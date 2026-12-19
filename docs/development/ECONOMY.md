# Economy baseline

Run `./tools/check.ps1` to regenerate `build/economy-simulation.csv`. The simulation loads the Luau configuration and income formulas used by the game. It checks duplicate and invalid catalog prices, staff and franchise eligibility, and offline caps.

| Scenario | Job wages per hour | Base-model passive income per hour | Cash from 8 hours offline, empty register | Next business or franchise |
| --- | ---: | ---: | ---: | --- |
| Early, level 2 with Lemonade | $2,700 | $3,600 | $3,600 | Hot Dog Cart in 0.60 hours |
| Mid, level 9 with first four businesses | $2,700 | $213,284 | $213,284 | Arcade in 2.08 hours |
| End, level 30 with maxed businesses, upgrades, and two franchises | $3,036 | $15,641,508 | $31,283,015 | Next franchise fee in 6.39 hours |

The scenarios assume six, four, and three completed logistics shifts per hour, respectively. Passive income assumes the register is emptied before its cap. Affordability divides the remaining price by combined income and records any level gate. The CSV includes vehicles, homes and properties. It excludes staff tips, missions, collectibles, rush payouts, property income, Robux and intervening expenses. These are comparison scenarios for the current economy. Progression timing still needs a playtest.

Existing sources include unemployment, career wages, business registers and tips, property tills, contracts, exploration rewards, collectibles and race purses. Major sinks include business purchases and upgrades, staff hiring, franchises, cars, homes, decor and property acquisitions. Bank transfers conserve balances. Paid products remain unconfigured.

In the mid case, passive revenue is about 79 times employment wages. Staff costs are currently upfront. Recurring operating costs and business inventory, suppliers, demand, marketing, location expansion and reports remain open. Compare the early, mid and end cases against actual time between collections and purchases before choosing new rates.
