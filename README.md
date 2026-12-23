# Kagerou (影狼)

**Zero-config local AI inference for Apple Silicon** — built on [`timlikesai/splash-m1`](https://github.com/timlikesai/splash-m1) with pre-benchmarked hardware × model recipes, persistent model residency, live menu bar telemetry, and OpenAI/Anthropic-compatible endpoints.

> Download a tuned model, launch Kagerou, connect your coding harness, and go. No 40-flag setup.

## Verified Performance (Apple M1 Max · 24-core GPU · 64 GB · AC Power)

Model: `Qwen4-35B-A3B-Fable-5-Coding-Distilled` (`Q4_K_M`, 5-layer `DFlash2` draft) · Engine: `Splash-M1 1.9.1-m1`

| Metric | Stock `Splash-M1` (`A0`, AC) | Kagerou `E8` (AC) | Gain |
| :--- | :---: | :---: | :---: |
| **Mixed throughput** | `105.13 tok/s` | **`116.46 tok/s`** (`A1`: `113.92`) | **+8.4% – +10.8%** |
| **Sequential (peak)** | `203.26 tok/s` | **`205.81 tok/s`** (`206.19` pk) | **+1.3%** |
| **JSON generation** | `122.70 tok/s` | **`143.14 tok/s`** (`Q1`: `148.93`) | **+16.7% – +21.4%** |
| **Draft acceptance** | `42.57%` | **`49.49%`** (`Q1`: `50.38%`) | **+6.9 – +7.8 pts** |
| **SSD weight reads / req** | `157–804 KB` | **`0 bytes`** | **−100%** |
| **PLE table in RAM** | `208 MB` (1.8%) | **`11.52 GB` (100%)** | **Full residency** |
| **RAM-resident context** | `696,305` tok | **`1,048,576` tok** | **+50.6% (Full 1M)** |
| **32K needle warm replay** | — | **`44.84 s` → `142.4 ms`** | **315× (`ok=True`)** |

*Measured cold with unique `cache_salt` per request via `bench/bench.py` on AC power. See `bench/results/PLAN.md` for full A/B ledger and caveats.*

## Winning 64 GB M1 Max Flags (`recipes/recipes.json`)

```text
--max-memory=44G --max-context=1048576 --ple-memory=off --kv-format=nvfp4 --state-format=bf16 --persistent-cache --idle-release=off --default-reasoning-effort=none
```

- **`--ple-memory=off` + `--max-memory=44G`**: Keeps the entire `11.52 GB` PLE n-gram table resident in RAM instead of streaming from SSD (`208 MB` cache → `0 B` SSD reads).
- **`--kv-format=nvfp4`**: Native 4-bit KV format Qwen4-35B-A3B was trained with (−42% KV page bytes).
- **`--state-format=bf16`**: Halves recurrent state footprint (−37% lane state bytes).
- **`--persistent-cache`**: Keeps the 32 GiB SSD prefix cache across restarts.

## Repository Layout

- `app/` — Native macOS AppKit menu bar app (`main.swift`, `KagerouMasks.swift`, `Menpo.swift`, `Resources/`)
- `recipes/recipes.json` — Hardware RAM-tier presets & `speed` / `balanced` / `reasoning` / `long_context` profiles
- `bench/` — Reproducible benchmark harness (`bench.py`), ephemeral challenger runner (`bench_challenger.py`), and `results/`
- `scripts/build_app.sh` — Builds standalone `build/Kagerou.app`

## Build & Benchmark

```bash
# Build standalone Kagerou.app
bash scripts/build_app.sh

# Benchmark the live server on :8088
python3 bench/bench.py --label my-run --repeats 2 --with-long

# Ephemeral challenger test (download -> bench -> delete; leaves :8088 untouched)
python3 bench/bench_challenger.py --model OWNER/REPO:VARIANT
```

## Attribution

Kagerou provides the curated configuration recipes, benchmarking suite, and native macOS menu bar layer. Underlying inference kernels are powered by [`timlikesai/splash-m1`](https://github.com/timlikesai/splash-m1) (community Apple7/8 port of Inco's Splash). Model weights by the Qwen team (`Qwen4-35B-A3B`) and community coding distillation (`Fable-5`).
