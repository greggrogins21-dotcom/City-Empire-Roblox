# Rojo and Studio workflow

`default.project.json` maps server code to ServerScriptService, shared code to ReplicatedStorage.Shared, and client code to StarterPlayer.StarterPlayerScripts. Lua source filenames select Script, LocalScript, or ModuleScript. Unmanaged Studio instances inside managed roots use Rojo's ignore-unknown setting. Root-level legacy packages remain outside Rojo. [Rojo project format](https://rojo.space/docs/v7/project-format/)

## Build a local place

Run PowerShell from the repository root. Put a copy of the approved archive in `build/CityEmpire-Studio-v76-2026-12-19.rbxl`. The paths named `build/v76`, `build/local-integrated.rbxl`, and `build/local-inventory` must be new on each run.

```powershell
./tools/check.ps1
$archive = 'build/CityEmpire-Studio-v76-2026-12-19.rbxl'
$hash = '7e925a7ebd07e9aa56bae69975b53b9b63b9c82714b0a5c780f57cb64e7b19ed'
node tools/extract-snapshot.mjs $archive build/v76 $hash
node tools/assemble-studio-copy.mjs $archive build/v76/snapshot-hierarchy.json build/sourcemap.json build/local-integrated.rbxl
$copyHash = (Get-FileHash build/local-integrated.rbxl).Hash
node tools/extract-snapshot.mjs build/local-integrated.rbxl build/local-inventory $copyHash
node tools/verify-studio-copy.mjs $archive build/local-integrated.rbxl build/v76/snapshot-hierarchy.json build/local-inventory/snapshot-hierarchy.json build/sourcemap.json
```

The assembly tool changes script sources and adds managed instances. It retains other serialized property chunks, shared strings, and parent relationships for existing instances. It rejects ambiguous paths, missing Studio script decisions, and output paths that already exist. The verifier compares every original instance and original non-source chunk, then checks that every shipped script matches its Rojo path and source bytes.

For interactive sync, open a fresh local copy, run `./.local-tools/rojo/rojo.exe serve default.project.json`, and connect the matching Rojo plugin to localhost in that window. Inspect the proposed operations before accepting. An unexpected removal, class replacement, or second world generator is a reconciliation issue. Disconnect after sync and run the acceptance group that covers the change.

## Runtime probes

Use an additional, clearly named local-only copy for automated Studio smoke and timing probes. The test project adds three files from `tests/studio/`. Keep that project and resulting place out of any hosted upload.

```powershell
node tools/add-studio-probes.mjs build/sourcemap.json build/probe-map.json
node tools/assemble-studio-copy.mjs $archive build/v76/snapshot-hierarchy.json build/probe-map.json build/probe.rbxl
```

Open the probe in Studio and use Play or Server & Clients. Record the tagged acceptance and performance results with the test environment. The probes run only in an unpublished local Studio session.
