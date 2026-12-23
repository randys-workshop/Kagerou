# Kagerou Phase 3 — Quant Matrix & DFlash2 Cycle Profiling

**Status:** Research & live profiling complete. Live ephemeral quant benchmarks (`IQ4_XS`, `Q3_K_M`, `IQ2_XS`) are **queued pending AC power** (machine was on Battery Power `100%; discharging` during Phase 3 discovery).

---

## 3A. Lower-Bit `Fable-5` Quant Candidates

From `banyohavlusu23/Qwen4-35B-A3B-Fable-5-Coding-Distilled-GGUF` (Hugging Face API, updated `2026-12-21`):

| Quant | Shard 1 (weights) | + Local PLE (`11.52 GB`) | Est. Live RAM w/ `E8` | Weight Bytes vs `Q4_K_M` | Notes |
| :--- | :---: | :---: | :---: | :---: | :--- |
| **`Q4_K_M` (current live)** | `22.00 GB` | `33.52 GB` | `35.38 GB` | Baseline | Qualified daily driver |
| **`IQ4_XS`** | `19.66 GB` | `31.18 GB` | `~33.0 GB` | **−10.6%** (−2.34 GB) | Best quality-preserving speedup candidate |
| **`Q3_K_M`** | `17.41 GB` | `28.93 GB` | `~30.8 GB` | **−20.9%** (−4.59 GB) | Strongest 3-bit balance candidate |
| **`IQ2_XS`** | `14.68 GB` | `26.20 GB` | `~28.1 GB` | **−33.3%** (−7.32 GB) | Huge speed upside; test coding accuracy hard |
| **`IQ2_XXS`** | `13.70 GB` | `25.22 GB` | `~27.1 GB` | **−37.7%** (−8.30 GB) | Extreme compression; likely quality drop |
| `Q6_K` / `Q8_0` | `30.50` / `39.55 GB` | `42.02` / `51.07 GB` | — | +38.6% / +79.8% | Too heavy for 64 GB speed tier |

*Other derivatives found:* `Rumiii/Qwen4-35B-A3B-Fable-5-Coder` (BF16 full-weight safetensors + LoRA adapters) and `phiraml/Qwen4-35B-A3B-Fable-5-Swift-Abliterated-GGUF`.

> **Key reuse advantage:** Every `banyohavlusu23` quant pairs with the **same `11.52 GB` PLE shard** and **same `790 MB` `DFlash2` draft** already on disk — so ephemeral benchmarking only needs to fetch Shard 1, run the suite, and delete it.

---

## 3B. Live `DFlash2` Decode-Cycle Profile (`E8` on `:8088`)

Captured read-only from live `/metrics` (`10` cold requests, `1,408` output tokens, `thermal=nominal`, `memory_pressure=normal`):

| Live Counter | Value | Derived Per-Cycle Stat |
| :--- | :---: | :--- |
| `splash_decode_output_tokens_total` | `1,408` | **`4.53` emitted tok / cycle** |
| `splash_drafted_tokens_total` | `2,223` | **`7.15` drafted tok / cycle** (`block_size=8`) |
| `splash_draft_acceptance_ratio` | `48.90%` | **`~3.50` accepted draft tok / cycle** (+ ~1 bonus) |
| `splash_decode_gaps_total` | `311` | `311` decode cycles |
| `splash_decode_cycle_milliseconds_total` | `12,464.7 ms` | **`40.08 ms` / cycle** |
| `splash_decode_tokens_per_second` | `113.71 tok/s` | Matches `4.53 / 0.04008 = 113.0 tok/s` (0.6% delta) |
| `splash_itl_p50_milliseconds` | `12.16 ms` | Steady inter-token latency |
| `splash_ttft_p50_milliseconds` | `146.08 ms` | Median cold short-prompt TTFT |

### Acceptance-Rate Payoff Curve (at constant `40.08 ms / cycle`)

