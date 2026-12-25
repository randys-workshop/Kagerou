# Challenger Benchmark — `Blackfrost-AI/Cyber-Frost-35B` (`APEX-I-Quality`)

**Date:** `2026-12-25`  
**Hardware:** Apple M1 Max · 24-core GPU · 64 GB unified memory · **AC Power**  
**Engine:** `Splash-M1 1.9.1-m1` (matched **E8** recipe: `ctx=1048576, kv=nvfp4, state=bf16, ple-memory=off, idle-release=off, default-reasoning-effort=none`)  
**Weights:** `mudler/Cyber-Frost-35B-APEX-GGUF` → `cyber-frost-35b-APEX-I-Quality.gguf` (`35.41 GB`, imatrix; `Qwen4-35B-A3B` derivative; injected `tokenizer.chat_template` from reference Qwen4 GGUF because APEX preview omitted it)  
**Draft Model:** `Blackfrost-AI/Cyber-Frost-35B-DFlash2` (`754 MB`, matched safetensors draft)  
**Run ID:** `CHALLENGER-CyberFrost35B-APEX-IQ-E8-1fb071` (raw record in [`ledger.jsonl`](ledger.jsonl))

---

## Head-to-Head vs `Fable-5` (`Q4_K_M`, `Q1-qualify-E6`)

| Metric | **`Fable-5` (`Q4_K_M`)** | **`Cyber-Frost-35B` (`APEX-IQ`)** | Delta |
| :--- | :---: | :---: | :---: |
| **Mixed throughput** | **`116.32 tok/s`** | `112.38 tok/s` | −3.4% |
| **Sequential (`sequence`)** | **`205.31 tok/s`** | `202.33 tok/s` | −1.5% |
| **Python (`code`)** | `148.93 tok/s` (pk `154.65`) | **`164.33 tok/s`** (pk **`164.91`**) | **+10.3% (#1!)** |
| **JSON (`json`)** | **`177.22 tok/s`** | `131.87 tok/s` | −25.6% |
| **Creative prose (`prose`)** | **`61.27 tok/s`** | `56.93 tok/s` | −7.1% |
| **Median TTFT** | `168.4 ms` | `168.8 ms` | tie |
| **15K–16K needle prefill** | `759.0 tok/s` | `757.5 tok/s` (`21.33 s`, `16,161 tok`) | tie |
| **15K–16K needle decode** | `63.59 tok/s` (`ok=True`) | **`89.59 tok/s`** (`ok=True`) | **+40.9% (#1!)** |
| **`DFlash2` draft acceptance** | **`50.38%`** | `47.31%` | −3.1 pts |
| **Peak memory** | **`36.08 GB`** | `37.12 GB` | +1.04 GB |
| **SSD weight reads** | `0 B` | `0 B` | — |

---

## Per-Repeat Raw Results

| Case | Rep 0 | Rep 1 | Rep 2 | Median | `ok` |
| :--- | :---: | :---: | :---: | :---: | :---: |
| `sequence` | `202.91` (`143.3 ms`) | `201.34` (`142.8 ms`) | `202.33` (`140.8 ms`) | **`202.33 tok/s`** | `True` |
| `code` | `164.33` (`189.2 ms`) | `163.74` (`189.8 ms`) | `164.91` (`190.5 ms`) | **`164.33 tok/s`** | `False` |
| `json` | `131.87` (`224.9 ms`) | `131.48` (`226.0 ms`) | `136.66` (`224.9 ms`) | **`131.87 tok/s`** | `True` |
| `prose` | `54.68` (`147.3 ms`) | `61.24` (`148.3 ms`) | `56.93` (`147.6 ms`) | **`56.93 tok/s`** | `True` |
| `long` (`16,161` in) | — | — | — | **`89.59 tok/s`** (`21.33 s` TTFT) | `True` |

---

## Verdict
- **Fastest coding & long-context decode model tested on this M1 Max so far** (`164.33 tok/s` Python median, `89.59 tok/s` at 16K context).
- Strong candidate for **Engineer** or **Analyst** (defensive security / forensics) once capability evals run in Phase 1.
- Ephemeral test — deleted after benchmarking and `:8088` `Fable-5` restored.
