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

## 3C. Recommended Next Runs (Once on AC Power)
1. **Isolated uncontended quant A/B** (download Shard 1 → symlink local PLE + draft → run `bench.py` → delete Shard 1):
   - Test order: **`Q3_K_M` (`17.41 GB`)** → **`IQ4_XS` (`19.66 GB`)** → **`IQ2_XS` (`14.68 GB`)**
   - Always pair with coding + JSON + `15K`/`32K` needle checks so we never trade real correctness for fake tok/s.
2. **DFlash2 coding-domain retuning:** Fine-tune the 5-layer `DFlash2` draft on coding/JSON trajectories to push acceptance from `48.9%` → `65%+` (100% lossless on target output).
