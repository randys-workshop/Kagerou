# Kagerou (影狼) — Architecture & Wire Contracts

**Organization:** Randy’s Workshop  
**Status:** Phase 0 Baseline Specification (`2026-12-25`)

## High-Level Topology

```text
Kagerou Studio (SwiftUI) ──┐
                           ├── Unix Socket (~/.kagerou/run/harness.sock) / 127.0.0.1:8096
kagerou CLI (headless) ────┘
                           ▼
             ┌────────────────────────────────────┐
             │      kagerou-harnessd (Rust)       │
             │  Loop · Checkpoints · Audit · Auth │
             └──┬──────────┬──────────┬──────────┬┘
                │          │          │          │
        kagerou-workflows  │    kagerou-tools    │
        (Bots & Routing)   │  (FS/Shell/Git/MCP) │
                           │          │          │
                   kagerou-memory     ▼          ▼
                   (SQLite + Vec)  Rolo DFIR  kagerou-providers
                                  (Deferred)  (Normalized Trait)
                                               ├── OpenAI-compatible (Kagerou Engine :8095,
                                               │   Splash-M1 :8088, llama.cpp, MLX, Ollama,
                                               │   LM Studio, OpenAI, OpenRouter, DeepSeek, xAI)
                                               ├── Anthropic API (optional, Keychain)
                                               └── Google Gemini API (optional, Keychain)
```

## Language & Module Boundaries

| Layer | Language | Responsibility | Hard Boundary |
| :--- | :--- | :--- | :--- |
| **Kagerou Engine** | Swift + Metal 3 | Local model loading, Metal kernels, speculative decoding, KV/prompt cache | Zero agent, UI, or forensic dependencies |
| **Kagerou Harness** | Rust (`harness/`) | Agent loop, provider normalization, permissions, memory, MCP, workflows, CLI | No duplicated Metal math |
| **Kagerou Bench** | Python (`bench/`) | Reproducible throughput, capability, lifecycle, and tensor-hash benchmarks | Frozen `bench.py` core for historical continuity |
| **Kagerou Studio** | SwiftUI (`app/`) | Thin menu bar / management UI consuming harness UDS/HTTP | No direct provider or inference logic |
| **Rolo (Proposed)** | Independent backend | Read-only deterministic DFIR parsing, hashing, timeline, case storage | Accessed strictly via MCP / read-only API from `analyst` bot |

## Configuration & State Root (`~/.kagerou/`)

```text
~/.kagerou/
├── config.toml         # Default backend, memory ceiling, outbound policy (deny by default)
├── bots/*.toml         # Specialist bot definitions (primary/fallback model, tools, scopes, perms)
├── workflows/*.toml    # Manual workflows & future auto-routing rules
├── memory.sqlite       # SQLite WAL: scoped memory + FTS5 + local embeddings
├── sessions/*.jsonl    # Append-only replayable session transcripts & checkpoints
├── audit.log           # Tool calls, approvals, external provider transfer decisions
└── run/harness.sock    # Primary local IPC Unix domain socket
```

Secrets/API keys are stored exclusively in **macOS Keychain**—never in config files, logs, or git.

## Provider Adapter Contract (`kagerou-providers`)

Every backend implements a single normalized `ProviderAdapter` trait with explicit `ModelCapabilities` metadata:

- `capabilities()`: `{ streaming, tool_calling, json_schema, vision, reasoning_effort, max_context, local }`
- Operations: `generate`, `stream`, `cancel`, `health`, `status`
- Normalized fields: messages, tool definitions/calls, structured JSON schema, multimodal parts, reasoning mode, token usage, typed errors.
- **Outbound policy gate:** External (non-loopback) requests fail closed unless explicitly allowed for the active provider, bot, and project/case.

## Engine Lifecycle Contract (Phase 3 Target)

Alongside OpenAI-compatible `/v1/chat/completions`, `/health`, `/status`, and `/metrics`, local engines expose:

- `POST /v1/kagerou/lifecycle/load` — load model/profile with memory budget
- `POST /v1/kagerou/lifecycle/unload` — release resident weights cleanly
- `POST /v1/kagerou/lifecycle/prewarm` — warm pipelines / mmap pages
- `GET  /v1/kagerou/lifecycle/status` — residency, RSS, VRAM working set, thermal & memory pressure

## Memory Scopes (`kagerou-memory`)

| Scope | Example Key | Purpose |
| :--- | :--- | :--- |
| `user` | `user:default` | Preferences & cross-project style |
| `project` | `project:kagerou` | Project decisions & architecture |
| `repo` | `repo:<id>` | Repository structure & conventions |
| `bot` | `bot:engineer` | Specialist-specific durable notes |
| `shared` | `shared:team` | Explicitly promoted cross-bot knowledge |
| `case` | `case:<id>` | **Strictly isolated** DFIR/Rolo case context (no cross-case leakage) |

Raw KV/prefix caches are reused **only** when model identity, quantization, and layout match. Across different models/providers, continuity comes solely from normalized history and scoped memory.

## Permission Tiers (`kagerou-tools`)

- `read_only` — default for `analyst` / `reviewer` and DFIR evidence mounts
- `workspace_write` — scoped file edits within the active repository
- `shell_approved` — terminal commands require explicit user confirmation
- `shell_auto` — allowlisted verification commands (tests, builds, status checks)
- `network_deny` (default) / `network_allow` — explicit per-bot/per-session control

All tool outputs and audit logs pass through secret redaction before persistence or display.

## Rolo DFIR Separation Requirements (Deferred)

When Rolo is integrated after Phase 6:

1. Read-only access to original evidence with SHA-256 verification.
2. Strict storage separation between original evidence, deterministic parser outputs (version-tagged), and AI-generated notes/hypotheses.
3. Every AI claim in a forensic workflow must link to source artifact IDs/offsets and be clearly marked as AI-generated interpretation.
4. Case-level isolation (`case:<id>`) and explicit human authorization before any data leaves the machine.
