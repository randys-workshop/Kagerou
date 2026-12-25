use kagerou_core::{AuditLog, KagerouConfig, PermissionTier};
use kagerou_harnessd::run_agent;
use kagerou_memory::MemoryStore;
use kagerou_providers::{OpenAICompatibleAdapter, ProviderAdapter};
use kagerou_tools::ToolRegistry;
use std::env;
use std::process::ExitCode;

fn main() -> ExitCode {
    let args: Vec<String> = env::args().collect();
    if args.len() < 2 {
        eprintln!("Usage: kagerou <health|config|memory|run> [options] [prompt]");
        return ExitCode::FAILURE;
    }

    let home = KagerouConfig::home_dir();
    let cfg = match KagerouConfig::load_or_default(&home.join("config.toml")) {
        Ok(c) => c,
        Err(e) => {
            eprintln!("config error: {e}");
            return ExitCode::FAILURE;
        }
    };

    match args[1].as_str() {
        "config" => {
            println!("{}", serde_json::to_string_pretty(&cfg).unwrap());
            ExitCode::SUCCESS
        }
        "health" => {
            let url = args.get(2).cloned().unwrap_or(cfg.default_provider_url);
            match OpenAICompatibleAdapter::local(&url).and_then(|a| a.health()) {
                Ok(true) => {
                    println!("OK: {url} is healthy");
                    ExitCode::SUCCESS
                }
                Ok(false) => {
                    eprintln!("UNHEALTHY: {url}");
                    ExitCode::FAILURE
                }
                Err(e) => {
                    eprintln!("ERROR: {e}");
                    ExitCode::FAILURE
                }
            }
        }
        "memory" => {
            let store = match MemoryStore::open(&home.join("memory.sqlite")) {
                Ok(s) => s,
                Err(e) => { eprintln!("memory error: {e}"); return ExitCode::FAILURE; }
            };
            let sub = args.get(2).map(|s| s.as_str()).unwrap_or("help");
            match sub {
                "add" if args.len() >= 6 => {
                    let source = args.get(6).map(|s| s.as_str()).unwrap_or("user");
                    match store.add(&args[3], &args[4], &args[5], source) {
                        Ok(id) => { println!("{id}"); ExitCode::SUCCESS }
                        Err(e) => { eprintln!("{e}"); ExitCode::FAILURE }
                    }
                }
                "list" if args.len() >= 4 => match store.list(&args[3]) {
                    Ok(rows) => { println!("{}", serde_json::to_string_pretty(&rows).unwrap()); ExitCode::SUCCESS }
                    Err(e) => { eprintln!("{e}"); ExitCode::FAILURE }
                },
                "search" if args.len() >= 5 => match store.search(&args[3], &args[4]) {
                    Ok(rows) => { println!("{}", serde_json::to_string_pretty(&rows).unwrap()); ExitCode::SUCCESS }
                    Err(e) => { eprintln!("{e}"); ExitCode::FAILURE }
                },
                "delete" if args.len() >= 4 => {
                    let Ok(id) = args[3].parse::<i64>() else { eprintln!("invalid id"); return ExitCode::FAILURE; };
                    match store.delete(id) {
                        Ok(n) => { println!("deleted {n}"); ExitCode::SUCCESS }
                        Err(e) => { eprintln!("{e}"); ExitCode::FAILURE }
                    }
                }
                "export" if args.len() >= 4 => match store.export_json(&args[3]) {
                    Ok(j) => { println!("{j}"); ExitCode::SUCCESS }
                    Err(e) => { eprintln!("{e}"); ExitCode::FAILURE }
                },
                _ => {
                    eprintln!("Usage: kagerou memory <add <scope> <key> <content> [source]|list <scope>|search <scope> <query>|delete <id>|export <scope>>");
                    ExitCode::FAILURE
                }
            }
        }
        "run" => {
            let mut url = cfg.default_provider_url.clone();
            let mut model = cfg.default_model.clone();
            let mut perm = cfg.default_permission;
            let mut workspace = env::current_dir().unwrap_or_else(|_| ".".into());
            let mut max_steps = cfg.max_steps;
            let mut max_tokens = cfg.max_tokens;
            let mut prompt_parts: Vec<String> = Vec::new();

            let mut i = 2;
            while i < args.len() {
                match args[i].as_str() {
                    "--url" if i + 1 < args.len() => { url = args[i + 1].clone(); i += 2; }
                    "--model" if i + 1 < args.len() => { model = args[i + 1].clone(); i += 2; }
                    "--workspace" if i + 1 < args.len() => { workspace = args[i + 1].clone().into(); i += 2; }
                    "--max-steps" if i + 1 < args.len() => { max_steps = args[i + 1].parse().unwrap_or(max_steps); i += 2; }
                    "--max-tokens" if i + 1 < args.len() => { max_tokens = args[i + 1].parse().unwrap_or(max_tokens); i += 2; }
                    "--perm" if i + 1 < args.len() => {
                        perm = match args[i + 1].as_str() {
                            "workspace_write" => PermissionTier::WorkspaceWrite,
                            "shell_approved" => PermissionTier::ShellApproved,
                            "shell_auto" => PermissionTier::ShellAuto,
                            _ => PermissionTier::ReadOnly,
                        };
                        i += 2;
                    }
                    other => { prompt_parts.push(other.to_string()); i += 1; }
                }
            }
            let prompt = prompt_parts.join(" ");
            if prompt.is_empty() {
                eprintln!("Usage: kagerou run [--url URL] [--model MODEL] [--perm read_only|workspace_write|shell_auto] [--workspace DIR] <prompt>");
                return ExitCode::FAILURE;
            }

            let adapter = match OpenAICompatibleAdapter::local(&url) {
                Ok(a) => a,
                Err(e) => { eprintln!("provider error: {e}"); return ExitCode::FAILURE; }
            };
            let tools = ToolRegistry::new(&workspace, perm);
            let audit = match AuditLog::new(home.join("audit.log")) {
                Ok(a) => a,
                Err(e) => { eprintln!("audit error: {e}"); return ExitCode::FAILURE; }
            };
            let mut system = "You are Kagerou, a concise local-first engineering assistant. Use provided tools when asked to inspect files or git state.".to_string();
            if let Some(agents) = tools.load_agents_md() {
                system.push_str("\n\n");
                system.push_str(&agents);
            }

            match run_agent(&adapter, &tools, &audit, &model, &system, &prompt, max_steps, max_tokens, Some(home.join("sessions"))) {
                Ok(res) => {
                    println!("{}", res.final_text);
                    eprintln!("[kagerou] session={} steps={} tool_calls={}", res.session_id, res.steps, res.tool_calls_executed);
                    ExitCode::SUCCESS
                }
                Err(e) => {
                    eprintln!("run error: {e}");
                    ExitCode::FAILURE
                }
            }
        }
        other => {
            eprintln!("Unknown subcommand: {other}");
            ExitCode::FAILURE
        }
    }
}
