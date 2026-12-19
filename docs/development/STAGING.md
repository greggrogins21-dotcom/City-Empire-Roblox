# Isolated Roblox staging

Create or select a private, separate **Dallas Empire Staging** experience. The existing City Empire experience uses universe `10789375633` and place `124963903572169`. The staging allowlist rejects using either of those identifiers for staging.

1. In Studio open a new Baseplate, then choose **File → Publish As → Create New Experience**. Name it **Dallas Empire Staging** and keep its audience Private in Creator Dashboard. Add only the intended collaborators or testers.
2. In Creator Dashboard open the staging experience and record its experience ID. Under **Configurations → Places** open its start place and record that place ID. Both identifiers are required.
3. In the staging place, open **File → Experience Settings → Security** and enable **Studio Access to API Services** when running Studio-backed persistence acceptance. Apply this setting only to the dedicated staging experience.
4. Fill in the staging universe and place IDs in `src/server/Infrastructure/EnvironmentConfig.luau` on the development branch. Run the environment tests and rebuild from the archived place with the normal source map.
5. In the integrated local copy choose **File → Publish As** and select the dedicated staging experience and verified start place. Check the target IDs together before confirming. Keep the audience private, and confirm the server log reports `environment=Staging store=PlayerData_Staging_v1`.
6. Use separate controlled test profiles for initial load, purchases, rejoin, contention and shutdown. Record the staged place version and commit per run.

The server selects its environment from Studio mode and Roblox-assigned universe and place IDs. All other Studio sessions use ephemeral in-memory profiles. Unrecognized hosted targets fail closed. Production remains disabled in EnvironmentConfig, and staging does not grant purchase receipts. [Roblox configuration guide](https://create.roblox.com/docs/projects/configure-games) · [Studio DataStore settings](https://create.roblox.com/docs/studio/mcp-open-cloud)
