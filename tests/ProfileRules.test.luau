--!strict

local Lease = require("../src/server/Infrastructure/ProfileLease")
local Schema = require("../src/server/Infrastructure/ProfileSchema")
local defaults = { StartingCash = 100, StartingBank = 200, MaxMoney = 1000 }

local original = {
	Version = 1,
	Data = {
		Cash = 0,
		Businesses = { Shop = { Worker = true } },
		Missions = { Completed = { First = true } },
		Unlocks = { Receipts = { "original" } },
	},
}
local migrated = assert(Schema.load(original, defaults))
assert(Schema.Version == 2 and migrated.Cash == 0 and migrated.Bank == 200)
assert(migrated.Businesses.Shop.Worker and migrated.Missions.Completed.First)
assert(migrated.Unlocks.Receipts[1] == "original" and type(migrated.Missions.Active) == "table")
migrated.Businesses.Shop.Worker = false
assert(original.Data.Businesses.Shop.Worker and original.Data.Bank == nil)
assert(assert(Schema.load(nil, defaults)).Cash == 100)
assert(Schema.load({ Version = 3, Data = {} }, defaults) == nil)
assert(Schema.load({ Version = false, Data = {} }, defaults) == nil)
assert(Schema.load({ Version = 1, Data = false }, defaults) == nil)
assert(Schema.load({ Data = { Missions = { Completed = true } } }, defaults) == nil)
for _, invalid in { 0 / 0, -1, math.huge, 0.5, 1001 } do
	assert(Schema.load({ Data = { Cash = invalid } }, defaults) == nil)
end

local active = Lease.new("Studio", "a", 100)
assert(Lease.owns(active, "a", 100))
assert(not Lease.owns(active, "b", 100))
assert(not Lease.owns(nil, "a", 100))
assert(not Lease.owns(active, "a", 100 + Lease.Duration))
assert(not Lease.canAcquire(active, "b", 100 + Lease.Duration - 1))
assert(Lease.canAcquire(active, "b", 100 + Lease.Duration))
assert(Lease.canAcquire(active, "a", 110))
assert(not Lease.canAcquire({ ServerId = "old", Time = 100 }, "b", 130))
assert(Lease.canAcquire({ ServerId = "old", Time = 100 }, "b", 100 + Lease.Duration))
assert(not Lease.canAcquire({ ServerId = "old", Time = 0 / 0 }, "b", 100))
print("Profile schema and lease rules passed")
