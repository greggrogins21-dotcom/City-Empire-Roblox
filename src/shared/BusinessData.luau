-- BusinessData
-- Location: ReplicatedStorage > Shared > BusinessData (ModuleScript)
-- Every business a player can own on their plot (the tycoon part of the game).
-- You buy them in order. Each one earns money every second into your plot's Cash Register,
-- and can be upgraded up to MaxLevel (income = Income x level).
-- To add a business: add an entry to the list (and a spot for it in BusinessData.Spots).

local BusinessData = {}

BusinessData.MaxLevel = 10

-- In buying order. Spot = which place on the plot the building goes (see Spots below).
BusinessData.List = {
	{
		Id = "Lemonade",
		Name = "Lemonade Stand",
		Cost = 250,
		Income = 1, -- dollars per second at level 1
		RequiredLevel = 1,
		Spot = 1,
		Size = Vector3.new(8, 7, 6),
		Wall = Color3.fromRGB(250, 230, 120),
		Accent = Color3.fromRGB(240, 200, 40),
		Material = Enum.Material.WoodPlanks,
	},
	{
		Id = "HotDog",
		Name = "Hot Dog Cart",
		Cost = 4000,
		Income = 3,
		RequiredLevel = 1,
		Spot = 2,
		Size = Vector3.new(10, 8, 7),
		Wall = Color3.fromRGB(220, 70, 60),
		Accent = Color3.fromRGB(250, 210, 60),
		Material = Enum.Material.SmoothPlastic,
	},
	{
		Id = "Coffee",
		Name = "Coffee Kiosk",
		Cost = 20000,
		Income = 8,
		RequiredLevel = 2,
		Spot = 3,
		Size = Vector3.new(12, 10, 10),
		Wall = Color3.fromRGB(120, 80, 55),
		Accent = Color3.fromRGB(60, 140, 90),
		Material = Enum.Material.Wood,
	},
	{
		Id = "Burger",
		Name = "Burger Joint",
		Cost = 100000,
		Income = 20,
		RequiredLevel = 5,
		Spot = 4,
		Size = Vector3.new(14, 13, 12),
		Wall = Color3.fromRGB(230, 120, 50),
		Accent = Color3.fromRGB(200, 40, 40),
		Material = Enum.Material.Brick,
	},
	{
		Id = "Arcade",
		Name = "Arcade",
		Cost = 450000,
		Income = 45,
		RequiredLevel = 9,
		Spot = 5,
		Size = Vector3.new(15, 16, 13),
		Wall = Color3.fromRGB(60, 40, 110),
		Accent = Color3.fromRGB(0, 220, 255),
		Material = Enum.Material.SmoothPlastic,
	},
	{
		Id = "Nightclub",
		Name = "Nightclub",
		Cost = 1500000,
		Income = 100,
		RequiredLevel = 14,
		Spot = 6,
		Size = Vector3.new(15, 20, 14),
		Wall = Color3.fromRGB(30, 30, 40),
		Accent = Color3.fromRGB(255, 60, 200),
		Material = Enum.Material.Concrete,
	},
}

-- Where buildings go on a plot. X = sideways, Z = toward the road (+) or away (-).
BusinessData.Spots = {
	Vector3.new(-17, 0, 6),
	Vector3.new(0, 0, 6),
	Vector3.new(17, 0, 6),
	Vector3.new(-17, 0, -15),
	Vector3.new(0, 0, -15),
	Vector3.new(17, 0, -15),
}

-- Where the Cash Register goes on a plot (near the road, beside the sign)
BusinessData.RegisterSpot = Vector3.new(10, 0, 21)

local byId = {}
for index, business in BusinessData.List do
	business.Order = index
	byId[business.Id] = business
end

function BusinessData.Get(id)
	return byId[id]
end

-- Money per second for a business at a given level
-- Each level adds +35% of the base income (level 10 = 4.15x)
function BusinessData.IncomeAt(business, level)
	return business.Income * (1 + 0.35 * (level - 1))
end

-- Price to go from 'level' to 'level + 1'
-- Gets steeper every level (x1.5 each time) so maxing a business takes real work
function BusinessData.UpgradeCost(business, level)
	return math.floor(business.Cost * 0.5 * 1.5 ^ (level - 1))
end

return BusinessData
