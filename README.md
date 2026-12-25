<div align="center">

<img src="docs/assets/kagerou.png" alt="Kagerou 影狼 — Shadow Wolf beneath a crimson moon" width="760" style="border-radius: 16px;" />

<h1>Kagerou 影狼</h1>

<p><strong>Zero-config local AI inference for Apple Silicon.</strong><br/>
Download a tuned model, launch Kagerou, connect your coding harness, and go. No 40-flag setup.</p>

<p>
  <a href="https://randys-workshop.github.io/Kagerou/"><img src="https://img.shields.io/badge/Live_Site-randys--workshop.github.io-c23523?style=for-the-badge" alt="Live Site" /></a>
  <a href="https://github.com/timlikesai/splash-m1"><img src="https://img.shields.io/badge/Engine-Splash--M1_1.9.1-d6b880?style=for-the-badge&labelColor=141210" alt="Splash-M1 1.9.1" /></a>
  <img src="https://img.shields.io/badge/Platform-macOS_Apple_Silicon-141210?style=for-the-badge&logo=apple&logoColor=f3ece0" alt="macOS Apple Silicon" />
  <img src="https://img.shields.io/badge/Peak_Decode-206.2_tok%2Fs-c23523?style=for-the-badge&labelColor=141210" alt="Peak Decode 206.2 tok/s" />
  <img src="https://img.shields.io/badge/RAM_Context-1%2C048%2C576_tok-d6b880?style=for-the-badge&labelColor=141210" alt="1M Context" />
</p>

<p>
  <a href="https://randys-workshop.github.io/Kagerou/">🌐 Front Page</a> ·
  <a href="#verified-benchmarks">📊 Benchmarks</a> ·
  <a href="#one-click-profiles">⚡ Profiles</a> ·
  <a href="#quickstart">🚀 Quickstart</a> ·
  <a href="bench/results/PLAN.md">📒 Full Ledger</a>
</p>

</div>

---

## Why Kagerou?

Most local AI tools dump dozens of cryptic flags on users and hope they already understand KV quantization, n-gram table caching, speculative decoding, and unified-memory budgets. Even on the exact same M1 Max and model weights, factory defaults left **double-digit throughput**, **350K tokens of context**, and **SSD-free decode** on the table.

Kagerou ships the benchmarked recipe as the default:

| | Feature | What Kagerou Does Automatically |
| :---: | :--- | :--- |
| 🧠 | **Auto RAM-Tier Recipes** | Detects physical unified memory (`hw.memsize`) and applies the matching `recipes.json` preset — pinning the full **11.52 GB PLE table** in RAM instead of streaming from SSD. |
| ⚡ | **Native `nvfp4` KV + `bf16` State** | Enables Qwen4's native 4-bit KV cache (**−42% page bytes**) and `bf16` recurrent state (**−37% lane bytes**) so the full **1,048,576-token** window fits in RAM. |
| 🖥️ | **Native macOS Menu Bar App** | Live AppKit popover with animated Menpo status icon, decode/prefill tok/s, TTFT, draft acceptance, cache reuse, thermal state, memory pressure, and one-click profiles. |
| 🔁 | **Persistent Prefix Cache** | Keeps the 32 GiB SSD prefix cache across restarts (`--persistent-cache`), turning a **33K-token** cold prompt (`44.84 s`) into a **`142.4 ms`** warm replay (**315×**). |

---

## What It Looks Like

<div align="center">
  <img src="docs/assets/kagerou-app-live.jpg" alt="Kagerou menu bar app running Fable-5 35B live at 113.7 tok/s decode" width="440" />
  <p><em>Actual Kagerou menu bar app running Fable-5 35B on the tuned E8 recipe — minimal Shadow Wolf icon, 35.5 GB weights (full PLE table in RAM), 146.1 ms TTFT, Nominal thermal, Normal memory pressure.</em></p>
</div>

---

## Verified Benchmarks

Controlled apples-to-apples ablation on an **Apple M1 Max (24-core GPU, 64 GB)** running `Qwen4-35B-A3B-Fable-5-Coding-Distilled (Q4_K_M)` with a 5-layer `DFlash2` draft on **AC power** and unique cold `cache_salt` per request.

```text
SEQUENTIAL DECODE
  Stock Splash-M1  █████████████████████████████░  203.3 tok/s
  Kagerou E8       ██████████████████████████████  205.8 tok/s  (peak 206.2)

STRUCTURED JSON
  Stock Splash-M1  ██████████████████░░░░░░░░░░░░  122.7 tok/s
  Kagerou E8       █████████████████████░░░░░░░░░  143.1 tok/s  (+16.7% | Q1: 148.9)

MIXED WORKLOAD
  Stock Splash-M1  ███████████████░░░░░░░░░░░░░░░  105.1 tok/s
  Kagerou E8       █████████████████░░░░░░░░░░░░░  116.5 tok/s  (+10.8%)
```

