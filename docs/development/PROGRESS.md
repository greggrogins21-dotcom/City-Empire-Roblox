# Development checkpoint

Branch `development/comprehensive-overhaul`. Recoverable prior tip `f1eebfaaef753d95990d23bdac7198b1cf974bc2`. Three-way reconciliation commit `a109facf9c05f9f82fb1fd7fe09e9ec3c6f5a9c8` brings GitHub main `d82a6ee20fa407f41451a98df95b922dc90da557` into development. Read the current tip with `git rev-parse HEAD` and verify it against `git ls-remote origin refs/heads/development/comprehensive-overhaul`.

| Milestone | Checkpoint |
| --- | --- |
| 1. Recovery | Recovered and verified the original overhaul history. Created and verified a complete Git bundle, fast-forward pushed the branch and confirmed both remote histories. |
| 2. Studio backup | Exported the newest saved Studio place as a read-only local copy. Kept all previous Git binary archives. Hashes, IDs and export date are in the [reconciliation report](../integration/RECONCILIATION_REPORT.md). |
| 3. Reconciliation | Committed the integrated Git and Studio sources. The archived Studio hierarchy can be independently checked. |
| 4. Rojo | Pinned toolchain, scripts-only build and integrated place assembly pass. The latter preserves 183 instances and matches 112 scripts. Interactive plugin sync and hosted save/reopen remain acceptance steps. |
| 5. Staging | Trusted environment selection and isolated namespaces are implemented. Private staging IDs remain unavailable. |
| 6. Regression audit | Corrected environment routing, release retry, regional access boundaries and shared vehicle purchases. A desktop HUD and map issue was corrected during Studio testing. Findings include pending full gameplay and persistence verification. |
| 7. Runtime | Executed solo and two-client probes. See the [acceptance matrix](../testing/STUDIO_ACCEPTANCE.md) for individual outcomes. |
| 8. Performance | Captured Studio startup, frame intervals, counts and memory. Several frame budgets failed. Scene-specific profiling and a comparable optimization cycle remain open. |
| 9. QA | Static, unit and mocked integration jobs passed locally. The merge commit also passed GitHub repository checks. |
| 10. Release workflow | [Pipeline](../release/RELEASE_PIPELINE.md) and [rollback](../release/ROLLBACK.md) documented. |
| 11–12. Readiness and features | [BLOCKED](../release/RELEASE_READINESS.md). Feature expansion stays paused. |

## Resume

1. Verify the branch and run `./tools/check.ps1`. Restore the exact version 76 export from the backup if it is missing. Rebuild a disposable Studio copy with the [Rojo workflow](ROJO_WORKFLOW.md). The verified local delivery is `build/CityEmpire-Verified-Local.rbxl`, SHA-256 `0bc20908bb52a33439af637d902b6a366a6b3c6422f4be8f079171673b2a3c6a`.
2. Continue the open local gameplay and device groups in the [acceptance matrix](../testing/STUDIO_ACCEPTANCE.md). Check the launchers, world prompts, career routes, race and housing using two players. Capture exact IDs and logs where an assertion fails.
3. When a private isolated experience is available, follow the [staging procedure](STAGING.md). Use its own IDs and controlled profiles to complete real DataStore, multiplayer and recovery tests.
4. Capture the remaining scenes on the same hardware and a real mobile device using the [performance procedure](../testing/PERFORMANCE.md). Measure script and network contributors before selecting an optimization, then rerun identical samples.
5. Reassess [release gates](../release/RELEASE_READINESS.md) and update the draft review with evidence. Leave production publication and default-branch merge for explicit authorization.
