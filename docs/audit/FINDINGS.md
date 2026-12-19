# Verified findings

| Priority | Finding | Initial evidence |
| --- | --- | --- |
| P0 | Timed-out joins took active profile locks and stale writers accepted missing locks. Fenced acquisition and save now cover both paths. | DataService and ProfileLease |
| P0 | Bank transfers previously lost the portion that exceeded the destination cap. Exact cash and bank operations now reject overflow, and property upgrades, commodity sales, and token payouts check the result before advancing state. Audit remaining reward call sites for wallet-cap feedback. | Money and EconomyService |
| P0 | Receipts previously acknowledged before saving and lost replay history after 100 entries. The current handler persists the reward and receipt together, preserves legacy receipt IDs, and checks the store response before acknowledging. One-time product disputes and ledger size monitoring still need a live-operations process. | StoreService, ReceiptGrant and ShopData |
| P1 | Startup now checks service prerequisites and gates incoming gameplay on server, client and profile readiness. A repeated client-ready signal resends wallet, progression, mission and collectible state. Studio startup and timing acceptance remains open. | ServerMain, RemoteService and ClientMain |
| P1 | The overwritten Dome mission now has its own ID. The previously playable GameDay and its prerequisite references retain their ID. Purchase and finite upgrade objectives accept already-owned assets. | MissionData and MissionOwnership |
| P1 | Plot, home and guest travel now share health, wanted, seating, interior, race and cooldown checks. Existing local/scripted teleports still need a wider review. | TravelService and TeleportPolicy |
| P1 | Home visits previously admitted any player while the owner was inside. Home privacy now defaults to closed and a player can opt in through HOME. Furniture and decor operations check the active owned interior and server-observed range. | HomeService and HomeController |
| P1 | Race entry used the seat name alone. The server now verifies the active registered vehicle, its occupant and ownership. Race movement thresholds require live tuning across network conditions. | RaceService and VehicleService |
| P2 | Large procedural generators and client update loops need device and server measurements. | MapService, InteriorService, CountryService, TownService, TrafficController, PedestrianController, WeatherController |

## Incoming requests

RemoteService applies a player-wide rate limit, per-contract limits, argument and action validation, and readiness gating. Service-specific permissions still apply.

| Entry points | Server authority |
| --- | --- |
| `ClientReady` | Accepts zero arguments, registers the individual client, and schedules that client's state synchronization. |
| `GoToPlot`, `HomeAction` | Plot ownership, home ownership and guest opt-in are server-side. Fast travel shares state eligibility. Furniture and decor require the active owned interior and proximity. |
| `CollectItem`, `CollectToken`, `MissionAction`, `SideQuestAction` | Definitions, target order, acceptance proximity, ownership checks and rewards live on the server. Studio verification is needed for producer coverage and marker reachability. |
| `BankTransaction`, `HustleAction`, `PropertyAction`, `TycoonAction` | Prices and balances are server-owned. The services check an ATM or teller, the trader, property signage, or the owner of the active plot. |
| `VehicleAction`, `RaceAction` | The server tracks owned vehicles, the actual driver seat and checkpoint order. Physics still use normal driver network ownership. |
| `WeaponAction`, `FireWeapon`, `ReloadWeapon` | Requests have bounded IDs and finite aim vectors. WeaponService uses owned/equipped state and handles fire, hit and reload on the server. Validate latency and weapon UI in Studio. |
| `CareerAction`, `OnboardingAction` | Work outcomes require the current server-owned shift and a valid site or chore. Tutorial map acknowledgement carries no currency or progression reward. |

Roblox prompts, touch signals, seats, and internal GameEvents can also initiate actions. The reviewed work includes teller endpoints, CountryService chores, home furniture and door interactions, collecting and racing. Remaining physical interactions and full multiplayer behavior require further review and Studio acceptance.
