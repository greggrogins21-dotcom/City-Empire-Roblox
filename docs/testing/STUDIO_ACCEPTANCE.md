# Studio acceptance

Run these groups in order using an unpublished local probe for startup and account isolation, then the approved integrated build in [private staging](../development/STAGING.md). For each new execution record source SHA, place version, Studio and device versions, test user aliases, and log or screenshot evidence. Controlled profiles are required for all persistence fixtures.

**Evidence keys** — S1 is Studio 0.751.0.7511598 on Windows, unpublished solo Play, in-memory profiles. Its Output entries appear in `0.751.0.7511598_20261219T212403Z_Studio_35DC1_last.log`, December 19 around 21:25 UTC. `DallasAcceptance` log IDs identify probe assertions. S2 is the December 19 two-client rerun on the same Studio version, using the unpublished probe SHA-256 `5623aa94f5a41fab675e3c6e82e95f196c191a1f4f62c2b0c9cf56cc1ba0f01e`. Tagged evidence is in `0.751.0.7511598_20261219T214532Z_Studio_58525_last.log` (server), `0.751.0.7511598_20261219T214552Z_Studio_8E381_last.log` and `0.751.0.7511598_20261219T214551Z_Studio_504AE_last.log` (clients). Open coverage is tracked in [findings](../audit/FINDINGS.md).

## A. Startup

| ID | Procedure and expected result | Actual result | Environment | Status | Evidence / defect |
| --- | --- | --- | --- | --- | --- |
| A01 | Play a built copy. Mandatory services reach Ready using Development storage. | 33 services started and server reached Ready. | S1 | Pass | A01 |
| A02 | Check City, Towns, plots, DFW, Motor Works and Downtown roots. | All six world groups present. | S1 | Pass | A02 |
| A03 | Compare runtime remotes with configured names and classes. | Every declared remote had its expected class. | S1 | Pass | A03 |
| A04 | Wait for client and profile readiness, then inspect leaderstats and HUD. | Profile and leaderstats synchronized. Initial HUD showed Level 1, $500 wallet and $0 bank. | S1 | Pass | A04 |
| A05 | Check current and regional interface mounts and client startup. | All seven checked GUI trees mounted. | S1 | Pass | A05 |
| A06 | Request careers, mission journal and property destinations. | Solo reads succeeded. Both rerun clients returned 6 careers, 71 missions and 28 property locations. One client failed the first two-client probe before it waited for acknowledgment. | S1, S2 | Pass | A06 |
| A08 | Wait for the server to acknowledge client readiness before requesting menu state. | Both clients observed the acknowledgment. | S2 | Pass | A08 |
| A07 | Rejoin with one side deliberately delayed and request a fresh state sync. Compare wallet, XP, missions and tokens. | Both startup orders and resync sequence await a controlled run. | Local Studio | Not run | QA-02 |

## B. New player and progression

| ID | Procedure and expected result | Actual result | Environment | Status | Evidence / defect |
| --- | --- | --- | --- | --- | --- |
| B01 | Pause and resume onboarding at the initial step. | Server kept the same step and toggled pause state. | S1 | Pass | B01 |
| B02 | With a fresh profile complete each tutorial step, including banking, plot, matching business, transportation and map. Rejoin mid-run. | Full sequence and persistence await testing. | Private staging | Blocked | QA-01, QA-03 |
| B03 | Apply for all six jobs and finish one shift each. Verify ordered stops, distinct ranch/civic chores, pay, promotion, cooldown, resignation and benefits. | The desktop player was hired, started logistics and was asked to move to the first marker when attempting work at spawn. Full routes and compensation await runtime validation. | S2 and staging | Partial | QA-03 |
| B04 | Accept and complete a story mission and timed activity. Check prerequisites, abandon/reaccept, wallet cap and replay. Check an older GameDay profile and pre-owned objectives. | Content and ownership rules passed automated checks. Runtime sequence awaits testing. | Studio or staging | Not run | QA-03 |
| B05 | Deposit and withdraw at a teller. Buy a business, collect income twice, purchase and spawn transport and buy a property. Balances and ownership must reconcile. | Full gameplay chain awaits testing. | Studio or staging | Not run | QA-03 |
| B06 | Open Map and select a mission, shift, plot and property. Set and clear a waypoint and verify road routing and minimap while moving. | Desktop click placed a custom pin at the pointer and displayed a route on both maps. Clear removed it. The four named route and movement cases remain open. | S2 | Partial | QA-05 |

