# Test results

| Check | Result |
| --- | --- |
| Original archive hash and extraction | Pass. All 167 instance references and 80 script sources inventoried. |
| `./tools/check.ps1 -Baseline` | Pass. Pinned Rojo build and sourcemap, all original script hashes and classes, recognized static require and remote references, and all 80 Luau files compiled. |
| Profile regression suite | Pass in Luau CLI. Schema reconciliation, future and invalid version rejection, balance and nested field validation, lease expiry and foreign lock handling. |
| DataService integration harness | Pass with mock Roblox services. Existing save migration, transient write response loss, competing join, missing and replaced lock fencing, release and shutdown persistence, expired access and failed load. |
| Roblox Studio | Pending. Only the installer was found. |
| Multiplayer, persistence API, and performance | Pending Studio and isolated test-environment acceptance. |
