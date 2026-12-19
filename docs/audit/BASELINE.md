# Baseline

GitHub reported `main` as the default branch. A live `git ls-remote --symref origin HEAD` confirmed `51e0fe848d5cdb0036abed59b2c7688f6847bc74`. The existing local clone matched it and contained one tracked file. Local IntelliJ metadata was untracked. Work proceeds on `development/comprehensive-overhaul`.

The original `CityEmpire-StudioSnapshot.rbxl` is 390,761 bytes. Its SHA-256 is `a45c331669b6dc6e055b095f4ff65b237aa0869b5849f790a279c65da0e86ae9` and its Git blob is `d3f19e82f34ecce12bd1c926315c6ceb14edc9d1`.

The read-only extractor decoded all 1,687 binary chunks and reconstructed 167 instance references across 88 classes. The [hierarchy manifest](snapshot-hierarchy.json) records the complete instance tree, the serialized property names by class, and hashes for all 80 extracted Luau sources. The baseline placement and byte-for-byte source comparison passed. The original snapshot retains serialized values, references, and shared strings. This inspection decoded names, hierarchy, source and execution flags. Other serialized property values remain in the binary.

- ServerScriptService has one enabled legacy Script and 33 modules, including world generators, infrastructure, gameplay services and server helpers.
- StarterPlayerScripts has one enabled LocalScript and 20 controllers.
- ReplicatedStorage.Shared has 25 ModuleScripts, including shared configuration, content, model generators and UI helpers.
- Workspace contains Terrain, Baseplate, Camera, and SpawnLocation. Lighting contains sky and effects. Most streets, buildings, interiors and gameplay interactables are constructed at runtime.
- RemoteService creates 23 events and 10 functions from Shared.Remotes. No serialized remote instances were found.
- DataService owns the version-1 `PlayerData_v1` envelope under `Player_<UserId>`. Individual gameplay modules extend its data tables.
- The project verifier generates a literal require graph in `build/dependencies.json`. Dynamic entry point loads are in ServerMain and ClientMain. Additional deferred lookup occurs in world services. The literal checks cover the recognized lookup forms.

Historical claims were checked against the sources where findings are recorded. The request mentioned a supplied audit. A separate audit file was absent from the verified baseline.
