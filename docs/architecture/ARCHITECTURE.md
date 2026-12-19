# Architecture

| Code | Roblox location | Role |
| --- | --- | --- |
| `src/server` | ServerScriptService | ServerMain orchestrates private services. RemoteService creates the client boundary. DataService owns the player profile. EconomyService and ProgressionService handle currency and progression. |
| `src/client` | StarterPlayer.StarterPlayerScripts | ClientMain starts controllers. Controllers build UI and presentation and request server actions. |
| `src/shared` | ReplicatedStorage.Shared | Existing module names are preserved for consumers of Config, Remotes, content data, model generators, Format and UIKit. |

ServerMain preserves the original service ordering at the baseline. Map, Landmark, Town, Country, Interior and Home services build world content. GameEvents connects activities to mission progression. The snapshot stores engine settings and serialized world objects outside of the source tree.

## Player persistence

The server allowlist binds staging and production to separate universe and place IDs. Production retains `PlayerData_v1` and `Player_<UserId>` keys when authorized. Staging uses `PlayerData_Staging_v1`. Other Studio sessions use a process-local store, and unknown hosted places fail closed. A unique token fences each load and write. New leases last 600 seconds, and a legacy lock gets the same grace period from its last recorded renewal. The server stops exposing loaded profile data near expiry if renewal cannot be confirmed. Saves serialize per player and send a stable copy to UpdateAsync. Departure and shutdown retry final saves within the lease. Unknown outcomes remain unconfirmed until a later response.

Version 2 reconciles missing fields and retains gameplay fields owned by other services. Invalid known fields and unsupported envelopes stop the load. Existing gameplay uses the mutable profile API, so future code that yields must reacquire its profile reference before further mutation. Before any change to a live experience, drain legacy servers because the old loader ignores lease tokens.

The design follows Roblox's [player data and purchasing guidance](https://create.roblox.com/docs/cloud-services/data-stores/player-data-purchasing) and [DataStore best practices](https://create.roblox.com/docs/cloud-services/data-stores/best-practices).

## Economy and purchase receipts

The economy applies exact whole amounts and reports rejected transfers before either balance changes. A property upgrade checks the cost and accrued income in one balance operation. Balance notifications run after the synchronous mutation. The server records user ID, category, reason and both deltas.

The receipt handler stages the entitlement, currency, and receipt marker in one profile operation. It acknowledges a receipt only after a fenced save confirms the profile snapshot. Receipts that are already recorded still require a confirmed save because the marker may have been staged by another callback before a successful write. Existing receipt IDs remain recognized, and new receipt IDs are retained without eviction. Monitor the per-profile DataStore payload budget before any live enablement. Distinct repeat receipts for a one-time product stay pending for operator resolution. Product and pass IDs remain zero and client purchase prompts are disabled.

Receipt behavior follows Roblox's [MarketplaceService documentation](https://create.roblox.com/docs/reference/engine/classes/MarketplaceService).

## Careers

CareerData defines the six jobs, qualifications, sites, shift tasks and promotion thresholds. CareerService owns shift progress and payout, and stores employment and career XP in the existing player profile. The unemployment benefit still uses `Job`. Fixed-route jobs require a player to be near the current task on foot. Ranch and civic shifts accept distinct validated CountryService chore prompts. Completing a shift grants career and player XP and advances the First Shift story objective. Employment, promotions and cooldowns survive reconnect. Active shifts are scoped to the current server session.

## Navigation and onboarding

The map projects CityLayout and TownData, receives mission and shift targets from their existing state events, and fetches property signs from the server when opened. City waypoints follow the shared road grid. Outlying targets display straight-line distance. Map selection is client-side. Its server acknowledgement advances only the last onboarding step.

Tutorial progress is monotonic and persisted with the player's skipped state. Contact interactions, mission acceptance, a successful deposit, and observed plot distance feed the tutorial alongside existing ownership, career and shift records.

## Local operations

`Diagnostics` stores per-server counters and monetary deltas for incoming request rejections, handler errors, profile loads and errors, economy transactions, and receipt confirmation. In the Development environment, `/diagnostics` prints the aggregated counters to Output. Counters are process-local and reset when the server stops. ShopData's purchase flag remains disabled.

See [the build and sync workflow](../../README.md) and [baseline inventory](../audit/BASELINE.md). Rojo project and sync flags follow its [project format](https://rojo.space/docs/v7/project-format/) and [sync rules](https://rojo.space/docs/v7/sync-details/).
