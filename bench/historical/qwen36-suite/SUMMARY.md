# Qwen3.6-35B-A3B Q2 — Historical Benchmark Summary

← [Back to Historical Benchmark Index](../README.md)

> **Hardware:** MacBook Pro · Apple M1 Max (24-core GPU) · 64 GB unified memory · macOS 27.3  
> **Note:** Recorded *before* the new standalone `E8` Kagerou recipe (`nvfp4` KV / `bf16` state / full PLE RAM). All speeds in decode tok/s.

## Benchmark Scores

| Model | Splash-M1 | Mixed | Sequence | Code | Prose | JSON |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| **Qwen3.6-35B-A3B Q2** | `1.9.1` | **103.2** | 176.7 | 135.2 | 65.7 | 119.2 |

## Result Files

### HTML Reports
- [`Qwen36191-notes.html`](Qwen36191-notes.html)
- [`Qwen36191.html`](Qwen36191.html)

### CSV Data
- [`Qwen36191-requests.csv`](Qwen36191-requests.csv)

### Raw JSON Responses & Metadata
- [`Qwen36191.json`](Qwen36191.json)
- [`Qwen36Extra.json`](Qwen36Extra.json)
- [`Qwen36Quality.json`](Qwen36Quality.json)
- [`Qwen36QualityLow.json`](Qwen36QualityLow.json)

### Prometheus Metric Snapshots
- [`Qwen36191.prom`](Qwen36191.prom)
- [`Qwen36Extra.prom`](Qwen36Extra.prom)
- [`Qwen36Final.prom`](Qwen36Final.prom)

### Logs & Checks
- [`Qwen36191.log`](Qwen36191.log)
- [`Qwen36Extra.log`](Qwen36Extra.log)
- [`Qwen36Quality.log`](Qwen36Quality.log)

### Images & Panels
- [`vision.png`](vision.png)

### Benchmark Scripts
- [`benchmark.py`](benchmark.py)
- [`extended.py`](extended.py)
- [`quality.py`](quality.py)

### Other
- [`include-low.flag`](include-low.flag)
