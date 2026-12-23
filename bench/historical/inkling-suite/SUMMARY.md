# Inkling-2 Mini Q2* — Historical Benchmark Summary

← [Back to Historical Benchmark Index](../README.md)

> **Hardware:** MacBook Pro · Apple M1 Max (24-core GPU) · 64 GB unified memory · macOS 27.3  
> **Note:** Recorded *before* the new standalone `E8` Kagerou recipe (`nvfp4` KV / `bf16` state / full PLE RAM). All speeds in decode tok/s.

## Benchmark Scores

| Model | Splash-M1 | Mixed | Sequence | Code | Prose | JSON |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| **Inkling-2 Mini Q2** | `1.9.1` | **57.5** | 85.7 | 63.0 | 40.6 | 71.9 |

*\*Inkling used minimal reasoning and larger output limits.*

## Result Files

### HTML Reports
- [`Inkling191-notes.html`](Inkling191-notes.html)
- [`Inkling191.html`](Inkling191.html)

### CSV Data
- [`Inkling191-requests.csv`](Inkling191-requests.csv)

### Raw JSON Responses & Metadata
- [`Inkling191.json`](Inkling191.json)
- [`InklingExtra.json`](InklingExtra.json)
- [`InklingQuality.json`](InklingQuality.json)

### Prometheus Metric Snapshots
- [`Inkling191.prom`](Inkling191.prom)
- [`InklingExtra.prom`](InklingExtra.prom)
- [`InklingFinal.prom`](InklingFinal.prom)

### Logs & Checks
- [`Inkling191.log`](Inkling191.log)
- [`InklingCode.log`](InklingCode.log)
- [`InklingExtra.log`](InklingExtra.log)
- [`InklingQuality.log`](InklingQuality.log)

### Images & Panels
- [`vision.png`](vision.png)

### Benchmark Scripts
- [`benchmark.py`](benchmark.py)
- [`extended.py`](extended.py)
- [`quality.py`](quality.py)
