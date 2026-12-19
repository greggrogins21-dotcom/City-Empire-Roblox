-- TownData
-- Location: ReplicatedStorage > Shared > TownData (ModuleScript)
-- The towns around Dallas, each at the end of its own highway out of the city.
-- TownService builds them; CityLayout uses this to name where you are; SideQuestData puts
-- town quest givers in them; HustleData puts traders in them.
--
-- Every town has a "frame": its center, facing along Axis (the main street runs along the axis,
-- pointing away from Dallas). Local positions: X = across the main street, Z = along it.

local TownData = {}

TownData.Radius = 300 -- half the size of a town's ground
TownData.StreetWidth = 30
TownData.HighwayWidth = 34

TownData.Towns = {
	{
		Id = "Plano",
		Name = "Plano",
		Tagline = "Big houses, bigger malls",
		Center = Vector3.new(85, 0, -1720),
		Axis = Vector3.new(0, 0, -1), -- north of Dallas
		Highway = "US-75", HighwayName = "Central Expressway", Shield = "US",
		Wall = Color3.fromRGB(235, 225, 205),
		Trim = Color3.fromRGB(70, 90, 110),
		Style = "Rich",
		Landmark = "Mall",
		Shops = {
			{ Name = "Plano Prime Steakhouse", Color = Color3.fromRGB(110, 40, 40) },
			{ Name = "Legacy Boutique", Color = Color3.fromRGB(170, 130, 180) },
			{ Name = "First Plano Bank", Color = Color3.fromRGB(40, 60, 90), Bank = true },
			{ Name = "Plano Fitness", Color = Color3.fromRGB(200, 60, 50) },
			{ Name = "Legacy Realty", Color = Color3.fromRGB(30, 50, 80) },
			{ Name = "Willow Spa", Color = Color3.fromRGB(120, 170, 130) },
			{ Name = "Legacy Jewelers", Color = Color3.fromRGB(30, 30, 40), Rob = true },
			{ Name = "Tech Haven", Color = Color3.fromRGB(40, 120, 200), Rob = true },
		},
	},
	{
		Id = "Irving",
		Name = "Irving",
		Tagline = "Office towers and side hustles",
		Center = Vector3.new(-1720, 0, -85),
		Axis = Vector3.new(-1, 0, 0), -- west of Dallas
		Highway = "183", HighwayName = "Airport Freeway", Shield = "State",
		Wall = Color3.fromRGB(200, 195, 185),
		Trim = Color3.fromRGB(40, 110, 120),
		Style = "Suburb",
		Landmark = "Towers",
		Shops = {
			{ Name = "Las Colinas Cinema", Color = Color3.fromRGB(150, 30, 50) },
			{ Name = "Mustang Diner", Color = Color3.fromRGB(200, 120, 40) },
			{ Name = "Irving Auto Works", Color = Color3.fromRGB(230, 180, 40) },
			{ Name = "Las Colinas Bank", Color = Color3.fromRGB(30, 70, 60), Bank = true },
			{ Name = "Irving Corner Mart", Color = Color3.fromRGB(50, 120, 200) },
			{ Name = "Irving Suds Laundry", Color = Color3.fromRGB(100, 170, 220) },
			{ Name = "Ricky's Pawn & Gold", Color = Color3.fromRGB(160, 130, 40), Rob = true },
			{ Name = "Phone Zone", Color = Color3.fromRGB(230, 90, 40), Rob = true },
		},
	},
	{
		Id = "Mesquite",
		Name = "Mesquite",
		Tagline = "Rodeo capital of Texas",
		Center = Vector3.new(1720, 0, 85),
		Axis = Vector3.new(1, 0, 0), -- east of Dallas
		Highway = "I-30", HighwayName = "R.L. Thornton Freeway", Shield = "Interstate",
		Wall = Color3.fromRGB(180, 130, 90),
		Trim = Color3.fromRGB(90, 55, 30),
		Style = "Country",
		Landmark = "Rodeo",
		Shops = {
			{ Name = "Mesquite BBQ Pit", Color = Color3.fromRGB(120, 50, 30) },
			{ Name = "Rodeo Barbershop", Color = Color3.fromRGB(200, 40, 40) },
			{ Name = "Cowtown Western Wear", Color = Color3.fromRGB(140, 90, 50) },
			{ Name = "Mesquite Savings Bank", Color = Color3.fromRGB(60, 50, 40), Bank = true },
			{ Name = "Mesquite Feed & Mart", Color = Color3.fromRGB(60, 120, 60) },
			{ Name = "Bull Ring Saloon", Color = Color3.fromRGB(90, 30, 30) },
			{ Name = "Silver Spur Pawn", Color = Color3.fromRGB(130, 130, 140), Rob = true },
			{ Name = "Tumbleweed Liquors", Color = Color3.fromRGB(100, 80, 40), Rob = true },
		},
	},
	{
		Id = "Arlington",
		Name = "Arlington",
		Tagline = "Ballparks, bright lights, big games",
		Center = Vector3.new(-85, 0, 1720),
		Axis = Vector3.new(0, 0, 1), -- south of Dallas
		Highway = "I-35E", HighwayName = "Stemmons Freeway", Shield = "Interstate",
		Wall = Color3.fromRGB(215, 205, 225),
		Trim = Color3.fromRGB(40, 60, 140),
		Style = "Suburb",
		Landmark = "Ballpark",
		Shops = {
			{ Name = "Arlington Arcade Hall", Color = Color3.fromRGB(80, 40, 140) },
			{ Name = "Ballpark Burgers", Color = Color3.fromRGB(200, 40, 40) },
			{ Name = "Arlington Grand Hotel", Color = Color3.fromRGB(40, 40, 70) },
			{ Name = "Arlington Trust Bank", Color = Color3.fromRGB(30, 50, 100), Bank = true },
			{ Name = "Arlington Gun Range", Color = Color3.fromRGB(70, 70, 60) },
			{ Name = "Fan Zone Sports", Color = Color3.fromRGB(40, 90, 200), Rob = true },
			{ Name = "Game Vault", Color = Color3.fromRGB(200, 30, 30), Rob = true },
			{ Name = "Dragon Wok", Color = Color3.fromRGB(200, 40, 30) },
		},
	},
}

