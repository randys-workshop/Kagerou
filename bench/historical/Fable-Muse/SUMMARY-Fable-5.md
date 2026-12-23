# Fable-5 (v1.9.1 vs v1.7.6) — Historical Benchmark Summary

← [Back to Historical Benchmark Index](../README.md)

> **Hardware:** MacBook Pro · Apple M1 Max (24-core GPU) · 64 GB unified memory · macOS 27.3  
> **Note:** Recorded *before* the new standalone `E8` Kagerou recipe (`nvfp4` KV / `bf16` state / full PLE RAM). All speeds in decode tok/s.

## Benchmark Scores

| Model | Splash-M1 | Mixed | Sequence | Code | Prose | JSON |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| **Fable-5** | `1.9.1` | **113.8** | 191.6 | 145.6 | 71.4 | 170.8 |
| **Fable-5** | `1.7.6` | **94.4** | 156.5 | 121.8 | 60.4 | 138.5 |

## Result Files

### HTML Reports
- [`Fable191-notes.html`](Fable191-notes.html)
- [`Fable191.html`](Fable191.html)

### CSV Data
- [`All-requests.csv`](All-requests.csv)
- [`Fable191-requests.csv`](Fable191-requests.csv)
- [`Model-queue.csv`](Model-queue.csv)

### Raw JSON Responses & Metadata
- [`Fable176.json`](Fable176.json)
- [`Fable191-models.json`](Fable191-models.json)
- [`Fable191.json`](Fable191.json)
- [`FableExtra.json`](FableExtra.json)
- [`FableQuality.json`](FableQuality.json)
- [`FableQualityLow.json`](FableQualityLow.json)

### Prometheus Metric Snapshots
- [`Fable191.prom`](Fable191.prom)
- [`FableExtra.prom`](FableExtra.prom)
- [`FableFinal.prom`](FableFinal.prom)

### Logs & Checks
- [`Fable176.log`](Fable176.log)
- [`Fable191.log`](Fable191.log)
- [`FableCode.log`](FableCode.log)
- [`FableExtra.log`](FableExtra.log)
- [`FableQuality.log`](FableQuality.log)
- [`LRU-checks.txt`](LRU-checks.txt)
- [`LRU.log`](LRU.log)

### Images & Panels
- [`Fable-panel.png`](Fable-panel.png)
- [`vision.png`](vision.png)

### Benchmark Scripts
- [`benchmark.py`](benchmark.py)
- [`extended.py`](extended.py)
- [`quality.py`](quality.py)
- [`report.py`](report.py)

### Other
- [`README.md`](README.md)
