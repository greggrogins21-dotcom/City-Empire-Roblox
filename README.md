## Latest playable snapshot — Motor Works

Open `CityEmpire-MotorWorks.rbxl` in Studio and press Play. Use **Motor Works** for the business ledger and GPS. Start events at the showroom board. See [MOTORWORKS-TESTS.md](MOTORWORKS-TESTS.md) for setup, verified results and prioritized remaining work. The earlier snapshots remain available below.

# City Empire — DFW prototype

Open CityEmpire-DFW-Prototype.rbxl in Roblox Studio and press Play. The new Trinity Exchange district is generated at server startup. CityEmpire-StudioSnapshot.rbxl preserves the earlier place.

## Included

- A river crossing, arch bridge, observation landmark, shops, roads and logistics buildings in a new district north of Plano.
- Four timed regional circuits lasting 16–20 minutes, with five stops, waypoints, rewards and a cooldown. Start at a contract board near City Plaza or the exchange.
- A regional map with destination waypoints and a seated speed display.
- Revised save-lock handling and bank transfer limit checks.

## Source files

The place contains the complete project. The Lua files here cover this update. DataService and EconomyService belong under ServerScriptService/Services. Routes, TrinityDistrict and DFWContracts belong under ServerScriptService/DFWExpansion. DFWInterface belongs under StarterPlayer/StarterPlayerScripts.

## Review and testing

See [REVIEW.md](REVIEW.md) for priorities, reproduction steps and the verification record. Studio Play started twice, loaded a profile, displayed the map and waypoint, and showed the generated district in Explorer. A final save was logged in the first session. Full routes, driving, multiplayer, mobile, outage recovery and performance remain unverified. This is a first district prototype. The full metro rebuild and broader mechanics work remain outstanding.

Studio's Download a Copy operation also saved the Roblox place. Check its publishing state before release.
