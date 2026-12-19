# Source reconciliation

| Input | Identity |
| --- | --- |
| Common Git ancestor | `51e0fe848d5cdb0036abed59b2c7688f6847bc74` |
| GitHub main at fetch | `d82a6ee20fa407f41451a98df95b922dc90da557` |
| Recovered overhaul | `f1eebfaaef753d95990d23bdac7198b1cf974bc2`, verified locally and pushed |
| Original Studio snapshot | SHA-256 `a45c331669b6dc6e055b095f4ff65b237aa0869b5849f790a279c65da0e86ae9`, 167 instances and 80 scripts |
| GitHub DFW prototype | SHA-256 `5daade63aa63a6e91ef4a256305c3df14bfa14f6b8eb897fead9c82404d8b493`, 172 instances and 84 scripts |
| GitHub Motor Works | SHA-256 `ade5973e3ce6c97b2a69e17977da2c2fe6c0c94e925839e7200305fb5d3aea9b`, 178 instances and 89 scripts |
| Latest saved City Empire Studio build | Universe `10789375633`, place `124963903572169`, version 76, 183 instances and 90 scripts |

GitHub initially advertised only main. Its six new commits after the common ancestor were fetched for the integration. A complete, verified backup of the recovered tip is at `build/dallas-empire-overhaul-f1eebfa.bundle`, SHA-256 `fce752c67662adb132b8f5013972af8d9e54299eab2dbf6b81749adc5bb2ac02`. Recover with `git clone -b development/comprehensive-overhaul build/dallas-empire-overhaul-f1eebfa.bundle RECOVERY_DIRECTORY` from the repository root.

Studio Version History listed one place, City Empire. Its newest saved version was the December 19, 2026 2:49 PM autosave. Version History **Open local copy**, followed by **Save to File As** in the separate window, produced the 410,619-byte export at `build/CityEmpire-Studio-v76-2026-12-19.rbxl` at 21:08 UTC. Its SHA-256 is `7e925a7ebd07e9aa56bae69975b53b9b63b9c82714b0a5c780f57cb64e7b19ed`. The export is read-only and represents saved version 76. Any unsaved editor state is outside that version. [Roblox Version History](https://create.roblox.com/docs/projects/version-history)

## Decisions

| Area | Decision |
| --- | --- |
| DataService and EconomyService | Keep the overhaul's token fencing, retry sequencing, exact wallets, and receipts. DFW and the Studio versions use the legacy envelope. Existing extension keys remain readable. Development uses in-memory profiles. Staging requires exact server-side IDs and a distinct store. |
| DFW and Trinity Exchange | Adopt the version 76 scripts. All four circuit definitions and regional world content remain. Route lookup has one authoritative definition and a forwarding module at the Motor Works path. |
| Motor Works and vehicles | Adopt the showroom, display finish, events, license, and ledger. The showroom and dealership use one validated vehicle purchase operation. The historical Studio-only test helper is absent in version 76 and remains in the Motor Works archive. |
| Downtown and Deep Ellum | Adopt version 76's two additional scripts. The district, contract prompts, and interface stay separate from the original downtown layout and story missions. |
| Protocols | Move the three regional channels into RemoteService with typed action bounds, readiness, and rate limits. Preserve the payload fields used by the interfaces. |
| Missions, careers, UI and config | Preserve the overhaul's 71 story missions, six careers, city map, HUD and onboarding. Retain the three regional views for the separate activities. |
| World, lighting, terrain and assets | Use version 76 as the place base. Retain its serialized non-source chunks and keep the binary snapshots separate. Generated world folders are checked before creating a second copy. |
| Repository exports | Preserve the three repository place files. Archive main's overlapping loose scripts and model packages outside Rojo at `assets/legacy-main/`. |

The version 76 hierarchy and 90 source hashes are recorded in [studio-v76-hierarchy.json](studio-v76-hierarchy.json). Cloud asset permissions and full route reachability require staging acceptance.
