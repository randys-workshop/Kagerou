use kagerou_core::{redact_secrets, CoreError, PermissionTier};
use serde_json::{json, Value};
use std::fs;
use std::path::{Component, Path, PathBuf};
use std::process::Command;
use thiserror::Error;

#[derive(Debug, Error)]
pub enum ToolError {
    #[error("Core error: {0}")]
    Core(#[from] CoreError),
    #[error("I/O error: {0}")]
    Io(#[from] std::io::Error),
    #[error("Unknown tool: {0}")]
    UnknownTool(String),
    #[error("Invalid arguments: {0}")]
    InvalidArgs(String),
    #[error("Path escapes workspace root: {0}")]
    PathEscape(String),
}

pub struct ToolRegistry {
    workspace_root: PathBuf,
    permission: PermissionTier,
}

impl ToolRegistry {
    pub fn new(workspace_root: impl Into<PathBuf>, permission: PermissionTier) -> Self {
        let root = workspace_root.into();
        let canon = fs::canonicalize(&root).unwrap_or(root);
        Self {
            workspace_root: canon,
            permission,
        }
    }

    pub fn schemas(&self) -> Vec<Value> {
        let mut tools = vec![
            json!({
                "type": "function",
                "function": {
                    "name": "read_file",
                    "description": "Read a text file inside the workspace.",
                    "parameters": {
                        "type": "object",
                        "properties": { "path": { "type": "string" } },
                        "required": ["path"]
                    }
                }
            }),
            json!({
                "type": "function",
                "function": {
                    "name": "list_dir",
                    "description": "List entries in a directory inside the workspace.",
                    "parameters": {
                        "type": "object",
                        "properties": { "path": { "type": "string" } }
                    }
                }
            }),
            json!({
                "type": "function",
                "function": {
                    "name": "git_status",
                    "description": "Show concise git status for the workspace.",
                    "parameters": { "type": "object", "properties": {} }
                }
            }),
        ];
        if matches!(
            self.permission,
            PermissionTier::WorkspaceWrite | PermissionTier::ShellApproved | PermissionTier::ShellAuto
        ) {
            tools.push(json!({
                "type": "function",
                "function": {
                    "name": "write_file",
                    "description": "Create or overwrite a text file inside the workspace.",
                    "parameters": {
                        "type": "object",
                        "properties": {
                            "path": { "type": "string" },
                            "content": { "type": "string" }
                        },
                        "required": ["path", "content"]
                    }
                }
            }));
        }
        if matches!(self.permission, PermissionTier::ShellAuto) {
            tools.push(json!({
                "type": "function",
                "function": {
                    "name": "run_shell",
                    "description": "Execute a shell command inside the workspace.",
                    "parameters": {
                        "type": "object",
                        "properties": { "command": { "type": "string" } },
                        "required": ["command"]
                    }
                }
            }));
        }
        tools
    }

    fn resolve_inside_workspace(&self, rel: &str) -> Result<PathBuf, ToolError> {
        let p = Path::new(rel);
        if p.is_absolute() {
            let canon = fs::canonicalize(p).unwrap_or_else(|_| p.to_path_buf());
            if !canon.starts_with(&self.workspace_root) {
                return Err(ToolError::PathEscape(rel.to_string()));
            }
            return Ok(canon);
        }
        let mut out = self.workspace_root.clone();
        for comp in p.components() {
            match comp {
                Component::CurDir => {}
                Component::Normal(seg) => out.push(seg),
                Component::ParentDir => return Err(ToolError::PathEscape(rel.to_string())),
                _ => return Err(ToolError::PathEscape(rel.to_string())),
            }
        }
        Ok(out)
    }

    pub fn execute(&self, name: &str, raw_args: &Value) -> Result<String, ToolError> {
        let args: Value = if let Some(s) = raw_args.as_str() {
            serde_json::from_str(s).unwrap_or_else(|_| json!({}))
        } else {
            raw_args.clone()
        };

        let result = match name {
            "read_file" => {
                let path = args["path"]
                    .as_str()
                    .ok_or_else(|| ToolError::InvalidArgs("missing 'path'".into()))?;
                let resolved = self.resolve_inside_workspace(path)?;
                let mut content = fs::read_to_string(resolved)?;
                if content.len() > 16_384 {
                    content.truncate(16_384);
                    content.push_str("\n...[truncated]");
                }
                Ok(content)
            }
            "list_dir" => {
                let rel = args["path"].as_str().unwrap_or(".");
                let resolved = self.resolve_inside_workspace(rel)?;
                let mut entries = Vec::new();
                for e in fs::read_dir(resolved)? {
                    let e = e?;
                    let suffix = if e.path().is_dir() { "/" } else { "" };
                    entries.push(format!("{}{}", e.file_name().to_string_lossy(), suffix));
                }
                entries.sort();
                Ok(entries.join("\n"))
            }
            "git_status" => {
                let out = Command::new("git")
                    .args(["status", "--short"])
                    .current_dir(&self.workspace_root)
                    .output()?;
                Ok(String::from_utf8_lossy(&out.stdout).to_string())
            }
            "write_file" => {
                if self.permission == PermissionTier::ReadOnly {
                    return Err(ToolError::Core(CoreError::PermissionDenied {
                        tool: name.to_string(),
                        tier: self.permission,
                    }));
                }
                let path = args["path"]
                    .as_str()
                    .ok_or_else(|| ToolError::InvalidArgs("missing 'path'".into()))?;
                let content = args["content"]
                    .as_str()
                    .ok_or_else(|| ToolError::InvalidArgs("missing 'content'".into()))?;
                let resolved = self.resolve_inside_workspace(path)?;
                if let Some(parent) = resolved.parent() {
                    fs::create_dir_all(parent)?;
                }
                fs::write(&resolved, content)?;
                Ok(format!("Wrote {} bytes to {}", content.len(), path))
            }
            "run_shell" => {
                if self.permission != PermissionTier::ShellAuto {
                    return Err(ToolError::Core(CoreError::PermissionDenied {
                        tool: name.to_string(),
                        tier: self.permission,
                    }));
                }
                let cmd = args["command"]
                    .as_str()
                    .ok_or_else(|| ToolError::InvalidArgs("missing 'command'".into()))?;
                let out = Command::new("sh")
                    .args(["-c", cmd])
                    .current_dir(&self.workspace_root)
                    .output()?;
                let mut combined = String::new();
                combined.push_str(&String::from_utf8_lossy(&out.stdout));
                if !out.stderr.is_empty() {
                    combined.push_str("\n[stderr]\n");
                    combined.push_str(&String::from_utf8_lossy(&out.stderr));
                }
                Ok(combined)
            }
            _ => Err(ToolError::UnknownTool(name.to_string())),
        }?;
        Ok(redact_secrets(&result))
    }

    /// Loads `AGENTS.md` from workspace root if present.
    pub fn load_agents_md(&self) -> Option<String> {
        let p = self.workspace_root.join("AGENTS.md");
        fs::read_to_string(p).ok()
    }

    /// Loads `SKILL.md` files from `<skills_dir>/<skill>/SKILL.md` or `<skills_dir>/*.md`.
    pub fn load_skills(skills_dir: &Path) -> Vec<(String, String)> {
        let mut out = Vec::new();
        let Ok(entries) = fs::read_dir(skills_dir) else {
            return out;
        };
        for entry in entries.flatten() {
            let path = entry.path();
            let skill_md = if path.is_dir() {
                path.join("SKILL.md")
            } else {
                continue;
            };
            if let Ok(content) = fs::read_to_string(&skill_md) {
                let name = entry.file_name().to_string_lossy().to_string();
                out.push((name, content));
            }
        }
        out.sort_by(|a, b| a.0.cmp(&b.0));
        out
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn read_only_denies_write_and_shell() {
        let reg = ToolRegistry::new(".", PermissionTier::ReadOnly);
        assert!(reg
            .execute("write_file", &json!({"path": "x.txt", "content": "hi"}))
            .is_err());
        assert!(reg
            .execute("run_shell", &json!({"command": "echo hi"}))
            .is_err());
    }

    #[test]
    fn blocks_parent_traversal() {
        let reg = ToolRegistry::new(".", PermissionTier::ReadOnly);
        assert!(reg
            .execute("read_file", &json!({"path": "../../etc/passwd"}))
            .is_err());
    }
}
