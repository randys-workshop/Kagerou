use chrono::Utc;
use kagerou_core::redact_secrets;
use rusqlite::{params, Connection};
use serde::{Deserialize, Serialize};
use std::fs;
use std::path::Path;
use thiserror::Error;

#[derive(Debug, Error)]
pub enum MemoryError {
    #[error("SQLite error: {0}")]
    Sqlite(#[from] rusqlite::Error),
    #[error("I/O error: {0}")]
    Io(#[from] std::io::Error),
    #[error("JSON error: {0}")]
    Json(#[from] serde_json::Error),
    #[error("Invalid scope '{0}' (expected user|project|repo|bot|shared|case:<id>)")]
    InvalidScope(String),
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct MemoryRecord {
    pub id: i64,
    pub scope: String,
    pub key: String,
    pub content: String,
    pub source: String,
    pub updated_at: String,
}

const VALID_PREFIXES: &[&str] = &["user:", "project:", "repo:", "bot:", "shared:", "case:"];

pub fn validate_scope(scope: &str) -> Result<(), MemoryError> {
    if VALID_PREFIXES.iter().any(|p| scope.starts_with(p) && scope.len() > p.len()) {
        Ok(())
    } else {
        Err(MemoryError::InvalidScope(scope.to_string()))
    }
}

pub struct MemoryStore {
    conn: Connection,
}

impl MemoryStore {
    pub fn open(path: &Path) -> Result<Self, MemoryError> {
        if let Some(parent) = path.parent() {
            fs::create_dir_all(parent)?;
        }
        let conn = Connection::open(path)?;
        conn.pragma_update(None, "journal_mode", "WAL")?;
        conn.pragma_update(None, "foreign_keys", "ON")?;
        Self::init_schema(&conn)?;
        Ok(Self { conn })
    }

    pub fn open_in_memory() -> Result<Self, MemoryError> {
        let conn = Connection::open_in_memory()?;
        Self::init_schema(&conn)?;
        Ok(Self { conn })
    }

    fn init_schema(conn: &Connection) -> Result<(), MemoryError> {
        conn.execute_batch(
            "CREATE TABLE IF NOT EXISTS memories (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                scope TEXT NOT NULL,
                key TEXT NOT NULL,
                content TEXT NOT NULL,
                source TEXT NOT NULL DEFAULT 'user',
                updated_at TEXT NOT NULL
            );
            CREATE INDEX IF NOT EXISTS idx_memories_scope ON memories(scope);
            CREATE VIRTUAL TABLE IF NOT EXISTS memories_fts USING fts5(
                key, content, content='memories', content_rowid='id'
            );
            CREATE TRIGGER IF NOT EXISTS memories_ai AFTER INSERT ON memories BEGIN
                INSERT INTO memories_fts(rowid, key, content) VALUES (new.id, new.key, new.content);
            END;
            CREATE TRIGGER IF NOT EXISTS memories_ad AFTER DELETE ON memories BEGIN
                INSERT INTO memories_fts(memories_fts, rowid, key, content) VALUES('delete', old.id, old.key, old.content);
            END;
            CREATE TRIGGER IF NOT EXISTS memories_au AFTER UPDATE ON memories BEGIN
                INSERT INTO memories_fts(memories_fts, rowid, key, content) VALUES('delete', old.id, old.key, old.content);
                INSERT INTO memories_fts(rowid, key, content) VALUES (new.id, new.key, new.content);
            END;",
        )?;
        Ok(())
    }

    pub fn add(&self, scope: &str, key: &str, content: &str, source: &str) -> Result<i64, MemoryError> {
        validate_scope(scope)?;
        let clean = redact_secrets(content);
        let ts = Utc::now().to_rfc3339();
        self.conn.execute(
            "INSERT INTO memories (scope, key, content, source, updated_at) VALUES (?1, ?2, ?3, ?4, ?5)",
            params![scope, key, clean, source, ts],
        )?;
        Ok(self.conn.last_insert_rowid())
    }

    pub fn list(&self, scope: &str) -> Result<Vec<MemoryRecord>, MemoryError> {
        validate_scope(scope)?;
        let mut stmt = self.conn.prepare(
            "SELECT id, scope, key, content, source, updated_at FROM memories WHERE scope = ?1 ORDER BY id ASC",
        )?;
        let rows = stmt
            .query_map(params![scope], |r| {
                Ok(MemoryRecord {
                    id: r.get(0)?,
                    scope: r.get(1)?,
                    key: r.get(2)?,
                    content: r.get(3)?,
                    source: r.get(4)?,
                    updated_at: r.get(5)?,
                })
            })?
            .collect::<Result<Vec<_>, _>>()?;
        Ok(rows)
    }

    /// Scoped FTS5 search — strictly confined to `scope` (never leaks across `case:<id>`!).
    pub fn search(&self, scope: &str, query: &str) -> Result<Vec<MemoryRecord>, MemoryError> {
        validate_scope(scope)?;
        let mut stmt = self.conn.prepare(
            "SELECT m.id, m.scope, m.key, m.content, m.source, m.updated_at
             FROM memories_fts f
             JOIN memories m ON m.id = f.rowid
             WHERE m.scope = ?1 AND memories_fts MATCH ?2
             ORDER BY rank",
        )?;
        let rows = stmt
            .query_map(params![scope, query], |r| {
                Ok(MemoryRecord {
                    id: r.get(0)?,
                    scope: r.get(1)?,
                    key: r.get(2)?,
                    content: r.get(3)?,
                    source: r.get(4)?,
                    updated_at: r.get(5)?,
                })
            })?
            .collect::<Result<Vec<_>, _>>()?;
        Ok(rows)
    }

    pub fn delete(&self, id: i64) -> Result<usize, MemoryError> {
        Ok(self.conn.execute("DELETE FROM memories WHERE id = ?1", params![id])?)
    }

    pub fn export_json(&self, scope: &str) -> Result<String, MemoryError> {
        Ok(serde_json::to_string_pretty(&self.list(scope)?)?)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn enforces_strict_case_isolation_and_fts_search() {
        let store = MemoryStore::open_in_memory().unwrap();
        store.add("case:001", "artifact", "suspicious login from alice", "verified_parser").unwrap();
        store.add("case:002", "artifact", "suspicious login from bob", "verified_parser").unwrap();

        let r1 = store.search("case:001", "suspicious").unwrap();
        assert_eq!(r1.len(), 1);
        assert!(r1[0].content.contains("alice"));
        assert!(!r1[0].content.contains("bob"));

        let r2 = store.list("case:002").unwrap();
        assert_eq!(r2.len(), 1);
        assert!(r2[0].content.contains("bob"));
    }

    #[test]
    fn rejects_invalid_scope_and_redacts_secrets() {
        let store = MemoryStore::open_in_memory().unwrap();
        assert!(store.add("global", "k", "v", "user").is_err());
        store.add("user:default", "note", "token sk-1234567890abcdef9999", "user").unwrap();
        let rows = store.list("user:default").unwrap();
        assert!(!rows[0].content.contains("1234567890abcdef"));
        assert!(rows[0].content.contains("[REDACTED]"));
    }
}
