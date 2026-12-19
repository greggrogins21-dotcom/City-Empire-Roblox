# Architecture

| Code | Roblox location | Role |
| --- | --- | --- |
| `src/server` | ServerScriptService | ServerMain orchestrates private services. RemoteService creates the client boundary. DataService owns the player profile. EconomyService and ProgressionService handle currency and progression. |
| `src/client` | StarterPlayer.StarterPlayerScripts | ClientMain starts controllers. Controllers build UI and presentation and request server actions. |
| `src/shared` | ReplicatedStorage.Shared | Existing module names are preserved for consumers of Config, Remotes, content data, model generators, Format and UIKit. |

ServerMain preserves the original service ordering at the baseline. Map, Landmark, Town, Country, Interior and Home services build world content. GameEvents connects activities to mission progression. The snapshot stores engine settings and serialized world objects outside of the source tree.

## Player persistence

Production retains the `PlayerData_v1` store and `Player_<UserId>` keys. Studio uses `PlayerData_Studio_v1`. A unique token fences each load and write. New leases last 600 seconds, and a legacy lock gets the same grace period from its last recorded renewal. The server stops exposing loaded profile data near expiry if renewal cannot be confirmed. Saves serialize per player and send a stable copy to UpdateAsync. Departure and shutdown retry final saves within the lease. Unknown outcomes remain unconfirmed until a later response.

Version 2 reconciles missing fields and retains gameplay fields owned by other services. Invalid known fields and unsupported envelopes stop the load. Existing gameplay uses the mutable profile API, so future code that yields must reacquire its profile reference before further mutation. Before any change to a live experience, drain legacy servers because the old loader ignores lease tokens.

The design follows Roblox's [player data and purchasing guidance](https://create.roblox.com/docs/cloud-services/data-stores/player-data-purchasing) and [DataStore best practices](https://create.roblox.com/docs/cloud-services/data-stores/best-practices).

See [the build and sync workflow](../../README.md) and [baseline inventory](../audit/BASELINE.md). Rojo project and sync flags follow its [project format](https://rojo.space/docs/v7/project-format/) and [sync rules](https://rojo.space/docs/v7/sync-details/).
