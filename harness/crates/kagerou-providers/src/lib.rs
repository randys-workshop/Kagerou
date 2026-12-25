use kagerou_core::{enforce_outbound_policy, is_loopback_url, CoreError, ModelCapabilities};
use serde::{Deserialize, Serialize};
use serde_json::{json, Value};
use std::process::Command;
use std::time::Duration;
use thiserror::Error;

#[derive(Debug, Error)]
pub enum ProviderError {
    #[error("Core policy error: {0}")]
    Core(#[from] CoreError),
    #[error("HTTP error: {0}")]
    Http(String),
    #[error("JSON error: {0}")]
    Json(#[from] serde_json::Error),
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ChatMessage {
    pub role: String,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub content: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub tool_calls: Option<Vec<ToolCall>>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub tool_call_id: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ToolCall {
    #[serde(default)]
    pub id: String,
    #[serde(rename = "type", default = "default_fn_type")]
    pub kind: String,
    pub function: ToolCallFunction,
}

fn default_fn_type() -> String {
    "function".to_string()
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ToolCallFunction {
    pub name: String,
    pub arguments: Value,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ChatRequest {
    pub model: String,
    pub messages: Vec<ChatMessage>,
    pub max_tokens: usize,
    pub temperature: f32,
    #[serde(skip_serializing_if = "Vec::is_empty")]
    pub tools: Vec<Value>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Usage {
    #[serde(default)]
    pub prompt_tokens: usize,
    #[serde(default)]
    pub completion_tokens: usize,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ChatResponse {
    pub message: ChatMessage,
    pub finish_reason: String,
    pub usage: Usage,
}

pub trait ProviderAdapter: Send + Sync {
    fn capabilities(&self) -> ModelCapabilities;
    fn health(&self) -> Result<bool, ProviderError>;
    fn chat(&self, request: &ChatRequest) -> Result<ChatResponse, ProviderError>;
}

/// Optional macOS Keychain secret lookup (service=`kagerou.<provider>`).
pub fn read_keychain_secret(service: &str) -> Option<String> {
    let out = Command::new("security")
        .args(["find-generic-password", "-s", service, "-w"])
        .output()
        .ok()?;
    if out.status.success() {
        let s = String::from_utf8(out.stdout).ok()?.trim().to_string();
        if !s.is_empty() {
            return Some(s);
        }
    }
    None
}

/// OpenAI-compatible HTTP adapter covering Kagerou Engine (:8095), Splash-M1 (:8088),
/// llama.cpp, MLX/oMLX, Ollama, LM Studio, OpenAI, OpenRouter, DeepSeek, and xAI.
pub struct OpenAICompatibleAdapter {
    base_url: String,
    api_key: Option<String>,
    allow_external: bool,
    caps: ModelCapabilities,
    agent: ureq::Agent,
}

impl OpenAICompatibleAdapter {
    pub fn new(
        base_url: impl Into<String>,
        api_key: Option<String>,
        allow_external: bool,
        caps: ModelCapabilities,
    ) -> Result<Self, ProviderError> {
        let url = base_url.into().trim_end_matches('/').to_string();
        enforce_outbound_policy(&url, allow_external)?;
        let agent = ureq::AgentBuilder::new()
            .timeout_connect(Duration::from_secs(5))
            .timeout_read(Duration::from_secs(120))
            .build();
        Ok(Self {
            base_url: url,
            api_key,
            allow_external,
            caps,
            agent,
        })
    }

    pub fn local(base_url: impl Into<String>) -> Result<Self, ProviderError> {
        let u = base_url.into();
        let mut caps = ModelCapabilities::local_qwen4();
        caps.local = is_loopback_url(&u);
        Self::new(u, None, false, caps)
    }

    fn apply_auth(&self, req: ureq::Request) -> ureq::Request {
        if let Some(ref key) = self.api_key {
            req.set("Authorization", &format!("Bearer {key}"))
        } else {
            req
        }
    }
}

impl ProviderAdapter for OpenAICompatibleAdapter {
    fn capabilities(&self) -> ModelCapabilities {
        self.caps.clone()
    }

    fn health(&self) -> Result<bool, ProviderError> {
        enforce_outbound_policy(&self.base_url, self.allow_external)?;
        let url = format!("{}/health", self.base_url);
        let req = self.apply_auth(self.agent.get(&url));
        match req.call() {
            Ok(resp) => Ok(resp.status() == 200),
            Err(_) => {
                // Fallback to /v1/models for servers without /health
                let murl = format!("{}/v1/models", self.base_url);
                let resp = self
                    .apply_auth(self.agent.get(&murl))
                    .call()
                    .map_err(|e| ProviderError::Http(e.to_string()))?;
                Ok(resp.status() == 200)
            }
        }
    }

    fn chat(&self, request: &ChatRequest) -> Result<ChatResponse, ProviderError> {
        enforce_outbound_policy(&self.base_url, self.allow_external)?;
        let url = format!("{}/v1/chat/completions", self.base_url);
        let mut payload = json!({
            "model": request.model,
            "messages": request.messages,
            "max_tokens": request.max_tokens,
            "temperature": request.temperature,
        });
        if !request.tools.is_empty() {
            payload["tools"] = Value::Array(request.tools.clone());
        }
        let resp = self
            .apply_auth(self.agent.post(&url))
            .set("Content-Type", "application/json")
            .send_json(payload)
            .map_err(|e| ProviderError::Http(e.to_string()))?;
        let val: Value = resp
            .into_json()
            .map_err(|e| ProviderError::Http(e.to_string()))?;
        let choice = &val["choices"][0];
        let msg: ChatMessage = serde_json::from_value(choice["message"].clone())?;
        let finish_reason = choice["finish_reason"]
            .as_str()
            .unwrap_or("stop")
            .to_string();
        let usage: Usage = serde_json::from_value(val["usage"].clone()).unwrap_or(Usage {
            prompt_tokens: 0,
            completion_tokens: 0,
        });
        Ok(ChatResponse {
            message: msg,
            finish_reason,
            usage,
        })
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn adapter_rejects_external_url_when_disallowed() {
        let res = OpenAICompatibleAdapter::local("https://api.openai.com");
        assert!(res.is_err());
    }
}
