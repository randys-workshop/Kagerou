# Challenger Benchmark — `inclusionAI/Agent-Venus-35BA3B` (`Q4_K_M`)

**Date:** `2026-12-24`  
**Hardware:** Apple M1 Max · 24-core GPU · 64 GB unified memory · **AC Power**  
**Engine:** `Splash-M1 1.9.1-m1` (matched **E8** recipe: `--max-memory 44G --max-context 1048576 --ple-memory off --kv-format nvfp4 --state-format bf16 --idle-release off --default-reasoning-effort none`)  
**Weights:** `bartowski/Agent-Venus-35BA3B-GGUF` → `Agent-Venus-35BA3B-Q4_K_M.gguf` (`36.13 GB`, single self-contained GGUF, fine-tuned from `Qwen4-35B-A3B`)  
**Draft Model:** Local `Fable-5` 5-layer `DFlash2` BF16 draft (`790 MB`) — **loaded and ran cleanly on first try**  
**Run ID:** `CHALLENGER-AgentVenus-Q4_K_M-with_draft-E8-dd632c` (raw record in [`ledger.jsonl`](ledger.jsonl))

---

## Head-to-Head vs `Fable-5` (`Q4_K_M`, `Q1-qualify-E6` / `E8`)

| Metric | **`Fable-5` (`Q4_K_M`)** | **`Agent-Venus-35BA3B` (`Q4_K_M`)** | Delta |
| :--- | :---: | :---: | :---: |
| **Mixed throughput** | **`116.32 tok/s`** | `107.55 tok/s` | −7.5% |
| **Sequential (`sequence`)** | **`205.31 tok/s`** | `203.69 tok/s` | −0.8% |
| **Python (`code`)** | **`148.93 tok/s`** (pk `154.65`) | `120.27 tok/s` | −19.2% |
| **JSON (`json`)** | **`177.22 tok/s`** | `113.76 tok/s` | −35.8% |
| **Creative prose (`prose`)** | **`61.27 tok/s`** | `59.70 tok/s` | −2.6% |
| **Median TTFT** | `168.4 ms` | **`163.8 ms`** | **−2.7% faster** |
| **15K needle prefill** | `759.0 tok/s` | **`760.9 tok/s`** (`19.78 s`) | +0.3% |
| **15K needle decode** | `63.59 tok/s` (`ok=True`) | **`86.39 tok/s`** (`ok=True`) | **+35.9% faster** |
| **`DFlash2` draft acceptance** | **`50.38%`** | `45.76%` | −4.6 pts |
| **Peak memory** | **`36.08 GB`** | `38.16 GB` | +2.08 GB |
| **SSD weight reads** | `0 B` | `0 B` | — |
| **Thermal / Memory pressure** | `nominal` / `normal` | `nominal` / `normal` | — |

---

## Per-Repeat Raw Results (`bench.py --repeats 3 --with-long --long-words 10000`)

| Case | Rep 0 | Rep 1 | Rep 2 | Median | `ok` |
| :--- | :---: | :---: | :---: | :---: | :---: |
| `sequence` (47 in / 192 out) | `205.71 tok/s` (`138.6 ms`) | `202.85 tok/s` (`138.6 ms`) | `203.69 tok/s` (`140.7 ms`) | **`203.69 tok/s`** | `True` |
| `code` (67 in / 233–335 out) | `123.08 tok/s` (`184.0 ms`) | `120.27 tok/s` (`182.9 ms`) | `113.81 tok/s` (`182.4 ms`) | **`120.27 tok/s`** | `False` |
| `json` (82 in / 149 out) | `113.12 tok/s` (`217.5 ms`) | `113.76 tok/s` (`217.3 ms`) | `118.02 tok/s` (`217.2 ms`) | **`113.76 tok/s`** | `True` |
| `prose` (52 in / 126–198 out) | `59.70 tok/s` (`145.1 ms`) | `63.00 tok/s` (`144.1 ms`) | `57.71 tok/s` (`145.2 ms`) | **`59.70 tok/s`** | `True` |
| `long` (15,049 in / 12 out) | — | — | — | `86.39 tok/s` (`19.78 s` TTFT) | `True` |

---

## Verdict
- **Pure throughput winner:** `Fable-5` (`Q4_K_M`) remains faster on mixed (`+8.8 tok/s`), Python (`+28.7 tok/s`), and JSON (`+63.5 tok/s`), with ~2.1 GB lower peak RAM and higher draft acceptance from its matched `DFlash2` draft (`50.38%` vs `45.76%`).
- **Agent-Venus strengths:** Virtually tied on sequential/prose/TTFT, **35.9% faster decode at 15K context** (`86.39 tok/s`), and post-trained specifically for **multi-step agentic tool use, browser/file/terminal ops, and multimodal computer use** (`mmproj` available).
- Ephemeral test — `/tmp/kagerou-venus-Q4_K_M` was deleted after benchmarking and live `Fable-5` on `:8088` was restored.