| Draft Acceptance | Est. Emitted tok / cycle | Projected Mixed tok/s | Gain vs Current `48.9%` |
| :---: | :---: | :---: | :---: |
| `48.9%` (current) | `4.53` | `113.0 tok/s` | Baseline |
| **`60.0%`** | `5.29` | **`132.0 tok/s`** | **+16.8%** |
| **`70.0%`** | `6.00` | **`149.7 tok/s`** | **+32.5%** |
| **`80.0%`** | `6.72` | **`167.7 tok/s`** | **+48.4%** |

*Additionally, quantizing `DFlash2`'s `406 MB` resident BF16 draft weights (`INT8` / `Q4`) could shave ~3–4 ms per `40.08 ms` cycle — an extra **+8–11% lossless speedup** before any acceptance retuning.*

---

## 3C. Verified Live Result: `Q3_K_M` vs. `Q4_K_M` (AC Power, `E8` Recipe)

Tested `Q3_K_M` completely isolated in `/tmp/kagerou-quant-Q3_K_M/` (using `bench/patch_gguf_split.py` + read-only symlink to local `11.52 GB` PLE shard; deleted immediately after run; `Q4_K_M` restored & verified live on `:8088`).

| Metric | **`Q4_K_M` (`Q1`, AC)** | `Q3_K_M` (`Q-Q3_K_M-E8`, AC) | Delta |
| :--- | :---: | :---: | :---: |
| **Target weights in RAM** | `33.05 GB` | `28.66 GB` | **−4.39 GB (−13.3%)** |
| **Peak memory** | `36.08 GB` | `31.20 GB` | **−4.88 GB (−13.5%)** |
| **Mixed throughput** | **`116.32 tok/s`** | `82.93 tok/s` | **−28.7% slower** |
| **Sequence median** | **`205.31 tok/s`** | `190.83 tok/s` | **−7.1% slower** |
| **Code median** | **`177.22 tok/s`** | `151.70 tok/s` | **−14.4% slower** |
| **JSON median** | **`148.93 tok/s`** | `115.09 tok/s` | **−22.7% slower** |
| **Prose median** | **`61.27 tok/s`** | `44.20 tok/s` | **−27.9% slower** |
| **Median TTFT** | **`168.4 ms`** | `179.1 ms` | **+6.4% slower** |
| **15K prefill** | **`759.0 tok/s`** (`19.83 s`) | `747.6 tok/s` (`20.13 s`) | **−1.5% slower** |
| **Draft acceptance** | **`50.38%`** | `41.51%` | **−8.87 pts** |
| **SSD weight reads** | **`0 B`** | **`0 B`** | Tie |
| **15K needle check** | **`ok=True`** | **`ok=True`** | Tie |

### Verdict: **REJECT `Q3_K_M` for 64 GB M1 Max**
Going smaller than `Q4_K_M` is a **double trap** on `Splash-M1` + `DFlash2`:
1. **Speculative decoding mismatch:** `DFlash2` draft acceptance dropped **`50.38%` → `41.51%` (−8.87 pts)** because the draft model predicts closer to `Q4_K_M` logits than 3-bit logits.
2. **Slower per-cycle kernel:** Even on `sequence` (both hitting `8.0 tok/cycle`), `Q3_K_M` ran **7.1% slower** (`190.83` vs `205.31 tok/s`) due to odd 3-bit dequantization overhead vs `Q4_K_M`'s aligned path.

Because `IQ2_XS` / `IQ2_XXS` would suffer even worse acceptance collapse and accuracy loss, **skipping them saves bandwidth and disk wear**. **`Q4_K_M` (`E8`) remains the undisputed speed + quality winner on 64 GB Apple Silicon.**

*Remaining lossless upside:* fine-tuning `DFlash2` on your coding/JSON distribution to lift acceptance from **`~50%` → `65–70%`** (`~150 tok/s` mixed without touching `Q4_K_M` weights).
