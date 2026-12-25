# Challenger Benchmark — `meta-models/Muse-Glimmer-1.5-30B` (`INT4-Q4_K`)

**Date:** `2026-12-25`  
**Hardware:** Apple M1 Max · 24-core GPU · 64 GB unified memory · **AC Power**  
**Engine:** `Splash-M1 1.9.1-m1` (`ctx=1048576, kv=int8, state=bf16, ple-memory=off, idle-release=off, default-reasoning-effort=none`) — note: Muse Glimmer does not support `nvfp4` KV format; `int8` is the supported fast format.  
**Weights:** `meta-models/Muse-Glimmer-1.5-30B-GGUF` → `Muse-Glimmer-1.5-30B-INT4-Q4_K.gguf` (`15.69 GB`)  
**Draft Model:** `meta-models/Muse-Glimmer-1.5-30B-assistant` (`5.2 GB` safetensors)  
**Run ID:** `CHALLENGER-MuseGlimmer15-30B-Q4_K-E8-c1585e` (raw record in [`ledger.jsonl`](ledger.jsonl))

---

## Summary vs `Fable-5` (`Q4_K_M`, `Q1-qualify-E6`)

| Metric | **`Fable-5` (`Q4_K_M`)** | **`Muse Glimmer 1.5 30B` (`Q4_K`)** | Delta |
| :--- | :---: | :---: | :---: |
| **Mixed throughput** | **`116.32 tok/s`** | `43.22 tok/s` | −62.8% |
| **Sequential (`sequence`)** | **`205.31 tok/s`** | `57.78 tok/s` | −71.9% |
| **Python (`code`)** | **`148.93 tok/s`** | `51.55 tok/s` (**`ok=True`**) | −65.4% |
| **JSON (`json`)** | **`177.22 tok/s`** | `38.81 tok/s` | −78.1% |
| **Creative prose (`prose`)** | **`61.27 tok/s`** | `20.05 tok/s` | −67.3% |
| **Median TTFT** | **`168.4 ms`** | `1842.1 ms` | +10.9× slower |
| **15K needle prefill** | **`759.0 tok/s`** | `159.5 tok/s` (`91.70 s`, `14,623 tok`) | −79.0% |
| **15K needle decode** | **`63.59 tok/s`** | `22.05 tok/s` (`ok=True`) | −65.3% |
| **Draft acceptance** | `50.38%` | **`68.68%`** | **+18.3 pts** |
| **Peak memory** | `36.08 GB` | **`19.21 GB`** | **−46.8% (−16.9 GB!)** |
| **All checks (`ok`)** | `code=False` (`merge_intervals`) | **`ALL True`** | **Passed!** |

---

## Per-Repeat Raw Results

| Case | Rep 0 | Rep 1 | Rep 2 | Median | `ok` |
| :--- | :---: | :---: | :---: | :---: | :---: |
| `sequence` | `62.90` (`1785.9 ms`) | `57.78` (`1790.9 ms`) | `57.61` (`1788.7 ms`) | **`57.78 tok/s`** | `True` |
| `code` | `50.91` (`1896.6 ms`) | `51.66` (`1887.8 ms`) | `51.55` (`1903.0 ms`) | **`51.55 tok/s`** | **`True`** |
| `json` | `38.81` (`2045.2 ms`) | `39.27` (`2042.5 ms`) | `38.69` (`2047.0 ms`) | **`38.81 tok/s`** | `True` |
| `prose` | `19.05` (`1793.5 ms`) | `20.15` (`1792.9 ms`) | `20.05` (`1796.4 ms`) | **`20.05 tok/s`** | `True` |
| `long` (`14,623` in) | — | — | — | `22.05 tok/s` (`91.70 s` TTFT) | `True` |

---

## Verdict
- **Notable correctness & footprint result:** Only model tested so far to pass **`ok=True` on every single harness check including `code` (`merge_intervals`)**, using just **`19.21 GB` peak RAM** (`−16.9 GB` vs `Fable-5`) with **`68.68%`** draft acceptance.
- **Speed:** Dense 30B architecture is ~2.7× slower than 3B-active Qwen4 MoE (`43.22` vs `116.32 tok/s` mixed) and ~11× slower TTFT (`1.84 s`). Worth noting as a **low-RAM / high-accuracy fallback or `Reviewer` candidate**.
- Ephemeral test — deleted after benchmarking and `:8088` `Fable-5` restored.
