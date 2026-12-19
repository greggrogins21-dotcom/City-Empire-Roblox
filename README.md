# City Empire — DFW prototype

Open `CityEmpire-DFW-Prototype.rbxl` in Roblox Studio. The place retains the existing city and adds a procedurally generated Trinity Exchange district north of Plano. The district is created when the server starts, so use Play to see it. The DFW Map button opens a schematic map. Select a destination for a direct waypoint. Contract boards near City Plaza and at the exchange start four timed circuits.

## Changes

- Added a river crossing with an arch landmark, observation sphere, roads, storefronts, landscaping and logistics buildings in the new district.
- Added four 16–20 minute circuits with five stops each, a countdown, waypoint, cancellation, completion rewards and a ten-minute cooldown. Progress is stored with the player profile.
- Added a regional map, destination selection and a seated speed display.
- Changed session-lock handling to avoid early takeover of a recent lock and to reject saves after the lock is lost. Failed departure saves remain eligible for an autosave retry.
- Prevented bank transfers from silently exceeding the configured balance limit.

## Source files

The Studio place is the complete project. The accompanying source files cover this update.

| File | Studio location |
| --- | --- |
| DataService.lua | ServerScriptService / Services / DataService |
| EconomyService.lua | ServerScriptService / Services / EconomyService |
| DFWRoutes.lua | ServerScriptService / DFWExpansion / Routes |
| TrinityDistrict.server.lua | ServerScriptService / DFWExpansion / TrinityDistrict |
| DFWContracts.server.lua | ServerScriptService / DFWExpansion / DFWContracts |
| DFWInterface.client.lua | StarterPlayer / StarterPlayerScripts / DFWInterface |

## Review and priorities

### P0 — before release

1. Exercise save recovery in a separate test experience. Force a failed final write, rejoin during an active session, and verify that the newest balance survives. The revised lease logic has not been tested under simulated DataStore outages or server shutdown.
2. Validate the new district in a running client. Inspect the bridge approaches, road intersections, board placement and route stops for collisions or floating geometry. Drive each route and verify completion and rewards after rejoining.

### P1 — core experience

1. Measure and reduce the existing city generation cost. Studio output reported 33,133 city parts, 21,613 town parts and 28,157 country parts. Profile startup, memory and frame time on a low-end phone and with multiple clients. Use streaming, shared meshes and distance-based detail where appropriate.
2. Expand the first district into a geographically consistent regional plan. The existing city remains in place. Downtown, Deep Ellum, Fort Worth, the airport and the freeway network need a coordinated art and road pass.
3. Test purchases, transfers, property ownership, income collection, respawn and mission completion with two clients. Check balance at the configured money limits and verify ownership after rejoining.
4. Make the new circuits more varied. They currently advance by proximity and a short dwell. Add distinct delivery, inspection and customer tasks after verifying route access and timing.

### P2 — polish

1. Tune driving, wet-road behavior, traffic lane following and camera feel with keyboard, controller and touch. Existing vehicle behavior was retained.
2. Refine map art and add road-following navigation. The current map is schematic and the waypoint points directly at the selected destination.
3. Review interface overlap on phone sizes and with chat open. Add controller focus checks, readable scaling and accessibility settings.
4. Build a progression balance sheet for expenses, staffing, rental income and offline earnings. Existing tycoon systems were retained and were not comprehensively rebalanced.

## Verification

Studio Play started the existing server and client, loaded a player profile, opened the regional map and logged a successful final save on stopping. The final lock-ownership guard and revised map selection were added after that play session. They require another playtest. Full mission runs, multiplayer, mobile, vehicle handling, district traversal and failure recovery remain unverified. No frame-rate or memory measurements were collected.

The Studio Download a Copy operation also saved the place to Roblox. Review the experience's current version and publishing state in Creator Dashboard before release.
