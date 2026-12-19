--!strict

local ReceiptGrant = require("../src/server/Infrastructure/ReceiptGrant")
local Money = require("../src/server/Infrastructure/Money")
local data: any = {
	Cash = 900,
	Bank = 0,
	Stats = { TotalEarned = 10 },
	Unlocks = { Receipts = { "old" } },
	Vehicles = {},
}
local bundle = { Key = "Bundle", OneTime = true, Rewards = { Vehicle = "Sedan", Cash = 120, Unlock = "Mansion" } }
local function credit(amount)
	local ok = Money.cash(data, 0, amount, 1000)
	return ok
end
assert(ReceiptGrant.stage(data, "old", 1, nil, false, false, credit) == "recorded")
assert(ReceiptGrant.stage(data, "first", 1, bundle, false, true, credit) == "invalid_reward")
assert(ReceiptGrant.stage(data, "first", 1, bundle, true, true, credit) == "credit_unavailable")
assert(data.Cash == 900 and not data.Unlocks.Bought_Bundle and not data.Vehicles.Owned and not data.Homes)

data.Cash = 500
assert(ReceiptGrant.stage(data, "first", 1, bundle, true, true, credit) == "staged")
assert(data.Cash == 620 and data.Homes.Owned.Mansion and data.Vehicles.Owned.Sedan and data.Unlocks.Bought_Bundle)
assert(ReceiptGrant.stage(data, "first", 2, bundle, true, true, credit) == "receipt_mismatch")
assert(ReceiptGrant.stage(data, "first", 1, bundle, true, true, credit) == "recorded")
assert(ReceiptGrant.stage(data, "second", 1, bundle, true, true, credit) == "already_owned")
assert(data.Cash == 620 and data.Unlocks.ReceiptLedger.second == nil)

local repeatable = { Key = "Cash", Rewards = { Cash = 1 } }
for index = 1, 150 do
	assert(ReceiptGrant.stage(data, "cash-" .. index, 2, repeatable, false, false, credit) == "staged")
end
assert(data.Cash == 770 and data.Stats.TotalEarned == 280)
assert(ReceiptGrant.stage(data, "cash-1", 2, repeatable, false, false, credit) == "recorded")
assert(ReceiptGrant.stage(data, "old", 1, nil, false, false, credit) == "recorded")
print("Receipt staging, replay, capacity, and ownership rules passed")
