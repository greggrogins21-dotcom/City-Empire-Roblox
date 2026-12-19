# Studio acceptance checklist

Use a separate local place copy and an isolated test experience where API access is necessary. Capture Studio Output, player counts, device details, and the branch commit for each session.

- [ ] Open a fresh snapshot copy, connect Rojo, review its proposed changes, save, and reopen. Confirm Workspace Terrain, spawn, lighting effects, avatar rules, and the three managed script roots.
- [ ] Start play and inspect server and client Output. Verify world construction, spawn, prompts, HUD, initial money, XP and missions.
- [ ] Use Start Server with two clients. Verify each sees only its own account state. Check join, leave, respawn and a second join.
- [ ] In the isolated persistence environment, verify old-profile reconciliation, autosave, simultaneous ownership contention, and final save after closing Studio. Confirm an unavailable store blocks gameplay rather than opening an empty profile.
- [ ] Test ATM balance conservation, insufficient funds, exact caps, business purchases, repeated collection, vehicle purchase and spawn, property ownership and reconnect.
- [ ] Verify mission prerequisites, inventory-dependent objectives, abandon/reaccept, mission and side activity rewards, and cooldown survival after reconnect.
- [ ] Verify vehicle, plot and home transitions on foot, seated, incapacitated, inside an interior, and during an active race. Check exit, respawn, and removal cleanup with two players.
- [ ] Verify Store displays unconfigured products and passes safely. Run receipt failure/retry tests in the isolated automated harness before any separate paid-product acceptance.
- [ ] Record generation time, server instance count, client memory and frame timing after spawn and after driving between districts on desktop and mobile emulation.