| Metric | Stock `Splash-M1` (`A0`, AC) | **Kagerou `E8` (AC)** | Gain |
| :--- | :---: | :---: | :---: |
| **Mixed throughput** | `105.13 tok/s` | **`116.46 tok/s`** | **+10.8%** |
| **Sequential (peak)** | `203.26 tok/s` | **`205.81 tok/s`** (`206.19` pk) | **+1.3%** |
| **JSON median** | `122.70 tok/s` | **`143.14 tok/s`** (`Q1`: `148.93`) | **+16.7% (+21.4% Q1)** |
| **Draft acceptance** | `42.57%` | **`49.49%`** (`Q1`: `50.38%`) | **+6.9 – +7.8 pts** |
| **SSD weight reads / req** | `157–804 KB` | **`0 bytes`** | **−100%** |
| **PLE table in RAM** | `208 MB` (1.8%) | **`11.52 GB` (100%)** | **Full residency** |
| **RAM-resident context** | `696,305` tok | **`1,048,576` tok** | **+50.6% (Full 1M)** |
| **32K needle warm replay** | — | **`44.84 s` → `142.4 ms`** | **315× (`ok=True`)** |

> All numbers above are reproducible via `bench/bench.py`. Full per-run telemetry lives in [`bench/results/ledger.jsonl`](bench/results/ledger.jsonl) and [`bench/results/PLAN.md`](bench/results/PLAN.md).

---

## Challenger Models Tested (Matched `E8`, AC Power)

Every candidate model tested on the same M1 Max (64 GB, `Splash-M1 1.9.1-m1`, `E8` recipe, AC power) is logged here and in [`bench/ledger.jsonl`](bench/ledger.jsonl):

| Model / Quant | Mixed | Seq | Code | JSON | Prose | 15K Decode | Draft Accept | Peak RAM | Report |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :--- |
| **`Sage-A1.5 Q4_K_M`** | **`144.20`** | **`218.70`** | **`189.85`**\* | `155.36` | **`81.33`** | `71.81` | `61.49%` | `23.03 GB` | [Report](bench/results/SAGE-A1.5.md) |
| **`Fable-5 Q4_K_M`** (live) | `116.32` | `205.31` | `148.93` | **`177.22`** | `61.27` | `63.59` | `50.38%` | `36.08 GB` | [PLAN](bench/results/PLAN.md) |
| **`Cyber-Frost-35B APEX-IQ`** | `112.38` | `202.33` | `164.33` | `131.87` | `56.93` | **`89.59`** | `47.31%` | `37.12 GB` | [Report](bench/results/CYBER-FROST-35B.md) |
| **`Agent-Venus-35BA3B Q4_K_M`** | `107.55` | `203.69` | `120.27` | `113.76` | `59.70` | `86.39` | `45.76%` | `38.16 GB` | [Report](bench/results/AGENT-VENUS-35BA3B.md) |
| **`Fable-5 Q3_K_M`** | `82.93` | `190.83` | `151.70` | `115.09` | `44.20` | `69.61` | `41.51%` | `31.20 GB` | [Phase 3](bench/results/PHASE3.md) |
| **`Muse Glimmer 1.5 30B Q4_K`** | `43.22` | `57.78` | `51.55`\* | `38.81` | `20.05` | `22.05` | **`68.68%`** | **`19.21 GB`** | [Report](bench/results/MUSE-GLIMMER-15-30B.md) |

*\*Passed `code` (`merge_intervals`) correctness check (`ok=True`). `Muse Glimmer 1.5 30B` passed `ok=True` on every check.*

---

## Historical 7-Model Archive (Pre-E8)

Before the new `E8` Kagerou recipe and standalone app, **429 test records across 7 models** (and both `Splash-M1 1.7.6` vs `1.9.1`) were extracted directly into browsable per-model folders under [`bench/historical/`](bench/historical/README.md) (SHA-256 verified via [`SHA256SUMS`](bench/historical/SHA256SUMS)):

