# Studio performance report

On December 19, 2026, an integrated local Studio run measured startup under the provisional 30-second budget. Both frame-interval p95 measurements exceeded the [provisional budgets](PERFORMANCE.md). This establishes the first reproducible baseline for this integration.

| Context | Samples over 60 s | Startup to server ready | p50 interval | p95 interval | Workspace instances / parts | Process memory start to end |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Server, one local player | 2,574 | 3.283 s | 18.05 ms | 31.95 ms | 112,863 / 94,658 | 2,746.9 to 3,827.7 MB |
| Client, one local player | 1,986 | 3.283 s | 20.09 ms | 76.09 ms | 52,067 / 39,942 | 3,739.7 to 3,828.0 MB |

The client probe synchronized in 6.943 seconds from its own start. The server number measures Heartbeat intervals, and the client number measures render intervals. The solo test ran both contexts in one Studio process, so the Stats readings overlap. Growth during startup includes world creation and streaming. The stationary run does not isolate retained memory, network throughput, or the CPU time of individual scripts.

**Capture conditions** — Studio 0.751.0.7511598 for Windows, 13th Gen Intel Core i5-13420H, 31.7 GiB recognized RAM, system GPU inventory RTX 4050 Laptop and Intel UHD. Graphics quality and the active GPU were unrecorded. Play mode on the unpublished solo probe, SHA-256 `61538eecf4f65aef24682ce0257b9e33a618aab3764a7889166763e7f51a60a3`. The player remained near the initial spawn. Probe entries appear in `0.751.0.7511598_20261219T212403Z_Studio_35DC1_last.log` from 21:25 through 21:27 UTC. The integrated source was based on `a109fac` with desktop layout adjustments in progress.

## Observed world costs

- MapService printed 33,133 parts, TownService 21,613, and CountryService 28,157. These generator counters can overlap with the final workspace total. Country terrain work continued after the ready signal, so 3.283 seconds represents gameplay readiness rather than the end of all generation.
- Motor Works reported 721 descendants and Downtown 880, each in 0.01 seconds in Studio startup output. These are the scripts' local wall-clock readings.
- InteriorService, HomeService, LandmarkService, VehicleService, TrafficController, PedestrianController and WeatherController need task-level captures. The aggregate frame samples cannot attribute their cost.

## Two-client Stationary Studio rerun

The unpublished readiness probe (SHA-256 `5623aa94f5a41fab675e3c6e82e95f196c191a1f4f62c2b0c9cf56cc1ba0f01e`) ran one server and two Studio client processes on the same Windows machine. Server startup took 6.742 seconds. The client probes observed the readiness acknowledgment in 4.690 and 35.774 seconds from their respective starts. The initial 60-second samples include streaming and process contention. They provide local multiplayer evidence with different conditions from the solo capture.

| Context | Samples | p50 / p95 interval | Workspace instances / parts | Process memory start to end |
| --- | ---: | ---: | ---: | ---: |
| Server | 1,339 | 17.07 / 112.00 ms | 112,863 / 94,658 | 2,193.6 to 2,332.6 MB |
| Client A | 1,452 | 30.03 / 49.16 ms | 6,489 / 2,217 | 1,555.7 to 2,117.2 MB |
| Client B | 514 | 51.25 / 171.78 ms | 7,120 / 2,485 | 1,671.3 to 2,099.4 MB |

The tagged entries are in the S2 logs listed in the [acceptance matrix](STUDIO_ACCEPTANCE.md). The timing budgets remain open. Keep the active graphics settings, clock window, foreground client and warmup consistent on future runs.

## Follow-up captures

Repeat the spawn baseline with fixed quality and then capture the Downtown, Deep Ellum, town, indoor, housing, business and vehicle routes in the [profiling workflow](PERFORMANCE.md). Record server and client MicroProfiler samples with world-ready timing and per-process memory. Include a 2–4 player controlled run and a real target mobile device. Compare the same routes and player counts before and after changing a measured bottleneck. Hosted server, paired before/after, real-device and network data remain outstanding. [Roblox MicroProfiler](https://create.roblox.com/docs/performance-optimization/microprofiler)
