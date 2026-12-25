use kagerou_core::PermissionTier;
use serde::{Deserialize, Serialize};
use std::collections::BTreeMap;
use std::fs;
use std::path::Path;
use thiserror::Error;

#[derive(Debug, Error)]
pub enum WorkflowError {
    #[error("I/O error: {0}")]
    Io(#[from] std::io::Error),
    #[error("TOML parse error: {0}")]
    Toml(#[from] toml::de::Error),
    #[error("Unknown bot '{0}'")]
    UnknownBot(String),
    #[error("Unknown workflow '{0}'")]
    UnknownWorkflow(String),
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct BotProfile {
    pub name: String,
    pub workflow: String,
    pub description: String,
    pub primary_model: String,
    pub fallback_model: Option<String>,
    pub provider_url: String,
    pub permission: PermissionTier,
    pub memory_scope: String,
    pub reasoning_effort: String,
    pub max_steps: usize,
    pub max_tokens: usize,
    pub system_prompt: String,
}

/// Built-in lean specialist team (overridable via `~/.kagerou/bots/*.toml`).
pub fn default_bots() -> Vec<BotProfile> {
    vec![
        BotProfile {
            name: "engineer".into(),
            workflow: "software-engineering".into(),
            description: "Software development, debugging, refactoring, and automated testing.".into(),
            primary_model: "local/qwen4-fable-5".into(),
            fallback_model: Some("local/agent-venus-35b-a3b".into()),
            provider_url: "http://127.0.0.1:8088".into(),
            permission: PermissionTier::WorkspaceWrite,
            memory_scope: "bot:engineer".into(),
            reasoning_effort: "none".into(),
            max_steps: 12,
            max_tokens: 1024,
            system_prompt: "You are Kagerou Engineer. Write clean, minimal, verified code and inspect files before editing.".into(),
        },
        BotProfile {
            name: "analyst".into(),
            workflow: "digital-forensics".into(),
            description: "Read-only DFIR log/artifact analysis and evidence-attributed reporting (Rolo-ready).".into(),
            primary_model: "local/agent-venus-35b-a3b".into(),
            fallback_model: Some("local/qwen4-fable-5".into()),
            provider_url: "http://127.0.0.1:8088".into(),
            permission: PermissionTier::ReadOnly,
            memory_scope: "case:default".into(),
            reasoning_effort: "low".into(),
            max_steps: 10,
            max_tokens: 1024,
            system_prompt: "You are Kagerou Analyst (read-only). Clearly separate verified artifact facts from AI-generated interpretations, cite source paths, and never modify evidence.".into(),
        },
        BotProfile {
            name: "researcher".into(),
            workflow: "research".into(),
            description: "Document analysis, technical synthesis, and long-context reasoning.".into(),
            primary_model: "local/qwen4-fable-5".into(),
            fallback_model: None,
            provider_url: "http://127.0.0.1:8088".into(),
            permission: PermissionTier::ReadOnly,
            memory_scope: "bot:researcher".into(),
            reasoning_effort: "low".into(),
            max_steps: 8,
            max_tokens: 1024,
            system_prompt: "You are Kagerou Researcher. Synthesize findings concisely from provided sources and flag uncertainties explicitly.".into(),
        },
        BotProfile {
            name: "operator".into(),
            workflow: "automation".into(),
            description: "Structured tool execution, workflow automation, and operational coordination.".into(),
            primary_model: "local/agent-venus-35b-a3b".into(),
            fallback_model: Some("local/qwen4-fable-5".into()),
            provider_url: "http://127.0.0.1:8088".into(),
            permission: PermissionTier::ShellApproved,
            memory_scope: "bot:operator".into(),
            reasoning_effort: "none".into(),
            max_steps: 10,
            max_tokens: 512,
            system_prompt: "You are Kagerou Operator. Execute structured tasks carefully within explicit permission boundaries.".into(),
        },
        BotProfile {
            name: "reviewer".into(),
            workflow: "code-review".into(),
            description: "Independent read-only code review, quality checks, and verification.".into(),
            primary_model: "local/qwen4-fable-5".into(),
            fallback_model: None,
            provider_url: "http://127.0.0.1:8088".into(),
            permission: PermissionTier::ReadOnly,
            memory_scope: "bot:reviewer".into(),
            reasoning_effort: "low".into(),
            max_steps: 8,
            max_tokens: 1024,
            system_prompt: "You are Kagerou Reviewer (read-only). Audit code and git status for bugs, risks, and missing tests without modifying files.".into(),
        },
    ]
}

pub struct BotRegistry {
    bots: BTreeMap<String, BotProfile>,
}

impl BotRegistry {
    pub fn load(bots_dir: &Path) -> Result<Self, WorkflowError> {
        let mut map = BTreeMap::new();
        for b in default_bots() {
            map.insert(b.name.clone(), b);
        }
        if bots_dir.is_dir() {
            for entry in fs::read_dir(bots_dir)? {
                let path = entry?.path();
                if path.extension().and_then(|e| e.to_str()) == Some("toml") {
                    let raw = fs::read_to_string(&path)?;
                    let profile: BotProfile = toml::from_str(&raw)?;
                    map.insert(profile.name.clone(), profile);
                }
            }
        }
        Ok(Self { bots: map })
    }

    pub fn list(&self) -> Vec<&BotProfile> {
        self.bots.values().collect()
    }

    pub fn by_name(&self, name: &str) -> Result<&BotProfile, WorkflowError> {
        self.bots
            .get(name)
            .ok_or_else(|| WorkflowError::UnknownBot(name.to_string()))
    }

    pub fn by_workflow(&self, slug: &str) -> Result<&BotProfile, WorkflowError> {
        self.bots
            .values()
            .find(|b| b.workflow == slug)
            .ok_or_else(|| WorkflowError::UnknownWorkflow(slug.to_string()))
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn resolves_builtin_bots_and_workflows() {
        let reg = BotRegistry::load(Path::new("/nonexistent/kagerou/bots")).unwrap();
        assert_eq!(reg.list().len(), 5);
        assert_eq!(reg.by_workflow("digital-forensics").unwrap().permission, PermissionTier::ReadOnly);
        assert_eq!(reg.by_workflow("digital-forensics").unwrap().memory_scope, "case:default");
        assert_eq!(reg.by_name("engineer").unwrap().workflow, "software-engineering");
        assert!(reg.by_name("missing").is_err());
    }
}
