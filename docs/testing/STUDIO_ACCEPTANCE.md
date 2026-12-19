# Studio acceptance checklist

Use a separate local place copy and an isolated test experience where API access is necessary. Capture Studio Output, player counts, device details, and the branch commit for each session.

- [ ] Open a fresh snapshot copy, connect Rojo, review its proposed changes, save, and reopen. Confirm Workspace Terrain, spawn, lighting effects, avatar rules, and the three managed script roots.
- [ ] Start play and inspect server and client Output. Verify world construction, spawn, prompts, HUD, initial money, XP and missions.
- [ ] Watch `ReplicatedStorage.ServerReady` and the player's `ProfileLoaded` attributes on the server. Check client-first and profile-first joins, request resync, and confirm wallet, XP, mission and token state appears in each order. Simulate a critical startup failure in the test copy and verify dependent gameplay stays gated.
- [ ] Use Start Server with two clients. Verify each sees only its own account state. Check join, leave, respawn and a second join.
- [ ] In the isolated persistence environment, verify old-profile reconciliation, autosave, simultaneous ownership contention, and final save after closing Studio. Confirm an unavailable store blocks gameplay rather than opening an empty profile.
- [ ] Test ATM balance conservation, insufficient funds, exact caps, business purchases, repeated collection, vehicle purchase and spawn, property ownership and reconnect.
- [ ] Verify mission prerequisites, inventory-dependent objectives, abandon/reaccept, mission and side activity rewards, and cooldown survival after reconnect.
- [ ] Use a save with a prior Game Day completion. Confirm Skyline Power retains that prerequisite and Dome Day is separate. Open Journal and compare statuses. Verify existing purchases satisfy matching objectives and a full wallet defers a mission reward until enough cash is deposited.
- [ ] Verify vehicle, plot and home transitions on foot, seated, incapacitated, inside an interior, and during an active race. Check exit, respawn, and removal cleanup with two players.
- [ ] With two clients, verify a private home stays off the visitor list, opt-in allows entry, and closing access returns the guest. Confirm guests cannot change furniture, buy decor, or trigger the owner's bed. Respawn the owner while a guest is present and confirm both return outside.
- [ ] Complete a car race in an owned vehicle. Confirm the server rejects an unrelated seat and a Studio-only test drive, and ends the race on seat loss or respawn. Check ordinary checkpoints, laps, stored records, and behavior under network emulation.
- [ ] Apply for all six careers through the Careers board. Accept and complete each first shift. Confirm each marker and work prompt is reachable, and a task cannot finish before its earlier stop. Verify ranch and civic shifts count distinct eligible chores.
- [ ] Finish enough shifts to promote through both rank thresholds. Verify expanded tasks and higher pay. Rejoin to confirm the current job, rank, XP and cooldown persist. Resign and verify the unemployment benefit resumes.
- [ ] Open Map on mouse and touch. Select an owned property, business plot, mission destination and career task. Set and clear an arbitrary waypoint. Confirm city routes use the drawn grid and out-of-city destinations retain a direct indicator. Confirm the minimap follows the character during normal gameplay.
- [ ] Follow onboarding with a new profile. Skip midway, rejoin, and resume. Confirm older profiles with completed activities advance only through consecutive satisfied steps.
- [ ] Verify Store displays unconfigured products and passes safely. Run receipt failure/retry tests in the isolated automated harness before any separate paid-product acceptance.
- [ ] In Studio, run `/diagnostics` after a deposit, withdrawal and regular gameplay actions. Confirm the server Output shows corresponding deltas and only aggregate counters. Check that the latest build leaves every product and pass unconfigured.
- [ ] Capture the desktop, mobile, and multiplayer samples in [the performance workflow](PERFORMANCE.md). Record benchmark rows and compare their budgets.
