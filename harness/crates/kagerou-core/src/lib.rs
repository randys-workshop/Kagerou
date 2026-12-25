use chrono::Utc;
use serde::{Deserialize, Serialize};
use std::fs::{self, OpenOptions};
use std::io::Write;
use std::path::{Path, PathBuf};
use thiserror::Error;

#[derive(Debug, Error)]
pub enum CoreError {
    #[error("I/O error: {0}")]
    Io(#[from] std::io::Error),
    #[error("TOML parse error: {0}")]
    Toml(#[from] toml::de::Error),
    #[error("JSON error: {0}")]
    Json(#[from] serde_json::Error),
    #[error("Outbound policy denied non-loopback endpoint '{0}'")]
    OutboundDenied(String),
    #[error("Permission denied for tool '{tool}' under tier {tier:?}")]
    PermissionDenied { tool: String, tier: PermissionTier },
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum PermissionTier {
    ReadOnly,
    WorkspaceWrite,
    ShellApproved,
    ShellAuto,
}

impl Default for PermissionTier {
    fn default() -> Self {
        Self::ReadOnly
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ModelCapabilities {
    pub streaming: bool,
    pub tool_calling: bool,
    pub json_schema: bool,
    pub vision: bool,
    pub reasoning_effort: bool,
    pub max_context: usize,
    pub local: bool,
}

impl ModelCapabilities {
    pub fn local_qwen4() -> Self {
        Self {
            streaming: true,
            tool_calling: true,
            json_schema: true,
            vision: false,
            reasoning_effort: true,
            max_context: 1_048_576,
            local: true,
        }
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct KagerouConfig {
    pub default_provider_url: String,
    pub default_model: String,
    pub allow_external_providers: bool,
    pub default_permission: PermissionTier,
    pub max_steps: usize,
    pub max_tokens: usize,
}

impl Default for KagerouConfig {
    fn default() -> Self {
        Self {
            default_provider_url: "http://127.0.0.1:8088".to_string(),
            default_model: "local/qwen4-fable-5".to_string(),
            allow_external_providers: false,
            default_permission: PermissionTier::ReadOnly,
            max_steps: 8,
            max_tokens: 512,
        }
    }
}

impl KagerouConfig {
    pub fn home_dir() -> PathBuf {
        let base = std::env::var("HOME").unwrap_or_else(|_| ".".to_string());
        PathBuf::from(base).join(".kagerou")
    }

    pub fn load_or_default(path: &Path) -> Result<Self, CoreError> {
        if !path.exists() {
            return Ok(Self::default());
        }
        let raw = fs::read_to_string(path)?;
        Ok(toml::from_str(&raw)?)
    }
}

/// Returns true only for loopback addresses (`127.0.0.1`, `localhost`, `[::1]`).
pub fn is_loopback_url(url: &str) -> bool {
    let trimmed = url.trim().to_ascii_lowercase();
    let without_scheme = trimmed
        .strip_prefix("http://")
        .or_else(|| trimmed.strip_prefix("https://"))
        .unwrap_or(&trimmed);
    let host_port = without_scheme.split('/').next().unwrap_or("");
    let host = if let Some(rest) = host_port.strip_prefix('[') {
        rest.split(']').next().unwrap_or("")
    } else {
        host_port.split(':').next().unwrap_or("")
    };
    matches!(host, "127.0.0.1" | "localhost" | "::1")
}

/// Enforces local-first outbound policy: external endpoints fail closed unless explicitly allowed.
pub fn enforce_outbound_policy(url: &str, allow_external: bool) -> Result<(), CoreError> {
    if is_loopback_url(url) || allow_external {
        Ok(())
    } else {
        Err(CoreError::OutboundDenied(url.to_string()))
    }
}

/// Redacts common API key / bearer token patterns before logging or persisting outputs.
pub fn redact_secrets(input: &str) -> String {
    let prefixes = ["sk-", "pk-", "AIza", "ghp_", "hf_", "Bearer "];
    let mut out = String::with_capacity(input.len());
    for word in input.split_inclusive(|c: char| c.is_whitespace() || c == '"' || c == '\'' || c == ',') {
        let mut matched = false;
        for p in &prefixes {
            if let Some(idx) = word.find(p) {
                let tail = &word[idx + p.len()..];
                let token_len = tail
                    .chars()
                    .take_while(|c| c.is_ascii_alphanumeric() || *c == '_' || *c == '-' || *c == '.')
                    .count();
                if token_len >= 12 {
                    out.push_str(&word[..idx + p.len()]);
                    out.push_str("[REDACTED]");
                    out.push_str(&tail[token_len..]);
                    matched = true;
                    break;
                }
            }
        }
        if !matched {
            out.push_str(word);
        }
    }
    out
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct AuditEntry {
    pub ts: String,
    pub event: String,
    pub detail: String,
}

pub struct AuditLog {
    path: PathBuf,
}

impl AuditLog {
    pub fn new(path: PathBuf) -> Result<Self, CoreError> {
        if let Some(parent) = path.parent() {
            fs::create_dir_all(parent)?;
        }
        Ok(Self { path })
    }

    pub fn record(&self, event: &str, detail: &str) -> Result<(), CoreError> {
        let entry = AuditEntry {
            ts: Utc::now().to_rfc3339(),
            event: event.to_string(),
            detail: redact_secrets(detail),
        };
        let mut f = OpenOptions::new().create(true).append(true).open(&self.path)?;
        writeln!(f, "{}", serde_json::to_string(&entry)?)?;
        Ok(())
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn loopback_policy_blocks_external_by_default() {
        assert!(is_loopback_url("http://127.0.0.1:8088"));
        assert!(is_loopback_url("http://localhost:8095/v1"));
        assert!(is_loopback_url("http://[::1]:8088"));
        assert!(!is_loopback_url("https://api.openai.com/v1"));
        assert!(enforce_outbound_policy("http://127.0.0.1:8088", false).is_ok());
        assert!(enforce_outbound_policy("https://api.openai.com/v1", false).is_err());
        assert!(enforce_outbound_policy("https://api.openai.com/v1", true).is_ok());
    }

    #[test]
    fn redacts_tokens() {
        let raw = "key=sk-1234567890abcdef1234 and hf_abcdefghijklmnopqrstuvwxyz";
        let red = redact_secrets(raw);
        assert!(!red.contains("1234567890abcdef"));
        assert!(!red.contains("abcdefghijklmnop"));
        assert!(red.contains("[REDACTED]"));
    }
}