local byId = {}
for _, town in TownData.Towns do
	byId[town.Id] = town
	-- Right-hand side of the main street, looking along the axis
	town.Side = Vector3.new(-town.Axis.Z, 0, town.Axis.X)
	town.Frame = CFrame.lookAt(town.Center, town.Center + town.Axis)
end

function TownData.Get(id)
	return byId[id]
end

-- World position from town-local coordinates (x across the street, z along it toward the far end)
function TownData.ToWorld(town, x, y, z)
	return town.Center + town.Side * x + Vector3.new(0, y, 0) + town.Axis * z
end

-- World CFrame at local (x, z) facing local direction (dx, dz)
function TownData.CFrameAt(town, x, z, dx, dz, y)
	local position = TownData.ToWorld(town, x, y or 0, z)
	local look = town.Side * dx + town.Axis * dz
	return CFrame.lookAt(position, position + look)
end

-- Where the highway to a town starts (the edge of Dallas) and ends (the town's edge)
TownData.CityEdge = 950
function TownData.HighwayEnds(town)
	local start = town.Center - town.Axis * (town.Center.Magnitude - TownData.CityEdge)
	-- Keep the highway on the town's main street line
	local finish = town.Center - town.Axis * TownData.Radius
	return start, finish
end

-- Places out in the countryside
TownData.Loop = { Half = 1200, Width = 34, Highway = "I-635", Name = "LBJ Freeway" } -- square loop around Dallas
TownData.Dome = { Center = Vector3.new(560, 0, 1720), Name = "Big D Dome" } -- football stadium by Arlington
TownData.Lake = { Center = Vector3.new(1600, 0, -1600), Radius = 170, Depth = 10, Name = "White Rock Lake" }
TownData.Hill = { Center = Vector3.new(-1600, 0, -1600), Radius = 230, Height = 95, Name = "Cedar Ridge" }

TownData.Mill = { Center = Vector3.new(-1750, 0, 1650), Name = "Trinity Steel Works" } -- abandoned mill to explore
TownData.DriveIn = { Center = Vector3.new(1720, 0, 1420), Name = "Lone Star Drive-In" }
-- A travel stop beside each town's highway, halfway out of the city
function TownData.TravelStop(town)
	local start, finish = TownData.HighwayEnds(town)
	return (start + finish) / 2 + town.Side * 95
end

-- Areas that the countryside scatter (trees, rocks) must leave empty
function TownData.IsReserved(position)
	local flatPos = Vector3.new(position.X, 0, position.Z)
	if (flatPos - TownData.Mill.Center).Magnitude < 200 or (flatPos - TownData.DriveIn.Center).Magnitude < 110 then
		return true
	end
	for _, town in TownData.Towns do
		if (flatPos - TownData.TravelStop(town)).Magnitude < 75 then
			return true
		end
	end
	local loop = TownData.Loop
	local ax, az = math.abs(position.X), math.abs(position.Z)
	if (math.abs(ax - loop.Half) < 40 and az < loop.Half + 40) or (math.abs(az - loop.Half) < 40 and ax < loop.Half + 40) then
		return true
	end
	if (Vector3.new(position.X, 0, position.Z) - TownData.Dome.Center).Magnitude < 240 then
		return true
	end
	if (Vector3.new(position.X, 0, position.Z) - TownData.Lake.Center).Magnitude < TownData.Lake.Radius + 90 then
		return true
	end
	if (Vector3.new(position.X, 0, position.Z) - TownData.Hill.Center).Magnitude < TownData.Hill.Radius + 30 then
		return true
	end
	return false
end

-- Which town (or highway) a position is in, or nil
function TownData.GetTownAt(position)
	local flat = Vector3.new(position.X, 0, position.Z)
	if (flat - TownData.Dome.Center).Magnitude < 200 then
		return "Arlington"
	end
	if (flat - TownData.Lake.Center).Magnitude < TownData.Lake.Radius + 80 then
		return "WhiteRock"
	end
	if (flat - TownData.Hill.Center).Magnitude < TownData.Hill.Radius then
		return "CedarRidge"
	end
	if (flat - TownData.Mill.Center).Magnitude < 170 then
		return "SteelMill"
	end
	local loop = TownData.Loop
	local ax, az = math.abs(position.X), math.abs(position.Z)
	if (math.abs(ax - loop.Half) < 25 and az < loop.Half + 20) or (math.abs(az - loop.Half) < 25 and ax < loop.Half + 20) then
		return "Highway"
	end
	for _, town in TownData.Towns do
		local offset = position - town.Center
		local along = offset:Dot(town.Axis)
		local across = offset:Dot(town.Side)
		if math.abs(along) <= TownData.Radius and math.abs(across) <= TownData.Radius then
			return town.Id
		end
		-- On the highway between Dallas and the town
		if along < -TownData.Radius and math.abs(across) <= 60 and position.Magnitude > TownData.CityEdge then
			return "Highway"
		end
	end
	return nil
end

return TownData
