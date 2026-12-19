# Verified findings

| Priority | Finding | Initial evidence |
| --- | --- | --- |
| P0 | Timed-out joins took active profile locks and stale writers accepted missing locks. Fenced acquisition and save now cover both paths. | DataService and ProfileLease |
| P0 | Bank transfers previously lost the portion that exceeded the destination cap. Exact cash and bank operations now reject overflow, and property upgrades, commodity sales, and token payouts check the result before advancing state. Audit remaining reward call sites for wallet-cap feedback. | Money and EconomyService |
| P0 | Receipts previously acknowledged before saving and lost replay history after 100 entries. The current handler persists the reward and receipt together, preserves legacy receipt IDs, and checks the store response before acknowledging. One-time product disputes and ledger size monitoring still need a live-operations process. | StoreService, ReceiptGrant and ShopData |
| P1 | Startup continues after failed initialization, and the client ready event lacks a general resync protocol. | ServerMain, DataService, and ClientMain |
| P1 | GameDay appears twice in the mission order and twice as a table key. | MissionData |
| P1 | The plot and home teleport routes apply different eligibility checks. | PlotService and HomeService |
| P2 | Large procedural generators and client update loops need device and server measurements. | MapService, InteriorService, CountryService, TownService, TrafficController, PedestrianController, WeatherController |

Follow up with remote and world interaction authority, reward delivery, side quests, property and tycoon reconciliation, race persistence, and content reference validation.
