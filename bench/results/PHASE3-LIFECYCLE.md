# Phase 3 — Model Lifecycle & Switching Baseline (`Fable-5` ↔ `Agent-Venus-35BA3B`)

**Date:** `2026-12-25`  
**Hardware:** Apple M1 Max · 24-core GPU · 64 GB unified memory · **AC Power**  
**Engine:** `Splash-M1 1.9.1-m1` (`E8` recipe)  
**Local Models:**
- `Fable-5 Q4_K_M`: `/Users/randy/Models/Qwen4-Fable5-Splash/splash-split` (`33.58 GB` + `790 MB` draft)
- `Agent-Venus-35BA3B Q4_K_M`: `/Users/randy/Models/Agent-Venus-35BA3B/Agent-Venus-35BA3B-Q4_K_M.gguf` (`36.12 GB` + shared `Fable-5` draft)

**Raw data:** [`lifecycle-fable5-venus.json`](lifecycle-fable5-venus.json) · **Script:** [`bench/lifecycle_bench.py`](../lifecycle_bench.py)

---

## Measured Transition Timings

| Step | Unload | Load → Ready | Total Switch | First Req (`"Say ok"`) |
| :--- | :---: | :---: | :---: | :---: |
| Baseline `Fable-5` (`:8088`) | — | — | — | `175.4 ms` |
| **`Fable-5` → `Agent-Venus` (cold)** | `567.2 ms` | `44.70 s` | **`45.27 s`** | `150.3 ms` |
| **`Agent-Venus` warm reload (OS cache)** | `272.1 ms` | **`12.44 s`** | **`12.71 s`** | `134.0 ms` |
| **`Agent-Venus` → `Fable-5` (LaunchAgent)** | `257.3 ms` | `25.73 s` | **`26.13 s`** | `134.9 ms` |

---

## Key Engineering Findings
1. **Unloading is instant (`257–567 ms`).** Releasing a 35B model is not the bottleneck.
2. **Cold SSD + startup dominates (`25.7–44.7 s`).** When weights are warm in the macOS page cache, reload drops **`3.6×`** (`44.70 s → 12.44 s`).
3. **No tensor-dedup win:** Per Phase 1's [SHA-256 audit](tensor-overlap-fable5-venus.json), `Fable-5` and `Agent-Venus-35BA3B` share **`0.0%` byte-identical weight data** (only `26` tiny `ssm_dt.bias`/`ssm_norm` vectors), so we intentionally skip building a content-addressed tensor dedup store.
4. **Switching optimization target:** Keep switching overhead driven by **warm mmap page-cache residency + precompiled Metal shader archives + buffer reuse** (rather than `Splash-M1`'s full cold bootstrap).
5. Live `Fable-5` on `:8088` was cleanly restored and verified after the run.
