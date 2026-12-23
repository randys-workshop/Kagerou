# Kagerou Historical Benchmark Archive (7 Models · 429 Records)

<div align="center">
  <img src="Kagerou-X-Red-Moon.png" alt="Kagerou Local AI Benchmarks" width="720" />
</div>

All historical benchmark suites extracted directly into browsable folders (SHA-256 verified via [`SHA256SUMS`](SHA256SUMS)).

> **Note:** These runs were captured **before** the new standalone `E8` Kagerou recipe (`--max-memory=44G --ple-memory=off --kv-format=nvfp4 --state-format=bf16 --persistent-cache`). For the controlled apples-to-apples AC ablation of `E8` vs. stock `Splash-M1`, see [`../../README.md`](../../README.md#verified-benchmarks) and [`../results/PLAN.md`](../results/PLAN.md).

## Models & Summaries

| Model | Splash-M1 | Mixed | Seq | Code | Prose | JSON | Summary & Files |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :--- |
| **Fable-5** | `1.9.1` | **113.8** | **191.6** | **145.6** | **71.4** | **170.8** | [Summary](Fable-Muse/SUMMARY-Fable-5.md) · [Report HTML](Fable-Muse/Fable191.html) · [CSV](Fable-Muse/Fable191-requests.csv) |
| **Qwen3.6-35B-A3B Q2** | `1.9.1` | 103.2 | 176.7 | 135.2 | 65.7 | 119.2 | [Summary](qwen36-suite/SUMMARY.md) · [Report HTML](qwen36-suite/Qwen36191.html) · [CSV](qwen36-suite/Qwen36191-requests.csv) |
| **Fable-5** | `1.7.6` | 94.4 | 156.5 | 121.8 | 60.4 | 138.5 | [Summary](Fable-Muse/SUMMARY-Fable-5.md) · [Raw JSON](Fable-Muse/Fable176.json) |
| **Qwen3.8 Flash-Next Q2** | `1.9.1` | 59.5 | 105.3 | 74.1 | 36.2 | 69.4 | [Summary](flashnext-suite/SUMMARY.md) · [Report HTML](flashnext-suite/FlashNext191.html) · [CSV](flashnext-suite/FlashNext191-requests.csv) |
| **Inkling-2 Mini Q2*** | `1.9.1` | 57.5 | 85.7 | 63.0 | 40.6 | 71.9 | [Summary](inkling-suite/SUMMARY.md) · [Report HTML](inkling-suite/Inkling191.html) · [CSV](inkling-suite/Inkling191-requests.csv) |
| **Ternary Bonsai 2.5 27B** | `1.9.1` | 40.6 | 69.6 | 54.5 | 24.3 | 63.5 | [Summary](bonsai-suite/SUMMARY.md) · [Report HTML](bonsai-suite/Bonsai191.html) · [CSV](bonsai-suite/Bonsai191-requests.csv) |
| **Muse Glimmer 1.5 30B** | `1.9.1` | 31.5 | 53.9 | 41.8 | 19.8 | 32.1 | [Summary](Fable-Muse/SUMMARY-Muse-Glimmer.md) · [Report HTML](Fable-Muse/Muse191.html) · [CSV](Fable-Muse/Muse191-requests.csv) |
| **Qwen3.8-27B IQ3** | `1.9.1` | 30.6 | 47.4 | 38.7 | 19.2 | 31.6 | [Summary](qwen38-suite/SUMMARY.md) · [Report HTML](qwen38-suite/Qwen38191.html) · [CSV](qwen38-suite/Qwen38191-requests.csv) |

*\*Inkling used minimal reasoning and larger output limits. All speeds in decode tok/s.*

## Combined & Cross-Model Files
- [`Summary.csv`](Summary.csv) — headline scores across all 7 models
- [`All-runs.csv`](All-runs.csv) — combined scalar request records across suites
- [`Qwen4-comparison.csv`](Qwen4-comparison.csv) — historical Qwen4 comparison table
- [`Kagerou-performance.html`](Kagerou-performance.html) — historical production performance report
- [`START-HERE.md`](START-HERE.md) — original archive methodology notes
- [`SHA256SUMS`](SHA256SUMS) — SHA-256 integrity checksums for extracted files
