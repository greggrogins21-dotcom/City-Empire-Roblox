-- CityLayout
-- Location: ReplicatedStorage > Shared > CityLayout (ModuleScript)
-- The "map math" for the city: where blocks are, which district a spot is in,
-- and where player plots go. Shared so the server (building the city) and the
-- client (showing district names) always agree. Districts come from Config.Map.DistrictGrid.

local Config = require(script.Parent:WaitForChild("Config"))
local TownData = require(script.Parent:WaitForChild("TownData"))

local MAP = Config.Map

local CityLayout = {}

CityLayout.CellSize = MAP.BlockSize + MAP.RoadWidth -- distance from one block center to the next
CityLayout.GroundTop = 0.6 -- height of the top of city blocks (sidewalk level)

-- Letter in Config.Map.DistrictGrid -> district id
local LETTERS = {
	D = "Downtown",
	P = "Plaza",
	E = "DeepEllum",
	U = "Uptown",
	H = "Highland",
	S = "Suburbs",
	T = "Southside",
	I = "Industrial",
	F = "FairGrounds",
	K = "Park",
	W = "River",
	O = "Prairie",
	L = "EmpireRow",
}

-- Names shown to players
CityLayout.DisplayNames = {
	Downtown = "Downtown Dallas",
	Plaza = "City Hall Plaza",
	DeepEllum = "Deep Ellum",
	Uptown = "Uptown",
	Highland = "Highland Heights",
	Suburbs = "Oak Hollow",
	Southside = "Southside Flats",
	Industrial = "Design District",
	FairGrounds = "Fair Grounds",
	Park = "Deck Park",
	River = "Trinity River",
	Prairie = "Prairie Outskirts",
	EmpireRow = "Empire Row",
	Outskirts = "Outskirts",
	Highway = "Texas Highway",
	WhiteRock = "White Rock Lake",
	CedarRidge = "Cedar Ridge",
	SteelMill = "Trinity Steel Works",
}

-- A short line about each district (shown under the name when you enter)
CityLayout.Taglines = {
	Downtown = "Glass towers and big money",
	Plaza = "The heart of the city",
	DeepEllum = "Music, murals and late nights",
	Uptown = "Rooftop bars and fancy rides",
	Highland = "Old money lives here",
	Suburbs = "Quiet streets, nosy neighbors",
	Southside = "Rough streets, real opportunity",
	Industrial = "Warehouses and side deals",
	FairGrounds = "Rides, rodeo and big crowds",
	Park = "Green space above the freeway",
	River = "Watch your step by the water",
	Prairie = "Wide open Texas",
	EmpireRow = "Where empires are built",
	Outskirts = "Nothing out here but trouble",
	Highway = "Long roads between big towns",
	WhiteRock = "Swim, fish and chill by the water",
	CedarRidge = "Hike to the top for the best view in Texas",
	SteelMill = "Abandoned since '86. Explore at your own risk",
}

-- World position of the center of block (i, j), at ground level
function CityLayout.GetBlockCenter(i, j)
	return Vector3.new(i * CityLayout.CellSize, 0, j * CityLayout.CellSize)
end

-- Which block (i, j) is closest to a world position
function CityLayout.GetBlockAt(position)
	local cell = CityLayout.CellSize
	return math.floor(position.X / cell + 0.5), math.floor(position.Z / cell + 0.5)
end

-- Which district block (i, j) belongs to
function CityLayout.GetDistrict(i, j)
	local radius = MAP.GridRadius
	if math.abs(i) > radius or math.abs(j) > radius then
		return "Outskirts"
	end
	local row = MAP.DistrictGrid[j + radius + 1]
	local letter = row and string.sub(row, i + radius + 1, i + radius + 1)
	return LETTERS[letter] or "Prairie"
end

function CityLayout.GetDistrictAt(position)
	-- The towns outside Dallas (and the highways to them) come first
	local town = TownData.GetTownAt(position)
	if town then
		return town
	end
	local i, j = CityLayout.GetBlockAt(position)
	return CityLayout.GetDistrict(i, j)
end

-- Is block (i, j) reserved for player plots?
function CityLayout.IsPlotBlock(i, j)
	for _, block in MAP.PlotBlocks do
		if block.X == i and block.Y == j then
			return true
		end
	end
	return false
end

-- Can people walk around this block's sidewalk? (not the river)
function CityLayout.IsWalkable(i, j)
	return CityLayout.GetDistrict(i, j) ~= "River"
end

-- Every plot spot in the city: { Id, Position (ground level), RoadSide (+1 or -1 on Z) }
function CityLayout.GetPlotSlots()
	local slots = {}
	local interior = MAP.BlockSize - 2 * MAP.SidewalkWidth
	local perSide = Config.Plots.PerSide
	local lotSize = interior / perSide

	for _, block in MAP.PlotBlocks do
		local center = CityLayout.GetBlockCenter(block.X, block.Y)
		for a = 0, perSide - 1 do
			for b = 0, perSide - 1 do
				local x = center.X - interior / 2 + lotSize * (a + 0.5)
				local z = center.Z - interior / 2 + lotSize * (b + 0.5)
				table.insert(slots, {
					Id = #slots + 1,
					Position = Vector3.new(x, CityLayout.GroundTop, z),
					RoadSide = if z >= center.Z then 1 else -1,
				})
			end
		end
	end
	return slots
end

-- The center line of every road (same list for X and Z)
function CityLayout.RoadLines()
	local lines = {}
	for k = -MAP.GridRadius - 1, MAP.GridRadius do
		table.insert(lines, (k + 0.5) * CityLayout.CellSize)
	end
	return lines
end

-- Town names and taglines (from TownData)
for _, town in TownData.Towns do
	CityLayout.DisplayNames[town.Id] = town.Name
	CityLayout.Taglines[town.Id] = town.Tagline
end

return CityLayout
