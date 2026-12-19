# Development checkpoint

Branch `development/comprehensive-overhaul`. Baseline `51e0fe848d5cdb0036abed59b2c7688f6847bc74`.

The source extraction, immutable snapshot check, Rojo build and script placement passed in commit `e6c27c6`. Profile lease fencing, schema reconciliation, and storage isolation passed automated Luau checks. See [baseline](../audit/BASELINE.md) and [test results](../testing/TEST_RESULTS.md). Studio integration acceptance remains open.

| Commit | Verified milestone |
| --- | --- |
| `e6c27c6` | Archived snapshot extraction, project structure and Rojo build |
| `980cd86` | Profile fencing and compatibility |
| `01aabfa` | Exact economy mutations and durable receipts |
| `e7e7a7f` | Remote and lifecycle checks, missions, travel, housing and race eligibility |
| `73b4314` | Six job paths, wages, promotions and a first-shift mission |
| `1e5f38f` | Navigation, onboarding, balance simulation and runtime benchmark workflow |

The latest commit adds local diagnostics and this checkpoint. Read its exact SHA with `git rev-parse HEAD`. The working source checkpoint is on `development/comprehensive-overhaul`.

1. Run `./tools/check.ps1` from the working branch. It writes the Rojo sourcemap, dependency graph, scripts-only place and balance CSV under `build/`.
2. Use [the sync workflow](../../README.md) to prepare a new isolated Studio copy. Begin with server/client readiness, profile recovery, collisions and cash conservation in [Studio acceptance](../testing/STUDIO_ACCEPTANCE.md).
3. Verify career sites and map marker reachability without changing the preserved snapshot. Capture [world performance baselines](../testing/PERFORMANCE.md).
4. Continue the entry-point and wallet-cap reward audit in [findings](../audit/FINDINGS.md). Account for runtime results before adding expenses, demand and suppliers to the business model. Use [the roadmap](ROADMAP.md) and [release assessment](../release/RELEASE_READINESS.md) for the remaining features.

Studio has an installer on this machine. A runnable Studio executable was not found. The GitHub connector reports read access and no push permission. The authenticated Git push dry run also returned HTTP 403.
