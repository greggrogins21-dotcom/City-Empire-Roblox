# Dallas Empire

The original place is [CityEmpire-StudioSnapshot.rbxl](CityEmpire-StudioSnapshot.rbxl). It is the archival source for serialized terrain, lighting, settings, and objects. The `src/` tree is the development source for Luau.

## Build and verify on Windows

Install Node.js 24. Download [Rojo 7.7.1](https://github.com/rojo-rbx/rojo/releases/tag/v7.7.1) and [Luau 0.748](https://github.com/luau-lang/luau/releases/tag/0.748). Extract the Windows binaries into `.local-tools/rojo/` and `.local-tools/luau/` as shown in [.github/workflows/checks.yml](.github/workflows/checks.yml). From the repository root run:

```powershell
./tools/check.ps1
```

The build creates `build/scripts-only.rbxl` and `build/sourcemap.json`. The place build contains the source tree only. To test the complete game, integrate the scripts with the archived place in Studio.

## Sync a local Studio copy

1. Install the matching Rojo Studio plugin from the same release. Open the archived place and immediately save a separate local copy under `build/`.
2. Run `./.local-tools/rojo/rojo.exe serve default.project.json` from the checkout.
3. In the Studio copy, connect the Rojo plugin to localhost. Review the initial changes. Managed scripts belong under `ServerScriptService`, `ReplicatedStorage.Shared`, and `StarterPlayer.StarterPlayerScripts`. Cancel if the plugin proposes deleting unfamiliar instances.
4. Save the copy and reopen it. Confirm terrain, lighting, spawn, and service placement before Play. Follow the [Studio acceptance checklist](docs/testing/STUDIO_ACCEPTANCE.md).

Use tabs and LF. The repository contains a StyLua configuration for targeted formatting. Avoid reformatting untouched extracted source. New standalone logic should use Luau strict mode and run under the Luau analyzer where practical.
