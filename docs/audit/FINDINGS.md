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

Follow up with remote and world interaction authority, reward delivery, side quests, property and tycoon reconciliation, race persistence, and content reference validation.
