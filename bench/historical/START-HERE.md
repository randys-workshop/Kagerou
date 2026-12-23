# Kagerou | Local benchmarks
MacBook Pro, M1 Max, 24 GPU cores, 64 GB unified memory, macOS 27.3. Swift menu bar app with Splash-M1.

Open Summary.csv or Kagerou-X-Red-Moon.png for all seven models and both Fable builds. All speeds are decode tokens per second. Mixed divides total output tokens by total decode seconds across 12 requests. Task columns are medians. Inkling used minimal reasoning and larger output limits. Flash-Next mixed is corrected to 59.5 tok/s.

Fable gained 20.5% mixed throughput on the same custom profile. The 19 serial requests took 71.62 seconds versus 86.10 previously. Both builds passed 24 interval checks. One pass per build, old first. No stock Splash control was measured.

Open each folder's *191.html offline for detailed results. Fable-Muse contains both Fable versions and Muse. Its original All-requests.csv covers those runs only. All-runs.csv at the top level combines scalar request fields across suites. See source JSON for full responses and nested measurements. Quality tests, retests and warmups are separate workloads. Historical production results are in Kagerou-performance.html and Qwen4-comparison.csv.
