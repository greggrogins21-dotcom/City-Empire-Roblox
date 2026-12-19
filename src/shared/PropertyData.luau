-- PropertyData
-- Location: ReplicatedStorage > Shared > PropertyData (ModuleScript)
-- City properties: real stores around Dallas you can BUY and run, spread across every
-- neighborhood. Each one earns money into its own till while you're away (up to TillHours of
-- income, even offline), so you have to travel around the city to collect from them.
-- Prices are checked on the SERVER (PropertyService). Store = the sign name on the building.

local PropertyData = {}

PropertyData.MaxLevel = 5
PropertyData.TillHours = 2 -- a till stops filling after this many hours of income

PropertyData.List = {
	-- Southside: cheap starter properties
	{ Id = "Laundromat", Store = "Corner Laundromat", District = "Southside", Price = 45000, Income = 4, RequiredLevel = 4 },
	{ Id = "SouthMarket", Store = "Southside Market", District = "Southside", Price = 65000, Income = 6, RequiredLevel = 5 },
	{ Id = "Barber", Store = "Fresh Cuts Barber", District = "Southside", Price = 75000, Income = 7, RequiredLevel = 5 },
	{ Id = "WingShack", Store = "Wing Shack", District = "Southside", Price = 95000, Income = 9, RequiredLevel = 6 },
	{ Id = "Taqueria", Store = "Taqueria El Sol", District = "Southside", Price = 110000, Income = 10, RequiredLevel = 6 },
	{ Id = "Tires", Store = "Trinity Tires", District = "Southside", Price = 160000, Income = 13, RequiredLevel = 7 },
	-- Deep Ellum: music, food and nightlife
	{ Id = "Records", Store = "Ellum Records", District = "Deep Ellum", Price = 130000, Income = 11, RequiredLevel = 7 },
	{ Id = "Pizza", Store = "Pecan Street Pizza", District = "Deep Ellum", Price = 190000, Income = 15, RequiredLevel = 8 },
	{ Id = "Gym", Store = "Iron Longhorn Gym", District = "Deep Ellum", Price = 270000, Income = 21, RequiredLevel = 10 },
	{ Id = "Arcade", Store = "Pixel Palace Arcade", District = "Deep Ellum", Price = 390000, Income = 30, RequiredLevel = 12 },
	{ Id = "MusicHall", Store = "Live Music Hall", District = "Deep Ellum", Price = 480000, Income = 36, RequiredLevel = 13 },
	-- Uptown: luxury
	{ Id = "Boots", Store = "Cowtown Boots Co.", District = "Uptown", Price = 420000, Income = 32, RequiredLevel = 12 },
	{ Id = "Spa", Store = "Golden Spur Spa", District = "Uptown", Price = 720000, Income = 52, RequiredLevel = 15 },
	{ Id = "Steakhouse", Store = "Uptown Steakhouse", District = "Uptown", Price = 950000, Income = 66, RequiredLevel = 17 },
	{ Id = "Jewelers", Store = "McKinney Ave Jewelers", District = "Uptown", Price = 1450000, Income = 96, RequiredLevel = 20, Alt = { "Bluebonnet Boutique", "Magnolia Bistro", "Sky Lounge" } },
	{ Id = "Crescent", Store = "The Crescent Hotel", District = "Uptown", Price = 2600000, Income = 165, RequiredLevel = 24, Alt = { "Uptown Fitness Club", "Sky Lounge", "Magnolia Bistro", "Bluebonnet Boutique" } },
	-- Downtown: the big money
	{ Id = "Diner", Store = "Reunion Diner", District = "Downtown", Price = 320000, Income = 25, RequiredLevel = 11 },
	{ Id = "Grill", Store = "Longhorn Grill", District = "Downtown", Price = 680000, Income = 49, RequiredLevel = 16 },
	{ Id = "Cinema", Store = "Big D Cinema", District = "Downtown", Price = 1850000, Income = 122, RequiredLevel = 22 },
	{ Id = "GrandHotel", Store = "Lone Star Grand Hotel", District = "Downtown", Price = 4800000, Income = 270, RequiredLevel = 28 },
	-- The towns around Dallas (drive out on the highways)
	{ Id = "MesquiteBBQ", Store = "Mesquite BBQ Pit", District = "Mesquite", Price = 180000, Income = 15, RequiredLevel = 8 },
	{ Id = "MustangDiner", Store = "Mustang Diner", District = "Irving", Price = 250000, Income = 20, RequiredLevel = 9 },
	{ Id = "BallparkBurgers", Store = "Ballpark Burgers", District = "Arlington", Price = 300000, Income = 23, RequiredLevel = 10 },
	{ Id = "BullRing", Store = "Bull Ring Saloon", District = "Mesquite", Price = 520000, Income = 38, RequiredLevel = 13 },
	{ Id = "LegacyBoutique", Store = "Legacy Boutique", District = "Plano", Price = 600000, Income = 44, RequiredLevel = 14 },
	{ Id = "ColinasCinema", Store = "Las Colinas Cinema", District = "Irving", Price = 1100000, Income = 74, RequiredLevel = 18 },
	{ Id = "PlanoPrime", Store = "Plano Prime Steakhouse", District = "Plano", Price = 1200000, Income = 80, RequiredLevel = 18 },
	{ Id = "ArlingtonGrand", Store = "Arlington Grand Hotel", District = "Arlington", Price = 2200000, Income = 140, RequiredLevel = 23 },
}

-- Backup stores per neighborhood (used when the city didn't build a property's own store)
local DISTRICT_ALTS = {
	Southside = { "Lone Star Mart", "Southside Fried Fish", "Quick Cash Loans" },
	["Deep Ellum"] = { "Hot Chicken Shack", "Mural Coffee Co.", "Two-Step Tattoo", "Ellum Vintage", "Kolache Korner" },
	Uptown = { "Bluebonnet Boutique", "Magnolia Bistro", "Sky Lounge", "Uptown Fitness Club" },
	Downtown = { "Tex-Mex Express", "Red River Pharmacy" },
}
for _, property in PropertyData.List do
	property.Alt = property.Alt or {}
	for _, alt in DISTRICT_ALTS[property.District] or {} do
		table.insert(property.Alt, alt)
	end
end

local byId, byStore = {}, {}
for index, property in PropertyData.List do
	property.Order = index
	byId[property.Id] = property
	byStore[property.Store] = property
end

function PropertyData.Get(id)
	return byId[id]
end

function PropertyData.ForStore(storeName)
	return byStore[storeName]
end

-- Money per second at a level (each level adds +50%: level 5 = 3x)
function PropertyData.IncomeAt(property, level)
	return property.Income * (1 + 0.5 * (level - 1))
end

-- Price to go from level to level + 1
function PropertyData.UpgradeCost(property, level)
	return math.floor(property.Price * 0.6 * 1.7 ^ (level - 1))
end

return PropertyData
