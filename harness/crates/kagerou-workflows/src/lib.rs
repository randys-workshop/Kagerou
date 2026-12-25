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
    #[error("Empty handoff chain")]
    EmptyChain,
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

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
pub struct RouteAlternative {
    pub bot: String,
    pub workflow: String,
    pub score: usize,
    pub matched_keywords: Vec<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
pub struct RouteDecision {
    pub bot: String,
    pub workflow: String,
    pub reason: String,
    pub confidence: f32,
    pub alternatives: Vec<RouteAlternative>,
}

struct RoutingRule {
    bot: &'static str,
    workflow: &'static str,
    keywords: &'static [(&'static str, usize)],
}

const ROUTING_RULES: &[RoutingRule] = &[
    RoutingRule {
        bot: "analyst",
        workflow: "digital-forensics",
        keywords: &[
            ("forensic", 4),
            ("forensics", 4),
            ("dfir", 4),
            ("pcap", 4),
            ("memory dump", 4),
            ("ioc", 4),
            ("artifact", 3),
            ("artifacts", 3),
            ("evidence", 3),
            ("timeline", 3),
            ("triage", 3),
            ("malware", 3),
            ("breach", 3),
            ("incident", 2),
            ("logs", 2),
            ("log", 2),
        ],
    },
    RoutingRule {
        bot: "reviewer",
        workflow: "code-review",
        keywords: &[
            ("code review", 4),
            ("pull request", 4),
            ("security review", 4),
            ("review", 3),
            ("audit", 3),
            ("diff", 3),
            ("pr", 3),
            ("vulnerability", 3),
            ("verify", 2),
            ("regression", 2),
            ("inspect", 2),
            ("quality", 2),
            ("check", 1),
        ],
    },
    RoutingRule {
        bot: "engineer",
        workflow: "software-engineering",
        keywords: &[
            ("implement", 3),
            ("refactor", 3),
            ("debug", 3),
            ("fix", 3),
            ("bug", 3),
            ("compile", 3),
            ("unit test", 3),
            ("feature", 3),
            ("endpoint", 3),
            ("crate", 3),
            ("patch", 3),
            ("build", 2),
            ("test", 2),
            ("tests", 2),
            ("api", 2),
            ("function", 2),
            ("module", 2),
            ("edit", 2),
            ("rust", 2),
            ("python", 2),
            ("typescript", 2),
            ("code", 1),
            ("write", 1),
        ],
    },
    RoutingRule {
        bot: "researcher",
        workflow: "research",
        keywords: &[
            ("research", 4),
            ("literature", 4),
            ("summarize", 3),
            ("summary", 3),
            ("compare", 3),
            ("explain", 3),
            ("synthesis", 3),
            ("synthesize", 3),
            ("paper", 3),
            ("papers", 3),
            ("documentation", 3),
            ("tradeoffs", 3),
            ("trade-offs", 3),
            ("docs", 2),
            ("report", 2),
            ("overview", 2),
            ("background", 2),
            ("benchmark", 2),
            ("benchmarks", 2),
            ("difference", 2),
        ],
    },
    RoutingRule {
        bot: "operator",
        workflow: "automation",
        keywords: &[
            ("automate", 4),
            ("automation", 4),
            ("cron", 4),
            ("runbook", 4),
            ("ci/cd", 4),
            ("deploy", 3),
            ("pipeline", 3),
            ("schedule", 3),
            ("workflow", 3),
            ("batch", 3),
            ("orchestrate", 3),
            ("restart", 3),
            ("backup", 3),
            ("ops", 3),
            ("script", 2),
            ("service", 2),
            ("sync", 2),
            ("monitor", 2),
            ("ci", 2),
        ],
    },
];

fn matches_keyword(lower_prompt: &str, tokens: &[&str], keyword: &str) -> bool {
    if keyword.contains(' ') || keyword.contains('/') || keyword.contains('-') {
        lower_prompt.contains(keyword)
    } else {
        tokens.iter().any(|t| *t == keyword)
    }
}

