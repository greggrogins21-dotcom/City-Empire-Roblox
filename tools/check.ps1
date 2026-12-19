param([switch]$Baseline)
$ErrorActionPreference = 'Stop'

New-Item -ItemType Directory -Force build | Out-Null
$extractDir = Join-Path build ("snapshot-" + [Guid]::NewGuid().ToString("N"))
node tools/extract-snapshot.mjs CityEmpire-StudioSnapshot.rbxl $extractDir
if ($LASTEXITCODE) { exit $LASTEXITCODE }
if ((Get-FileHash "$extractDir/snapshot-hierarchy.json").Hash -ne (Get-FileHash docs/audit/snapshot-hierarchy.json).Hash) {
    throw 'Snapshot inventory differs from the committed baseline.'
}
& ./.local-tools/rojo/rojo.exe sourcemap default.project.json -o build/sourcemap.json
if ($LASTEXITCODE) { exit $LASTEXITCODE }
& ./.local-tools/rojo/rojo.exe build default.project.json -o build/scripts-only.rbxl
if ($LASTEXITCODE) { exit $LASTEXITCODE }
$flags = @()
if ($Baseline) { $flags += '--baseline' }
node tools/verify-project.mjs build/sourcemap.json @flags | Set-Content -Encoding utf8 build/dependencies.json
if ($LASTEXITCODE) { exit $LASTEXITCODE }
$sources = @(Get-ChildItem src -Recurse -Filter '*.luau' | ForEach-Object FullName)
& ./.local-tools/luau/luau-compile.exe --null @sources
if ($LASTEXITCODE) { exit $LASTEXITCODE }
Write-Output "Verified archived snapshot, Rojo build and placement, static references, and compilation of $($sources.Count) scripts."
