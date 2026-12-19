-- Runs from the bundle built by tools/build-economy-simulation.mjs.
local vector = {}
local function vec(x, y, z)
	return setmetatable({ X = x, Y = y, Z = z }, vector)
end
function vector.__add(a, b)
	return vec(a.X + b.X, a.Y + b.Y, a.Z + b.Z)
end
local modules = {}
local env = setmetatable({
	script = { Parent = { WaitForChild = function(_, name) return name end } },
	Vector2 = { new = vec },
	Vector3 = { new = vec, zero = vec(0, 0, 0) },
	Color3 = { new = vec, fromRGB = vec },
	CFrame = { lookAt = function(origin) return origin end },
	Enum = { Material = {} },
}, { __index = getfenv() })
local function load(name)
	if not modules[name] then
		modules[name] = setfenv(assert(sources[name], name), env)()
	end
	return modules[name]
end
env.require = load

local config = load("Config")
local business = load("BusinessData")
local tycoon = load("TycoonData")
local careers = load("CareerData")
local progress = load("CareerProgress")
local vehicles = load("VehicleData")
local properties = load("PropertyData")
local homes = load("HomeData")

local function validatePrices(entries, key, allowZero)
	local seen = {}
	for _, entry in entries do
		local price = entry[key]
		assert(not seen[entry.Id], "Duplicate ID " .. entry.Id)
		seen[entry.Id] = true
		assert(price % 1 == 0 and price <= config.Economy.MaxMoney and (price > 0 or (price == 0 and allowZero(entry))),
			"Invalid price for " .. entry.Id)
	end
end
local function noZero() return false end
validatePrices(business.List, "Cost", noZero)
validatePrices(vehicles.List, "Price", function(entry) return entry.RobuxOnly == true end)
validatePrices(properties.List, "Price", noZero)
validatePrices(homes.Homes, "Price", noZero)
validatePrices(tycoon.Upgrades, "Price", noZero)
validatePrices(careers.List, "Wage", noZero)

local entry = { Owned = { Lemonade = 1 }, Register = 0 }
local baseRate = tycoon.Income(entry, 0, false)
local capSeconds = config.Tycoon.RegisterCapSeconds
assert(baseRate == 1)
assert(tycoon.OfflineCredit(entry, baseRate, 119, capSeconds) == 0)
assert(tycoon.OfflineCredit(entry, baseRate, 120, capSeconds) == 60)
assert(tycoon.OfflineCredit(entry, baseRate, 8 * 3600, capSeconds) == 3600)
entry.Register = 3500
assert(tycoon.OfflineCredit(entry, baseRate, 8 * 3600, capSeconds) == 100)
entry.Register = 4000
assert(tycoon.OfflineCredit(entry, baseRate, 8 * 3600, capSeconds) == 0)
entry.Register = 0

local maximum = { Owned = {}, Staff = {}, Upgrades = {}, Franchises = 2, Register = 0 }
for _, asset in business.List do
	maximum.Owned[asset.Id] = business.MaxLevel
	maximum.Staff[asset.Id] = { Worker = true, Manager = true }
end
for _, upgrade in tycoon.Upgrades do
	maximum.Upgrades[upgrade.Id] = true
end
assert(tycoon.CanFranchise(maximum.Owned) and not tycoon.CanFranchise(entry.Owned))
assert(tycoon.RegisterHours(maximum) == 2)

local jobs = careers.Get("Logistics")
local scenarios = {
	{ Name = "Early", Level = 2, Cash = config.Economy.StartingCash - business.List[1].Cost,
		Empire = entry, CareerXP = 0, Shifts = 6, Comfort = 0, Target = business.List[2] },
	{ Name = "Mid", Level = 9, Cash = 0,
		Empire = { Owned = { Lemonade = 5, HotDog = 4, Coffee = 3, Burger = 2 }, Register = 0,
			Staff = { Lemonade = { Manager = true } }, Upgrades = { Paving = true, Palms = true } },
		CareerXP = 120, Shifts = 4, Comfort = 0.1, Target = business.Get("Arcade") },
	{ Name = "End", Level = 30, Cash = 0, Empire = maximum, CareerXP = 330, Shifts = 3, Comfort = 0.3,
		Target = { Name = "Next franchise", Cost = tycoon.FranchiseCost(maximum.Franchises), RequiredLevel = 1 } },
}
local function affordability(target, price, scenario, rate)
	local hours = math.max(0, price - scenario.Cash) / rate
	return string.format("%.2f%s", hours, if target.RequiredLevel > scenario.Level then " (level " .. target.RequiredLevel .. ")" else "")
end
print("scenario,employment_per_hour,passive_per_hour,register_capacity,offline_8h,vehicle_hours,home_hours,property_hours,next_business,next_business_hours")
for _, scenario in scenarios do
	local rank = progress.rank(careers.Ranks, scenario.CareerXP)
	local employment = progress.wage(jobs.Wage, rank) * scenario.Shifts
	local income = tycoon.Income(scenario.Empire, scenario.Comfort, false)
	local passive = income * 3600
	local rate = employment + passive
	local car = if scenario.Level < 5 then vehicles.List[1] else vehicles.Get("Sedan")
	local home = if scenario.Level < 5 then homes.GetHome("Trailer")
		elseif scenario.Level < 20 then homes.GetHome("House") else homes.GetHome("Mansion")
	local property = if scenario.Level < 20 then properties.Get("Laundromat") else properties.List[#properties.List]
	print(string.format("%s,%d,%.0f,%.0f,%d,%s,%s,%s,%s,%s",
		scenario.Name, employment, passive, income * capSeconds * tycoon.RegisterHours(scenario.Empire),
		tycoon.OfflineCredit(scenario.Empire, income, 8 * 3600, capSeconds), affordability(car, car.Price, scenario, rate),
		affordability(home, home.Price, scenario, rate), affordability(property, property.Price, scenario, rate),
		scenario.Target.Name, affordability(scenario.Target, scenario.Target.Cost, scenario, rate)))
end
