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
node tools/verify-missions.mjs
if ($LASTEXITCODE) { exit $LASTEXITCODE }
$sources = @(Get-ChildItem src -Recurse -Filter '*.luau' | ForEach-Object FullName)
& ./.local-tools/luau/luau-compile.exe --null @sources
if ($LASTEXITCODE) { exit $LASTEXITCODE }
$tests = @(Get-ChildItem tests -Filter '*.test.luau' | ForEach-Object FullName)
foreach ($testFile in $tests) {
    & ./.local-tools/luau/luau.exe $testFile
    if ($LASTEXITCODE) { exit $LASTEXITCODE }
}
$serviceBody = Get-Content src/server/Services/DataService.luau -Raw
$storeBody = Get-Content src/server/Services/StoreService.luau -Raw
$harnessBody = Get-Content tests/DataService.mock.luau -Raw
$bundle = @"
local function loadDataService()
$serviceBody
end
local function loadStoreService()
$storeBody
end
$harnessBody
"@
[IO.File]::WriteAllText((Join-Path (Get-Location) 'build/data-service.mock.luau'), $bundle)
& ./.local-tools/luau/luau.exe build/data-service.mock.luau
if ($LASTEXITCODE) { exit $LASTEXITCODE }
$serverBody = Get-Content src/server/ServerMain.server.luau -Raw
$startupHarness = Get-Content tests/ServerMain.mock.luau -Raw
$startup = @"
local function loadServerMain()
$serverBody
end
$startupHarness
"@
[IO.File]::WriteAllText((Join-Path (Get-Location) 'build/server-main.mock.luau'), $startup)
& ./.local-tools/luau/luau.exe build/server-main.mock.luau
if ($LASTEXITCODE) { exit $LASTEXITCODE }
$careerData = Get-Content src/shared/CareerData.luau -Raw
$careerService = Get-Content src/server/Services/CareerService.luau -Raw
$careerHarness = Get-Content tests/CareerService.mock.luau -Raw
$careers = @"
local function loadCareerData()
$careerData
end
local function loadCareerService()
$careerService
end
$careerHarness
"@
[IO.File]::WriteAllText((Join-Path (Get-Location) 'build/careers.mock.luau'), $careers)
& ./.local-tools/luau/luau.exe build/careers.mock.luau
if ($LASTEXITCODE) { exit $LASTEXITCODE }
node tools/build-economy-simulation.mjs
if ($LASTEXITCODE) { exit $LASTEXITCODE }
& ./.local-tools/luau/luau.exe build/economy-simulation.luau | Set-Content -Encoding utf8 build/economy-simulation.csv
if ($LASTEXITCODE) { exit $LASTEXITCODE }
& ./.local-tools/luau/luau-compile.exe --null tools/studio-benchmark.luau
if ($LASTEXITCODE) { exit $LASTEXITCODE }
$strictModules = @(Get-ChildItem src -Recurse -Filter '*.luau' |
    Where-Object { (Get-Content $_.FullName -TotalCount 1) -eq '--!strict' } | ForEach-Object FullName)
if ($strictModules) {
    & ./.local-tools/luau/luau-analyze.exe @strictModules
    if ($LASTEXITCODE) { exit $LASTEXITCODE }
}
Write-Output "Verified archived snapshot, Rojo build and placement, static references, and compilation of $($sources.Count) scripts."
