# Test results

| Check | Result |
| --- | --- |
| Original archive hash and extraction | Pass. All 167 instance references and 80 script sources inventoried. |
| `./tools/check.ps1 -Baseline` | Pass. Pinned Rojo build and sourcemap, all original script hashes and classes, recognized static require and remote references, and all 80 Luau files compiled. |
| Profile regression suite | Pass in Luau CLI. Schema reconciliation, future and invalid version rejection, balance and nested field validation, lease expiry and foreign lock handling. |
| DataService integration harness | Pass with mock Roblox services. Existing save migration, transient write response loss, competing join, missing and replaced lock fencing, release and shutdown persistence, expired access and failed load. |
| Economy and receipt rules | Pass in Luau CLI. Whole-amount validation, transfer conservation, exact caps, atomic upgrade calculation, receipt ID matching, one-time entitlement, home ownership, and replay beyond 100 receipts. |
| StoreService integration harness | Pass with mock Roblox services. Receipt stays pending before load and through out-of-service and ambiguous write responses. Replays resolve after persistence with a single reward across reconnect. |
| Server lifecycle and incoming requests | Pass in Luau CLI. Mock ServerMain success, optional dependency failure, critical initialization and start failure. Contract tests cover actions, argument types, numeric limits, trailing nil compatibility and unsupported request names. |
| Fast travel | Pass for isolated policy logic with wanted, seated, indoors, dead, race and cooldown cases. |
| Mission content and asset ownership | Pass for 71 mission IDs, required NPC and prerequisite references, acyclic prerequisites, reward values, recognized event producers and previously acquired asset counts. Producer coverage is source-level and still requires exercising the world interactions. |
| Careers | Pass in Luau CLI. Six configurations load, and promotion thresholds and wage calculations pass. The service harness verifies a fixed-route shift and a ranch shift, location and level checks, payout retry at capacity, replay rejection, distinct chores, reconnect and resignation. |
| Navigation and onboarding | Projection round-trip, city road snapping and out-of-grid fallback passed, as did tutorial gating, pause/resume and completion. Map labels, waypoint interaction and the UI layout await Studio. |
| Economy scenarios | The source-driven model generated three projections. Catalog IDs and prices, offline minimum duration and caps, and franchise prerequisites passed. See [economy baseline](../development/ECONOMY.md). |
| Benchmark harness | Compiles with Luau CLI. Actual profiling remains pending. See [performance budgets and capture instructions](PERFORMANCE.md). |
| Local diagnostics | Pass for numeric aggregation, negative deltas and snapshot isolation. Studio chat command and output remain pending manual validation. |
| Roblox Studio | Pending. Only the installer was found. |
| Multiplayer, persistence API, and performance | Pending Studio and isolated test-environment acceptance. |