| Model | Splash-M1 | Mixed | Seq | Code | Prose | JSON | Summary & Files |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :--- |
| **Fable-5** | `1.9.1` | **`113.8`** | **`191.6`** | **`145.6`** | **`71.4`** | **`170.8`** | [Summary](bench/historical/Fable-Muse/SUMMARY-Fable-5.md) · [HTML](bench/historical/Fable-Muse/Fable191.html) · [CSV](bench/historical/Fable-Muse/Fable191-requests.csv) |
| **Qwen3.6-35B-A3B Q2** | `1.9.1` | `103.2` | `176.7` | `135.2` | `65.7` | `119.2` | [Summary](bench/historical/qwen36-suite/SUMMARY.md) · [HTML](bench/historical/qwen36-suite/Qwen36191.html) · [CSV](bench/historical/qwen36-suite/Qwen36191-requests.csv) |
| **Fable-5** | `1.7.6` | `94.4` | `156.5` | `121.8` | `60.4` | `138.5` | [Summary](bench/historical/Fable-Muse/SUMMARY-Fable-5.md) · [JSON](bench/historical/Fable-Muse/Fable176.json) |
| **Qwen3.8 Flash-Next Q2** | `1.9.1` | `59.5` | `105.3` | `74.1` | `36.2` | `69.4` | [Summary](bench/historical/flashnext-suite/SUMMARY.md) · [HTML](bench/historical/flashnext-suite/FlashNext191.html) · [CSV](bench/historical/flashnext-suite/FlashNext191-requests.csv) |
| **Inkling-2 Mini Q2**\* | `1.9.1` | `57.5` | `85.7` | `63.0` | `40.6` | `71.9` | [Summary](bench/historical/inkling-suite/SUMMARY.md) · [HTML](bench/historical/inkling-suite/Inkling191.html) · [CSV](bench/historical/inkling-suite/Inkling191-requests.csv) |
| **Ternary Bonsai 2.5 27B** | `1.9.1` | `40.6` | `69.6` | `54.5` | `24.3` | `63.5` | [Summary](bench/historical/bonsai-suite/SUMMARY.md) · [HTML](bench/historical/bonsai-suite/Bonsai191.html) · [CSV](bench/historical/bonsai-suite/Bonsai191-requests.csv) |
| **Muse Glimmer 1.5 30B** | `1.9.1` | `31.5` | `53.9` | `41.8` | `19.8` | `32.1` | [Summary](bench/historical/Fable-Muse/SUMMARY-Muse-Glimmer.md) · [HTML](bench/historical/Fable-Muse/Muse191.html) · [CSV](bench/historical/Fable-Muse/Muse191-requests.csv) |
| **Qwen3.8-27B IQ3** | `1.9.1` | `30.6` | `47.4` | `38.7` | `19.2` | `31.6` | [Summary](bench/historical/qwen38-suite/SUMMARY.md) · [HTML](bench/historical/qwen38-suite/Qwen38191.html) · [CSV](bench/historical/qwen38-suite/Qwen38191-requests.csv) |

*\*All speeds in decode tok/s. Inkling used minimal reasoning and larger output limits. Browse the full index at [`bench/historical/README.md`](bench/historical/README.md).*

---

## One-Click Profiles

Switch modes directly from **Models & Options** in the Kagerou menu bar popover — no plist editing or terminal commands:

| Profile | Mode | Best For |
| :--- | :--- | :--- |
| **Speed** | No extra thinking overhead | Autocomplete, fast edits, extraction |
| **Balanced** | Low reasoning effort | Everyday coding, tracing, debugging |
| **Reasoning** | High reasoning effort | Complex math, architecture, planning |
| **Long Context** | Full `1M` window + persistent SSD cache | Large repos, archives, multi-turn sessions |

---

## Winning 64 GB M1 Max Recipe

```text
--max-memory=44G --max-context=1048576 --ple-memory=off --kv-format=nvfp4 --state-format=bf16 --persistent-cache --idle-release=off --default-reasoning-effort=none
```

Defined in [`recipes/recipes.json`](recipes/recipes.json) alongside draft presets for `32 GB` and `128 GB+` Macs.

---

## Quickstart

```bash
git clone https://github.com/randys-workshop/Kagerou.git
cd Kagerou

# Build standalone menu bar app (build/Kagerou.app)
bash scripts/build_app.sh

# Benchmark your live :8088 server
python3 bench/bench.py --label my-run --repeats 2 --with-long

# Ephemeral challenger test (download → bench → delete; leaves :8088 untouched)
python3 bench/bench_challenger.py --model OWNER/REPO:VARIANT
```

---

## Repository Layout

```text
Kagerou/
├── app/                   # Native AppKit menu bar app (main.swift, Menpo, KagerouMasks, Resources/)
├── docs/                  # Live GitHub Pages front page (index.html + assets/)
├── recipes/recipes.json   # Hardware RAM-tier presets & one-click profiles
├── bench/                 # Reproducible bench.py, bench_challenger.py, run_exp.sh & results/
└── scripts/build_app.sh   # Compiles standalone build/Kagerou.app
```

---

## Attribution

Kagerou provides the curated recipes, benchmarking suite, and native macOS menu bar layer. Underlying inference kernels are powered by [`timlikesai/splash-m1`](https://github.com/timlikesai/splash-m1) (Apple7/8 community port of Inco's Splash). Model weights by the Qwen team (`Qwen4-35B-A3B`) and community coding distillation (`Fable-5`).
