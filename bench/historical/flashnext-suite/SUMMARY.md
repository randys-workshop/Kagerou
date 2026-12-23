# Qwen3.8 Flash-Next Q2 — Historical Benchmark Summary

← [Back to Historical Benchmark Index](../README.md)

> **Hardware:** MacBook Pro · Apple M1 Max (24-core GPU) · 64 GB unified memory · macOS 27.3  
> **Note:** Recorded *before* the new standalone `E8` Kagerou recipe (`nvfp4` KV / `bf16` state / full PLE RAM). All speeds in decode tok/s.

## Benchmark Scores

| Model | Splash-M1 | Mixed | Sequence | Code | Prose | JSON |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| **Qwen3.8 Flash-Next Q2** | `1.9.1` | **59.5** | 105.3 | 74.1 | 36.2 | 69.4 |

## Result Files

### HTML Reports
- [`FlashNext191-notes.html`](FlashNext191-notes.html)
- [`FlashNext191.html`](FlashNext191.html)

### CSV Data
- [`FlashNext191-requests.csv`](FlashNext191-requests.csv)

### Raw JSON Responses & Metadata
- [`FlashNext191.json`](FlashNext191.json)
- [`FlashNextExtra.json`](FlashNextExtra.json)
- [`FlashNextQuality.json`](FlashNextQuality.json)
- [`FlashNextQualityLow.json`](FlashNextQualityLow.json)

### Prometheus Metric Snapshots
- [`FlashNext191.prom`](FlashNext191.prom)
- [`FlashNextExtra.prom`](FlashNextExtra.prom)
- [`FlashNextFinal.prom`](FlashNextFinal.prom)

### Logs & Checks
- [`FlashNext191.log`](FlashNext191.log)
- [`FlashNextExtra.log`](FlashNextExtra.log)
- [`FlashNextQuality.log`](FlashNextQuality.log)

### Images & Panels
- [`vision.png`](vision.png)

### Benchmark Scripts
- [`benchmark.py`](benchmark.py)
- [`extended.py`](extended.py)
- [`quality.py`](quality.py)

### Other
- [`include-low.flag`](include-low.flag)
