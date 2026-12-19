param(
    [switch]$Baseline,
    [ValidateSet('All', 'Static', 'Unit', 'Mock')]
    [string]$Suite = 'All'
)
$ErrorActionPreference = 'Stop'

New-Item -ItemType Directory -Force build | Out-Null

function Invoke-LuauMock {
    param([string]$Name, [System.Collections.IDictionary]$Sources, [string]$Harness)

    $lines = foreach ($entry in $Sources.GetEnumerator()) {
        "local function $($entry.Key)()"
        [IO.File]::ReadAllText((Join-Path (Get-Location) $entry.Value))
        'end'
    }
    $lines += [IO.File]::ReadAllText((Join-Path (Get-Location) $Harness))
    $bundle = Join-Path (Get-Location) "build/$Name.mock.luau"
    [IO.File]::WriteAllText($bundle, ($lines -join "`n"))
    & ./.local-tools/luau/luau.exe $bundle
    if ($LASTEXITCODE) { exit $LASTEXITCODE }
}

if ($Suite -in @('All', 'Static')) {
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
    node tools/verify-missions.mjs
    if ($LASTEXITCODE) { exit $LASTEXITCODE }
    $sources = @(Get-ChildItem src -Recurse -Filter '*.luau' | ForEach-Object FullName)
    $studioProbeSources = @(Get-ChildItem tests/studio -Filter '*.luau' | ForEach-Object FullName)
    & ./.local-tools/luau/luau-compile.exe --null @sources @studioProbeSources tools/studio-benchmark.luau
    if ($LASTEXITCODE) { exit $LASTEXITCODE }
    $strict = @(Get-ChildItem src -Recurse -Filter '*.luau' |
        Where-Object { (Get-Content $_.FullName -TotalCount 1) -eq '--!strict' } | ForEach-Object FullName)
    & ./.local-tools/luau/luau-analyze.exe @strict
    if ($LASTEXITCODE) { exit $LASTEXITCODE }
    Write-Output "Verified archived snapshot and placement. Compiled $($sources.Count) game scripts."
}
if ($Suite -in @('All', 'Unit')) {
    foreach ($test in (Get-ChildItem tests -Filter '*.test.luau')) {
        & ./.local-tools/luau/luau.exe $test.FullName
        if ($LASTEXITCODE) { exit $LASTEXITCODE }
    }
    node tools/build-economy-simulation.mjs
    if ($LASTEXITCODE) { exit $LASTEXITCODE }
    & ./.local-tools/luau/luau.exe build/economy-simulation.luau | Set-Content -Encoding utf8 build/economy-simulation.csv
    if ($LASTEXITCODE) { exit $LASTEXITCODE }
}
if ($Suite -in @('All', 'Mock')) {
    Invoke-LuauMock 'data-service' ([ordered]@{
        loadDataService = 'src/server/Services/DataService.luau'
        loadStoreService = 'src/server/Services/StoreService.luau'
    }) 'tests/DataService.mock.luau'
    Invoke-LuauMock 'server-main' ([ordered]@{
        loadServerMain = 'src/server/ServerMain.server.luau'
    }) 'tests/ServerMain.mock.luau'
    Invoke-LuauMock 'careers' ([ordered]@{
        loadCareerData = 'src/shared/CareerData.luau'
        loadCareerService = 'src/server/Services/CareerService.luau'
    }) 'tests/CareerService.mock.luau'
}
