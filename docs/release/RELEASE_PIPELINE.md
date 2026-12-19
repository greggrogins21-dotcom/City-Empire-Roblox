# Development and release pipeline

1. Fetch main and the integration branch. Start fixes and features on `fix/*` or `feature/*` from `development/comprehensive-overhaul`.
2. Commit reviewed source changes with linked audit, test, and migration decisions. Run the static, unit, and mocked integration CI suites.
3. Assemble or sync an isolated Studio copy against the pinned place archive. Verify script mappings and preserved Studio content. Run affected Studio test groups and record evidence.
4. Publish the verified non-probe build only to the allowlisted private staging start place. Complete hosted persistence, representative multiplayer, and target-device tests.
5. Open or update a draft PR with the source SHA, staged place version, test results, and blockers. Resolve beta gates with another reviewer. Use a `release/*` branch to pin the approved candidate if needed.
6. A repository administrator should configure main to require PR review, passing checks and restricted pushes. Production publication, merge and production rollback need explicit approval.

Retain the published version, source commit, environment configuration, feature flags and compatible schema for every approved release.
