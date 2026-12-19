# Local setup

1. Clone the repository and switch to `development/comprehensive-overhaul`. Use a separate `feature/*` or `fix/*` branch for subsequent changes.
2. Install Node.js 24 and Roblox Studio. Download Windows Luau 0.748 and Rojo 7.7.1 into `.local-tools/luau` and `.local-tools/rojo` as shown in [repository checks](../../.github/workflows/checks.yml). Use the matching Rojo Studio plugin for interactive sync. [Luau release](https://github.com/luau-lang/luau/releases/tag/0.748) · [Rojo release](https://github.com/rojo-rbx/rojo/releases/tag/v7.7.1)
3. Run `./tools/check.ps1` in PowerShell. The `Static`, `Unit`, and `Mock` suites can also be run individually with `-Suite`. Use the checked-in StyLua Luau configuration for focused formatting of edited files.
4. Retrieve the approved version 76 archive. Verify its digest and build a local Studio copy with [the Rojo workflow](ROJO_WORKFLOW.md). Choose **File → Open from File** in Studio and test the new copy.

The CI build contains scripts. The integrated Studio build combines them with the archived place. Local Studio tests use in-memory profiles. See the isolated [staging setup](STAGING.md) for Roblox DataStore tests.
