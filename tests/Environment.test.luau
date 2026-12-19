--!strict

local Environment = require("../src/server/Infrastructure/Environment")
local MemoryStore = require("../src/server/Infrastructure/MemoryProfileStore")
local config = {
	ProductionUniverseId = 10, ProductionPlaceId = 11, ProductionEnabled = false,
	StagingUniverseId = 20, StagingPlaceId = 21,
}
assert(Environment.select(true, 0, 0, config).Name == "Development")
assert(Environment.select(true, 10, 11, config).StoreName == nil)
assert(Environment.select(false, 10, 11, config).Name == "Blocked")
assert(Environment.select(true, 20, 21, config).StoreName == "PlayerData_Staging_v1")
assert(Environment.select(false, 20, 21, config).Name == "Staging")
assert(Environment.select(false, 20, 11, config).Name == "Blocked")
assert(Environment.select(false, 10, 21, config).Name == "Blocked")
assert(Environment.select(false, 999, 21, config).Name == "Blocked")
config.ProductionEnabled = true
assert(Environment.select(false, 10, 11, config).StoreName == "PlayerData_v1")
assert(Environment.select(true, 10, 11, config).Name == "Development")
config.StagingUniverseId = 10
assert(Environment.select(false, 10, 21, config).Name == "Blocked")
assert(Environment.select(true, 10, 21, config).StoreName == nil)
config.StagingUniverseId = 20
config.StagingPlaceId = 11
assert(Environment.select(false, 20, 11, config).Name == "Blocked")

local localA, localB = MemoryStore.new(table.clone), MemoryStore.new(table.clone)
local record = assert(localA:UpdateAsync("Player_1", function() return { Cash = 5 } end))
record.Cash = 8
assert(localA:UpdateAsync("Player_1", function(saved) assert(saved and saved.Cash == 5) return saved end))
assert(localB:UpdateAsync("Player_1", function(saved) assert(saved == nil) return nil end) == nil)
print("Trusted environment IDs, production guard, and development store isolation passed")
