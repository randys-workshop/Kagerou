# Challenger Benchmark — `InternScience/Sage-A1.5` (`Q4_K_M`)

**Date:** `2026-12-25`  
**Hardware:** Apple M1 Max · 24-core GPU · 64 GB unified memory · **AC Power**  
**Engine:** `Splash-M1 1.9.1-m1` (`ctx=1010000, kv=int8, state=bf16, ple-memory=off, idle-release=off, default-reasoning-effort=none`) — note: `Qwen3.6-35B-A3B` max context is `1,010,000` tokens and supports `int8` or `bf16` KV (not `nvfp4`).  
**Weights:** `InternScience/Sage-A1.5-Q4_K_M-GGUF` → `Sage-A1.5-Q4_K_M.gguf` (`21.71 GB`)  
**Draft Model:** `incoai/Qwen3.6-35B-A3B-DFlash2` (`1.05 GB` safetensors)  
**Run ID:** `CHALLENGER-Sage-A1.5-Q4_K_M-E8-24277d` (raw record in [`ledger.jsonl`](ledger.jsonl))

---

## Head-to-Head vs `Fable-5` (`Q4_K_M`, `Q1-qualify-E6`)

| Metric | **`Fable-5` (`Q4_K_M`)** | **`Sage-A1.5` (`Q4_K_M`)** | Delta |
| :--- | :---: | :---: | :---: |
| **Mixed throughput** | `116.32 tok/s` | **`144.20 tok/s`** | **+24.0% (#1!)** |
| **Sequential (`sequence`)** | `205.31 tok/s` | **`218.70 tok/s`** (pk **`219.47`**) | **+6.5% (#1!)** |
| **Python (`code`)** | `148.93 tok/s` (`ok=False`) | **`189.85 tok/s`** (**`ok=True`**) | **+27.5% (#1!)** |
| **JSON (`json`)** | **`177.22 tok/s`** (`ok=True`) | `155.36 tok/s` (`ok=False`, hit 256 cap) | −12.3% |
| **Creative prose (`prose`)** | `61.27 tok/s` | **`81.33 tok/s`** | **+32.7% (#1!)** |
| **Median TTFT** | `168.4 ms` | **`125.1 ms`** | **−25.7% (#1!)** |
| **15K needle prefill** | `759.0 tok/s` | **`821.5 tok/s`** (`18.31 s`, `15,039 tok`) | **+8.2% (#1!)** |
| **15K needle decode** | `63.59 tok/s` (`ok=True`) | **`71.81 tok/s`** (`ok=True`) | **+12.9%** |
| **`DFlash2` draft acceptance** | `50.38%` | **`61.49%`** | **+11.1 pts** |
| **Peak memory** | `36.08 GB` | **`23.03 GB`** | **−36.2% (−13.05 GB!)** |
| **SSD weight reads** | `0 B` | `0 B` | — |

---

## Per-Repeat Raw Results

| Case | Rep 0 | Rep 1 | Rep 2 | Median | `ok` |
| :--- | :---: | :---: | :---: | :---: | :---: |
| `sequence` | `217.72` (`105.3 ms`) | `219.47` (`104.0 ms`) | `218.70` (`106.2 ms`) | **`218.70 tok/s`** | `True` |
| `code` | `190.35` (`133.8 ms`) | `188.93` (`133.7 ms`) | `189.85` (`133.6 ms`) | **`189.85 tok/s`** | **`True`** |
| `json` | `152.84` (`167.1 ms`) | `155.36` (`166.1 ms`) | `167.90` (`174.2 ms`) | **`155.36 tok/s`** | `False` (256-tok cap) |
| `prose` | `75.76` (`116.6 ms`) | `81.75` (`116.1 ms`) | `81.33` (`115.7 ms`) | **`81.33 tok/s`** | `True` |
| `long` (`15,039` in) | — | — | — | `71.81 tok/s` (`18.31 s` TTFT) | `True` |

---

## Verdict
- **New all-around throughput & efficiency champion on M1 Max:** **`144.20 tok/s` mixed**, **`189.85 tok/s` Python (`ok=True`!)**, **`125.1 ms` TTFT**, **`61.49%` draft acceptance**, and only **`23.03 GB` peak RAM** (13 GB lighter than `Fable-5` because `Qwen3.6-35B-A3B` has no 11.52 GB PLE table).
- **Watch item for Phase 1 capability eval:** `json` hit the `256`-token cap on all 3 repeats (`ok=False`) — verify strict JSON compliance and multi-step tool-calling accuracy against `Fable-5` and `Agent-Venus-35BA3B` before assigning permanent specialist roles.
- Ephemeral test — deleted after benchmarking and `:8088` `Fable-5` restored.
