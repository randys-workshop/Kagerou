# Ternary Bonsai 2.5 27B — Historical Benchmark Summary

← [Back to Historical Benchmark Index](../README.md)

> **Hardware:** MacBook Pro · Apple M1 Max (24-core GPU) · 64 GB unified memory · macOS 27.3  
> **Note:** Recorded *before* the new standalone `E8` Kagerou recipe (`nvfp4` KV / `bf16` state / full PLE RAM). All speeds in decode tok/s.

## Benchmark Scores

| Model | Splash-M1 | Mixed | Sequence | Code | Prose | JSON |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| **Ternary Bonsai 2.5 27B** | `1.9.1` | **40.6** | 69.6 | 54.5 | 24.3 | 63.5 |

## Result Files

### HTML Reports
- [`Bonsai191-notes.html`](Bonsai191-notes.html)
- [`Bonsai191.html`](Bonsai191.html)

### CSV Data
- [`Bonsai191-requests.csv`](Bonsai191-requests.csv)

### Raw JSON Responses & Metadata
- [`Bonsai191-models.json`](Bonsai191-models.json)
- [`Bonsai191.json`](Bonsai191.json)
- [`BonsaiCodeRetest.json`](BonsaiCodeRetest.json)
- [`BonsaiExtra.json`](BonsaiExtra.json)
- [`BonsaiQuality.json`](BonsaiQuality.json)
- [`BonsaiQualityLow.json`](BonsaiQualityLow.json)

### Prometheus Metric Snapshots
- [`Bonsai191.prom`](Bonsai191.prom)
- [`BonsaiAfterRetest.prom`](BonsaiAfterRetest.prom)
- [`BonsaiExtra.prom`](BonsaiExtra.prom)
- [`BonsaiFinal.prom`](BonsaiFinal.prom)

### Logs & Checks
- [`Bonsai191.log`](Bonsai191.log)
- [`BonsaiCode.log`](BonsaiCode.log)
- [`BonsaiCodeRetest.log`](BonsaiCodeRetest.log)
- [`BonsaiExtra.log`](BonsaiExtra.log)
- [`BonsaiQuality.log`](BonsaiQuality.log)
- [`BonsaiRetestChecks.log`](BonsaiRetestChecks.log)

### Images & Panels
- [`vision.png`](vision.png)

### Benchmark Scripts
- [`benchmark.py`](benchmark.py)
- [`extended.py`](extended.py)
- [`quality.py`](quality.py)
- [`repeat_code.py`](repeat_code.py)

### Other
- [`include-low.flag`](include-low.flag)
