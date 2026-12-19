--!strict

local ownership = require("../src/server/Infrastructure/MissionOwnership")
local data = {
	Vehicles = { Owned = { Sedan = true } },
	Unlocks = { Weapons = { Pistol = true, Unowned = false } },
	Properties = { Records = { Level = 3 }, Barber = { Level = 2 } },
	Businesses = { Owned = { Burger = 7, Arcade = 5 } },
	Careers = { Logistics = { Shifts = 2 }, Civic = { Shifts = 1 } },
	Homes = {
		Active = "House",
		Owned = { Trailer = true, House = true },
		Furniture = { House = { Couch = true }, Trailer = { Lamp = true } },
		Decor = { House = { Floor = true, Walls = true } },
	},
}
local function property(id)
	return { District = if id == "Records" then "Deep Ellum" else "Southside" }
end
local function home(id)
	return { Tier = if id == "House" then 2 else 1 }
end
for objective, expected in {
	Vehicles = 1, Weapons = 1, Homes = 2, BiggerHome = 1, Properties = 2, PropertyUpgrades = 3,
	["Property:Deep Ellum"] = 1, ["Property:Downtown"] = 0, BusinessUpgrades = 10, BusinessStages = 3,
	BurgerUpgrades = 6, ArcadeUpgrades = 4, Furniture = 2, ActiveFurniture = 1, ActiveDecor = 2, CareerShifts = 3,
} do
	assert(ownership.count(data, objective, property, home) == expected, objective)
end
print("Previously acquired mission assets and upgrades count toward objectives")
