# Kagerou local tests • 22 December 2026

Open Fable191.html for the Splash upgrade comparison and Muse191.html for Muse versus upgraded Fable. The HTML reports run offline. All-requests.csv includes all phases. The per-model CSV files cover the 21 core requests and extended set. The JSON files retain model answers and the quality sets include questions and expected answers. The PNG is the synthetic image prompt. The menu previews use the installed Swift source and live service metrics.

## How to read the files

- Fable176 is the old Fable control. Fable191 and Muse191 use Splash-M1 1.9.1-m1. Extra, Quality and QualityLow all ran on the new engine.
- The main speed is the sum of output tokens divided by the sum of engine decode seconds over twelve serial requests. The four task medians are separate. Long prompt processing and both parallel requests are excluded from the main score. No other client should use the endpoint during a run since counters cover the whole server.
- TTFT in request files measures seconds to visible streamed output or a tool call. Wall time includes prompt processing. Cached counts come from API usage. Decode and prefill rates use changes in service counters. Thermal samples are point readings. A length stop can leave the answer incomplete.
- Quality checks exact integer values with no extra keys. Raw JSON means Python could parse the whole response. Both checks must pass to use a result directly. Low effort was requested with a larger completion budget. Treat that pair as an operating-mode comparison.
- Code logs record the reviewed Python runs. The additional LRU checks assume both returned classes expose membership and length. No report script executes model-generated Python.
- The model queue is the bundled suggestions list screened by memory, not an exhaustive compatibility list. It includes multiple quantizations of the same family. Muse GGUF has been tested. Fable is a separate coding distillation. A 64 GB minimum leaves little headroom for macOS. Qwen3.6-35B-A3B Q4_K_M is a useful next comparison for sparse coding throughput.

## Repeat with another installed profile

Use Python 3.9 or later. Start the selected model first and confirm its ID and readiness on port 8088. The profiles here define local and claude-sonnet-4-5 as local aliases. The commands below submit synthetic prompts only to loopback. Choose a new label for each run. Use a fresh copy of the extracted folder to avoid overwriting evidence.

```sh
curl -fsS http://127.0.0.1:8088/v1/models
python3 benchmark.py Example191
curl -fsS http://127.0.0.1:8088/metrics -o Example191.prom
python3 extended.py ExampleExtra
touch include-low.flag
python3 quality.py ExampleQuality
python3 report.py Example191.json ExampleExtra.json Fable191.json
```

The flag enables the optional low-effort repeat. Only use it if the model supports low reasoning. Inspect all finish reasons and errors. Add a trusted Example191-notes.html fragment with hardware, weights, draft, runtime settings, startup, calibration, verified correctness, exceptions and interpretation before rendering the report. Keep generated answers out of that fragment. Report tables are escaped automatically.

## Local recovery

The original 1.7.6-m1 version remains installed. The pre-update menu app, Swift source, launch profiles and localmodel helper are backed up under Library/Application Support/LocalModels/Backups/pre-1.9.1-m1-20261222 inside the user account. The activation script alongside the backup supports an engine-only rollback with Fable already running and idle. From that directory run `python3 activate.py rollback` to restore the saved Fable launch configuration and CLI version. It restarts Fable and checks readiness. It leaves the updated menu and the separate Muse profile in place. Use this only while the launch configuration still matches the saved versions.
