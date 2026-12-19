# City Empire review

## P0 — release blockers

### Save recovery
The original session lock could be taken over after a short wait while its owner was active. The update checks lock age, requires the current server to own the lock before writing, and retains failed departure saves for a later retry. Outage recovery and cross-server races remain untested.

In a separate test experience, join server A, make a purchase, then try joining server B while A is active. Verify B cannot acquire the live lock. Simulate a failed final write, restore writes and check the latest balance and ownership. Test shutdown separately. Studio uses a shared fallback server ID when JobId is empty.

### Route completion
The four new circuits advance after a two-second dwell. Drive every route from its board, check each stop, reward, cooldown, cancellation and expiry, then rejoin mid-route. Inspect bridge grades, road seams and blocked stops. Full circuits have not been completed in testing.

## P1 — core experience

### Performance
Studio reported 33,133 city parts, 21,613 town parts and 28,157 country parts. These are generator counts and may overlap. Measure startup, memory and frame time on a low-end phone and with multiple clients. Reduce distant detail and reuse models after checking streaming compatibility.

### Regional layout
The existing world has a Reunion Tower-inspired landmark, four towns, a lake and rural areas. The update adds one district with a river crossing, observation room, shops and logistics buildings. The full metro still needs coordinated downtown, Deep Ellum, Fort Worth and airport art and road passes.

### Driving and traffic
The existing vehicle service updates steering and throttle on Heartbeat and varies speed and turn response. The update adds a speed display. Compare slow and fast cars on turns, reverse and braking, then repeat in rain and on touch. Check traffic at intersections and profile occupied vehicles.

### Business and multiplayer
Existing business code supports six businesses, staff, upgrades, franchises and capped offline earnings. Record time to each purchase and the effects of expenses and staffing. Test franchise resets and offline caps. With two clients, test simultaneous purchases, register collection, transfers at the balance limit, respawn and rejoin. Compare ownership and balances.

## P2 — polish

### Interface and navigation
The map opens and selecting a destination displays a direct waypoint. The map is schematic. Contract board labels overlap other plaza labels in the server view. Reduce their visibility distance or use a dedicated kiosk. Check chat overlap, small screens and controller focus. Add road-following navigation after mapping the road network.

### Mission variety and city activity
Studio reported 70 story missions, 16 side quests and seven races or activities. The four new circuits are regional tours. Add distinct delivery, appraisal and customer tasks after route testing. Measure pedestrian and traffic costs before adding schedules and neighborhood ambience.

## Verification
Studio Play started twice. The first session logged a successful final save. The second loaded the previous balance, opened the revised map and displayed the selected waypoint. Server Explorer showed the generated district and a building. Full mission runs, purchases, driving, multiplayer, mobile, outage recovery and performance measurements remain unverified. Studio's copy operation also saved the Roblox place; check its publishing state before release.