/// Transparent rule-based router selecting the best specialist bot for `prompt`.
pub fn route_task(prompt: &str, reg: &BotRegistry) -> RouteDecision {
    let lower = prompt.to_lowercase();
    let tokens: Vec<&str> = lower
        .split(|c: char| !c.is_alphanumeric())
        .filter(|t| !t.is_empty())
        .collect();

    let mut scored: Vec<RouteAlternative> = ROUTING_RULES
        .iter()
        .filter(|rule| reg.by_name(rule.bot).is_ok())
        .filter_map(|rule| {
            let mut score = 0usize;
            let mut matched = Vec::new();
            for &(kw, weight) in rule.keywords {
                if matches_keyword(&lower, &tokens, kw) {
                    score += weight;
                    matched.push(format!("{kw} (+{weight})"));
                }
            }
            if score > 0 {
                Some(RouteAlternative {
                    bot: rule.bot.to_string(),
                    workflow: rule.workflow.to_string(),
                    score,
                    matched_keywords: matched,
                })
            } else {
                None
            }
        })
        .collect();

    scored.sort_by(|a, b| b.score.cmp(&a.score).then_with(|| a.bot.cmp(&b.bot)));

    if let Some(winner) = scored.first().cloned() {
        let alternatives: Vec<RouteAlternative> = scored.into_iter().skip(1).collect();
        let runner_up_score = alternatives.first().map(|a| a.score).unwrap_or(0);
        let raw_conf =
            winner.score as f32 / (winner.score as f32 + runner_up_score as f32 + 2.0);
        let confidence = (raw_conf.clamp(0.35, 0.99) * 100.0).round() / 100.0;
        let comparison = match alternatives.first() {
            Some(alt) => format!("over {} (score {})", alt.workflow, alt.score),
            None => "with no competing rule matches".to_string(),
        };
        let reason = format!(
            "Matched {} keywords [{}] (score {}) {}",
            winner.workflow,
            winner.matched_keywords.join(", "),
            winner.score,
            comparison
        );
        RouteDecision {
            bot: winner.bot,
            workflow: winner.workflow,
            reason,
            confidence,
            alternatives,
        }
    } else {
        let fallback = reg
            .by_name("engineer")
            .ok()
            .or_else(|| reg.list().into_iter().next())
            .expect("BotRegistry must contain at least one bot");
        RouteDecision {
            bot: fallback.name.clone(),
            workflow: fallback.workflow.clone(),
            reason: "No domain-specific keywords matched; defaulted to fallback specialist"
                .to_string(),
            confidence: 0.25,
            alternatives: Vec::new(),
        }
    }
}

/// Parse a comma-separated handoff chain (e.g. `"researcher,engineer,reviewer"`).
pub fn parse_handoff_chain<'a>(
    chain: &str,
    reg: &'a BotRegistry,
) -> Result<Vec<&'a BotProfile>, WorkflowError> {
    let names: Vec<&str> = chain
        .split(',')
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .collect();
    if names.is_empty() {
        return Err(WorkflowError::EmptyChain);
    }
    let mut bots = Vec::with_capacity(names.len());
    for name in names {
        bots.push(reg.by_name(name)?);
    }
    Ok(bots)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn test_registry() -> BotRegistry {
        BotRegistry::load(Path::new("/nonexistent/kagerou/bots")).unwrap()
    }

    #[test]
    fn resolves_builtin_bots_and_workflows() {
        let reg = test_registry();
        assert_eq!(reg.list().len(), 5);
        assert_eq!(
            reg.by_workflow("digital-forensics").unwrap().permission,
            PermissionTier::ReadOnly
        );
        assert_eq!(
            reg.by_workflow("digital-forensics").unwrap().memory_scope,
            "case:default"
        );
        assert_eq!(
            reg.by_name("engineer").unwrap().workflow,
            "software-engineering"
        );
        assert!(reg.by_name("missing").is_err());
    }

    #[test]
    fn routes_all_five_categories() {
        let reg = test_registry();

        let forensics = route_task("analyze forensic logs for alice", &reg);
        assert_eq!(forensics.bot, "analyst");
        assert_eq!(forensics.workflow, "digital-forensics");
        assert!(forensics.reason.contains("forensic"));

        let eng = route_task("implement and refactor the parser module with unit test", &reg);
        assert_eq!(eng.bot, "engineer");
        assert_eq!(eng.workflow, "software-engineering");

        let research = route_task("research and summarize recent papers on caching tradeoffs", &reg);
        assert_eq!(research.bot, "researcher");
        assert_eq!(research.workflow, "research");

        let ops = route_task("automate the nightly backup cron pipeline and runbook", &reg);
        assert_eq!(ops.bot, "operator");
        assert_eq!(ops.workflow, "automation");

        let review = route_task("perform a code review and security audit of this pull request", &reg);
        assert_eq!(review.bot, "reviewer");
        assert_eq!(review.workflow, "code-review");
    }

    #[test]
    fn route_fallback_and_alternatives() {
        let reg = test_registry();

        let fallback = route_task("hello there", &reg);
        assert_eq!(fallback.bot, "engineer");
        assert_eq!(fallback.confidence, 0.25);
        assert!(fallback.alternatives.is_empty());

        let mixed = route_task("audit forensic evidence and review code", &reg);
        assert_eq!(mixed.bot, "analyst");
        assert!(!mixed.alternatives.is_empty());
        assert_eq!(mixed.alternatives[0].bot, "reviewer");
    }

    #[test]
    fn parses_handoff_chain() {
        let reg = test_registry();

        let chain = parse_handoff_chain("researcher, engineer , reviewer", &reg).unwrap();
        let names: Vec<&str> = chain.iter().map(|b| b.name.as_str()).collect();
        assert_eq!(names, vec!["researcher", "engineer", "reviewer"]);

        assert!(matches!(
            parse_handoff_chain("  ,  ", &reg),
            Err(WorkflowError::EmptyChain)
        ));
        assert!(matches!(
            parse_handoff_chain("researcher,missing", &reg),
            Err(WorkflowError::UnknownBot(_))
        ));
    }
}
