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

## Integration and acceptance findings

| ID | Priority | Finding and current status |
| --- | --- | --- |
| QA-01 | P0 | Hosted DataStore and cross-server lease behavior require a dedicated private staging universe and place. Environment allowlisting and store routing passed CLI tests. A redundant write after observed lease release was removed and covered by the mock regression. Cloud acceptance remains blocked. |
| QA-02 | P1 | One startup request group failed in the first two-client run despite GUI mounting. The test had no server acknowledgment of the client-ready handshake. Both clients passed after the rerun waited for acknowledgment and logged each endpoint result. Controlled resync and failure injection remain open. |
| QA-03 | P1 | Full world progression remains open, including career prompt reachability, wallet-cap feedback in remaining historical reward paths, mission events, active business income, banking, transport, property and onboarding completion. |
| QA-04 | P1 | Local player profile references and plot assignments were independent in a two-client test. Simultaneous purchases, guest permissions, race behavior, departure and reconnect still need integrated gameplay runs. |
| QA-05 | P1 | Top-bar buttons conflicted with CoreGui and desktop waypoints had a vertical offset. Launchers now use Roblox's top-bar safe area, and input uses the map surface's coordinate space. Desktop map placement, clear and Careers launch passed. The Roblox People list can cover the map action bar until dismissed. Touch and gamepad remain open. |
| QA-06 | P2 | Server and desktop client p95 missed provisional frame budgets. Solo and local two-client captures establish baseline evidence. Asset wrapping warnings were also present in Studio. Isolate script, mesh and network costs with comparable tests on actual devices. |

The regional Studio scripts now use the centralized contracts and limit context-sensitive actions to server-observed state and location. Motor Works purchases use the same vehicle purchase operation as Empire Motors. Hosted unknown environments fail closed, staging requires an exact allowlisted pair, and Development uses process-local profiles. [Reconciliation decisions](../integration/RECONCILIATION_REPORT.md)
