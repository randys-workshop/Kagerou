# Kagerou (影狼) / Fable-5 Hill-Climb Plan & Ledger

**Hardware:** Apple M1 Max · 24-core GPU · 64 GB unified memory (`51.84 GiB` recommended GPU working set) · macOS 27.3  
**Engine:** `Splash-M1 1.9.1-m1` (`/Users/randy/Library/Application Support/Splash-M1/1.9.1-m1/engine/splash`)  
**Model:** `Qwen4-35B-A3B-Fable-5-Coding-Distilled` (`Q4_K_M`, 40 layers, 256 experts, hidden 2048, vocab 248,320, max ctx 1,048,576)  
**Draft:** `DFlash2DraftModel` (5 sliding-window layers, `sliding_window=2048`, `block_size=8`, `790 MB`)  
**Status:** **Qualified winner (`E6`) is LIVE on `http://127.0.0.1:8088`.**

## Key Discovery
Under the original Kagerou config (`--max-memory=30G`), only **208 MB (`1.8%`)** of Fable-5's **11.52 GB PLE n-gram table** was cached in RAM (`streamed_table_bytes: 208683008`). Every novel prompt hit the SSD (`158–661 KB/req`), and RAM-resident context was capped at **696,305 tokens**.

## Experiment Ledger
| Run | Config (delta) | Power | Mixed tok/s | Seq med | Code med | JSON med | Prose med | TTFT med | Long Pre / Dec | Acc % | Disk Rd | Peak Mem | Verdict |
| :--- | :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :--- |
| `L0-live` | Original `30G`, `ple=auto`, `kv=int8`, `state=fp32` | Batt | 104.68 | 193.19 | 171.32 | 122.77 | 55.14 | 177.1 ms | 782.0 / 61.76 (4.5K) | 44.85% | 158–661 KB | 24.04 GB | Baseline |
| `E1-ple-ram` | `--max-memory=44G --ple-memory=off` | AC | 105.46 | 204.42 | 179.22 | 124.56 | 58.02 | 167.9 ms | 809.5 / 69.68 (4.5K) | 48.29% | **0 B** | 35.55 GB | **KEEP** |
| `E2-ctrl` | Repeat of `E1` (old port still bound) | AC | 107.22 | 204.69 | 171.23 | 134.52 | 55.95 | 168.1 ms | 809.0 / 88.79 (4.5K) | 50.87% | **0 B** | 35.86 GB | Control |
| `E2-kv-nvfp4-v2` | `E1` + `--kv-format=nvfp4` | AC | 112.26 | 205.18 | 173.63 | 138.61 | 59.44 | 169.6 ms | 796.1 / 72.14 (4.5K) | 49.25% | **0 B** | 35.59 GB | **KEEP** (1M RAM!) |
| `E3-prefill-full` | `E2` + `--prefill-mode=full` | AC | 108.82 | 206.27 | 172.56 | 131.69 | 57.69 | 170.1 ms | 792.6 / 96.08 (4.5K) | 47.55% | **0 B** | 35.59 GB | Reject (noise, less safe) |
| `E4-verify-all` | `E2` + `--verify-rows=all` | AC | 110.83 | 205.39 | 176.15 | 132.45 | 56.44 | 170.3 ms | 791.2 / 72.52 (4.5K) | 45.59% | **0 B** | 35.59 GB | Reject for speed (use for deterministic repeats) |
| `E5-single-lane` | `E2` + `--max-concurrent-requests=1` | AC | 108.00 | 205.85 | 174.34 | 131.69 | 56.70 | 169.1 ms | 792.6 / 96.94 (4.5K) | 46.95% | **0 B** | 35.21 GB | Reject (only -380 MB) |
| `E6-state-bf16` | `E2` + `--state-format=bf16` | AC | **116.69** | 205.06 | **179.85** | 143.31 | 59.14 | **167.8 ms** | 796.4 / 73.95 (4.5K) | 49.84% | **0 B** | 35.38 GB | **KEEP (WINNER)** |
| `Q1-qualify-E6` | `E6` ×3 repeats + 15K needle | AC | **116.32** | **205.31** | 177.22 | **148.93** (pk 154.65) | **61.27** | 168.4 ms | 759.0 / 63.59 (15K, OK) | **50.38%** | **0 B** | 36.08 GB | **QUALIFIED** |
| `E7-cached-states-exact` | `E6` + `--cached-states=exact` | AC | 116.36 | 203.32 | 179.73 | 142.99 | 59.06 | 166.8 ms | 792.8 / 90.19 (4.5K) | 49.93% | **0 B** | 35.59 GB | Reject (tie, +210 MB) |
| `E8-final-persistent` | `E6` + `--persistent-cache` | AC | **116.46** | **205.81** | **178.45** | **143.14** | **59.00** | 168.1 ms | 793.6 / 54.15 (4.5K) | 49.49% | **0 B** | **35.38 GB** | **FINAL LIVE** |

## 32K Cold + Warm Replay Verification (on `E6`)
- **COLD (33,059 tok):** `prefill = 737.3 tok/s`, `ttft = 44.84 s`, `decode = 63.50 tok/s`, `disk_rd = 0`, **`ok=True`**
- **WARM (33,059 tok):** **`ttft = 142.4 ms`** (**`315.0×` speedup**), `decode = 63.36 tok/s`, **`ok=True`**

## Structural Findings
- `kv_page_bytes`: `353,280 B` (`int8`) → **`204,800 B` (`nvfp4`, −42.0%)**
- `lane_state_bytes`: `169.67 MB` (`fp32`) → **`106.76 MB` (`bf16`, −37.1%)**
- `target_weights_bytes`: `21.53 GB` (weights only) → **`33.05 GB`** (`+11.52 GB` full PLE table resident, `streamed_table_bytes = 0`)
- `DFlash2DraftModel` (`790.32 MB` BF16): already uses a rank-256 `candidate_selector` (`top_k=16`) instead of a full `248,320 × 2048` LM head—no unpruned LM head bottleneck left.
- **Plateau declared** across Splash-M1 1.9.1-m1 runtime flags: `E6` / `Q1` / `E7` / `E8` all land within `116.32–116.69 tok/s` (`±0.16%`).

## Non-applicable / Ruled-Out Flags
- `--disable-ane` / `--ane-ffn-share` / `--recalibrate-ane`: require `dense_ffn` (Qwen4-35B-A3B is MoE).
- `--activations=auto`: only affects Apple M5 and later (no-op on M1 Max).

## Remaining Levers (Out of Scope / Future Work)
1. **Add `--persistent-cache`** to your Swift app launch flags so the 32 GiB SSD prefix cache survives restarts.
2. **DFlash2 draft head vocabulary pruning** (draft currently carries full `248,320` vocab in `790 MB`; pruning requires custom draft checkpoint/kernel support).
3. **Full `32K–128K` needle verification** on `nvfp4` KV + `bf16` recurrent state before relying on `bf16` state for critical long-horizon tasks.
4. **Re-run the `merge_intervals` prompt note:** Fable-5 consistently emitted `start <= merged[-1][1]` (overlap only) rather than `+1` for adjacent closed integers across ALL configs including original `L0`—that is a model characteristic, not a config regression.
