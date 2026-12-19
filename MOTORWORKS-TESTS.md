GitHub file locations: source scripts and .rbxmx imports are at the repository root. The local delivery organizes them into source/ and packages/.

# Motor Works release notes and test record

## Open and play

Open CityEmpire-MotorWorks.rbxl in Roblox Studio and press Play. The city, exchange and showroom are generated at server startup. Use Motor Works to open the ledger and GPS. At the showroom, use the event board, choose an event, then choose a package at the planning desk. Follow the objective and interact with the indicated displays and client desks before returning to operations. The license terminal sells the business and collects profit. The staff and marketing desks offer upgrades.

The place is the complete snapshot. The source folder contains changed files and selected existing services, and is not a complete source export. DFWQuality.rbxmx imports as a folder under ServerScriptService. MotorInterface.rbxmx imports under StarterPlayer/StarterPlayerScripts. Do not import these into the supplied place again. DFWExpansion and DFWInterface from the earlier prototype remain in the place. The original backup and earlier prototype are retained separately.

## What changed

- Added a generated Trinity Motor Works showroom, display lot, exterior trim on existing car models, and regional client desks.
- Added a $4,500 personal business license, staff and marketing upgrades, a gross/cost/net ledger and profit collection. Accrual is capped at two hours per calculation and $50,000 uncollected.
- Added Showroom Launch (18 minutes), Fleet Supply Order (22 minutes) and Trinity Car Meet (25 minutes). They include a package choice, display inspections, regional confirmations and a return to operations. Standard costs $150 and premium costs $500 for a 25% reward bonus. Completed events have a ten-minute cooldown.
- Added a ledger, event and package menus, objective and direct GPS. The events share several interaction types and still rely heavily on travel.

## Studio results

One local Studio client and server were used. The test helper was enabled with /motorcheck instant, which sets prompt holds to zero for that Studio session. Its navigation commands teleported the test player. These results do not establish normal travel times, prompt hold behavior or driving quality.

1. Started Play and opened Motor Works. The showroom generated 721 descendants in 0.01 seconds in the observed log.
2. Started Showroom Launch, chose Standard, and observed a $150 deduction. Interacted with the sedan, pickup, coupe, Plano desk and operations desk in sequence. Studio showed a $3,900 payout and a level increase.
3. Purchased the $4,500 license. Studio logged the deduction and 100 XP. Stopped Play and observed the final save message.
4. Started Play again. The saved cash and level loaded and the ledger showed License active. The preceding event payout was reflected in the saved cash.
5. Two observed server memory readings were 3,191.4 MB and 3,325.7 MB about 15 seconds after the helper started. These are total Studio server readings, not the showroom's incremental cost. Hardware, frame time and a comparable baseline were not recorded.

Testing changed the Studio-connected player's cash, XP and license. No attempt was made to revert those persisted changes. Studio's Download a Copy operation also logged a save to Roblox. Check the experience version in Creator Dashboard before publishing.

## Remaining verification, in priority order

### P0 — progress and reliability

1. In a separate test experience, test failed writes, reconnects, server shutdown and simultaneous sessions. Verify cash, ownership, mission completion and upgrades after rejoining. Record before/after balances and logs. The normal save/rejoin path passed once; failure recovery remains untested.
2. Run all three events without /motorcheck navigation or instant prompts. Verify deadlines, cancellation, cooldown, premium cost and reward, and respawn midway. Check that each stop is accessible by road and on foot. Only Showroom Launch was completed in the test above.
3. Test two clients purchasing and upgrading simultaneously. Verify ownership stays personal and balances match the ledger. Test collection after an actual offline interval and at the balance cap.

### P1 — performance and city quality

1. Record a clean baseline and compare startup, client frame time, memory, instance count and script time using Studio MicroProfiler and a physical low-end phone. Proposed target is 30 FPS with frame times under 33.3 ms for most frames. Establish a memory budget from device measurements.
2. Drive every route with keyboard, controller and touch. Inspect road joins, intersections, slopes, collisions and showroom access. Add road-following navigation after route geometry is verified.
3. Plan a connected regional layout in QGIS using TxDOT roads, USGS elevation and appropriately licensed footprints. The current district is schematic and was not built from GIS data. Review each dataset's terms before use.
4. Create original vehicle and building meshes in Blender, with LODs, collision proxies and materials. Current cars use the existing part-based models with added trim. QGIS and Blender were unavailable during this work.

### P2 — depth and presentation

1. Extend the downtown demonstration into distinct Deep Ellum, Uptown, Fort Worth, airport and suburban districts. Add activities and fictional neighborhood business groups with local cultural feedback.
2. Balance business strategies, rentals, staffing and offline earnings across the whole economy. The new license is one additional loop.
3. Add more varied mission objectives, polish storefront interiors and UI, and run controller and phone layout checks. Obtain independent player feedback and record reference comparisons before claiming the visual targets are met.

## Planning references

- TxDOT roadway inventory: https://www.txdot.gov/data-maps/roadway-inventory.html
- USGS 3D Elevation Program: https://www.usgs.gov/3d-elevation-program

These were planning references only. No street photography, GIS layers or third-party vehicle meshes were imported in this stage. Rights for existing project assets were not independently verified.
