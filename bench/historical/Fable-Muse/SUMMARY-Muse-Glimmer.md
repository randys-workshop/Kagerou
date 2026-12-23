# Muse Glimmer 1.5 30B — Historical Benchmark Summary

← [Back to Historical Benchmark Index](../README.md)

> **Hardware:** MacBook Pro · Apple M1 Max (24-core GPU) · 64 GB unified memory · macOS 27.3  
> **Note:** Recorded *before* the new standalone `E8` Kagerou recipe (`nvfp4` KV / `bf16` state / full PLE RAM). All speeds in decode tok/s.

## Benchmark Scores

| Model | Splash-M1 | Mixed | Sequence | Code | Prose | JSON |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| **Muse Glimmer 1.5 30B** | `1.9.1` | **31.5** | 53.9 | 41.8 | 19.8 | 32.1 |

## Result Files

### HTML Reports
- [`Muse191-notes.html`](Muse191-notes.html)
- [`Muse191.html`](Muse191.html)

### CSV Data
- [`All-requests.csv`](All-requests.csv)
- [`Muse191-requests.csv`](Muse191-requests.csv)

### Raw JSON Responses & Metadata
- [`Muse191-models.json`](Muse191-models.json)
- [`Muse191.json`](Muse191.json)
- [`MuseExtra.json`](MuseExtra.json)
- [`MuseQuality.json`](MuseQuality.json)
- [`MuseQualityLow.json`](MuseQualityLow.json)

### Prometheus Metric Snapshots
- [`Muse191.prom`](Muse191.prom)
- [`MuseExtra.prom`](MuseExtra.prom)
- [`MuseFinal.prom`](MuseFinal.prom)

### Logs & Checks
- [`Muse191.log`](Muse191.log)
- [`MuseCode.log`](MuseCode.log)
- [`MuseExtra.log`](MuseExtra.log)
- [`MuseQuality.log`](MuseQuality.log)

### Images & Panels
- [`Muse-panel.png`](Muse-panel.png)
- [`vision.png`](vision.png)

### Benchmark Scripts
- [`benchmark.py`](benchmark.py)
- [`extended.py`](extended.py)
- [`quality.py`](quality.py)
- [`report.py`](report.py)

### Other
- [`README.md`](README.md)
