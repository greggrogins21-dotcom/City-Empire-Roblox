# Verified findings

| Priority | Finding | Initial evidence |
| --- | --- | --- |
| P0 | Timed-out joins took active profile locks and stale writers accepted missing locks. Fenced acquisition and save now cover both paths. | DataService and ProfileLease |
| P0 | Bank transfers can debit the full amount while capping the destination. Cash credits log nominal values above the cap. | EconomyService Deposit, Withdraw and AddCash |
| P0 | Receipts are acknowledged before a durable save and the receipt list truncates after 100 entries. Product and pass IDs are all zero. | StoreService processReceipt and ShopData |
| P1 | Startup continues after failed initialization, and the client ready event lacks a general resync protocol. | ServerMain, DataService, and ClientMain |
| P1 | GameDay appears twice in the mission order and twice as a table key. | MissionData |
| P1 | The plot and home teleport routes apply different eligibility checks. | PlotService and HomeService |
| P2 | Large procedural generators and client update loops need device and server measurements. | MapService, InteriorService, CountryService, TownService, TrafficController, PedestrianController, WeatherController |

Follow up with remote and world interaction authority, reward delivery, side quests, property and tycoon reconciliation, race persistence, and content reference validation.
