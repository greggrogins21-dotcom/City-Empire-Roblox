# World performance

These are provisional beta budgets. Record hardware, graphics settings, streaming state, player count, and commit for every capture. Establish the runtime baseline first so changes can be compared using the same conditions.

| Metric | Budget |
| --- | --- |
| Server startup to ready | 30 seconds or less on the reference Studio machine |
| Client render interval p95 | 33.3 ms or less on target mobile hardware and 20 ms or less on the reference desktop |
| Server Heartbeat interval p95 | 25 ms or less at the planned player count |
| Client memory after returning to spawn | Within 10% of the post-warmup value on a repeat of the same route |
| Workspace instance and part count | Track both. Changes beyond 10% of the verified integrated baseline require review. |

After syncing an isolated Studio copy, start one server and one client. Paste [studio-benchmark.luau](../../tools/studio-benchmark.luau) into the command bar in the server and again in the client context. The script prints one 60-second sample with startup duration, interval percentiles, workspace counts and total process memory. Run three times standing at City Hall, three times on a route through Downtown, Deep Ellum and a town, and repeat after driving back to City Hall. Repeat the route with four players and with a mobile graphics profile. Use a real reference phone for the mobile frame budget. Studio device emulation can verify screen layout and input.

The sample reports interval timing and OS-reported memory. Use the Roblox profiler to explain any spikes or growth. [Roblox Stats reference](https://create.roblox.com/docs/reference/engine/classes/Stats) · [MicroProfiler](https://create.roblox.com/docs/performance-optimization/microprofiler)

| Area | Source inspection and first measurement |
| --- | --- |
| MapService and TownService | Procedural roads, districts, towns, buildings and generators run at startup. Compare the startup sample and generated part totals before converting anything to reusable models. |
| CountryService | Builds the largest countryside environments and traverses Workspace for terrain carving. Capture startup and measure terrain work before changing the geometry. |
| InteriorService and HomeService | Interiors are created server-side and homes are instanced as needed. Check part count before entry, after visits, and after owners leave. |
| LandmarkService | Static geometry and moving rides coexist. Compare idle and occupied ride intervals near Fair Grounds. |
| VehicleService | Server Heartbeat drives active player vehicles. Compare idle, solo driving, and four concurrent drivers. Confirm respawn and despawn release instances. |
| TrafficController and PedestrianController | Client simulations already use reduced mobile population limits and spawn/despawn distances. Compare dense districts and outlying towns. |
| WeatherController | Night changes now use an attribute signal, and streamed-out lamps and windows leave tracking immediately. Inspect memory after repeatedly leaving and returning to the same district. |

No Roblox runtime performance captures were available for this branch.