## C. Multiplayer

| ID | Procedure and expected result | Actual result | Environment | Status | Evidence / defect |
| --- | --- | --- | --- | --- | --- |
| C01 | Start a server with two clients. Both must reach profile ready with distinct player profiles and plot IDs. | Two loaded profiles and distinct plots observed. Balances under simultaneous transactions are covered in C02. | S2 | Pass | C01 |
| C02 | Buy or collect simultaneously and compare each player's balances, property and active vehicle. Leave and rejoin. | Transaction isolation and cleanup sequence await testing. | Local Studio and staging | Not run | QA-04 |
| C03 | Visit a private home, enable guests, enter, close access and respawn the owner. Check exit, guest cleanup, unauthorized furniture and bed interaction. | End-to-end two-player permissions await testing. | Local Studio and staging | Not run | QA-04 |
| C04 | Start a race from the registered owned vehicle. Check unrelated seat rejection, ordered checkpoints, lap completion and cleanup on death or seat loss. | Full multiplayer race awaits testing. | Local Studio and staging | Not run | QA-04 |

## D. DataStore persistence

| ID | Procedure and expected result | Actual result | Environment | Status | Evidence / defect |
| --- | --- | --- | --- | --- | --- |
| D01 | Verify the server reports staging IDs and `PlayerData_Staging_v1`. Create a profile, buy assets, gain career and mission progress, rejoin and compare saved state. | Server-selection and store-name tests passed in CLI. An isolated hosted target is unavailable. | Private staging | Blocked | QA-01 |
| D02 | Seed representative legacy profiles. Load, save and reopen each. Exercise competing servers, interrupted saves and shutdown. Old and renewed session holders must follow the lease. | Mocked lease and retry tests passed. Roblox backend behavior remains unverified. | Private staging | Blocked | QA-01 |
| D03 | Open the store view. Product/pass IDs stay unconfigured. Run duplicate and interrupted receipt cases through the isolated harness. | Durable retry and replay passed against the mock. Live receipt acceptance remains outside the disabled-monetization run. | Mock and private staging | Blocked | QA-01 |

## E. Failure and recovery

| ID | Procedure and expected result | Actual result | Environment | Status | Evidence / defect |
| --- | --- | --- | --- | --- | --- |
| E01 | Send a text amount to the banking remote from a ready client. | Server returned `invalid_arguments` in solo and on both rerun clients. | S1, S2 | Pass | E01 |
| E02 | Induce required service failure or a persistence error in a disposable test. Pending gameplay stays gated. Compare retry and error output. | Lifecycle and persistence fixtures passed. Engine failure sequence awaits a controlled run. | Studio and staging | Not run | QA-01, QA-02 |
| E03 | Repeat a transaction, disconnect during progress and die inside activities. Check balances, prompt cleanup, travel eligibility and return state. | Full recovery scenarios await testing. | Studio and staging | Not run | QA-03, QA-04 |

## F. Devices

| ID | Procedure and expected result | Actual result | Environment | Status | Evidence / defect |
| --- | --- | --- | --- | --- | --- |
| F01 | Open Map and Careers using the desktop top bar and inspect HUD text. | Both launchers opened and menus responded. The built-in People list covered some map controls until dismissed. | S2 | Pass | QA-05 |
| F02 | Check HUD, dialogs, map, driving and prompt inputs on touch and controller. Repeat touch checks on a real phone. | Device controls and UI await hands-on testing. | Device emulator, real phone, gamepad | Not run | QA-05 |
| F03 | Capture spawn, travel, interiors, businesses and multiplayer performance. Check the provisional budgets. | Solo and two-client startup passed the budget. Desktop client and server interval p95 missed theirs in both runs. | S1, S2 | Fail | [Performance report](PERFORMANCE_REPORT.md), QA-06 |
