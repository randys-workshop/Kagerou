# Qwen3.8-27B IQ3 — Historical Benchmark Summary

← [Back to Historical Benchmark Index](../README.md)

> **Hardware:** MacBook Pro · Apple M1 Max (24-core GPU) · 64 GB unified memory · macOS 27.3  
> **Note:** Recorded *before* the new standalone `E8` Kagerou recipe (`nvfp4` KV / `bf16` state / full PLE RAM). All speeds in decode tok/s.

## Benchmark Scores

| Model | Splash-M1 | Mixed | Sequence | Code | Prose | JSON |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| **Qwen3.8-27B IQ3** | `1.9.1` | **30.6** | 47.4 | 38.7 | 19.2 | 31.6 |

## Result Files

### HTML Reports
- [`Qwen38191-notes.html`](Qwen38191-notes.html)
- [`Qwen38191.html`](Qwen38191.html)

### CSV Data
- [`Qwen38191-requests.csv`](Qwen38191-requests.csv)

### Raw JSON Responses & Metadata
- [`Qwen38191.json`](Qwen38191.json)
- [`Qwen38Extra.json`](Qwen38Extra.json)
- [`Qwen38Quality.json`](Qwen38Quality.json)
- [`Qwen38QualityLow.json`](Qwen38QualityLow.json)

### Prometheus Metric Snapshots
- [`Qwen38191.prom`](Qwen38191.prom)
- [`Qwen38Extra.prom`](Qwen38Extra.prom)
- [`Qwen38Final.prom`](Qwen38Final.prom)

### Logs & Checks
- [`Qwen38191.log`](Qwen38191.log)
- [`Qwen38Extra.log`](Qwen38Extra.log)
- [`Qwen38Quality.log`](Qwen38Quality.log)

### Images & Panels
- [`vision.png`](vision.png)

### Benchmark Scripts
- [`benchmark.py`](benchmark.py)
- [`extended.py`](extended.py)
- [`quality.py`](quality.py)

### Other
- [`include-low.flag`](include-low.flag)
