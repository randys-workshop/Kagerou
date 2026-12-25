use chrono::Utc;
use kagerou_core::{redact_secrets, AuditLog, CoreError};
use kagerou_providers::{ChatMessage, ChatRequest, ProviderAdapter, ProviderError};
use kagerou_tools::ToolRegistry;
use serde::{Deserialize, Serialize};
use std::fs::{self, OpenOptions};
use std::io::Write;
use std::path::PathBuf;
use thiserror::Error;

#[derive(Debug, Error)]
pub enum HarnessError {
    #[error("Core error: {0}")]
    Core(#[from] CoreError),
    #[error("Provider error: {0}")]
    Provider(#[from] ProviderError),
    #[error("I/O error: {0}")]
    Io(#[from] std::io::Error),
    #[error("JSON error: {0}")]
    Json(#[from] serde_json::Error),
    #[error("Max steps ({0}) exceeded without final response")]
    MaxSteps(usize),
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct RunResult {
    pub session_id: String,
    pub steps: usize,
    pub final_text: String,
    pub tool_calls_executed: usize,
}

pub fn run_agent(
    adapter: &dyn ProviderAdapter,
    tools: &ToolRegistry,
    audit: &AuditLog,
    model: &str,
    system_prompt: &str,
    user_prompt: &str,
    max_steps: usize,
    max_tokens: usize,
    sessions_dir: Option<PathBuf>,
) -> Result<RunResult, HarnessError> {
    let session_id = format!("kgr-{}", Utc::now().format("%Y%m%d-%H%M%S"));
    let mut messages: Vec<ChatMessage> = vec![
        ChatMessage {
            role: "system".to_string(),
            content: Some(system_prompt.to_string()),
            tool_calls: None,
            tool_call_id: None,
        },
        ChatMessage {
            role: "user".to_string(),
            content: Some(user_prompt.to_string()),
            tool_calls: None,
            tool_call_id: None,
        },
    ];
    let tool_schemas = tools.schemas();
    let mut total_tool_calls = 0usize;

    let session_path = if let Some(dir) = sessions_dir {
        fs::create_dir_all(&dir)?;
        Some(dir.join(format!("{session_id}.jsonl")))
    } else {
        None
    };

    let append_session = |msg: &ChatMessage| -> Result<(), HarnessError> {
        if let Some(ref sp) = session_path {
            let mut f = OpenOptions::new().create(true).append(true).open(sp)?;
            writeln!(f, "{}", redact_secrets(&serde_json::to_string(msg)?))?;
        }
        Ok(())
    };
    append_session(&messages[1])?;

    for step in 1..=max_steps {
        let req = ChatRequest {
            model: model.to_string(),
            messages: messages.clone(),
            max_tokens,
            temperature: 0.0,
            tools: tool_schemas.clone(),
        };
        let resp = adapter.chat(&req)?;
        append_session(&resp.message)?;

        if let Some(tcs) = resp.message.tool_calls.clone().filter(|v| !v.is_empty()) {
            messages.push(resp.message);
            for tc in tcs {
                total_tool_calls += 1;
                audit.record(
                    "tool_call",
                    &format!("{} {}", tc.function.name, tc.function.arguments),
                )?;
                let output = match tools.execute(&tc.function.name, &tc.function.arguments) {
                    Ok(o) => o,
                    Err(e) => format!("TOOL_ERROR: {e}"),
                };
                let tmsg = ChatMessage {
                    role: "tool".to_string(),
                    content: Some(output),
                    tool_calls: None,
                    tool_call_id: Some(if tc.id.is_empty() {
                        format!("call_{step}")
                    } else {
                        tc.id
                    }),
                };
                append_session(&tmsg)?;
                messages.push(tmsg);
            }
            continue;
        }

        let final_text = resp.message.content.unwrap_or_default();
        audit.record(
            "run_complete",
            &format!("session={session_id} steps={step} tools={total_tool_calls}"),
        )?;
        return Ok(RunResult {
            session_id,
            steps: step,
            final_text,
            tool_calls_executed: total_tool_calls,
        });
    }

    Err(HarnessError::MaxSteps(max_steps))
}

#[cfg(test)]
mod tests {
    use super::*;
    use kagerou_core::{ModelCapabilities, PermissionTier};
    use kagerou_providers::{ChatResponse, ToolCall, ToolCallFunction, Usage};
    use serde_json::json;
    use std::sync::Mutex;

    struct MockAdapter {
        turn: Mutex<usize>,
    }

    impl ProviderAdapter for MockAdapter {
        fn capabilities(&self) -> ModelCapabilities {
            ModelCapabilities::local_qwen4()
        }
        fn health(&self) -> Result<bool, ProviderError> {
            Ok(true)
        }
        fn chat(&self, _req: &ChatRequest) -> Result<ChatResponse, ProviderError> {
            let mut t = self.turn.lock().unwrap();
            *t += 1;
            if *t == 1 {
                Ok(ChatResponse {
                    message: ChatMessage {
                        role: "assistant".into(),
                        content: None,
                        tool_calls: Some(vec![ToolCall {
                            id: "call_1".into(),
                            kind: "function".into(),
                            function: ToolCallFunction {
                                name: "list_dir".into(),
                                arguments: json!({"path": "."}),
                            },
                        }]),
                        tool_call_id: None,
                    },
                    finish_reason: "tool_calls".into(),
                    usage: Usage { prompt_tokens: 10, completion_tokens: 5 },
                })
            } else {
                Ok(ChatResponse {
                    message: ChatMessage {
                        role: "assistant".into(),
                        content: Some("Listed workspace successfully.".into()),
                        tool_calls: None,
                        tool_call_id: None,
                    },
                    finish_reason: "stop".into(),
                    usage: Usage { prompt_tokens: 20, completion_tokens: 6 },
                })
            }
        }
    }

    #[test]
    fn executes_tool_call_then_finishes() {
        let dir = std::env::temp_dir().join("kagerou_harness_test");
        let _ = fs::remove_dir_all(&dir);
        fs::create_dir_all(&dir).unwrap();
        let audit = AuditLog::new(dir.join("audit.log")).unwrap();
        let tools = ToolRegistry::new(".", PermissionTier::ReadOnly);
        let mock = MockAdapter { turn: Mutex::new(0) };

        let res = run_agent(
            &mock,
            &tools,
            &audit,
            "mock",
            "sys",
            "list files",
            4,
            128,
            Some(dir.join("sessions")),
        )
        .unwrap();
        assert_eq!(res.steps, 2);
        assert_eq!(res.tool_calls_executed, 1);
        assert_eq!(res.final_text, "Listed workspace successfully.");
        let _ = fs::remove_dir_all(&dir);
    }
}
