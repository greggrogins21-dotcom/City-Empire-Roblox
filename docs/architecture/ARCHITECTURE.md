# Architecture

| Code | Roblox location | Role |
| --- | --- | --- |
| `src/server` | ServerScriptService | ServerMain orchestrates private services. RemoteService creates the client boundary. DataService owns the player profile. EconomyService and ProgressionService handle currency and progression. |
| `src/client` | StarterPlayer.StarterPlayerScripts | ClientMain starts controllers. Controllers build UI and presentation and request server actions. |
| `src/shared` | ReplicatedStorage.Shared | Existing module names are preserved for consumers of Config, Remotes, content data, model generators, Format and UIKit. |

ServerMain preserves the original service ordering at the baseline. Map, Landmark, Town, Country, Interior and Home services build world content. GameEvents connects activities to mission progression. The snapshot stores engine settings and serialized world objects outside of the source tree.

See [the build and sync workflow](../../README.md) and [baseline inventory](../audit/BASELINE.md). Rojo project and sync flags follow its [project format](https://rojo.space/docs/v7/project-format/) and [sync rules](https://rojo.space/docs/v7/sync-details/).
