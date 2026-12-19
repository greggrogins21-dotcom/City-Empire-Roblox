# Verification results

Run on December 19, 2026 against the integrated development source. `./tools/check.ps1` ran the static, unit and mocked integration groups. GitHub Actions reported success on the three-way merge `a109fac`.

| Category | Scope | Result |
| --- | --- | --- |
| Archive and place | Original archive hash and 167 instances/80 scripts. Studio v76 archive has 183 instances/90 scripts. Assembled delivery preserves all 183 original serialized instances and matches all 112 script paths, classes and source bytes. | Pass |
| Static and content checks | Pinned Rojo sourcemap and build, Luau compile for 112 mapped game scripts, recognized require paths and remote contracts, 71 mission IDs, event names, prerequisites and NPC references. | Pass |
| Luau unit and content suites | Profile schema and leases, exact wallet and receipt rules, remote contract validation, travel, bootstrap, configuration and trusted environment selection, ownership objectives, career and navigation rules, diagnostics and economy projections. | Pass |
| Mock Roblox integration | DataService, StoreService and careers. Covers competing joins, ownership loss, load/save faults, response-loss retry, receipt confirmation and replay, shutdown, representative delivered work, payout limits and reconnect. | Pass |
| Studio solo runtime | Ready sequence, worlds, remotes, profile and HUD mounts, career/mission/property reads, onboarding pause and resume, and banking invalid-amount handling. | Pass for executed assertions |
| Studio multiplayer runtime | Two clients got independent loaded profiles and different plots. Both observed the readiness acknowledgment, read 6 careers, 71 missions and 28 property locations, paused/resumed onboarding and received banking rejection. The desktop map registered and cleared a custom waypoint, and the career UI accepted a logistics application and started a shift. | Pass for executed checks. [Studio acceptance](STUDIO_ACCEPTANCE.md) |
| Studio performance | Solo and two-client stationary captures. Solo ready in 3.283 seconds, client p95 76.09 ms and server p95 31.95 ms. Both test types exceeded interval budgets. | Fail for frame interval gates |
| Hosted staging | Separate staging universe and place IDs are unset. Live DataStore, staged reconnect and cross-server locking await staging. | Blocked |
| Real devices | Touch, controller and real-device timings await acceptance. | Not run |

The static job verifies syntax, recognized require references and content contracts. It does not provide a full Studio engine typecheck. The local Studio probe uses ephemeral profiles. Mocked async behavior is covered independently from the engine acceptance. See [grouped test evidence](STUDIO_ACCEPTANCE.md) and [performance measurements](PERFORMANCE_REPORT.md).
