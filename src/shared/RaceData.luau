-- RaceData
-- Location: ReplicatedStorage > Shared > RaceData (ModuleScript)
-- Street races and small activities. Drive (or walk/swim) into a glowing START gate and press
-- START. Beat the clock through every checkpoint for a Gold, Silver or Bronze medal.
--   Mode "Car"  = you must be driving your own car
--   Mode "Foot" = on foot (hiking)            Mode "Swim" = on foot, through the lake
-- Medals = seconds for { Gold, Silver, Bronze }. Rewards = cash for each medal.
-- Hike checkpoints come from the Cedar Ridge trail that TownService builds (Points = "Trail").

local TownData = require(script.Parent:WaitForChild("TownData"))

local RaceData = {}

RaceData.RepeatCooldown = 600 -- racing the same course again within 10 minutes pays half

local function road(x, z)
	return Vector3.new(x, 2, z)
end

local lake = TownData.Lake
local function water(x, z)
	return lake.Center + Vector3.new(x, lake.Depth, z)
end
local function beach(x)
	return lake.Center + Vector3.new(x, lake.Depth + 3.5, lake.Radius + 8)
end

RaceData.List = {
	{
		Id = "EllumSprint",
		Name = "Deep Ellum Sprint",
		Text = "A quick loop around the neon blocks of Deep Ellum.",
		Mode = "Car",
		RequiredLevel = 3,
		Points = { road(425, -255), road(765, -255), road(765, 255), road(425, 255), road(425, -255) },
		Medals = { 34, 44, 58 },
		Rewards = { 1500, 800, 400 },
	},
	{
		Id = "DowntownLoop",
		Name = "Downtown Grand Loop",
		Text = "Tear through Downtown, past the glass towers and back.",
		Mode = "Car",
		RequiredLevel = 6,
		Points = { road(85, -425), road(595, -425), road(595, 85), road(-255, 85), road(-255, -425), road(85, -425) },
		Medals = { 55, 70, 90 },
		Rewards = { 2500, 1300, 650 },
	},
	{
		Id = "US75Drag",
		Name = "US-75 Drag",
		Text = "Straight-line speed up Central Expressway to Plano.",
		Mode = "Car",
		RequiredLevel = 5,
		Points = { road(85, -930), road(85, -1200), road(85, -1500), road(85, -1950) },
		Medals = { 18, 23, 30 },
		Rewards = { 1800, 900, 450 },
	},
	{
		Id = "I30Drag",
		Name = "I-30 Drag",
		Text = "Floor it east on the Thornton Freeway into Mesquite.",
		Mode = "Car",
		RequiredLevel = 5,
		Points = { road(930, 85), road(1200, 85), road(1500, 85), road(1950, 85) },
		Medals = { 18, 23, 30 },
		Rewards = { 1800, 900, 450 },
	},
	{
		Id = "LBJGrandPrix",
		Name = "LBJ Grand Prix",
		Text = "The big one: all the way around Dallas on the I-635 loop.",
		Mode = "Car",
		RequiredLevel = 12,
		Points = { road(85, -1200), road(1200, -1200), road(1200, 1200), road(-1200, 1200), road(-1200, -1200), road(85, -1200) },
		Medals = { 175, 215, 270 },
		Rewards = { 12000, 6000, 3000 },
	},
	{
		Id = "CedarRidgeHike",
		Name = "Cedar Ridge Trail",
		Text = "Hike the trail to the summit lookout. Best view in Texas.",
		Mode = "Foot",
		RequiredLevel = 1,
		Points = "Trail",
		Medals = nil, -- worked out from the trail length (RaceService)
		Rewards = { 1200, 700, 350 },
	},
	{
		Id = "WhiteRockSwim",
		Name = "White Rock Swim",
		Text = "Swim out around the buoys and back to the beach.",
		Mode = "Swim",
		RequiredLevel = 1,
		Points = { beach(-10), water(-40, 100), water(-80, 30), water(0, -40), water(70, 20), water(40, 110), beach(30) },
		Medals = { 40, 52, 70 },
		Rewards = { 900, 500, 250 },
	},
}

local byId = {}
for _, race in RaceData.List do
	byId[race.Id] = race
end

function RaceData.Get(id)
	return byId[id]
end

RaceData.MedalNames = { "GOLD", "SILVER", "BRONZE" }

return RaceData
