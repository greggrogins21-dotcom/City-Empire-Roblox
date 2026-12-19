--!strict

local Money = require("../src/server/Infrastructure/Money")
local wallet = { Cash = 75, Bank = 95, Stats = { TotalEarned = 20 } }
local limit = 100

for _, invalid in { "10", 0.5, 0, -1, math.huge, -math.huge, 0 / 0, limit + 1 } do
	assert(Money.amount(invalid, limit) == nil)
	assert(not Money.transfer(wallet, invalid, true, limit))
end
local ok, reason = Money.transfer(wallet, 6, true, limit)
assert(not ok and reason == "balance_limit" and wallet.Cash == 75 and wallet.Bank == 95)
assert(Money.transfer(wallet, 5, true, limit))
assert(wallet.Cash == 70 and wallet.Bank == 100 and wallet.Stats.TotalEarned == 20)
assert(not Money.transfer(wallet, 31, false, limit))
assert(Money.transfer(wallet, 30, false, limit))
assert(wallet.Cash == 100 and wallet.Bank == 70 and wallet.Stats.TotalEarned == 20)

assert(not Money.cash(wallet, 0, 1, limit))
assert(not Money.cash(wallet, 3, 4, limit))
assert(wallet.Cash == 100 and wallet.Stats.TotalEarned == 20)
assert(Money.cash(wallet, 10, 5, limit))
assert(wallet.Cash == 95 and wallet.Stats.TotalEarned == 25)
assert(not Money.cash(wallet, 100, 10, limit))
assert(wallet.Cash == 95 and wallet.Stats.TotalEarned == 25)
print("Money validation, cap handling and transfer conservation passed")
