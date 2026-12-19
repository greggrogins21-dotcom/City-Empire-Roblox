-- MapService
-- Location: ServerScriptService > Services > MapService (ModuleScript)
-- Builds the whole city when the server starts: roads, sidewalks, street lamps, trees,
-- skyscrapers, shops with signs, houses, warehouses, parks, City Hall and the plaza.
-- Uses a fixed "seed", so the city looks the same every time.
-- To change the city's size or layout, edit Config.Map (not this file).

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local CityLayout = require(Shared:WaitForChild("CityLayout"))
local BusinessModels = require(Shared:WaitForChild("BusinessModels"))
local CarModels = require(Shared:WaitForChild("CarModels"))

local MapService = {}

local MAP = Config.Map
local GROUND_TOP = CityLayout.GroundTop -- top of the sidewalks
local LOT_TOP = GROUND_TOP + 0.1 -- top of the ground inside the sidewalks
local HALF = MAP.BlockSize / 2
local INNER = HALF - MAP.SidewalkWidth -- half-size of the area inside the sidewalks
local CURB = HALF - 1.2 -- trees and street lamps stand here, next to the road

----------------------------------------------------------------------
-- Looks
----------------------------------------------------------------------
local SIDEWALK_COLOR = Color3.fromRGB(178, 176, 170)
local GRASS_COLOR = Color3.fromRGB(96, 150, 72)
local WOOD_COLOR = Color3.fromRGB(120, 85, 55)

local DRY_GRASS = Color3.fromRGB(176, 160, 102)
local LOT_STYLES = {
	Plaza = { Color = Color3.fromRGB(214, 208, 196), Material = Enum.Material.Pavement },
	Downtown = { Color = Color3.fromRGB(150, 150, 155), Material = Enum.Material.Concrete },
	DeepEllum = { Color = Color3.fromRGB(120, 95, 85), Material = Enum.Material.Brick },
	Uptown = { Color = Color3.fromRGB(190, 185, 175), Material = Enum.Material.Pavement },
	Highland = { Color = Color3.fromRGB(80, 150, 60), Material = Enum.Material.Grass },
	Suburbs = { Color = GRASS_COLOR, Material = Enum.Material.Grass },
	Southside = { Color = Color3.fromRGB(130, 135, 95), Material = Enum.Material.Grass },
	Industrial = { Color = Color3.fromRGB(95, 93, 90), Material = Enum.Material.Asphalt },
	FairGrounds = { Color = Color3.fromRGB(200, 185, 150), Material = Enum.Material.Sand },
	Park = { Color = GRASS_COLOR, Material = Enum.Material.Grass },
	River = { Color = Color3.fromRGB(110, 140, 80), Material = Enum.Material.Grass },
	Prairie = { Color = DRY_GRASS, Material = Enum.Material.Grass },
	EmpireRow = { Color = GRASS_COLOR, Material = Enum.Material.Grass },
}

local TOWER_CORE_COLORS = {
	Color3.fromRGB(190, 190, 195),
	Color3.fromRGB(120, 125, 135),
	Color3.fromRGB(215, 205, 190),
	Color3.fromRGB(80, 85, 95),
}
local TOWER_GLASS_COLORS = {
	Color3.fromRGB(70, 110, 150),
	Color3.fromRGB(60, 90, 110),
	Color3.fromRGB(110, 140, 160),
	Color3.fromRGB(45, 60, 80),
}
local SHOP_WALL_COLORS = {
	Color3.fromRGB(165, 95, 70),
	Color3.fromRGB(205, 190, 160),
	Color3.fromRGB(140, 150, 160),
	Color3.fromRGB(180, 80, 70),
	Color3.fromRGB(120, 140, 110),
}
local AWNING_COLORS = {
	Color3.fromRGB(200, 50, 50),
	Color3.fromRGB(40, 120, 70),
	Color3.fromRGB(40, 80, 160),
	Color3.fromRGB(230, 160, 30),
	Color3.fromRGB(120, 50, 130),
}
local SIGN_TEXT_COLORS = {
	Color3.fromRGB(255, 220, 90),
	Color3.fromRGB(255, 255, 255),
	Color3.fromRGB(120, 230, 255),
	Color3.fromRGB(255, 130, 130),
}
local HOUSE_WALL_COLORS = {
	Color3.fromRGB(240, 230, 205),
	Color3.fromRGB(200, 220, 235),
	Color3.fromRGB(240, 205, 190),
	Color3.fromRGB(215, 232, 200),
	Color3.fromRGB(235, 235, 235),
}
local HOUSE_ROOF_COLORS = {
	Color3.fromRGB(110, 60, 50),
	Color3.fromRGB(60, 65, 75),
	Color3.fromRGB(90, 70, 55),
}
local WAREHOUSE_COLORS = {
	Color3.fromRGB(120, 125, 130),
	Color3.fromRGB(150, 140, 120),
	Color3.fromRGB(100, 110, 115),
}
local CONTAINER_COLORS = {
	Color3.fromRGB(170, 50, 40),
	Color3.fromRGB(40, 90, 150),
	Color3.fromRGB(50, 120, 70),
	Color3.fromRGB(210, 120, 30),
}
local LEAF_COLORS = {
	Color3.fromRGB(70, 130, 55),
	Color3.fromRGB(85, 145, 60),
	Color3.fromRGB(60, 115, 50),
}
local FLOWER_COLORS = {
	Color3.fromRGB(230, 80, 120),
	Color3.fromRGB(250, 200, 60),
	Color3.fromRGB(160, 90, 220),
	Color3.fromRGB(250, 250, 250),
}

-- Shop names: Dallas flavor, all made up (no real brands)
local STORE_SETS = {
	DeepEllum = {
		"Ellum Records", "The Blue Note Room", "Two-Step Tattoo", "Big D BBQ", "Kolache Korner",
		"Neon Armadillo", "Ellum Vintage", "Hot Chicken Shack", "Mural Coffee Co.", "Rattlesnake Lounge",
		"Live Music Hall", "Pecan Street Pizza", "Iron Longhorn Gym", "Pixel Palace Arcade",
	},
	Uptown = {
		"Uptown Steakhouse", "Bluebonnet Boutique", "McKinney Ave Jewelers", "Sky Lounge",
		"Golden Spur Spa", "Lone Star Luxury", "Cowtown Boots Co.", "Magnolia Bistro",
		"Uptown Fitness Club", "The Crescent Hotel",
	},
	Southside = {
		"Lone Star Mart", "Southside Market", "Lone Star Outfitters", "Quick Cash Loans", "Wing Shack",
		"Trinity Tires", "Fresh Cuts Barber", "Taqueria El Sol", "Corner Laundromat", "Southside Fried Fish",
		"Southside Boxing Gym",
	},
	Downtown = {
		"Reunion Diner", "Big D Bank", "Longhorn Grill", "Red River Pharmacy", "Tex-Mex Express",
		"Lone Star Grand Hotel", "Big D Cinema",
	},
}

local rng = Random.new(MAP.Seed)
local partCount = 0
local storeIndex = 0 -- rotates through each district's shop names

----------------------------------------------------------------------
-- Small helpers
----------------------------------------------------------------------
local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

local function finishPart(part, name, size, where, color, material, parent, extra)
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = if typeof(where) == "Vector3" then CFrame.new(where) else where
	part.Color = color
	part.Material = material
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if extra then
		for property, value in extra do
			part[property] = value
		end
	end
	part.Parent = parent
	partCount += 1
	return part
end

-- where = a Vector3 position or a full CFrame. extra = optional table of other properties.
local function makePart(name, size, where, color, material, parent, extra)
	return finishPart(Instance.new("Part"), name, size, where, color, material, parent, extra)
end

local function makeWedge(name, size, where, color, material, parent)
	return finishPart(Instance.new("WedgePart"), name, size, where, color, material, parent)
end

-- A cylinder standing upright
local function makePillar(name, height, diameter, groundPosition, color, material, parent, extra)
	local where = CFrame.new(groundPosition + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, 0, math.rad(90))
	local part = makePart(name, Vector3.new(height, diameter, diameter), where, color, material, parent, extra)
	part.Shape = Enum.PartType.Cylinder
	return part
end

local function makeFolder(name, parent)
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

-- Which way a building should face, based on where its lot sits in the block
local function facingFromOffset(offsetX, offsetZ)
	if math.abs(offsetZ) >= math.abs(offsetX) and math.abs(offsetZ) > 1 then
		return Vector3.new(0, 0, math.sign(offsetZ))
	elseif math.abs(offsetX) > 1 then
		return Vector3.new(math.sign(offsetX), 0, 0)
	end
	return nil -- the middle lot of the block
end

-- The SurfaceGui face that points in direction 'dir'
local function faceFor(dir)
	if dir.Z > 0.5 then
		return Enum.NormalId.Back
	elseif dir.Z < -0.5 then
		return Enum.NormalId.Front
	elseif dir.X > 0.5 then
		return Enum.NormalId.Right
	end
	return Enum.NormalId.Left
end

-- How wide the front of a building is (building = { X, Z, W, D })
local function faceWidth(building, dir)
	return if dir.X ~= 0 then building.D else building.W
end

-- A direction along the front of the building (sideways)
local function alongFace(dir)
	return if dir.X ~= 0 then Vector3.new(0, 0, 1) else Vector3.new(1, 0, 0)
end

-- Places a flat piece (door, window, sign...) on the front of a building
local function facadePart(name, building, dir, width, height, centerY, thickness, color, material, parent, sideOffset)
	local half = if dir.X ~= 0 then building.W / 2 else building.D / 2
	local position = Vector3.new(building.X, centerY, building.Z)
		+ dir * (half + thickness / 2)
		+ alongFace(dir) * (sideOffset or 0)
	local size = if dir.X ~= 0 then Vector3.new(thickness, height, width) else Vector3.new(width, height, thickness)
	return makePart(name, size, position, color, material, parent)
end


----------------------------------------------------------------------
-- Neighborhood details (their own random numbers, so the city layout never shifts)
----------------------------------------------------------------------
local detailRng = Random.new(MAP.Seed + 999)
local function dpick(list)
	return list[detailRng:NextInteger(1, #list)]
end
local function chance(p)
	return detailRng:NextNumber() < p
end

local GOLD = Color3.fromRGB(225, 185, 80)
local CAR_PAINT = { Color3.fromRGB(200, 40, 45), Color3.fromRGB(40, 70, 150), Color3.fromRGB(235, 235, 240), Color3.fromRGB(25, 25, 30), Color3.fromRGB(120, 125, 130), Color3.fromRGB(60, 110, 70), Color3.fromRGB(150, 110, 70) }
local LUXURY_PAINT = { Color3.fromRGB(15, 15, 18), Color3.fromRGB(245, 245, 248), Color3.fromRGB(190, 20, 30), Color3.fromRGB(30, 50, 110), Color3.fromRGB(210, 180, 90) }

-- A parked car (anchored). cframe = where the car sits on the ground, facing its LookVector.
local function parkedCar(folder, spec, cframe)
	local model = Instance.new("Model")
	model.Name = "ParkedCar"
	CarModels.Build(spec, model, nil, cframe, true)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.CanCollide = part.Name == "Body"
			part.CanTouch = false
			partCount += 1
		end
	end
	model.Parent = folder
	return model
end

-- An old car up on cinder blocks: no wheels, faded paint
local function junkCar(folder, cframe)
	local car = parkedCar(folder, { Id = "Junk", Style = "Hatch", Size = Vector3.new(6, 2.2, 11), Color = dpick({ Color3.fromRGB(120, 80, 55), Color3.fromRGB(110, 120, 110), Color3.fromRGB(140, 60, 50) }) }, cframe + Vector3.new(0, 0.3, 0))
	for _, part in car:GetDescendants() do
		if part:IsA("BasePart") and (part.Name == "Tire" or part.Name == "Rim" or part.Name == "Hub") then
			part:Destroy()
		elseif part:IsA("BasePart") then
			part.Material = if part.Material == Enum.Material.Glass then Enum.Material.Glass else Enum.Material.CorrodedMetal
		end
	end
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			makePart("CinderBlock", Vector3.new(1.2, 1.4, 1.2), cframe * CFrame.new(sx * 2, 0.7, sz * 3.2), Color3.fromRGB(150, 150, 150), Enum.Material.Concrete, folder)
		end
	end
end

local function trashCan(folder, position)
	makePillar("TrashCan", 2.4, 1.6, position, dpick({ Color3.fromRGB(40, 80, 45), Color3.fromRGB(50, 60, 90), Color3.fromRGB(70, 70, 75) }), Enum.Material.SmoothPlastic, folder)
	makePart("TrashLid", Vector3.new(1.8, 0.2, 1.8), position + Vector3.new(0, 2.5, 0), Color3.fromRGB(40, 40, 44), Enum.Material.SmoothPlastic, folder)
end

local function dumpster(folder, cframe)
	makePart("Dumpster", Vector3.new(7, 4, 4), cframe * CFrame.new(0, 2, 0), dpick({ Color3.fromRGB(40, 90, 50), Color3.fromRGB(40, 60, 120) }), Enum.Material.CorrodedMetal, folder)
	makePart("DumpsterLid", Vector3.new(7.2, 0.3, 4.2), cframe * CFrame.new(0, 4.15, 0) * CFrame.Angles(math.rad(-8), 0, 0), Color3.fromRGB(30, 30, 32), Enum.Material.Plastic, folder)
	for i = 1, detailRng:NextInteger(2, 4) do
		makePart("TrashBag", Vector3.new(1.6, 1.4, 1.6), cframe * CFrame.new(-3 + i * 1.6, 0.7, 2.8), Color3.fromRGB(20, 20, 22), Enum.Material.Plastic, folder, { Shape = Enum.PartType.Ball })
	end
end

local function burnBarrel(folder, position)
	makePillar("Barrel", 3, 2, position, Color3.fromRGB(90, 50, 35), Enum.Material.CorrodedMetal, folder)
	local fire = makePart("BarrelFire", Vector3.new(1.4, 1.2, 1.4), position + Vector3.new(0, 3.4, 0), Color3.fromRGB(255, 120, 30), Enum.Material.Neon, folder, { CanCollide = false })
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 140, 60)
	light.Range = 14
	light.Brightness = 1.2
	light.Parent = fire
end

local GRAFFITI = { "BIG D", "SOUTHSIDE", "RRK", "DALLAS 214", "LONE STAR", "KINGS", "TX", "2 STEP" }
local function graffiti(folder, cframe, width)
	local wall = makePart("Graffiti", Vector3.new(width, 3.2, 0.1), cframe, Color3.fromRGB(255, 255, 255), Enum.Material.SmoothPlastic, folder, { Transparency = 1, CanCollide = false })
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 25
		gui.Parent = wall
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Text = dpick(GRAFFITI)
		label.TextColor3 = dpick({ Color3.fromRGB(255, 70, 160), Color3.fromRGB(60, 220, 255), Color3.fromRGB(255, 220, 40), Color3.fromRGB(120, 255, 90), Color3.fromRGB(255, 120, 40) })
		label.TextStrokeTransparency = 0
		label.TextStrokeColor3 = Color3.fromRGB(20, 20, 20)
		label.Font = dpick({ Enum.Font.FredokaOne, Enum.Font.LuckiestGuy, Enum.Font.PermanentMarker, Enum.Font.Bangers })
		label.TextScaled = true
		label.Rotation = detailRng:NextNumber(-8, 8)
		label.Parent = gui
	end
end

-- Cone-shaped topiary bush (stacked cylinders)
local function topiary(folder, position, height)
	makePillar("TopiaryPot", 1.6, 2.6, position, Color3.fromRGB(230, 225, 215), Enum.Material.Marble, folder)
	for k = 0, 3 do
		local size = (4 - k) * 0.85
		makePillar("Topiary", height / 4, size, position + Vector3.new(0, 1.6 + k * height / 4, 0), Color3.fromRGB(45, 110, 50), Enum.Material.Grass, folder)
	end
end

local function lounger(folder, cframe)
	makePart("Lounger", Vector3.new(2.4, 0.5, 6), cframe * CFrame.new(0, 1, 0), Color3.fromRGB(245, 245, 245), Enum.Material.Fabric, folder)
	makePart("LoungerBack", Vector3.new(2.4, 0.5, 2.4), cframe * CFrame.new(0, 1.7, 2.6) * CFrame.Angles(math.rad(40), 0, 0), Color3.fromRGB(245, 245, 245), Enum.Material.Fabric, folder)
	for _, sz in { -2.6, 2.4 } do
		makePart("LoungerLeg", Vector3.new(2.2, 0.8, 0.3), cframe * CFrame.new(0, 0.4, sz), Color3.fromRGB(180, 180, 185), Enum.Material.Metal, folder)
	end
end

local function umbrella(folder, position, color)
	makePillar("UmbrellaPole", 7, 0.3, position, Color3.fromRGB(200, 200, 205), Enum.Material.Metal, folder)
	makePillar("UmbrellaTop", 0.6, 7, position + Vector3.new(0, 6.8, 0), color, Enum.Material.Fabric, folder)
	makePillar("UmbrellaPeak", 0.8, 3, position + Vector3.new(0, 7.3, 0), color, Enum.Material.Fabric, folder)
end

----------------------------------------------------------------------
-- Street furniture
----------------------------------------------------------------------
local function buildTree(folder, groundPosition, scale)
	scale = scale or rng:NextNumber(0.9, 1.25)
	local trunkHeight = 6 * scale
	makePillar("Trunk", trunkHeight, 1.2 * scale, groundPosition, Color3.fromRGB(105, 75, 50), Enum.Material.Wood, folder)
	local leafSize = 7 * scale
	local leaves = makePart(
		"Leaves",
		Vector3.new(leafSize, leafSize, leafSize),
		groundPosition + Vector3.new(0, trunkHeight + leafSize * 0.35, 0),
		pick(LEAF_COLORS),
		Enum.Material.Grass,
		folder
	)
	leaves.Shape = Enum.PartType.Ball
end

local function buildBush(folder, groundPosition, color)
	local size = rng:NextNumber(2.5, 3.5)
	local bush = makePart(
		"Bush",
		Vector3.new(size, size, size),
		groundPosition + Vector3.new(0, size * 0.35, 0),
		color or pick(LEAF_COLORS),
		Enum.Material.Grass,
		folder
	)
	bush.Shape = Enum.PartType.Ball
end

local function buildLamp(folder, groundPosition)
	makePillar("LampPost", 14, 0.7, groundPosition, Color3.fromRGB(45, 45, 50), Enum.Material.Metal, folder)
	makePart(
		"LampHead",
		Vector3.new(2.4, 0.6, 2.4),
		groundPosition + Vector3.new(0, 14.3, 0),
		Color3.fromRGB(255, 236, 190),
		Enum.Material.Neon,
		folder,
		{ CanCollide = false }
	)
end

-- A park bench; 'dir' is the way people sitting on it face
local function buildBench(folder, groundPosition, dir)
	local alongX = dir.Z ~= 0
	makePart(
		"BenchBase",
		if alongX then Vector3.new(4, 1.2, 1) else Vector3.new(1, 1.2, 4),
		groundPosition + Vector3.new(0, 0.6, 0),
		Color3.fromRGB(110, 110, 115),
		Enum.Material.Concrete,
		folder
	)
	makePart(
		"BenchSeat",
		if alongX then Vector3.new(5, 0.4, 1.6) else Vector3.new(1.6, 0.4, 5),
		groundPosition + Vector3.new(0, 1.4, 0),
		WOOD_COLOR,
		Enum.Material.Wood,
		folder
	)
	makePart(
		"BenchBack",
		if alongX then Vector3.new(5, 1.6, 0.3) else Vector3.new(0.3, 1.6, 5),
		groundPosition + Vector3.new(0, 2.4, 0) - dir * 0.75,
		WOOD_COLOR,
		Enum.Material.Wood,
		folder
	)
end

-- Trees along the sidewalks of a block
local function buildSidewalkTrees(folder, center)
	for _, side in { -1, 1 } do
		for _, along in { -30, 30 } do
			buildTree(folder, Vector3.new(center.X + side * CURB, GROUND_TOP, center.Z + along))
			buildTree(folder, Vector3.new(center.X + along, GROUND_TOP, center.Z + side * CURB))
		end
	end
end


----------------------------------------------------------------------
-- Street life: little details on every city sidewalk (their own random numbers, so the city
-- layout never changes): hydrants, bus stops with ads, newspaper boxes, parking meters, bike
-- racks, food carts, sidewalk chalk art, and painted art in the middle of some intersections
----------------------------------------------------------------------
local AD_LINES = {
	{ "BIG D BBQ", "Smoked low & slow since 1952", Color3.fromRGB(120, 40, 20) },
	{ "EMPIRE MOTORS", "Drive home a legend today", Color3.fromRGB(60, 30, 120) },
	{ "LONE STAR REALTY", "Your dream home is waiting", Color3.fromRGB(20, 40, 90) },
	{ "TEXAS STAR", "Ride the tallest wheel in Texas", Color3.fromRGB(200, 40, 60) },
	{ "BIG D BANK", "Your money. Safe. Since forever.", Color3.fromRGB(30, 90, 50) },
	{ "DART", "Ride the rails, skip the traffic", Color3.fromRGB(30, 90, 170) },
	{ "CLUB LONE STAR", "Open til sunrise", Color3.fromRGB(20, 20, 26) },
	{ "VOTE MAYOR PRICE", "Keep Dallas BIG", Color3.fromRGB(150, 30, 45) },
}
local CHALK = { Color3.fromRGB(255, 150, 190), Color3.fromRGB(140, 210, 255), Color3.fromRGB(255, 230, 120), Color3.fromRGB(160, 255, 160), Color3.fromRGB(220, 170, 255) }

local function adSurface(part, face, ad)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 30
	gui.LightInfluence = 0.3
	gui.Parent = part
	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = ad[3]
	bg.Parent = gui
	local title = Instance.new("TextLabel")
	title.Size = UDim2.fromScale(0.9, 0.5)
	title.Position = UDim2.fromScale(0.05, 0.1)
	title.BackgroundTransparency = 1
	title.Text = ad[1]
	title.TextColor3 = Color3.fromRGB(255, 255, 255)
	title.Font = Enum.Font.GothamBlack
	title.TextScaled = true
	title.Parent = bg
	local line = Instance.new("TextLabel")
	line.Size = UDim2.fromScale(0.9, 0.25)
	line.Position = UDim2.fromScale(0.05, 0.65)
	line.BackgroundTransparency = 1
	line.Text = ad[2]
	line.TextColor3 = Color3.fromRGB(255, 230, 150)
	line.Font = Enum.Font.GothamBold
	line.TextScaled = true
	line.Parent = bg
end

local STREET_ITEMS = {}

STREET_ITEMS.hydrant = function(folder, cf)
	local red = Color3.fromRGB(200, 35, 35)
	local body = makePart("Hydrant", Vector3.new(2.2, 1.1, 1.1), cf * CFrame.new(0, 1.1, 0) * CFrame.Angles(0, 0, math.rad(90)), red, Enum.Material.Metal, folder)
	body.Shape = Enum.PartType.Cylinder
	makePart("HydrantCap", Vector3.new(1.3, 0.5, 1.3), cf * CFrame.new(0, 2.4, 0), Color3.fromRGB(230, 200, 40), Enum.Material.Metal, folder)
	for _, sx in { -1, 1 } do
		makePart("HydrantNozzle", Vector3.new(0.5, 0.45, 0.45), cf * CFrame.new(sx * 0.75, 1.4, 0), red, Enum.Material.Metal, folder)
	end
end

STREET_ITEMS.newsBoxes = function(folder, cf)
	for k, color in { Color3.fromRGB(30, 80, 170), Color3.fromRGB(230, 190, 40), Color3.fromRGB(190, 40, 40) } do
		local x = (k - 2) * 1.8
		makePart("NewsBox", Vector3.new(1.6, 2.6, 1.4), cf * CFrame.new(x, 1.3, 0), color, Enum.Material.Metal, folder)
		makePart("NewsWindow", Vector3.new(1.1, 0.8, 0.05), cf * CFrame.new(x, 2.1, -0.72), Color3.fromRGB(220, 230, 235), Enum.Material.Glass, folder)
	end
end

STREET_ITEMS.busStop = function(folder, cf)
	local frame = Color3.fromRGB(60, 62, 70)
	makePart("ShelterRoof", Vector3.new(9, 0.4, 4), cf * CFrame.new(0, 8.2, 0.2), frame, Enum.Material.Metal, folder)
	makePart("ShelterBack", Vector3.new(9, 6.5, 0.2), cf * CFrame.new(0, 4.6, 1.9), Color3.fromRGB(190, 215, 230), Enum.Material.Glass, folder, { Transparency = 0.5 })
	for _, sx in { -1, 1 } do
		makePart("ShelterPost", Vector3.new(0.3, 8, 0.3), cf * CFrame.new(sx * 4.4, 4.2, 1.9), frame, Enum.Material.Metal, folder)
	end
	local ad = makePart("ShelterAd", Vector3.new(0.3, 6, 3.6), cf * CFrame.new(4.4, 4.6, 0.1), frame, Enum.Material.Metal, folder)
	adSurface(ad, Enum.NormalId.Left, AD_LINES[detailRng:NextInteger(1, #AD_LINES)])
	adSurface(ad, Enum.NormalId.Right, AD_LINES[detailRng:NextInteger(1, #AD_LINES)])
	makePart("ShelterBench", Vector3.new(6, 0.4, 1.4), cf * CFrame.new(-0.6, 1.8, 1.1), Color3.fromRGB(140, 100, 60), Enum.Material.Wood, folder)
	makePart("BenchLegs", Vector3.new(5.6, 1.6, 0.3), cf * CFrame.new(-0.6, 0.8, 1.3), frame, Enum.Material.Metal, folder)
	-- DART stop sign by the curb
	makePart("StopPole", Vector3.new(0.25, 9, 0.25), cf * CFrame.new(-5.6, 4.5, -2.2), Color3.fromRGB(170, 170, 175), Enum.Material.Metal, folder)
	local sign = makePart("StopSign", Vector3.new(1.8, 1.4, 0.15), cf * CFrame.new(-5.6, 8.4, -2.2), Color3.fromRGB(30, 90, 170), Enum.Material.SmoothPlastic, folder)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.Parent = sign
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Text = "DART\nBUS"
	text.TextColor3 = Color3.fromRGB(255, 255, 255)
	text.Font = Enum.Font.GothamBlack
	text.TextScaled = true
	text.Parent = gui
	local back = gui:Clone()
	back.Face = Enum.NormalId.Back
	back.Parent = sign
end

STREET_ITEMS.meters = function(folder, cf)
	for k = -1, 1 do
		makePart("MeterPost", Vector3.new(0.25, 3.4, 0.25), cf * CFrame.new(k * 6, 1.7, -2), Color3.fromRGB(80, 80, 86), Enum.Material.Metal, folder)
		makePart("MeterHead", Vector3.new(0.7, 1, 0.5), cf * CFrame.new(k * 6, 3.8, -2), Color3.fromRGB(150, 155, 160), Enum.Material.Metal, folder)
		makePart("MeterWindow", Vector3.new(0.5, 0.35, 0.05), cf * CFrame.new(k * 6, 4, -2.27), Color3.fromRGB(240, 220, 120), Enum.Material.Neon, folder)
	end
end

STREET_ITEMS.bikeRack = function(folder, cf)
	makePart("RackBase", Vector3.new(6, 0.2, 0.6), cf * CFrame.new(0, 0.1, 0), Color3.fromRGB(90, 90, 96), Enum.Material.Metal, folder)
	for k = -2, 2 do
		local loop = makePart("RackLoop", Vector3.new(0.2, 2.2, 2.2), cf * CFrame.new(k * 1.3, 1.1, 0), Color3.fromRGB(160, 165, 170), Enum.Material.Metal, folder)
		loop.Shape = Enum.PartType.Cylinder
		loop.Transparency = 0.1
	end
	if chance(0.6) then
		-- A parked bike
		local paint = dpick({ Color3.fromRGB(200, 40, 40), Color3.fromRGB(40, 120, 200), Color3.fromRGB(240, 200, 40) })
		for _, dz in { -1.4, 1.4 } do
			local wheel = makePart("BikeWheel", Vector3.new(0.15, 2, 2), cf * CFrame.new(-1.3, 1, dz) * CFrame.Angles(0, 0, 0), Color3.fromRGB(25, 25, 25), Enum.Material.Rubber, folder)
			wheel.Shape = Enum.PartType.Cylinder
		end
		makePart("BikeFrame", Vector3.new(0.15, 0.15, 2.6), cf * CFrame.new(-1.3, 1.6, 0), paint, Enum.Material.Metal, folder)
		makePart("BikeSeat", Vector3.new(0.4, 0.2, 0.8), cf * CFrame.new(-1.3, 2.3, 0.6), Color3.fromRGB(30, 30, 30), Enum.Material.Leather, folder)
		makePart("BikeBars", Vector3.new(1.4, 0.12, 0.12), cf * CFrame.new(-1.3, 2.3, -1.1), Color3.fromRGB(60, 60, 60), Enum.Material.Metal, folder)
	end
end

STREET_ITEMS.foodCart = function(folder, cf)
	local kinds = {
		{ "TACOS", Color3.fromRGB(30, 140, 90), Color3.fromRGB(255, 200, 40) },
		{ "ELOTE", Color3.fromRGB(230, 180, 40), Color3.fromRGB(200, 40, 40) },
		{ "PALETAS", Color3.fromRGB(240, 120, 170), Color3.fromRGB(255, 255, 255) },
		{ "HOT DOGS", Color3.fromRGB(200, 40, 40), Color3.fromRGB(255, 220, 60) },
	}
	local kind = kinds[detailRng:NextInteger(1, #kinds)]
	local body = makePart("CartBody", Vector3.new(5, 2.6, 2.6), cf * CFrame.new(0, 2.2, 0), kind[2], Enum.Material.SmoothPlastic, folder)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.Parent = body
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Text = kind[1]
	text.TextColor3 = kind[3]
	text.Font = Enum.Font.Bangers
	text.TextScaled = true
	text.Parent = gui
	for _, sx in { -1.8, 1.8 } do
		local wheel = makePart("CartWheel", Vector3.new(0.4, 1.6, 1.6), cf * CFrame.new(sx, 0.8, 1.35) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(30, 30, 30), Enum.Material.Rubber, folder)
		wheel.Shape = Enum.PartType.Cylinder
	end
	makePart("UmbrellaPole", Vector3.new(0.2, 5, 0.2), cf * CFrame.new(1.8, 5.5, 0), Color3.fromRGB(240, 240, 240), Enum.Material.Metal, folder)
	for k = 0, 5 do
		local angle = k / 6 * math.pi * 2
		makePart("UmbrellaPanel", Vector3.new(2.2, 0.15, 3.2), cf * CFrame.new(1.8, 8, 0) * CFrame.Angles(0, angle, 0) * CFrame.new(0, 0, 1.5) * CFrame.Angles(math.rad(20), 0, 0), if k % 2 == 0 then kind[2] else Color3.fromRGB(255, 255, 255), Enum.Material.Fabric, folder)
	end
	BusinessModels.Person(folder, cf * CFrame.new(-0.5, 0, 2.2) * CFrame.Angles(0, math.pi, 0), { Apron = Color3.fromRGB(245, 245, 240), Name = "Vendor" })
end

STREET_ITEMS.chalk = function(folder, cf)
	-- Hopscotch drawn on the sidewalk, plus a chalk doodle
	local color = dpick(CHALK)
	local layout = { { 0, 0 }, { 0, 1 }, { -0.5, 2 }, { 0.5, 2 }, { 0, 3 }, { -0.5, 4 }, { 0.5, 4 }, { 0, 5 } }
	for k, cell in layout do
		local square = makePart("Chalk", Vector3.new(1.4, 0.04, 1.4), cf * CFrame.new(cell[1] * 1.5, 0.03, -2 + cell[2] * 1.5), dpick(CHALK), Enum.Material.SmoothPlastic, folder, { CanCollide = false, Transparency = 0.25 })
		local _ = k
		local _ = square
	end
	local doodle = makePart("ChalkDoodle", Vector3.new(4, 0.04, 4), cf * CFrame.new(3.5, 0.03, 1), Color3.fromRGB(150, 150, 150), Enum.Material.SmoothPlastic, folder, { CanCollide = false, Transparency = 1 })
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.LightInfluence = 0.4
	gui.Parent = doodle
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Text = dpick({ "BIG D ♥", "Y'ALL", "☺", "★ TX ★", "HI MOM", "DALLAS" })
	text.TextColor3 = color
	text.Font = Enum.Font.PermanentMarker
	text.TextScaled = true
	text.TextTransparency = 0.15
	text.Parent = gui
end

STREET_ITEMS.planter = function(folder, cf)
	makePart("StreetPlanter", Vector3.new(5, 1.8, 2.4), cf * CFrame.new(0, 0.9, 0), Color3.fromRGB(150, 145, 138), Enum.Material.Concrete, folder)
	for k = -1, 1 do
		local flower = makePart("StreetFlowers", Vector3.new(1.6, 1.6, 1.6), cf * CFrame.new(k * 1.5, 2.2, 0), dpick({ Color3.fromRGB(230, 80, 110), Color3.fromRGB(250, 210, 60), Color3.fromRGB(170, 100, 220), Color3.fromRGB(80, 150, 70) }), Enum.Material.Grass, folder)
		flower.Shape = Enum.PartType.Ball
	end
end

STREET_ITEMS.trash = function(folder, cf)
	trashCan(folder, cf.Position)
end

local STREET_SETS = {
	Downtown = { "hydrant", "newsBoxes", "busStop", "meters", "meters", "planter", "trash", "foodCart" },
	Plaza = { "busStop", "planter", "foodCart", "chalk", "newsBoxes", "hydrant" },
	DeepEllum = { "hydrant", "bikeRack", "bikeRack", "chalk", "foodCart", "newsBoxes", "trash", "busStop" },
	Uptown = { "planter", "planter", "meters", "bikeRack", "busStop", "hydrant", "newsBoxes" },
	Southside = { "hydrant", "trash", "chalk", "chalk", "foodCart", "busStop", "bikeRack" },
	Industrial = { "hydrant", "trash", "busStop" },
	Suburbs = { "hydrant", "chalk", "bikeRack" },
	Highland = { "hydrant", "planter" },
}

-- Painted art in the middle of an intersection (a big Texas star or a colorful ring)
local function intersectionArt(folder, center)
	local y = 0.21
	if chance(0.5) then
		local disc = makePart("StreetArtDisc", Vector3.new(0.02, 22, 22), CFrame.new(center.X, y, center.Z) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(30, 60, 140), Enum.Material.SmoothPlastic, folder, { CanCollide = false })
		disc.Shape = Enum.PartType.Cylinder
		local ring = makePart("StreetArtRing", Vector3.new(0.025, 18, 18), CFrame.new(center.X, y + 0.002, center.Z) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(240, 240, 240), Enum.Material.SmoothPlastic, folder, { CanCollide = false })
		ring.Shape = Enum.PartType.Cylinder
		local inner = makePart("StreetArtInner", Vector3.new(0.03, 16.5, 16.5), CFrame.new(center.X, y + 0.004, center.Z) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(190, 30, 45), Enum.Material.SmoothPlastic, folder, { CanCollide = false })
		inner.Shape = Enum.PartType.Cylinder
		for n = 0, 4 do
			makePart("StreetArtStar", Vector3.new(2.4, 0.035, 7.5), CFrame.new(center.X, y + 0.008, center.Z) * CFrame.Angles(0, n / 5 * math.pi * 2, 0) * CFrame.new(0, 0, -3.4), Color3.fromRGB(245, 245, 245), Enum.Material.SmoothPlastic, folder, { CanCollide = false })
		end
	else
		local colors = { Color3.fromRGB(230, 60, 60), Color3.fromRGB(240, 150, 40), Color3.fromRGB(240, 220, 60), Color3.fromRGB(70, 180, 90), Color3.fromRGB(60, 120, 220), Color3.fromRGB(150, 80, 200) }
		for k, color in colors do
			local radius = 12 - k * 1.6
			local band = makePart("StreetArtBand", Vector3.new(0.02 + k * 0.003, radius * 2, radius * 2), CFrame.new(center.X, y + k * 0.003, center.Z) * CFrame.Angles(0, 0, math.rad(90)), color, Enum.Material.SmoothPlastic, folder, { CanCollide = false })
			band.Shape = Enum.PartType.Cylinder
		end
	end
end

local function streetLife(folder, center, district, i, j)
	local set = STREET_SETS[district]
	if not set then
		return
	end
	local spots = { -50, -42, -18, -8, 8, 18, 42, 50 }
	for _, normal in { Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0), Vector3.new(0, 0, 1), Vector3.new(0, 0, -1) } do
		local along = Vector3.new(-normal.Z, 0, normal.X)
		local count = detailRng:NextInteger(1, 2)
		local used = {}
		for _ = 1, count do
			local slot = detailRng:NextInteger(1, #spots)
			if not used[slot] then
				used[slot] = true
				local kind = set[detailRng:NextInteger(1, #set)]
				local offset = spots[slot]
				local base = Vector3.new(center.X, GROUND_TOP, center.Z) + normal * 65 + along * offset
				if kind == "foodCart" or kind == "busStop" then
					-- These need the full sidewalk: keep them away from the trees and the block corners
					offset = math.clamp(offset, -45, 45)
					if math.abs(math.abs(offset) - 30) < 9 then
						offset = if offset > 0 then 14 else -14
					end
					base = Vector3.new(center.X, GROUND_TOP, center.Z) + normal * 65 + along * offset
				end
				-- Items face the road
				local cf = CFrame.lookAt(base, base + normal)
				STREET_ITEMS[kind](folder, cf)
			end
		end
	end
	-- Painted art in the intersection at this block's south-east corner
	if (district == "DeepEllum" or district == "Downtown" or district == "Uptown" or district == "Plaza" or district == "Southside") and chance(0.35) then
		intersectionArt(folder, Vector3.new(center.X + CityLayout.CellSize / 2, 0, center.Z + CityLayout.CellSize / 2))
	end
	local _ = i
	local _ = j
end

----------------------------------------------------------------------
-- Roads
----------------------------------------------------------------------
local function buildRoads(mapFolder)
	local roads = makeFolder("Roads", mapFolder)
	local cell = CityLayout.CellSize
	local halfExtent = MAP.GridRadius * cell + HALF + MAP.RoadWidth

	makePart(
		"Asphalt",
		Vector3.new(halfExtent * 2, 0.4, halfExtent * 2),
		Vector3.new(0, 0, 0),
		Color3.fromRGB(45, 45, 50),
		Enum.Material.Asphalt,
		roads
	)

	-- Yellow center lines
	local lineColor = Color3.fromRGB(230, 200, 60)
	local lineLength = MAP.BlockSize - 10
	for k = -MAP.GridRadius - 1, MAP.GridRadius do
		local roadCenter = (k + 0.5) * cell
		for b = -MAP.GridRadius, MAP.GridRadius do
			local segmentCenter = b * cell
			makePart(
				"LaneLine",
				Vector3.new(0.6, 0.05, lineLength),
				Vector3.new(roadCenter, 0.225, segmentCenter),
				lineColor,
				Enum.Material.SmoothPlastic,
				roads,
				{ CanCollide = false }
			)
			makePart(
				"LaneLine",
				Vector3.new(lineLength, 0.05, 0.6),
				Vector3.new(segmentCenter, 0.225, roadCenter),
				lineColor,
				Enum.Material.SmoothPlastic,
				roads,
				{ CanCollide = false }
			)
		end
	end

	-- Zebra crosswalks at the four crossroads around City Plaza
	local stripeColor = Color3.fromRGB(235, 235, 235)
	for _, corner in { Vector2.new(-1, -1), Vector2.new(-1, 1), Vector2.new(1, -1), Vector2.new(1, 1) } do
		local crossX, crossZ = corner.X * cell / 2, corner.Y * cell / 2
		for _, offset in { -12, -8, -4, 4, 8, 12 } do
			for _, side in { -1, 1 } do
				makePart(
					"Crosswalk",
					Vector3.new(1.6, 0.05, 6),
					Vector3.new(crossX + offset, 0.225, crossZ + side * 19),
					stripeColor,
					Enum.Material.SmoothPlastic,
					roads,
					{ CanCollide = false }
				)
				makePart(
					"Crosswalk",
					Vector3.new(6, 0.05, 1.6),
					Vector3.new(crossX + side * 19, 0.225, crossZ + offset),
					stripeColor,
					Enum.Material.SmoothPlastic,
					roads,
					{ CanCollide = false }
				)
			end
		end
	end
end

----------------------------------------------------------------------
-- Buildings
----------------------------------------------------------------------
-- Downtown skyscraper: concrete core wrapped in bands of glass windows
-- Labels a shop door so InteriorService can turn it into an entrance
local function tagDoor(door, storeName, dir)
	door:SetAttribute("StoreName", storeName)
	door:SetAttribute("OutX", dir.X)
	door:SetAttribute("OutZ", dir.Z)
	door:SetAttribute("District", CityLayout.GetDistrictAt(door.Position))
end

-- Runs a builder into a throwaway folder and deletes it. Used on blocks where LandmarkService
-- puts a landmark: the random numbers get used up exactly as before, so the rest of the city
-- comes out identical.
local function scratch(builder, ...)
	local folder = Instance.new("Folder")
	builder(folder, ...)
	folder:Destroy()
end

-- Extra detail on every downtown tower (uses its own random numbers, so the city layout never changes):
-- vertical metal fins, a lit crown, rooftop AC units and water tanks, and a helipad on the tallest ones
local CROWN_COLORS = { Color3.fromRGB(120, 200, 255), Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 200, 90), Color3.fromRGB(150, 255, 200) }
local function towerDetails(folder, x, z, w, d, height)
	local top = LOT_TOP + height
	local fin = Color3.fromRGB(70, 75, 85)
	-- Fins up the faces (2 per face) from the lobby to the roof
	for _, along in { -1, 1 } do
		for _, side in { -1, 1 } do
			makePart("Fin", Vector3.new(0.8, height - 10, 0.8), Vector3.new(x + along * w * 0.22, LOT_TOP + 10 + (height - 10) / 2, z + side * (d / 2 + 0.4)), fin, Enum.Material.Metal, folder)
			makePart("Fin", Vector3.new(0.8, height - 10, 0.8), Vector3.new(x + side * (w / 2 + 0.4), LOT_TOP + 10 + (height - 10) / 2, z + along * d * 0.22), fin, Enum.Material.Metal, folder)
		end
	end
	-- Corner pillars
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			makePart("CornerPillar", Vector3.new(1.4, height, 1.4), Vector3.new(x + sx * (w / 2 + 0.2), LOT_TOP + height / 2, z + sz * (d / 2 + 0.2)), Color3.fromRGB(55, 58, 66), Enum.Material.Metal, folder)
		end
	end
	-- Glowing crown band near the top (lights up the skyline at night)
	if chance(0.6) then
		makePart("CrownLight", Vector3.new(w + 1.2, 0.6, d + 1.2), Vector3.new(x, top - 3, z), dpick(CROWN_COLORS), Enum.Material.Neon, folder)
	end
	-- Rooftop equipment
	for k = 1, detailRng:NextInteger(1, 3) do
		local spot = Vector3.new(x + detailRng:NextNumber(-w * 0.3, w * 0.3), top + 2.5, z + detailRng:NextNumber(-d * 0.3, d * 0.3))
		if (spot - Vector3.new(x, spot.Y, z)).Magnitude > w * 0.22 then
			makePart("ACUnit", Vector3.new(3, 2.2, 3), spot, Color3.fromRGB(170, 172, 175), Enum.Material.DiamondPlate, folder)
			local fan = makePart("ACFan", Vector3.new(0.2, 2.2, 2.2), CFrame.new(spot + Vector3.new(0, 1.2, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(60, 60, 64), Enum.Material.Metal, folder)
			fan.Shape = Enum.PartType.Cylinder
		end
		local _ = k
	end
	if chance(0.45) then
		local tank = Vector3.new(x - w * 0.3, top + 1.5, z + d * 0.28)
		for _, dx in { -1.2, 1.2 } do
			makePart("TankLeg", Vector3.new(0.4, 4, 0.4), tank + Vector3.new(dx, 1.5, 0), Color3.fromRGB(80, 70, 60), Enum.Material.Metal, folder)
		end
		local body = makePart("WaterTank", Vector3.new(5, 4.5, 4.5), CFrame.new(tank + Vector3.new(0, 5.5, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(140, 100, 70), Enum.Material.WoodPlanks, folder)
		body.Shape = Enum.PartType.Cylinder
		local cap = makePart("TankCap", Vector3.new(1.6, 4.8, 4.8), CFrame.new(tank + Vector3.new(0, 8.4, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(70, 60, 55), Enum.Material.Metal, folder)
		cap.Shape = Enum.PartType.Cylinder
	end
	if height >= 150 and height < 180 and chance(0.6) then
		-- Helipad (the 180+ towers have an antenna instead)
		local pad = makePart("Helipad", Vector3.new(0.4, w * 0.5, w * 0.5), CFrame.new(x, top + 5.8, z) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(45, 48, 52), Enum.Material.Asphalt, folder)
		pad.Shape = Enum.PartType.Cylinder
		makePart("HelipadRing", Vector3.new(0.42, w * 0.5 - 2, w * 0.5 - 2), CFrame.new(x, top + 5.81, z) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(240, 200, 50), Enum.Material.SmoothPlastic, folder).Shape = Enum.PartType.Cylinder
		makePart("HelipadInner", Vector3.new(0.44, w * 0.5 - 3, w * 0.5 - 3), CFrame.new(x, top + 5.82, z) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(45, 48, 52), Enum.Material.Asphalt, folder).Shape = Enum.PartType.Cylinder
		for _, dx in { -2.2, 2.2 } do
			makePart("HelipadH", Vector3.new(0.9, 0.1, 6), Vector3.new(x + dx, top + 6.05, z), Color3.fromRGB(245, 245, 245), Enum.Material.SmoothPlastic, folder)
		end
		makePart("HelipadH", Vector3.new(3.5, 0.1, 0.9), Vector3.new(x, top + 6.05, z), Color3.fromRGB(245, 245, 245), Enum.Material.SmoothPlastic, folder)
		for k = 0, 7 do
			local angle = k / 8 * math.pi * 2
			makePart("HelipadLight", Vector3.new(0.6, 0.4, 0.6), Vector3.new(x + math.cos(angle) * w * 0.24, top + 6.1, z + math.sin(angle) * w * 0.24), Color3.fromRGB(80, 255, 120), Enum.Material.Neon, folder)
		end
	end
	-- Entrance planters and bollards at the base
	for _, sx in { -1, 1 } do
		makePart("Planter", Vector3.new(3, 1.6, 3), Vector3.new(x + sx * (w / 2 - 2), LOT_TOP + 0.8, z + d / 2 + 3), Color3.fromRGB(150, 150, 155), Enum.Material.Concrete, folder)
		local shrub = makePart("Shrub", Vector3.new(2.8, 2.8, 2.8), Vector3.new(x + sx * (w / 2 - 2), LOT_TOP + 2.6, z + d / 2 + 3), Color3.fromRGB(60, 120, 55), Enum.Material.Grass, folder)
		shrub.Shape = Enum.PartType.Ball
	end
end

local function buildTower(folder, x, z, w, d, dir)
	local height = rng:NextInteger(90, 220)
	local glass = pick(TOWER_GLASS_COLORS)

	makePart("Tower", Vector3.new(w, height, d), Vector3.new(x, LOT_TOP + height / 2, z), pick(TOWER_CORE_COLORS), Enum.Material.Concrete, folder)
	makePart(
		"Lobby",
		Vector3.new(w + 0.4, 9, d + 0.4),
		Vector3.new(x, LOT_TOP + 4.5, z),
		Color3.fromRGB(35, 45, 55),
		Enum.Material.Glass,
		folder,
		{ Reflectance = 0.1 }
	)

	local y = 13
	while y + 7 <= height - 5 do
		makePart(
			"Windows",
			Vector3.new(w + 0.3, 7, d + 0.3),
			Vector3.new(x, LOT_TOP + y + 3.5, z),
			glass,
			Enum.Material.Glass,
			folder,
			{ Reflectance = 0.25 }
		)
		y += 12
	end

	-- Ground-floor business with a revolving-style door and a gold sign (bank, diner, pharmacy...)
	if dir then
		local building = { X = x, Z = z, W = w + 0.4, D = d + 0.4 }
		storeIndex += 1
		local storeName = STORE_SETS.Downtown[(storeIndex - 1) % #STORE_SETS.Downtown + 1]
		local door = facadePart("Door", building, dir, 5, 8, LOT_TOP + 4, 0.8, Color3.fromRGB(150, 190, 210), Enum.Material.Glass, folder)
		facadePart("DoorFrame", building, dir, 6, 0.6, LOT_TOP + 8.3, 1, Color3.fromRGB(200, 170, 90), Enum.Material.Metal, folder)
		facadePart("Canopy", building, dir, 12, 0.6, LOT_TOP + 9.6, 5, Color3.fromRGB(30, 35, 45), Enum.Material.Metal, folder)
		local sign = facadePart("Sign", building, dir, 16, 2.2, LOT_TOP + 11.4, 0.5, Color3.fromRGB(25, 28, 35), Enum.Material.SmoothPlastic, folder)
		sign.Name = "Sign_" .. storeName
		local gui = Instance.new("SurfaceGui")
		gui.Face = faceFor(dir)
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 30
		gui.Parent = sign
		local text = Instance.new("TextLabel")
		text.Size = UDim2.fromScale(1, 1)
		text.BackgroundTransparency = 1
		text.Text = storeName
		text.TextColor3 = Color3.fromRGB(240, 200, 90)
		text.Font = Enum.Font.GothamBlack
		text.TextScaled = true
		text.Parent = gui
		tagDoor(door, storeName, dir)
	end

	makePart("RoofTrim", Vector3.new(w + 0.8, 1.5, d + 0.8), Vector3.new(x, LOT_TOP + height + 0.75, z), Color3.fromRGB(60, 62, 68), Enum.Material.Metal, folder)
	makePart("RoofUnit", Vector3.new(w * 0.4, 4, d * 0.4), Vector3.new(x, LOT_TOP + height + 3.5, z), Color3.fromRGB(125, 125, 130), Enum.Material.Metal, folder)

	if height >= 180 then
		local roofTop = Vector3.new(x, LOT_TOP + height + 5.5, z)
		makePillar("Antenna", 24, 0.8, roofTop, Color3.fromRGB(150, 150, 155), Enum.Material.Metal, folder)
		local beacon = makePart("Beacon", Vector3.new(1.6, 1.6, 1.6), roofTop + Vector3.new(0, 24.5, 0), Color3.fromRGB(255, 50, 50), Enum.Material.Neon, folder)
		beacon.Shape = Enum.PartType.Ball
	end
	towerDetails(folder, x, z, w, d, height)
end

-- Shop: brick building with a storefront, door, awning and a sign with the store's name
-- Painted street art on a building's side wall: a big colorful mural with a word and shapes
local MURAL_WORDS = { "DALLAS", "BIG D", "LONE STAR", "Y'ALL", "DEEP ELLUM", "TEXAS FOREVER", "HOWDY", "BIG DREAMS", "HUSTLE", "LOVE BIG D", "STAY GOLDEN", "TRINITY" }
local MURAL_FONTS = { Enum.Font.Bangers, Enum.Font.PermanentMarker, Enum.Font.LuckiestGuy, Enum.Font.FredokaOne }
local MURAL_PALETTES = {
	{ Color3.fromRGB(255, 90, 120), Color3.fromRGB(255, 200, 60) },
	{ Color3.fromRGB(40, 120, 220), Color3.fromRGB(80, 230, 200) },
	{ Color3.fromRGB(140, 60, 200), Color3.fromRGB(255, 120, 60) },
	{ Color3.fromRGB(30, 150, 90), Color3.fromRGB(250, 230, 90) },
	{ Color3.fromRGB(230, 60, 50), Color3.fromRGB(40, 60, 150) },
}
local function streetArt(folder, building, side, height)
	local wallWidth = faceWidth(building, side)
	local muralHeight = math.min(height - 5, 20)
	if wallWidth < 10 or muralHeight < 7 then
		return
	end
	local panel = facadePart("StreetArt", building, side, wallWidth - 3, muralHeight, LOT_TOP + 2.5 + muralHeight / 2, 0.15, Color3.fromRGB(255, 255, 255), Enum.Material.SmoothPlastic, folder)
	local palette = dpick(MURAL_PALETTES)
	local gui = Instance.new("SurfaceGui")
	gui.Face = faceFor(side)
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 12
	gui.LightInfluence = 0.6
	gui.Parent = panel
	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	bg.BorderSizePixel = 0
	bg.Parent = gui
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(palette[1], palette[2])
	gradient.Rotation = detailRng:NextInteger(0, 90)
	gradient.Parent = bg
	-- Big painted circles and stripes
	for _ = 1, detailRng:NextInteger(3, 6) do
		local blob = Instance.new("Frame")
		local size = detailRng:NextNumber(0.15, 0.45)
		blob.Size = UDim2.fromScale(size, size * wallWidth / muralHeight)
		blob.Position = UDim2.fromScale(detailRng:NextNumber(-0.1, 0.9), detailRng:NextNumber(-0.2, 0.8))
		blob.BackgroundColor3 = dpick({ Color3.fromRGB(255, 255, 255), Color3.fromRGB(20, 20, 30), palette[1]:Lerp(Color3.new(1, 1, 1), 0.4), palette[2]:Lerp(Color3.new(0, 0, 0), 0.3) })
		blob.BackgroundTransparency = 0.25
		blob.BorderSizePixel = 0
		blob.Parent = bg
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(1, 0)
		round.Parent = blob
	end
	local word = Instance.new("TextLabel")
	word.Size = UDim2.fromScale(0.9, 0.6)
	word.Position = UDim2.fromScale(0.05, 0.2)
	word.BackgroundTransparency = 1
	word.Text = dpick(MURAL_WORDS)
	word.TextColor3 = Color3.fromRGB(255, 255, 255)
	word.TextStrokeColor3 = Color3.fromRGB(20, 20, 30)
	word.TextStrokeTransparency = 0
	word.Font = dpick(MURAL_FONTS)
	word.TextScaled = true
	word.Rotation = detailRng:NextInteger(-6, 6)
	word.Parent = bg
	local tag = Instance.new("TextLabel")
	tag.Size = UDim2.fromScale(0.25, 0.12)
	tag.Position = UDim2.fromScale(0.72, 0.84)
	tag.BackgroundTransparency = 1
	tag.Text = dpick({ "- KENJI", "- ROSA M.", "- DEX", "- ELLUM ARTS", "- ANON" })
	tag.TextColor3 = Color3.fromRGB(20, 20, 30)
	tag.Font = Enum.Font.PermanentMarker
	tag.TextScaled = true
	tag.Parent = bg
end

local function buildShop(folder, x, z, w, d, dir, names, minHeight, maxHeight)
	names = names or STORE_SETS.Downtown
	local height = rng:NextInteger(minHeight or 24, maxHeight or 48)
	local wall = pick(SHOP_WALL_COLORS)
	local building = { X = x, Z = z, W = w, D = d }

	makePart("Shop", Vector3.new(w, height, d), Vector3.new(x, LOT_TOP + height / 2, z), wall, Enum.Material.Brick, folder)

	local y = 14
	while y + 5 <= height - 3 do
		makePart(
			"Windows",
			Vector3.new(w + 0.3, 4.5, d + 0.3),
			Vector3.new(x, LOT_TOP + y + 2.25, z),
			Color3.fromRGB(60, 80, 100),
			Enum.Material.Glass,
			folder,
			{ Reflectance = 0.15 }
		)
		y += 9
	end
	makePart("Cornice", Vector3.new(w + 1.2, 1.2, d + 1.2), Vector3.new(x, LOT_TOP + height + 0.6, z), wall:Lerp(Color3.new(0, 0, 0), 0.35), Enum.Material.Concrete, folder)

	local front = faceWidth(building, dir)
	local storefront = facadePart("Storefront", building, dir, front - 4, 7, LOT_TOP + 4.5, 0.4, Color3.fromRGB(150, 195, 215), Enum.Material.Glass, folder)
	local door = facadePart("Door", building, dir, 4, 7.6, LOT_TOP + 3.8, 0.7, Color3.fromRGB(55, 40, 30), Enum.Material.Wood, folder)
	facadePart("Awning", building, dir, front - 2, 0.5, LOT_TOP + 9, 4, pick(AWNING_COLORS), Enum.Material.Fabric, folder)
	local sign = facadePart("Sign", building, dir, math.min(front - 6, 24), 3, LOT_TOP + 11.6, 0.5, Color3.fromRGB(25, 25, 30), Enum.Material.SmoothPlastic, folder)

	storeIndex += 1
	local storeName = names[(storeIndex - 1) % #names + 1]
	sign.Name = "Sign_" .. storeName
	tagDoor(door, storeName, dir)
	storefront:SetAttribute("StoreName", storeName)

	local gui = Instance.new("SurfaceGui")
	gui.Face = faceFor(dir)
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 30
	gui.Parent = sign

	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Text = storeName
	text.TextColor3 = pick(SIGN_TEXT_COLORS)
	text.Font = Enum.Font.GothamBlack
	text.TextScaled = true
	text.Parent = gui
	-- Street art on a side wall of some shops
	if chance(0.45) then
		local side = alongFace(dir) * (if chance(0.5) then 1 else -1)
		streetArt(folder, building, side, height)
	end
	return height
end

-- House: walls, a sloped roof, a door, two windows and a tree in the front yard
local function buildHouse(folder, x, z, w, d, dir, rough)
	local wallHeight = rng:NextInteger(10, 13)
	local roofColor = pick(HOUSE_ROOF_COLORS)
	local building = { X = x, Z = z, W = w, D = d }

	makePart("House", Vector3.new(w, wallHeight, d), Vector3.new(x, LOT_TOP + wallHeight / 2, z), pick(HOUSE_WALL_COLORS), Enum.Material.SmoothPlastic, folder)

	-- Two wedges make a pointed roof; the ridge runs along the front of the house
	local roofHeight = 6
	local roofY = LOT_TOP + wallHeight + roofHeight / 2
	if dir.Z ~= 0 then
		local size = Vector3.new(w + 2, roofHeight, d / 2 + 1)
		makeWedge("Roof", size, CFrame.new(x, roofY, z - d / 4 - 0.5), roofColor, Enum.Material.Slate, folder)
		makeWedge("Roof", size, CFrame.new(x, roofY, z + d / 4 + 0.5) * CFrame.Angles(0, math.pi, 0), roofColor, Enum.Material.Slate, folder)
	else
		local size = Vector3.new(d + 2, roofHeight, w / 2 + 1)
		makeWedge("Roof", size, CFrame.new(x - w / 4 - 0.5, roofY, z) * CFrame.Angles(0, math.rad(90), 0), roofColor, Enum.Material.Slate, folder)
		makeWedge("Roof", size, CFrame.new(x + w / 4 + 0.5, roofY, z) * CFrame.Angles(0, math.rad(-90), 0), roofColor, Enum.Material.Slate, folder)
	end

	local front = faceWidth(building, dir)
	facadePart("Door", building, dir, 3.5, 7, LOT_TOP + 3.5, 0.3, Color3.fromRGB(110, 70, 45), Enum.Material.Wood, folder)
	for _, side in { -1, 1 } do
		facadePart("Window", building, dir, 3.5, 3.5, LOT_TOP + 5.5, 0.25, Color3.fromRGB(170, 210, 235), Enum.Material.Glass, folder, side * front * 0.3)
	end

	local depthHalf = if dir.X ~= 0 then w / 2 else d / 2
	local yard = Vector3.new(x, LOT_TOP, z) + dir * (depthHalf + 4) + alongFace(dir) * (front / 2 - 1.5)
	buildTree(folder, yard, rng:NextNumber(0.7, 0.9))

	-- Neighborhood details (detail random numbers only)
	local side = alongFace(dir)
	local base = Vector3.new(x, LOT_TOP, z)
	local faceCenter = base + dir * depthHalf
	local function along(a, up, deep)
		return if dir.X ~= 0 then Vector3.new(deep, up, a) else Vector3.new(a, up, deep)
	end
	local lamp = makePart("PorchLight", Vector3.new(0.6, 0.8, 0.6), faceCenter + dir * 0.4 + side * 2.6 + Vector3.new(0, 7.6, 0), Color3.fromRGB(255, 220, 160), Enum.Material.Neon, folder)
	local _ = lamp
	makePart("Doorstep", along(5, 0.6, 2.4), faceCenter + dir * 1.2 + Vector3.new(0, 0.3, 0), Color3.fromRGB(170, 165, 158), Enum.Material.Concrete, folder)
	if not rough then
		-- Tidy suburb: flower boxes, mailbox, attached garage, driveway, maybe a car and a hoop
		for _, s in { -1, 1 } do
			makePart("FlowerBox", along(4, 0.8, 0.9), faceCenter + dir * 0.6 + side * (s * front * 0.3) + Vector3.new(0, 3.4, 0), Color3.fromRGB(110, 70, 45), Enum.Material.Wood, folder)
			for k = -1, 1 do
				makePart("Flower", Vector3.new(0.6, 0.6, 0.6), faceCenter + dir * 0.6 + side * (s * front * 0.3 + k * 1.2) + Vector3.new(0, 4, 0), dpick(FLOWER_COLORS), Enum.Material.SmoothPlastic, folder, { Shape = Enum.PartType.Ball })
			end
		end
		local mailSpot = base + dir * (depthHalf + 8) - side * (front * 0.35)
		makePart("MailboxPost", Vector3.new(0.4, 3.4, 0.4), mailSpot + Vector3.new(0, 1.7, 0), Color3.fromRGB(110, 75, 50), Enum.Material.Wood, folder)
		makePart("Mailbox", along(0.9, 1, 1.8), mailSpot + Vector3.new(0, 3.7, 0), dpick({ Color3.fromRGB(30, 30, 35), Color3.fromRGB(200, 40, 40), Color3.fromRGB(240, 240, 240) }), Enum.Material.Metal, folder)
		if chance(0.65) then
			local depthSize = (if dir.X ~= 0 then w else d) * 0.75
			local garage = base + side * (front / 2 + 3.8) + dir * (depthHalf - depthSize / 2)
			makePart("Garage", along(7.2, 8, depthSize), garage + Vector3.new(0, 4, 0), Color3.fromRGB(235, 230, 220), Enum.Material.SmoothPlastic, folder)
			makePart("GarageRoof", along(7.8, 0.6, depthSize + 0.6), garage + Vector3.new(0, 8.3, 0), Color3.fromRGB(70, 65, 62), Enum.Material.Slate, folder)
			local doorFront = garage + dir * (depthSize / 2)
			makePart("GarageDoor", along(6, 6.4, 0.3), doorFront + dir * 0.1 + Vector3.new(0, 3.2, 0), Color3.fromRGB(245, 245, 245), Enum.Material.SmoothPlastic, folder)
			for k = 1, 3 do
				makePart("GarageDoorLine", along(6, 0.1, 0.35), doorFront + dir * 0.12 + Vector3.new(0, k * 1.6, 0), Color3.fromRGB(200, 200, 200), Enum.Material.SmoothPlastic, folder)
			end
			makePart("Driveway", along(6.6, 0.12, 10), doorFront + dir * 5 + Vector3.new(0, 0.06, 0), Color3.fromRGB(190, 188, 182), Enum.Material.Pavement, folder)
			if chance(0.45) then
				local spec = dpick({
					{ Id = "Sedan", Style = "Sedan", Size = Vector3.new(6.5, 2.3, 13) },
					{ Id = "SUV", Style = "SUV", Size = Vector3.new(7.2, 3, 14.5) },
					{ Id = "Truck", Style = "Truck", Size = Vector3.new(7.2, 3.1, 14.5) },
					{ Id = "Hatch", Style = "Hatch", Size = Vector3.new(6, 2.2, 11) },
				})
				spec = table.clone(spec)
				spec.Color = dpick(CAR_PAINT)
				local carSpot = doorFront + dir * 6.5
				parkedCar(folder, spec, CFrame.lookAt(carSpot, carSpot - dir))
			end
			if chance(0.3) then
				makePart("Backboard", along(3.6, 2.6, 0.2), doorFront + dir * 0.4 + Vector3.new(0, 9.6, 0), Color3.fromRGB(245, 245, 245), Enum.Material.SmoothPlastic, folder)
				makePart("Hoop", along(1.6, 0.15, 1.4), doorFront + dir * 1.2 + Vector3.new(0, 8.6, 0), Color3.fromRGB(255, 100, 30), Enum.Material.Metal, folder)
			end
			trashCan(folder, garage - dir * (depthSize / 2 - 1) + side * 4.6)
		end
		-- Front yard life: a Texas flag, garden gnomes, a kid's bike, a sprinkler or a lemonade stand
		local yardBase = base + dir * (depthHalf + 6) - side * (front * 0.18)
		local roll = detailRng:NextNumber()
		if roll < 0.25 then
			makePart("FlagPole", Vector3.new(0.3, 12, 0.3), yardBase + Vector3.new(0, 6, 0), Color3.fromRGB(220, 220, 225), Enum.Material.Metal, folder)
			makePart("FlagBlue", Vector3.new(0.1, 2.6, 1.3), yardBase + side * 0.8 + Vector3.new(0, 10.7, 0), Color3.fromRGB(30, 60, 140), Enum.Material.Fabric, folder)
			makePart("FlagWhite", Vector3.new(0.1, 1.3, 2.6), yardBase + side * 2.75 + Vector3.new(0, 11.35, 0), Color3.fromRGB(245, 245, 245), Enum.Material.Fabric, folder)
			makePart("FlagRed", Vector3.new(0.1, 1.3, 2.6), yardBase + side * 2.75 + Vector3.new(0, 10.05, 0), Color3.fromRGB(190, 30, 45), Enum.Material.Fabric, folder)
		elseif roll < 0.45 then
			for k = 0, detailRng:NextInteger(1, 3) - 1 do
				local spot = yardBase + side * (k * 1.6)
				makePart("GnomeBody", Vector3.new(0.8, 1, 0.8), spot + Vector3.new(0, 0.5, 0), dpick({ Color3.fromRGB(40, 90, 180), Color3.fromRGB(60, 150, 60) }), Enum.Material.SmoothPlastic, folder)
				makePart("GnomeFace", Vector3.new(0.6, 0.5, 0.6), spot + Vector3.new(0, 1.25, 0), Color3.fromRGB(240, 200, 170), Enum.Material.SmoothPlastic, folder)
				makePart("GnomeHat", Vector3.new(0.7, 0.9, 0.7), spot + Vector3.new(0, 1.9, 0), Color3.fromRGB(200, 30, 40), Enum.Material.SmoothPlastic, folder)
			end
		elseif roll < 0.6 then
			-- A kid's bike lying in the grass
			for _, dz in { -0.9, 0.9 } do
				local wheel = makePart("KidBikeWheel", Vector3.new(1.4, 1.4, 0.15), CFrame.new(yardBase + side * dz + Vector3.new(0, 0.15, 0)) * CFrame.Angles(math.rad(90), 0, 0), Color3.fromRGB(25, 25, 25), Enum.Material.Rubber, folder)
				wheel.Shape = Enum.PartType.Cylinder
			end
			makePart("KidBikeFrame", Vector3.new(0.15, 0.15, 1.8), CFrame.lookAt(yardBase + Vector3.new(0, 0.3, 0), yardBase + side + Vector3.new(0, 0.3, 0)), dpick({ Color3.fromRGB(230, 60, 140), Color3.fromRGB(40, 160, 220) }), Enum.Material.Metal, folder)
		elseif roll < 0.72 then
			-- Kid's lemonade stand
			makePart("KidStand", Vector3.new(3, 2.4, 1.4), yardBase + Vector3.new(0, 1.2, 0), Color3.fromRGB(200, 160, 110), Enum.Material.WoodPlanks, folder)
			local sign = makePart("KidSign", Vector3.new(3, 1, 0.1), yardBase + dir * 0.76 + Vector3.new(0, 1.6, 0), Color3.fromRGB(255, 240, 150), Enum.Material.SmoothPlastic, folder)
			local gui = Instance.new("SurfaceGui")
			gui.Face = faceFor(dir)
			gui.Parent = sign
			local text = Instance.new("TextLabel")
			text.Size = UDim2.fromScale(1, 1)
			text.BackgroundTransparency = 1
			text.Text = "LEMONADE 25¢"
			text.TextColor3 = Color3.fromRGB(200, 60, 40)
			text.Font = Enum.Font.PermanentMarker
			text.TextScaled = true
			text.Parent = gui
			makePart("KidPitcher", Vector3.new(0.6, 0.9, 0.6), yardBase + Vector3.new(0.6, 2.85, 0), Color3.fromRGB(255, 240, 120), Enum.Material.Glass, folder)
		elseif roll < 0.82 then
			makePart("Sprinkler", Vector3.new(0.4, 0.5, 0.4), yardBase + Vector3.new(0, 0.25, 0), Color3.fromRGB(60, 60, 66), Enum.Material.Metal, folder)
			makePart("SprinklerSpray", Vector3.new(3, 3, 3), yardBase + Vector3.new(0, 0.4, 0), Color3.fromRGB(190, 230, 255), Enum.Material.Glass, folder, { Transparency = 0.75, CanCollide = false, Shape = Enum.PartType.Ball })
		end
	else
		-- Rough side of town: boarded-up window, junk in the yard, satellite dish
		facadePart("Boards", building, dir, 4, 4, LOT_TOP + 5.5, 0.4, Color3.fromRGB(160, 125, 80), Enum.Material.WoodPlanks, folder, (if chance(0.5) then 1 else -1) * front * 0.3)
		local yardSpot = base + dir * (depthHalf + 5.5) + side * (front * 0.18)
		if chance(0.3) then
			junkCar(folder, CFrame.lookAt(yardSpot, yardSpot + side))
		else
			for k = 1, detailRng:NextInteger(1, 3) do
				makePart("TrashBag", Vector3.new(1.6, 1.4, 1.6), yardSpot + side * (k * 1.7) + Vector3.new(0, 0.7, 0), Color3.fromRGB(20, 20, 22), Enum.Material.Plastic, folder, { Shape = Enum.PartType.Ball })
			end
			for k = 0, detailRng:NextInteger(1, 3) do
				makePart("OldTire", Vector3.new(0.9, 2.6, 2.6), CFrame.new(yardSpot - side * 3 + Vector3.new(0, 0.45 + k * 0.9, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(25, 25, 25), Enum.Material.Rubber, folder, { Shape = Enum.PartType.Cylinder })
			end
		end
		if chance(0.2) then
			makePart("LawnCouch", along(6, 2, 2.6), base + dir * (depthHalf + 3) - side * (front * 0.25) + Vector3.new(0, 1, 0), Color3.fromRGB(120, 90, 60), Enum.Material.Fabric, folder)
		end
		if chance(0.45) then
			local dish = makePart("SatelliteDish", Vector3.new(0.4, 2.6, 2.6), CFrame.new(faceCenter + side * (front * 0.35) + Vector3.new(0, wallHeight + 1.5, 0)) * CFrame.Angles(0, math.rad(30), math.rad(70)), Color3.fromRGB(220, 220, 220), Enum.Material.Metal, folder, { Shape = Enum.PartType.Cylinder })
			local _ = dish
		end
	end
end

-- The middle lot of a residential block: a little garden
local function buildGarden(folder, x, z)
	local center = Vector3.new(x, LOT_TOP, z)
	buildTree(folder, center, 1.2)
	for _, offset in { Vector3.new(6, 0, 6), Vector3.new(-6, 0, 6), Vector3.new(6, 0, -6), Vector3.new(-6, 0, -6) } do
		buildBush(folder, center + offset, pick(FLOWER_COLORS))
	end
	buildBench(folder, center + Vector3.new(0, 0, 9), Vector3.new(0, 0, -1))
end

-- Warehouse: metal building, big loading door and shipping containers beside it
local function buildWarehouse(folder, x, z, w, d, dir)
	local height = rng:NextInteger(18, 30)
	local building = { X = x, Z = z, W = w, D = d }

	makePart("Warehouse", Vector3.new(w, height, d), Vector3.new(x, LOT_TOP + height / 2, z), pick(WAREHOUSE_COLORS), Enum.Material.Metal, folder)
	makePart("WarehouseRoof", Vector3.new(w + 1, 1, d + 1), Vector3.new(x, LOT_TOP + height + 0.5, z), Color3.fromRGB(70, 72, 75), Enum.Material.Metal, folder)

	local front = faceWidth(building, dir)
	local doorHeight = math.min(height - 4, 14)
	facadePart("LoadingDoor", building, dir, math.min(front * 0.5, 16), doorHeight, LOT_TOP + doorHeight / 2, 0.4, Color3.fromRGB(60, 62, 66), Enum.Material.DiamondPlate, folder)

	local containerSize = if dir.Z ~= 0 then Vector3.new(7, 8, 16) else Vector3.new(16, 8, 7)
	local containerSpot = Vector3.new(x, LOT_TOP + 4, z) + alongFace(dir) * (front / 2 + 4.5)
	makePart("Container", containerSize, containerSpot, pick(CONTAINER_COLORS), Enum.Material.CorrodedMetal, folder)
	if rng:NextNumber() < 0.5 then
		makePart("Container", containerSize, containerSpot + Vector3.new(0, 8, 0), pick(CONTAINER_COLORS), Enum.Material.CorrodedMetal, folder)
	end
end

-- Runs 'build' for every lot in a block. build(x, z, width, depth, facingDirection)
local function forEachLot(center, lots, fill, build)
	local lotSize = (INNER * 2) / lots
	for a = 0, lots - 1 do
		for b = 0, lots - 1 do
			local offsetX = -INNER + lotSize * (a + 0.5)
			local offsetZ = -INNER + lotSize * (b + 0.5)
			local width = lotSize * fill * rng:NextNumber(0.8, 1)
			local depth = lotSize * fill * rng:NextNumber(0.8, 1)
			build(center.X + offsetX, center.Z + offsetZ, width, depth, facingFromOffset(offsetX, offsetZ))
		end
	end
end

----------------------------------------------------------------------
-- Special blocks
----------------------------------------------------------------------
-- The center block: City Hall with columns, a fountain, benches and trees
local function buildPlaza(folder, center)
	local hall = makePart(
		"CityHall",
		Vector3.new(70, 34, 26),
		Vector3.new(center.X, GROUND_TOP + 17, center.Z - 45),
		Color3.fromRGB(230, 228, 220),
		Enum.Material.Concrete,
		folder
	)
	makePart(
		"CityHallWindows",
		Vector3.new(70.4, 5, 26.4),
		Vector3.new(center.X, GROUND_TOP + 12.5, center.Z - 45),
		Color3.fromRGB(70, 100, 130),
		Enum.Material.Glass,
		folder,
		{ Reflectance = 0.2 }
	)

	local sign = Instance.new("SurfaceGui")
	sign.Face = Enum.NormalId.Back -- the side facing the spawn point
	sign.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sign.PixelsPerStud = 20
	sign.Parent = hall

	local signText = Instance.new("TextLabel")
	signText.Size = UDim2.fromScale(1, 0.25)
	signText.Position = UDim2.fromScale(0, 0.08)
	signText.BackgroundTransparency = 1
	signText.Text = "DALLAS CITY HALL"
	signText.TextColor3 = Color3.fromRGB(40, 40, 50)
	signText.Font = Enum.Font.GothamBlack
	signText.TextScaled = true
	signText.Parent = sign

	-- Columns and a roof over the entrance
	for _, x in { -30, -18, -6, 6, 18, 30 } do
		makePillar("Column", 28, 2.4, Vector3.new(center.X + x, GROUND_TOP, center.Z - 30.5), Color3.fromRGB(240, 238, 232), Enum.Material.Marble, folder)
	end
	makePart("Portico", Vector3.new(72, 2, 6), Vector3.new(center.X, GROUND_TOP + 29, center.Z - 30.5), Color3.fromRGB(235, 232, 225), Enum.Material.Marble, folder)

	-- Fountain
	local fountainCenter = Vector3.new(center.X, GROUND_TOP, center.Z - 18)
	local basin = makePart("FountainBasin", Vector3.new(2, 20, 20), Vector3.zero, Color3.fromRGB(180, 178, 170), Enum.Material.Concrete, folder)
	basin.Shape = Enum.PartType.Cylinder
	basin.CFrame = CFrame.new(fountainCenter + Vector3.new(0, 1, 0)) * CFrame.Angles(0, 0, math.rad(90))
	local water = makePart("FountainWater", Vector3.new(2.2, 17, 17), Vector3.zero, Color3.fromRGB(60, 140, 210), Enum.Material.Glass, folder, { Transparency = 0.3, CanCollide = false })
	water.Shape = Enum.PartType.Cylinder
	water.CFrame = basin.CFrame
	makePillar("FountainSpout", 6, 1.4, fountainCenter + Vector3.new(0, 2, 0), Color3.fromRGB(190, 188, 180), Enum.Material.Marble, folder)
	makePillar("FountainJet", 3, 0.9, fountainCenter + Vector3.new(0, 8, 0), Color3.fromRGB(150, 210, 255), Enum.Material.Neon, folder, { Transparency = 0.4, CanCollide = false })

	-- Benches facing the fountain
	buildBench(folder, fountainCenter + Vector3.new(-16, 0, 0), Vector3.new(1, 0, 0))
	buildBench(folder, fountainCenter + Vector3.new(16, 0, 0), Vector3.new(-1, 0, 0))

	-- Trees in planters on the four corners of the plaza
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local spot = Vector3.new(center.X + sx * 55, GROUND_TOP, center.Z + sz * 55)
			makePart("Planter", Vector3.new(7, 1.4, 7), spot + Vector3.new(0, 0.7, 0), Color3.fromRGB(150, 145, 135), Enum.Material.Concrete, folder)
			buildTree(folder, spot + Vector3.new(0, 1.4, 0), 1.3)
			for _, offset in { Vector3.new(5, 0, 0), Vector3.new(-5, 0, 0), Vector3.new(0, 0, 5), Vector3.new(0, 0, -5) } do
				buildBush(folder, spot + offset, pick(FLOWER_COLORS))
			end
		end
	end
end

-- A park: crossing paths, a pond, trees, benches and flowers
local function buildPark(folder, center)
	local pathColor = Color3.fromRGB(205, 195, 175)
	makePart("Path", Vector3.new(INNER * 2, 0.1, 6), Vector3.new(center.X, LOT_TOP + 0.05, center.Z), pathColor, Enum.Material.Pavement, folder)
	makePart("Path", Vector3.new(6, 0.12, INNER * 2), Vector3.new(center.X, LOT_TOP + 0.06, center.Z), pathColor, Enum.Material.Pavement, folder)

	local pond = Vector3.new(center.X + 30, LOT_TOP, center.Z - 30)
	local edge = makePart("PondEdge", Vector3.new(0.6, 26, 26), Vector3.zero, Color3.fromRGB(150, 145, 135), Enum.Material.Slate, folder)
	edge.Shape = Enum.PartType.Cylinder
	edge.CFrame = CFrame.new(pond + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.rad(90))
	local water = makePart("PondWater", Vector3.new(0.62, 23, 23), Vector3.zero, Color3.fromRGB(55, 130, 190), Enum.Material.Glass, folder, { Transparency = 0.15 })
	water.Shape = Enum.PartType.Cylinder
	water.CFrame = CFrame.new(pond + Vector3.new(0, 0.32, 0)) * CFrame.Angles(0, 0, math.rad(90))

	local treeSpots = {
		Vector3.new(-40, 0, -40), Vector3.new(-22, 0, -48), Vector3.new(-48, 0, -20),
		Vector3.new(-40, 0, 40), Vector3.new(-20, 0, 48), Vector3.new(-48, 0, 22),
		Vector3.new(40, 0, 40), Vector3.new(22, 0, 48), Vector3.new(48, 0, 22), Vector3.new(12, 0, -52),
	}
	for _, offset in treeSpots do
		buildTree(folder, Vector3.new(center.X, LOT_TOP, center.Z) + offset)
	end

	buildBench(folder, Vector3.new(center.X - 25, LOT_TOP, center.Z - 6), Vector3.new(0, 0, 1))
	buildBench(folder, Vector3.new(center.X + 25, LOT_TOP, center.Z + 6), Vector3.new(0, 0, -1))
	buildBench(folder, Vector3.new(center.X - 6, LOT_TOP, center.Z + 25), Vector3.new(1, 0, 0))
	buildBench(folder, Vector3.new(center.X + 6, LOT_TOP, center.Z - 25), Vector3.new(-1, 0, 0))

	for _, offset in { Vector3.new(9, 0, 9), Vector3.new(-9, 0, 9), Vector3.new(9, 0, -9), Vector3.new(-9, 0, -9) } do
		buildBush(folder, Vector3.new(center.X, LOT_TOP, center.Z) + offset, pick(FLOWER_COLORS))
	end
end

----------------------------------------------------------------------
-- Dallas districts
----------------------------------------------------------------------
-- Colorful painted mural on the side wall of a building
local MURAL_COLORS = {
	Color3.fromRGB(240, 80, 60), Color3.fromRGB(250, 200, 50), Color3.fromRGB(60, 170, 220),
	Color3.fromRGB(150, 70, 200), Color3.fromRGB(60, 190, 120), Color3.fromRGB(250, 130, 180),
}
local function buildMural(folder, building, dir, height)
	local side = alongFace(dir)
	if rng:NextNumber() < 0.5 then
		side = -side
	end
	local wallWidth = faceWidth(building, side)
	local panels = 4
	local panelWidth = (wallWidth - 2) / panels
	for n = 1, panels do
		local offset = -wallWidth / 2 + 1 + panelWidth * (n - 0.5)
		local panelHeight = math.min(height - 4, rng:NextInteger(10, 22))
		facadePart("Mural", building, side, panelWidth, panelHeight, LOT_TOP + 2 + panelHeight / 2, 0.3, pick(MURAL_COLORS), Enum.Material.SmoothPlastic, folder, offset)
	end
end

-- Uptown: glass mid-rise with shops at street level
local function buildMidrise(folder, x, z, w, d, dir)
	local height = rng:NextInteger(50, 110)
	local building = { X = x, Z = z, W = w, D = d }
	makePart("Midrise", Vector3.new(w, height, d), Vector3.new(x, LOT_TOP + height / 2, z), Color3.fromRGB(225, 222, 215), Enum.Material.Concrete, folder)
	local glass = pick({ Color3.fromRGB(120, 170, 190), Color3.fromRGB(90, 140, 160), Color3.fromRGB(150, 180, 170) })
	local y = 12
	while y + 6 <= height - 4 do
		makePart("Windows", Vector3.new(w + 0.3, 6, d + 0.3), Vector3.new(x, LOT_TOP + y + 3, z), glass, Enum.Material.Glass, folder, { Reflectance = 0.3 })
		y += 9
	end
	makePart("RoofTrim", Vector3.new(w + 0.8, 1.2, d + 0.8), Vector3.new(x, LOT_TOP + height + 0.6, z), Color3.fromRGB(70, 70, 75), Enum.Material.Metal, folder)
	-- Rooftop terrace with a pool
	makePart("RooftopPool", Vector3.new(w * 0.45, 0.3, d * 0.3), Vector3.new(x, LOT_TOP + height + 1.3, z), Color3.fromRGB(70, 180, 230), Enum.Material.Glass, folder, { Transparency = 0.2 })
	-- Rooftop terrace: deck, loungers, umbrellas and a glass railing
	makePart("RoofDeck", Vector3.new(w * 0.7, 0.2, d * 0.55), Vector3.new(x, LOT_TOP + height + 1.25, z), Color3.fromRGB(150, 110, 75), Enum.Material.WoodPlanks, folder)
	for _, sx in { -1, 1 } do
		umbrella(folder, Vector3.new(x + sx * w * 0.28, LOT_TOP + height + 1.3, z - d * 0.18), dpick({ Color3.fromRGB(245, 245, 245), Color3.fromRGB(240, 120, 60), Color3.fromRGB(40, 90, 160) }))
		makePart("RoofRail", Vector3.new(0.2, 2.6, d), Vector3.new(x + sx * (w / 2 + 0.2), LOT_TOP + height + 2.5, z), Color3.fromRGB(200, 230, 245), Enum.Material.Glass, folder, { Transparency = 0.5 })
	end
	-- Balconies on the street side
	if dir then
		local building2 = { X = x, Z = z, W = w + 2, D = d + 2 }
		local level = 20
		while level <= height - 12 do
			for _, offset in { -0.25, 0.25 } do
				local front = faceWidth(building2, dir)
				facadePart("Balcony", building2, dir, 6, 0.4, LOT_TOP + level, 2.4, Color3.fromRGB(210, 205, 198), Enum.Material.Concrete, folder, front * offset)
				facadePart("BalconyRail", building2, dir, 6, 1.6, LOT_TOP + level + 1, 0.2, Color3.fromRGB(190, 220, 235), Enum.Material.Glass, folder, front * offset).Transparency = 0.4
			end
			level += 18
		end
	end
	if dir then
		local front = faceWidth(building, dir)
		facadePart("Storefront", building, dir, front - 4, 8, LOT_TOP + 4.5, 0.4, Color3.fromRGB(170, 210, 225), Enum.Material.Glass, folder)
		facadePart("Awning", building, dir, front - 2, 0.5, LOT_TOP + 9.5, 4, Color3.fromRGB(30, 30, 35), Enum.Material.Fabric, folder)
	end
end

-- Highland Heights: big mansion with columns, a pool, hedges and a driveway
-- Highland Park estate: a modern two-story luxury home with glass walls, a cantilevered upper
-- floor, gold trim, rooftop terrace, garage wing, gated driveway with a supercar, fountain,
-- topiaries, and an infinity pool with loungers out back.
local function buildMansion(folder, x, z, w, d, dir)
	dir = dir or Vector3.new(0, 0, 1)
	local side = alongFace(dir)
	local sideExtent = if dir.X ~= 0 then d else w -- lot size across the front
	local dirExtent = if dir.X ~= 0 then w else d -- lot size from front to back
	local bodyW, bodyD, height = sideExtent * 0.62, dirExtent * 0.42, rng:NextInteger(18, 24)
	local center = Vector3.new(x, LOT_TOP, z) - dir * (dirExtent * 0.1)
	local wall = pick({ Color3.fromRGB(245, 240, 228), Color3.fromRGB(235, 225, 205), Color3.fromRGB(215, 205, 190) })
	local glass = Color3.fromRGB(120, 160, 185)
	local dark = Color3.fromRGB(35, 36, 40)
	local function box(name, alongSize, upSize, deepSize, position, color, material, extra)
		local size = if dir.X ~= 0 then Vector3.new(deepSize, upSize, alongSize) else Vector3.new(alongSize, upSize, deepSize)
		return makePart(name, size, position, color, material, folder, extra)
	end
	local up = function(y)
		return Vector3.new(0, y, 0)
	end
	local half = bodyD / 2
	local groundH = 10
	local upperH = height - groundH

	-- Ground floor with a glass curtain wall across most of the front
	box("Mansion", bodyW, groundH, bodyD, center + up(groundH / 2), wall, Enum.Material.SmoothPlastic)
	local glassCenter = center + dir * (half + 0.15) + side * (bodyW * 0.12)
	box("GlassWall", bodyW * 0.62, groundH - 1.6, 0.3, glassCenter + up(groundH / 2), glass, Enum.Material.Glass, { Transparency = 0.2, Reflectance = 0.35 })
	for k = -3, 3 do
		box("Mullion", 0.3, groundH - 1.6, 0.45, glassCenter + side * (k * bodyW * 0.1) + up(groundH / 2), dark, Enum.Material.Metal)
	end
	box("WoodCladding", bodyW * 0.18, groundH - 1.6, 0.35, center + dir * (half + 0.15) - side * (bodyW * 0.38) + up(groundH / 2), Color3.fromRGB(130, 85, 50), Enum.Material.WoodPlanks)

	-- Upper floor sticks out over the front (cantilever), with a glass band and gold trim
	local upperCenter = center + dir * (bodyD * 0.1) - side * (bodyW * 0.08)
	local upperW, upperD = bodyW * 0.8, bodyD * 0.95
	box("UpperFloor", upperW, upperH, upperD, upperCenter + up(groundH + upperH / 2), wall:Lerp(Color3.new(0, 0, 0), 0.05), Enum.Material.SmoothPlastic)
	box("UpperGlass", upperW * 0.85, upperH - 2.4, 0.3, upperCenter + dir * (upperD / 2 + 0.15) + up(groundH + upperH / 2), glass, Enum.Material.Glass, { Transparency = 0.2, Reflectance = 0.35 })
	box("GoldTrim", upperW + 0.5, 0.45, upperD + 0.5, upperCenter + up(groundH + 0.2), GOLD, Enum.Material.Metal)
	box("RoofSlab", upperW + 2.4, 0.9, upperD + 2.4, upperCenter + up(height + 0.45), dark, Enum.Material.Slate)
	box("RoofGoldEdge", upperW + 2.5, 0.25, upperD + 2.5, upperCenter + up(height + 0.05), GOLD, Enum.Material.Metal)
	-- Rooftop terrace: glass railing, lounge chairs and a little garden
	for _, s in { -1, 1 } do
		box("TerraceRail", upperW + 2, 2.2, 0.2, upperCenter + dir * (s * (upperD / 2 + 1)) + up(height + 2), Color3.fromRGB(200, 230, 245), Enum.Material.Glass, { Transparency = 0.5 })
		box("TerraceRail", 0.2, 2.2, upperD + 2, upperCenter + side * (s * (upperW / 2 + 1)) + up(height + 2), Color3.fromRGB(200, 230, 245), Enum.Material.Glass, { Transparency = 0.5 })
	end
	box("RoofGarden", upperW * 0.3, 0.8, upperD * 0.5, upperCenter - side * (upperW * 0.25) + up(height + 1.3), Color3.fromRGB(70, 140, 60), Enum.Material.Grass)
	umbrella(folder, upperCenter + side * (upperW * 0.2) + up(height + 0.9), dpick({ Color3.fromRGB(245, 245, 245), Color3.fromRGB(30, 30, 35), GOLD }))

	-- Grand entrance: tall dark doors with gold handles, a canopy and marble steps
	local doorSpot = center + dir * half - side * (bodyW * 0.22)
	box("Door", 5.5, 8.6, 0.4, doorSpot + dir * 0.25 + up(4.3), Color3.fromRGB(45, 30, 22), Enum.Material.Wood)
	for _, s in { -1, 1 } do
		box("DoorHandle", 0.25, 1.8, 0.4, doorSpot + dir * 0.5 + side * (s * 0.5) + up(4.3), GOLD, Enum.Material.Metal)
	end
	box("EntryCanopy", 9, 0.6, 5, doorSpot + dir * 2.6 + up(9.4), dark, Enum.Material.Metal)
	box("CanopyLight", 8, 0.15, 0.2, doorSpot + dir * 5 + up(9.05), Color3.fromRGB(255, 225, 170), Enum.Material.Neon)
	box("Steps", 8, 0.5, 3, doorSpot + dir * 1.7 + up(0.25), Color3.fromRGB(240, 238, 232), Enum.Material.Marble)
	for _, s in { -1, 1 } do
		topiary(folder, doorSpot + dir * 2 + side * (s * 4.6), 5)
	end

	-- Garage wing on the driveway side
	local garageDepth = bodyD * 0.75
	local garage = center + side * (sideExtent * 0.32 + 1) + dir * (half - garageDepth / 2)
	box("Garage", 8.5, 8, garageDepth, garage + up(4), wall, Enum.Material.SmoothPlastic)
	box("GarageRoof", 9, 0.6, garageDepth + 0.6, garage + up(8.3), dark, Enum.Material.Slate)
	box("GarageDoor", 7, 6.5, 0.3, garage + dir * (garageDepth / 2 + 0.1) + up(3.25), Color3.fromRGB(60, 62, 68), Enum.Material.Metal)

	-- Infinity pool out back with an underwater glow, loungers and an umbrella
	local poolSpot = center - dir * (half + 5.5)
	box("PoolEdge", 24, 0.4, 9, poolSpot + up(0.2), Color3.fromRGB(240, 236, 228), Enum.Material.Marble)
	box("PoolWater", 22, 0.42, 7, poolSpot + up(0.22), Color3.fromRGB(70, 190, 235), Enum.Material.Glass, { Transparency = 0.15 })
	local glow = box("PoolGlow", 21.5, 0.2, 6.5, poolSpot + up(0.05), Color3.fromRGB(60, 200, 255), Enum.Material.Neon, { CanCollide = false })
	local poolLight = Instance.new("PointLight")
	poolLight.Color = Color3.fromRGB(80, 200, 255)
	poolLight.Range = 16
	poolLight.Parent = glow
	for _, s in { -1, 1 } do
		local spot = poolSpot + dir * 4 + side * (s * 7)
		lounger(folder, CFrame.lookAt(spot, spot - dir))
	end
	umbrella(folder, poolSpot + dir * 4.5, dpick({ Color3.fromRGB(245, 245, 245), Color3.fromRGB(240, 120, 60), Color3.fromRGB(40, 90, 160) }))

	-- Front yard: fountain, landscape lights, gated driveway with a supercar
	local frontEdge = Vector3.new(x, LOT_TOP, z) + dir * (dirExtent / 2)
	local fountainSpot = frontEdge - dir * (dirExtent * 0.2) - side * (sideExtent * 0.12)
	makePillar("FountainBasin", 1.4, 9, fountainSpot, Color3.fromRGB(235, 232, 225), Enum.Material.Marble, folder)
	makePillar("FountainWater", 0.2, 8, fountainSpot + up(1.25), Color3.fromRGB(80, 170, 230), Enum.Material.Glass, folder, { Transparency = 0.3, CanCollide = false })
	makePillar("FountainTier", 3, 1.2, fountainSpot + up(1.4), Color3.fromRGB(235, 232, 225), Enum.Material.Marble, folder)
	makePillar("FountainBowl", 0.6, 3.6, fountainSpot + up(4.4), Color3.fromRGB(235, 232, 225), Enum.Material.Marble, folder)
	makePillar("FountainJet", 2.4, 0.5, fountainSpot + up(5), Color3.fromRGB(190, 230, 255), Enum.Material.Neon, folder, { Transparency = 0.4, CanCollide = false })
	for k = -2, 2 do
		makePart("GroundLight", Vector3.new(0.5, 0.5, 0.5), frontEdge - dir * 4 + side * (k * sideExtent * 0.12) + up(0.25), Color3.fromRGB(255, 225, 170), Enum.Material.Neon, folder)
	end
	local drive = frontEdge - dir * (dirExtent * 0.16) + side * (sideExtent * 0.32)
	box("Driveway", 7, 0.12, dirExtent * 0.32, drive + up(0.06), Color3.fromRGB(200, 195, 185), Enum.Material.Pavement)
	for _, s in { -1, 1 } do
		local pillar = frontEdge - dir * 1 + side * (sideExtent * 0.32 + s * 4.6)
		box("GatePillar", 2, 5, 2, pillar + up(2.5), Color3.fromRGB(200, 190, 175), Enum.Material.Limestone)
		box("PillarCap", 2.4, 0.5, 2.4, pillar + up(5.25), GOLD, Enum.Material.Metal)
		makePart("GateLamp", Vector3.new(0.8, 0.8, 0.8), pillar + up(5.9), Color3.fromRGB(255, 225, 170), Enum.Material.Neon, folder, { Shape = Enum.PartType.Ball })
	end
	for k = -3, 3 do
		box("GateBar", 0.15, 4.2, 0.15, frontEdge - dir * 1 + side * (sideExtent * 0.32 + k * 1.1) + up(2.1), dark, Enum.Material.Metal)
	end
	box("GateRail", 7, 0.25, 0.2, frontEdge - dir * 1 + side * (sideExtent * 0.32) + up(4.1), GOLD, Enum.Material.Metal)
	if chance(0.75) then
		local spec = table.clone(dpick({
			{ Id = "Hyper", Style = "Hyper", Size = Vector3.new(7, 1.7, 13.5) },
			{ Id = "Coupe", Style = "Coupe", Size = Vector3.new(6.8, 1.8, 13) },
			{ Id = "Limo", Style = "Limo", Size = Vector3.new(7, 2.4, 17) },
			{ Id = "SUV", Style = "SUV", Size = Vector3.new(7.4, 3, 15) },
			{ Id = "Cruiser", Style = "Convertible", Size = Vector3.new(7.2, 2, 15) },
		}))
		spec.Color = dpick(LUXURY_PAINT)
		local carSpot = drive - dir * 1.5
		parkedCar(folder, spec, CFrame.lookAt(carSpot, carSpot - dir))
	end
	-- Hedges along the sides
	for _, s in { -1, 1 } do
		local hedgeSpot = Vector3.new(x, LOT_TOP + 1.5, z) + side * (s * (sideExtent / 2 - 1))
		makePart("Hedge", if dir.X ~= 0 then Vector3.new(dirExtent - 4, 3, 2) else Vector3.new(2, 3, dirExtent - 4), hedgeSpot, Color3.fromRGB(50, 110, 45), Enum.Material.Grass, folder)
	end
	buildTree(folder, frontEdge - dir * 5 - side * (sideExtent * 0.3), 1.2)
end

local function buildBlockFence(folder, center, chainLink)
	local color = if chainLink then Color3.fromRGB(150, 155, 160) else Color3.fromRGB(245, 245, 240)
	local material = if chainLink then Enum.Material.DiamondPlate else Enum.Material.WoodPlanks
	local height = if chainLink then 5 else 2.5
	local length = INNER - 8
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			-- two pieces per side, leaving a gap in the middle
			local a = makePart("Fence", Vector3.new(length, height, 0.3), Vector3.new(center.X + sx * (INNER / 2 + 2), LOT_TOP + height / 2, center.Z + sz * (INNER - 0.5)), color, material, folder)
			local b = makePart("Fence", Vector3.new(0.3, height, length), Vector3.new(center.X + sx * (INNER - 0.5), LOT_TOP + height / 2, center.Z + sz * (INNER / 2 + 2)), color, material, folder)
			if chainLink then
				a.Transparency = 0.45
				b.Transparency = 0.45
			end
		end
	end
end

-- Southside: 3-story brick apartment with a fire escape and AC units
local function buildApartment(folder, x, z, w, d, dir)
	dir = dir or Vector3.new(0, 0, 1)
	local height = rng:NextInteger(22, 30)
	local building = { X = x, Z = z, W = w, D = d }
	makePart("Apartment", Vector3.new(w, height, d), Vector3.new(x, LOT_TOP + height / 2, z), pick({ Color3.fromRGB(150, 80, 60), Color3.fromRGB(170, 120, 90), Color3.fromRGB(120, 110, 100) }), Enum.Material.Brick, folder)
	local front = faceWidth(building, dir)
	for floor = 0, 2 do
		for n = -1, 1 do
			facadePart("Window", building, dir, 3, 3.5, LOT_TOP + 5 + floor * 8, 0.25, Color3.fromRGB(110, 140, 160), Enum.Material.Glass, folder, n * front * 0.3)
		end
		facadePart("FireEscape", building, dir, 6, 0.4, LOT_TOP + 8 + floor * 8, 2.5, Color3.fromRGB(40, 40, 45), Enum.Material.DiamondPlate, folder, front * 0.3)
		facadePart("AC", building, dir, 2, 1.5, LOT_TOP + 4 + floor * 8, 1.6, Color3.fromRGB(200, 200, 200), Enum.Material.Metal, folder, -front * 0.3)
	end
	facadePart("Door", building, dir, 3.5, 7, LOT_TOP + 3.5, 0.3, Color3.fromRGB(60, 45, 35), Enum.Material.Wood, folder)

	-- Southside detail: stoop, satellite dishes, laundry line, graffiti, FOR RENT sign
	local side = alongFace(dir)
	local depthHalf = if dir.X ~= 0 then w / 2 else d / 2
	local faceCenter = Vector3.new(x, LOT_TOP, z) + dir * depthHalf
	local function along(a, up, deep)
		return if dir.X ~= 0 then Vector3.new(deep, up, a) else Vector3.new(a, up, deep)
	end
	makePart("Stoop", along(6, 1.2, 3), faceCenter + dir * 1.5 + Vector3.new(0, 0.6, 0), Color3.fromRGB(150, 145, 140), Enum.Material.Concrete, folder)
	for floor = 0, 2 do
		if chance(0.5) then
			makePart("SatelliteDish", Vector3.new(0.3, 1.8, 1.8), CFrame.new(faceCenter + dir * 0.9 - side * (front * 0.15) + Vector3.new(0, 7 + floor * 8, 0)) * CFrame.Angles(0, math.rad(detailRng:NextNumber(-40, 40)), math.rad(75)), Color3.fromRGB(225, 225, 225), Enum.Material.Metal, folder, { Shape = Enum.PartType.Cylinder })
		end
	end
	local lineY = LOT_TOP + 10.5
	local lineStart = faceCenter + dir * 2.4 + side * (front * 0.3 - 2.5)
	makePart("LaundryLine", along(5, 0.05, 0.05), lineStart + Vector3.new(0, lineY - LOT_TOP, 0), Color3.fromRGB(230, 230, 230), Enum.Material.SmoothPlastic, folder)
	for k = -1, 1 do
		makePart("Laundry", along(1, 1.4, 0.1), lineStart + side * (k * 1.5) + Vector3.new(0, lineY - LOT_TOP - 0.75, 0), dpick({ Color3.fromRGB(230, 60, 60), Color3.fromRGB(60, 120, 220), Color3.fromRGB(245, 245, 240), Color3.fromRGB(250, 210, 60) }), Enum.Material.Fabric, folder)
	end
	if chance(0.6) then
		graffiti(folder, CFrame.lookAt(faceCenter + dir * 0.4 + side * (front * 0.32) + Vector3.new(0, 2.2, 0), faceCenter + dir * 5 + side * (front * 0.32) + Vector3.new(0, 2.2, 0)), 6)
	end
	if chance(0.35) then
		local rent = makePart("ForRent", along(3, 1.6, 0.2), faceCenter + dir * 0.4 - side * (front * 0.32) + Vector3.new(0, 3.2, 0), Color3.fromRGB(230, 40, 40), Enum.Material.SmoothPlastic, folder)
		local gui = Instance.new("SurfaceGui")
		gui.Face = faceFor(dir)
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 30
		gui.Parent = rent
		local text = Instance.new("TextLabel")
		text.Size = UDim2.fromScale(1, 1)
		text.BackgroundTransparency = 1
		text.Text = "FOR RENT"
		text.TextColor3 = Color3.fromRGB(255, 255, 255)
		text.Font = Enum.Font.GothamBlack
		text.TextScaled = true
		text.Parent = gui
	end
end

-- Southside: a basketball court in the middle of the block
local function buildCourt(folder, x, z)
	makePart("Court", Vector3.new(30, 0.12, 18), Vector3.new(x, LOT_TOP + 0.06, z), Color3.fromRGB(200, 110, 60), Enum.Material.Concrete, folder)
	makePart("CourtLine", Vector3.new(0.3, 0.13, 18), Vector3.new(x, LOT_TOP + 0.07, z), Color3.fromRGB(245, 245, 245), Enum.Material.SmoothPlastic, folder)
	for _, s in { -1, 1 } do
		makePillar("HoopPole", 10, 0.5, Vector3.new(x + s * 15.5, LOT_TOP, z), Color3.fromRGB(60, 60, 65), Enum.Material.Metal, folder)
		makePart("Backboard", Vector3.new(0.3, 3, 4.5), Vector3.new(x + s * 15, LOT_TOP + 10, z), Color3.fromRGB(245, 245, 245), Enum.Material.SmoothPlastic, folder)
		makePart("Rim", Vector3.new(1.6, 0.15, 1.6), Vector3.new(x + s * 14, LOT_TOP + 9, z), Color3.fromRGB(230, 90, 30), Enum.Material.Metal, folder)
	end
end

-- Design District: railroad tracks along one side of the block
local function buildRails(folder, center)
	local z = center.Z + INNER - 6
	for _, offset in { -1.4, 1.4 } do
		makePart("Rail", Vector3.new(INNER * 2, 0.4, 0.4), Vector3.new(center.X, LOT_TOP + 0.4, z + offset), Color3.fromRGB(90, 80, 75), Enum.Material.Metal, folder)
	end
	for n = -10, 10 do
		makePart("Tie", Vector3.new(1, 0.25, 4.6), Vector3.new(center.X + n * 6, LOT_TOP + 0.12, z), WOOD_COLOR, Enum.Material.Wood, folder)
	end
	-- A parked boxcar
	makePart("Boxcar", Vector3.new(36, 9, 7), Vector3.new(center.X + rng:NextNumber(-20, 20), LOT_TOP + 5.2, z), pick(CONTAINER_COLORS), Enum.Material.CorrodedMetal, folder)
end

-- Downtown landmark: a tall tower with a glowing ball on top
local function buildBallTower(folder, center)
	local base = Vector3.new(center.X, LOT_TOP, center.Z)
	makePart("TowerPlaza", Vector3.new(60, 0.2, 60), base + Vector3.new(0, 0.1, 0), Color3.fromRGB(205, 200, 190), Enum.Material.Pavement, folder)
	makePillar("TowerShaft", 170, 9, base, Color3.fromRGB(215, 212, 205), Enum.Material.Concrete, folder)
	local top = base + Vector3.new(0, 185, 0)
	local ball = makePart("TowerBall", Vector3.new(30, 30, 30), top, Color3.fromRGB(60, 65, 80), Enum.Material.Glass, folder, { Reflectance = 0.2 })
	ball.Shape = Enum.PartType.Ball
	-- Rings of lights around the ball
	for ring = -2, 2 do
		local ringRadius = 15.2 * math.cos(math.rad(ring * 25))
		local ringY = 15.2 * math.sin(math.rad(ring * 25))
		for n = 0, 15 do
			local angle = n / 16 * math.pi * 2
			local light = makePart("BallLight", Vector3.new(1, 1, 1), top + Vector3.new(math.cos(angle) * ringRadius, ringY, math.sin(angle) * ringRadius), Color3.fromRGB(255, 240, 200), Enum.Material.Neon, folder, { CanCollide = false })
			light.Shape = Enum.PartType.Ball
		end
	end
	for _, offset in { Vector3.new(22, 0, 22), Vector3.new(-22, 0, 22), Vector3.new(22, 0, -22), Vector3.new(-22, 0, -22) } do
		buildTree(folder, base + offset, 1.1)
	end
end

-- Trinity River: a real channel of swimmable water (carved out by carveRiver below).
-- Each river block keeps its sidewalk ring and grassy banks; reeds, kayaks and a fishing dock dress it.
local RIVER_HALF = INNER - 10 -- half-width of the water channel
local function buildRiver(folder, center, i, j)
	-- Use the river's own random numbers, but advance the city's generator exactly as the old
	-- river did (30 draws), so every store and building after this block stays where it was.
	for _ = 1, 30 do
		rng:NextNumber()
	end
	local rng = Random.new(MAP.Seed * 31 + i * 977 + j * 131)
	-- Sidewalk ring (not a full slab: the middle is open water)
	local edge = MAP.SidewalkWidth
	for _, s in { -1, 1 } do
		makePart("Sidewalk", Vector3.new(MAP.BlockSize, GROUND_TOP, edge), Vector3.new(center.X, GROUND_TOP / 2, center.Z + s * (HALF - edge / 2)), SIDEWALK_COLOR, Enum.Material.Concrete, folder)
		makePart("Sidewalk", Vector3.new(edge, GROUND_TOP, INNER * 2), Vector3.new(center.X + s * (HALF - edge / 2), GROUND_TOP / 2, center.Z), SIDEWALK_COLOR, Enum.Material.Concrete, folder)
		-- Grass bank between the sidewalk and the water, with a guard rail
		local bankW = INNER - RIVER_HALF
		makePart("RiverBank", Vector3.new(bankW, 0.1, INNER * 2), Vector3.new(center.X + s * (RIVER_HALF + bankW / 2), GROUND_TOP + 0.05, center.Z), Color3.fromRGB(88, 138, 66), Enum.Material.Grass, folder)
		for z = -INNER + 4, INNER - 4, 10 do
			makePart("RailPost", Vector3.new(0.4, 3.2, 0.4), Vector3.new(center.X + s * (RIVER_HALF + 0.6), GROUND_TOP + 1.6, center.Z + z), Color3.fromRGB(70, 75, 80), Enum.Material.Metal, folder)
		end
		makePart("Rail", Vector3.new(0.3, 0.3, INNER * 2 - 6), Vector3.new(center.X + s * (RIVER_HALF + 0.6), GROUND_TOP + 3, center.Z), Color3.fromRGB(70, 75, 80), Enum.Material.Metal, folder)
		makePart("Rail", Vector3.new(0.2, 0.2, INNER * 2 - 6), Vector3.new(center.X + s * (RIVER_HALF + 0.6), GROUND_TOP + 1.8, center.Z), Color3.fromRGB(70, 75, 80), Enum.Material.Metal, folder)
		-- Trees along the levee path
		for z = -INNER + 12, INNER - 12, 28 do
			local trunkPos = Vector3.new(center.X + s * (INNER - 3), LOT_TOP, center.Z + z + rng:NextNumber(-4, 4))
			makePillar("Trunk", 7, 1, trunkPos, Color3.fromRGB(95, 70, 50), Enum.Material.Wood, folder)
			local leaves = makePart("Leaves", Vector3.new(7, 7, 7), trunkPos + Vector3.new(0, 8, 0), Color3.fromRGB(70, 125, 55):Lerp(Color3.fromRGB(110, 150, 60), rng:NextNumber()), Enum.Material.Grass, folder)
			leaves.Shape = Enum.PartType.Ball
		end
	end
	local waterY = -1 -- the river's surface
	-- Reeds and cattails in clumps down by the water
	for _ = 1, 8 do
		local s = if rng:NextNumber() < 0.5 then -1 else 1
		local base = Vector3.new(center.X + s * (RIVER_HALF - rng:NextNumber(3, 7)), waterY, center.Z + rng:NextNumber(-INNER + 6, INNER - 6))
		for _ = 1, 5 do
			local h = rng:NextNumber(3, 5.5)
			local spot = base + Vector3.new(rng:NextNumber(-1.5, 1.5), h / 2 - 1, rng:NextNumber(-1.5, 1.5))
			makePart("Reed", Vector3.new(0.25, h, 0.25), CFrame.new(spot) * CFrame.Angles(rng:NextNumber(-0.15, 0.15), 0, rng:NextNumber(-0.15, 0.15)), Color3.fromRGB(110, 135, 60), Enum.Material.Grass, folder, { CanCollide = false })
			makePart("Cattail", Vector3.new(0.4, 1, 0.4), spot + Vector3.new(0, h / 2, 0), Color3.fromRGB(110, 70, 40), Enum.Material.Fabric, folder, { CanCollide = false })
		end
	end
	-- Lily pads
	for _ = 1, 6 do
		local pad = makePart("LilyPad", Vector3.new(0.1, 2.2, 2.2), CFrame.new(center.X + rng:NextNumber(-RIVER_HALF + 8, RIVER_HALF - 8), waterY + 0.05, center.Z + rng:NextNumber(-INNER, INNER)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(70, 140, 60), Enum.Material.Grass, folder, { CanCollide = false })
		pad.Shape = Enum.PartType.Cylinder
	end
	-- Kayaks drifting on the water
	if (i + j) % 2 == 0 then
		for k = 1, 2 do
			local cf = CFrame.new(center.X + rng:NextNumber(-30, 30), waterY + 0.35, center.Z + rng:NextNumber(-40, 40)) * CFrame.Angles(0, rng:NextNumber(0, math.pi), 0)
			local color = if k == 1 then Color3.fromRGB(240, 120, 30) else Color3.fromRGB(240, 200, 40)
			makePart("Kayak", Vector3.new(2.4, 0.8, 11), cf, color, Enum.Material.SmoothPlastic, folder)
			makePart("KayakSeat", Vector3.new(1.6, 0.3, 2.4), cf * CFrame.new(0, 0.45, 0), Color3.fromRGB(30, 30, 35), Enum.Material.SmoothPlastic, folder)
			makePart("Paddle", Vector3.new(0.2, 0.2, 7), cf * CFrame.new(0, 0.7, 0.8) * CFrame.Angles(0, math.rad(80), 0), Color3.fromRGB(40, 40, 40), Enum.Material.Metal, folder, { CanCollide = false })
		end
	else
		-- A wooden fishing dock off the bank, with a bench and a rod
		local s = if j % 4 == 1 then 1 else -1
		local x0 = center.X + s * (RIVER_HALF - 9)
		makePart("Dock", Vector3.new(18, 0.6, 8), Vector3.new(x0, GROUND_TOP - 0.3, center.Z), Color3.fromRGB(140, 105, 70), Enum.Material.WoodPlanks, folder)
		for _, dx in { -8, 0, 8 } do
			for _, dz in { -3.5, 3.5 } do
				makePart("DockPost", Vector3.new(0.7, 14, 0.7), Vector3.new(x0 + dx, GROUND_TOP - 7, center.Z + dz), Color3.fromRGB(100, 75, 50), Enum.Material.Wood, folder)
			end
		end
		makePart("BenchSeat", Vector3.new(5, 0.4, 1.6), Vector3.new(x0 - s * 5, GROUND_TOP + 1.4, center.Z + 2), Color3.fromRGB(110, 80, 55), Enum.Material.Wood, folder)
		makePart("Rod", Vector3.new(0.12, 0.12, 9), CFrame.lookAt(Vector3.new(x0 - s * 6, GROUND_TOP + 2, center.Z - 2), Vector3.new(x0 - s * 14, GROUND_TOP + 6, center.Z - 2)), Color3.fromRGB(40, 40, 40), Enum.Material.Metal, folder, { CanCollide = false })
		makePart("Bucket", Vector3.new(1.2, 1.4, 1.2), Vector3.new(x0, GROUND_TOP + 0.7, center.Z - 2.5), Color3.fromRGB(200, 200, 205), Enum.Material.Metal, folder)
	end
end

-- Cut the water channel: open holes in the baseplate and the city asphalt under the river
-- blocks, bridge decks where the roads cross, and fill the channel with terrain water.
local function splitAround(part, holes)
	-- Replace an axis-aligned part with pieces that cover everything except the holes ({x1,x2,z1,z2})
	local p, size = part.Position, part.Size
	local minX, maxX, minZ, maxZ = p.X - size.X / 2, p.X + size.X / 2, p.Z - size.Z / 2, p.Z + size.Z / 2
	local xs = { minX, maxX }
	for _, h in holes do
		table.insert(xs, math.clamp(h[1], minX, maxX))
		table.insert(xs, math.clamp(h[2], minX, maxX))
	end
	table.sort(xs)
	local pieces = {}
	for k = 1, #xs - 1 do
		local x1, x2 = xs[k], xs[k + 1]
		if x2 - x1 > 0.01 then
			local cuts = {}
			for _, h in holes do
				if h[1] < x2 - 0.01 and h[2] > x1 + 0.01 then
					table.insert(cuts, { math.max(h[3], minZ), math.min(h[4], maxZ) })
				end
			end
			table.sort(cuts, function(a, b)
				return a[1] < b[1]
			end)
			local z = minZ
			local spans = {}
			for _, c in cuts do
				if c[1] > z then
					table.insert(spans, { z, c[1] })
				end
				z = math.max(z, c[2])
			end
			if maxZ > z then
				table.insert(spans, { z, maxZ })
			end
			for _, span in spans do
				local piece = part:Clone()
				piece.Size = Vector3.new(x2 - x1, size.Y, span[2] - span[1])
				piece.Position = Vector3.new((x1 + x2) / 2, p.Y, (span[1] + span[2]) / 2)
				table.insert(pieces, piece)
			end
		end
	end
	for index, piece in pieces do
		if index > 1 then
			piece.Name = part.Name .. "Piece"
		end
		piece.Parent = part.Parent
	end
	part:Destroy()
	return pieces
end

local function carveRiver(mapFolder)
	local columns = {}
	for i = -MAP.GridRadius, MAP.GridRadius do
		for j = -MAP.GridRadius, MAP.GridRadius do
			if CityLayout.GetDistrict(i, j) == "River" then
				local col = columns[i] or { MinJ = j, MaxJ = j }
				col.MinJ = math.min(col.MinJ, j)
				col.MaxJ = math.max(col.MaxJ, j)
				columns[i] = col
			end
		end
	end
	local terrain = workspace.Terrain
	local cell = CityLayout.CellSize
	local bridges = makeFolder("RiverBridges", mapFolder)
	for i, col in columns do
		local cx = CityLayout.GetBlockCenter(i, 0).X
		local x1, x2 = cx - RIVER_HALF, cx + RIVER_HALF
		local z1 = CityLayout.GetBlockCenter(i, col.MinJ).Z - INNER
		local z2 = CityLayout.GetBlockCenter(i, col.MaxJ).Z + INNER
		-- Holes: the whole channel in the baseplate; only the block insides in the asphalt
		-- (the roads stay and become bridges)
		local baseplate = workspace:FindFirstChild("Baseplate")
		local bottom = -16
		if baseplate and baseplate:IsA("BasePart") then
			bottom = baseplate.Position.Y - baseplate.Size.Y / 2
			local pieces = splitAround(baseplate, { { x1, x2, z1, z2 } })
			if pieces[1] then
				pieces[1].Name = "Baseplate"
			end
		end
		local asphalt = mapFolder:FindFirstChild("Roads") and mapFolder.Roads:FindFirstChild("Asphalt")
		if asphalt then
			local holes = {}
			for j = col.MinJ, col.MaxJ do
				local c = CityLayout.GetBlockCenter(i, j)
				table.insert(holes, { x1, x2, c.Z - INNER, c.Z + INNER })
			end
			splitAround(asphalt, holes)
		end
		-- Bridge decks (with railings) where each road crosses the river
		for j = col.MinJ, col.MaxJ - 1 do
			local zc = (j + 0.5) * cell
			local span = cell - INNER * 2 -- road plus both sidewalks
			makePart("BridgeDeck", Vector3.new(x2 - x1 + 4, 2.4, span), Vector3.new(cx, -1.4, zc), Color3.fromRGB(150, 148, 142), Enum.Material.Concrete, bridges)
			for _, s in { -1, 1 } do
				local railZ = zc + s * (span / 2 - 0.4)
				makePart("BridgeWall", Vector3.new(x2 - x1, 2.6, 0.8), Vector3.new(cx, GROUND_TOP + 1.3, railZ), Color3.fromRGB(205, 200, 190), Enum.Material.Concrete, bridges)
				makePart("BridgeCap", Vector3.new(x2 - x1 + 0.4, 0.4, 1.2), Vector3.new(cx, GROUND_TOP + 2.8, railZ), Color3.fromRGB(170, 165, 158), Enum.Material.Concrete, bridges)
				for x = x1 + 8, x2 - 8, 16 do
					makePart("BridgeLamp", Vector3.new(0.4, 6, 0.4), Vector3.new(x, GROUND_TOP + 5.8, railZ), Color3.fromRGB(40, 45, 50), Enum.Material.Metal, bridges)
					local bulb = makePart("BridgeBulb", Vector3.new(1, 1, 1), Vector3.new(x, GROUND_TOP + 9, railZ), Color3.fromRGB(255, 235, 180), Enum.Material.Neon, bridges, { CanCollide = false })
					local light = Instance.new("PointLight")
					light.Range = 18
					light.Brightness = 0.8
					light.Parent = bulb
				end
			end
			-- Piers down into the water
			for _, x in { cx - RIVER_HALF / 2, cx + RIVER_HALF / 2 } do
				makePart("BridgePier", Vector3.new(4, 16, span - 10), Vector3.new(x, -10.6, zc), Color3.fromRGB(135, 132, 126), Enum.Material.Concrete, bridges)
			end
		end
		-- Terrain: muddy riverbed, sloping grass banks, then water up to the surface
		local depthBottom = math.min(bottom, -16)
		local midZ, lenZ = (z1 + z2) / 2, z2 - z1
		terrain:FillBlock(CFrame.new(cx, depthBottom - 2, midZ), Vector3.new(x2 - x1 + 8, 4, lenZ + 8), Enum.Material.Mud)
		for k = 0, 3 do
			local top = -4 * k
			local width = 4 + 5 * k
			local y = top - 2
			if top - 4 >= depthBottom - 4 then
				for _, s in { -1, 1 } do
					local x = if s < 0 then x1 + width / 2 else x2 - width / 2
					terrain:FillBlock(CFrame.new(x, y, midZ), Vector3.new(width, 4, lenZ), if k == 0 then Enum.Material.Grass else Enum.Material.Ground)
				end
				terrain:FillBlock(CFrame.new(cx, y, z1 + width / 2), Vector3.new(x2 - x1, 4, width), if k == 0 then Enum.Material.Grass else Enum.Material.Ground)
				terrain:FillBlock(CFrame.new(cx, y, z2 - width / 2), Vector3.new(x2 - x1, 4, width), if k == 0 then Enum.Material.Grass else Enum.Material.Ground)
			end
		end
		terrain:FillBlock(CFrame.new(cx, (depthBottom - 1) / 2, midZ), Vector3.new(x2 - x1, -1 - depthBottom, lenZ), Enum.Material.Water)
	end
end

-- The white arch bridge over the road crossing the river (a Dallas icon)
local function buildArchBridge(folder, x, z)
	local span, rise, segments = 150, 60, 24
	local previous
	for n = 0, segments do
		local t = n / segments * math.pi
		local point = Vector3.new(x - math.cos(t) * span / 2, LOT_TOP + math.sin(t) * rise, z)
		if previous then
			local middle = (point + previous) / 2
			local length = (point - previous).Magnitude
			makePart("Arch", Vector3.new(2.5, 2.5, length + 0.4), CFrame.lookAt(middle, point), Color3.fromRGB(250, 250, 250), Enum.Material.SmoothPlastic, folder)
			if n % 2 == 0 and n > 1 and n < segments then
				for _, sideZ in { -14, 14 } do
					local deck = Vector3.new(point.X, LOT_TOP + 6, z + sideZ)
					local cableMiddle = (point + deck) / 2
					makePart("Cable", Vector3.new(0.3, 0.3, (point - deck).Magnitude), CFrame.lookAt(cableMiddle, point), Color3.fromRGB(235, 235, 235), Enum.Material.Metal, folder, { CanCollide = false })
				end
			end
		end
		previous = point
	end
end

-- Fair Grounds: a football stadium
local function buildStadium(folder, center)
	local base = Vector3.new(center.X, LOT_TOP, center.Z)
	makePart("Field", Vector3.new(70, 0.2, 40), base + Vector3.new(0, 0.1, 0), Color3.fromRGB(60, 150, 60), Enum.Material.Grass, folder)
	for n = -3, 3 do
		makePart("YardLine", Vector3.new(0.4, 0.22, 40), base + Vector3.new(n * 10, 0.11, 0), Color3.fromRGB(245, 245, 245), Enum.Material.SmoothPlastic, folder)
	end
	local segments = 32
	for n = 0, segments - 1 do
		local angle = n / segments * math.pi * 2
		local spot = base + Vector3.new(math.cos(angle) * 52, 0, math.sin(angle) * 36)
		local wall = makePart("Stands", Vector3.new(12, 18, 4), CFrame.lookAt(spot + Vector3.new(0, 9, 0), base + Vector3.new(0, 9, 0)) * CFrame.Angles(math.rad(-25), 0, 0), Color3.fromRGB(150, 150, 160), Enum.Material.Concrete, folder)
		wall.Name = "Stands"
		if n % 2 == 0 then
			makePart("Seats", Vector3.new(11, 0.6, 3), CFrame.lookAt(spot + Vector3.new(0, 14, 0), base + Vector3.new(0, 14, 0)), if n % 4 == 0 then Color3.fromRGB(0, 50, 110) else Color3.fromRGB(200, 200, 210), Enum.Material.SmoothPlastic, folder)
		end
	end
	for _, offset in { Vector3.new(58, 0, 42), Vector3.new(-58, 0, 42), Vector3.new(58, 0, -42), Vector3.new(-58, 0, -42) } do
		makePillar("LightTower", 40, 1.2, base + offset * 0.95, Color3.fromRGB(80, 80, 85), Enum.Material.Metal, folder)
		makePart("Floodlight", Vector3.new(6, 3, 1), base + offset * 0.95 + Vector3.new(0, 41, 0), Color3.fromRGB(255, 250, 230), Enum.Material.Neon, folder)
	end
end

-- Fair Grounds: Ferris wheel, food stands and a giant lone star
local function buildFairRides(folder, center)
	local base = Vector3.new(center.X, LOT_TOP, center.Z)
	local hub = base + Vector3.new(0, 34, -20)
	local wheelRadius, spokes = 28, 16
	for n = 0, spokes - 1 do
		local angle = n / spokes * math.pi * 2
		local rim = hub + Vector3.new(math.cos(angle) * wheelRadius, math.sin(angle) * wheelRadius, 0)
		local nextAngle = (n + 1) / spokes * math.pi * 2
		local nextRim = hub + Vector3.new(math.cos(nextAngle) * wheelRadius, math.sin(nextAngle) * wheelRadius, 0)
		makePart("WheelRim", Vector3.new(1, 1, (nextRim - rim).Magnitude), CFrame.lookAt((rim + nextRim) / 2, nextRim), Color3.fromRGB(255, 60, 80), Enum.Material.Neon, folder)
		makePart("Spoke", Vector3.new(0.5, 0.5, wheelRadius), CFrame.lookAt((hub + rim) / 2, rim), Color3.fromRGB(240, 240, 240), Enum.Material.Metal, folder)
		makePart("Gondola", Vector3.new(3, 3, 3), rim - Vector3.new(0, 2, 0), pick({ Color3.fromRGB(250, 200, 50), Color3.fromRGB(60, 170, 220), Color3.fromRGB(150, 70, 200) }), Enum.Material.SmoothPlastic, folder)
	end
	for _, s in { -1, 1 } do
		local foot = base + Vector3.new(s * 14, 0, -20)
		makePart("WheelLeg", Vector3.new(1.5, 1.5, (hub - foot).Magnitude), CFrame.lookAt((hub + foot) / 2, hub), Color3.fromRGB(200, 200, 205), Enum.Material.Metal, folder)
	end
	-- Food stands
	local stands = { "Fried Everything", "Corn Dog Corral", "Funnel Cake Co.", "Lemonade Ranch" }
	for n, name in stands do
		local spot = base + Vector3.new(-45 + n * 18, 0, 35)
		makePart("Stand", Vector3.new(10, 7, 7), spot + Vector3.new(0, 3.5, 0), pick(AWNING_COLORS), Enum.Material.WoodPlanks, folder)
		local sign = makePart("StandSign", Vector3.new(10, 2, 0.4), spot + Vector3.new(0, 8, -3.3), Color3.fromRGB(30, 30, 35), Enum.Material.SmoothPlastic, folder)
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Front
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 30
		gui.Parent = sign
		local text = Instance.new("TextLabel")
		text.Size = UDim2.fromScale(1, 1)
		text.BackgroundTransparency = 1
		text.Text = name
		text.TextColor3 = Color3.fromRGB(255, 220, 90)
		text.Font = Enum.Font.GothamBlack
		text.TextScaled = true
		text.Parent = gui
	end
	-- Giant lone star on a pole
	makePillar("StarPole", 22, 1.2, base + Vector3.new(40, 0, -45), Color3.fromRGB(200, 200, 205), Enum.Material.Metal, folder)
	for n = 0, 4 do
		local angle = n / 5 * math.pi * 2
		makePart("StarPoint", Vector3.new(2, 9, 1), CFrame.new(base + Vector3.new(40, 30, -45)) * CFrame.Angles(0, 0, angle) * CFrame.new(0, 4, 0), Color3.fromRGB(255, 255, 255), Enum.Material.Neon, folder)
	end
end

-- Prairie: mesquite trees, hay bales, a windmill and an oil pumpjack
local function buildMesquite(folder, spot)
	makePillar("Trunk", 4, 0.9, spot, Color3.fromRGB(90, 65, 45), Enum.Material.Wood, folder)
	local canopy = makePart("Canopy", Vector3.new(9, 2.5, 9), spot + Vector3.new(0, 5, 0), Color3.fromRGB(110, 130, 60), Enum.Material.Grass, folder)
	canopy.Shape = Enum.PartType.Ball
end
local function buildPumpjack(folder, spot)
	makePart("PumpBase", Vector3.new(14, 1, 5), spot + Vector3.new(0, 0.5, 0), Color3.fromRGB(70, 70, 75), Enum.Material.Concrete, folder)
	for _, s in { -1, 1 } do
		makePart("PumpLeg", Vector3.new(0.8, 9, 0.8), CFrame.new(spot + Vector3.new(0, 5, s * 1.5)) * CFrame.Angles(s * math.rad(12), 0, 0), Color3.fromRGB(40, 40, 45), Enum.Material.Metal, folder)
	end
	makePart("WalkingBeam", Vector3.new(15, 1.2, 1.2), CFrame.new(spot + Vector3.new(0, 9.5, 0)) * CFrame.Angles(0, 0, math.rad(8)), Color3.fromRGB(40, 40, 45), Enum.Material.Metal, folder)
	makePart("HorseHead", Vector3.new(2, 4, 1.4), spot + Vector3.new(7.5, 9, 0), Color3.fromRGB(200, 60, 40), Enum.Material.Metal, folder)
	makePart("Counterweight", Vector3.new(3, 3, 3), spot + Vector3.new(-5, 4, 0), Color3.fromRGB(200, 60, 40), Enum.Material.Metal, folder)
end
local function buildWindmill(folder, spot)
	makePart("WindmillTower", Vector3.new(1.5, 26, 1.5), spot + Vector3.new(0, 13, 0), Color3.fromRGB(150, 150, 155), Enum.Material.Metal, folder)
	for n = 0, 7 do
		makePart("Blade", Vector3.new(0.4, 5, 1.2), CFrame.new(spot + Vector3.new(0, 26, -1)) * CFrame.Angles(0, 0, n / 8 * math.pi * 2) * CFrame.new(0, 2.8, 0), Color3.fromRGB(200, 200, 205), Enum.Material.Metal, folder)
	end
end
local function buildPrairie(folder, center)
	local base = Vector3.new(center.X, LOT_TOP, center.Z)
	for _ = 1, rng:NextInteger(4, 7) do
		buildMesquite(folder, base + Vector3.new(rng:NextNumber(-55, 55), 0, rng:NextNumber(-55, 55)))
	end
	for _ = 1, rng:NextInteger(2, 4) do
		local bale = makePart("HayBale", Vector3.new(3, 3, 3), base + Vector3.new(rng:NextNumber(-50, 50), 1.5, rng:NextNumber(-50, 50)), Color3.fromRGB(220, 190, 110), Enum.Material.Fabric, folder)
		bale.Shape = Enum.PartType.Cylinder
	end
	local roll = rng:NextNumber()
	if roll < 0.5 then
		buildPumpjack(folder, base + Vector3.new(rng:NextNumber(-20, 20), 0, rng:NextNumber(-20, 20)))
	elseif roll < 0.8 then
		buildWindmill(folder, base + Vector3.new(rng:NextNumber(-20, 20), 0, rng:NextNumber(-20, 20)))
	end
	-- Wooden ranch fence posts around the edge
	for n = -6, 6 do
		for _, s in { -1, 1 } do
			makePart("Post", Vector3.new(0.6, 4, 0.6), base + Vector3.new(n * 9.5, 2, s * (INNER - 1)), WOOD_COLOR, Enum.Material.Wood, folder)
			makePart("Post", Vector3.new(0.6, 4, 0.6), base + Vector3.new(s * (INNER - 1), 2, n * 9.5), WOOD_COLOR, Enum.Material.Wood, folder)
		end
	end
end

----------------------------------------------------------------------
-- Sky, sun and the ground around the city
----------------------------------------------------------------------
local function setupLighting()
	Lighting.ClockTime = 15.5 -- golden Texas afternoon
	Lighting.Brightness = 2.2
	Lighting.OutdoorAmbient = Color3.fromRGB(135, 135, 140)
	Lighting.EnvironmentDiffuseScale = 0.6
	Lighting.EnvironmentSpecularScale = 0.6
	Lighting.GlobalShadows = true

	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	atmosphere.Density = 0.28
	atmosphere.Offset = 0.2
	atmosphere.Color = Color3.fromRGB(199, 210, 225)
	atmosphere.Decay = Color3.fromRGB(110, 125, 150)
	atmosphere.Glare = 0.2
	atmosphere.Haze = 1.2
	atmosphere.Parent = Lighting

	local colors = Lighting:FindFirstChild("CityColors") or Instance.new("ColorCorrectionEffect")
	colors.Name = "CityColors"
	colors.Saturation = 0.12
	colors.Contrast = 0.06
	colors.Brightness = 0.02
	colors.Parent = Lighting

	local bloom = Lighting:FindFirstChild("CityBloom") or Instance.new("BloomEffect")
	bloom.Name = "CityBloom"
	bloom.Intensity = 0.35
	bloom.Size = 20
	bloom.Threshold = 1.6
	bloom.Parent = Lighting
end

-- Turns the grey grid baseplate around the city into grass (only while the game runs)
local function dressBaseplate()
	local baseplate = workspace:FindFirstChild("Baseplate")
	if baseplate and baseplate:IsA("BasePart") then
		baseplate.Color = Color3.fromRGB(85, 135, 65)
		baseplate.Material = Enum.Material.Grass
		for _, child in baseplate:GetChildren() do
			if child:IsA("Texture") then
				child:Destroy()
			end
		end
	end
end

----------------------------------------------------------------------
-- Lifecycle (called by ServerMain)
----------------------------------------------------------------------
function MapService:Init() end

function MapService:Start()
	local oldMap = workspace:FindFirstChild("Map")
	if oldMap then
		oldMap:Destroy()
	end

	local mapFolder = Instance.new("Folder")
	mapFolder.Name = "Map"
	rng = Random.new(MAP.Seed)
	partCount = 0
	storeIndex = rng:NextInteger(0, 20)

	setupLighting()
	dressBaseplate()
	buildRoads(mapFolder)

	local districtFolders = {}
	for i = -MAP.GridRadius, MAP.GridRadius do
		for j = -MAP.GridRadius, MAP.GridRadius do
			local district = CityLayout.GetDistrict(i, j)
			local isPlotBlock = CityLayout.IsPlotBlock(i, j)
			districtFolders[district] = districtFolders[district] or makeFolder(district, mapFolder)
			local blockFolder = makeFolder(string.format("Block_%d_%d", i, j), districtFolders[district])
			local center = CityLayout.GetBlockCenter(i, j)

			-- Sidewalk around the edge, ground inside (river blocks build their own ring)
			if district ~= "River" then
				makePart("Sidewalk", Vector3.new(MAP.BlockSize, GROUND_TOP, MAP.BlockSize), Vector3.new(center.X, GROUND_TOP / 2, center.Z), SIDEWALK_COLOR, Enum.Material.Concrete, blockFolder)
				local lotStyle = if isPlotBlock then LOT_STYLES.EmpireRow else (LOT_STYLES[district] or LOT_STYLES.Prairie)
				makePart("Lot", Vector3.new(INNER * 2, 0.1, INNER * 2), Vector3.new(center.X, GROUND_TOP + 0.05, center.Z), lotStyle.Color, lotStyle.Material, blockFolder)
			end

			-- Street lamps on every corner
			for _, sx in { -1, 1 } do
				for _, sz in { -1, 1 } do
					buildLamp(blockFolder, Vector3.new(center.X + sx * CURB, GROUND_TOP, center.Z + sz * CURB))
				end
			end

			if district == "Plaza" then
				buildPlaza(blockFolder, center)
			elseif isPlotBlock then
				blockFolder.Name ..= "_Plots" -- left open: PlotService puts player plots here
			elseif district == "Park" then
				buildPark(blockFolder, center)
			elseif district == "River" then
				buildRiver(blockFolder, center, i, j)
				if j == 0 then
					-- The landmark arch bridge over the road on the north side of this block
					buildArchBridge(blockFolder, center.X, center.Z - CityLayout.CellSize / 2)
				end
			elseif district == "Downtown" then
				buildSidewalkTrees(blockFolder, center)
				if i == -2 and j == -1 then
					scratch(buildBallTower, center) -- Reunion Tower block: LandmarkService builds the real one
				elseif i == -1 and j == 1 then
					scratch(function(scratchFolder)
						forEachLot(center, 2, 0.85, function(x, z, w, d, dir)
							buildTower(scratchFolder, x, z, w, d, dir)
						end)
					end) -- Empire Sky Tower block (LandmarkService)
				elseif i == 1 and j == -1 then
					scratch(function(scratchFolder)
						forEachLot(center, 2, 0.85, function(x, z, w, d, dir)
							buildTower(scratchFolder, x, z, w, d, dir)
						end)
					end) -- Big D Bank Tower block (LandmarkService)
				else
					forEachLot(center, 2, 0.85, function(x, z, w, d, dir)
						buildTower(blockFolder, x, z, w, d, dir)
					end)
				end
			elseif district == "DeepEllum" then
				forEachLot(center, 2, 0.8, function(x, z, w, d, dir)
					local height = buildShop(blockFolder, x, z, w, d, dir, STORE_SETS.DeepEllum, 18, 30)
					buildMural(blockFolder, { X = x, Z = z, W = w, D = d }, dir, height)
				end)
			elseif district == "Uptown" then
				buildSidewalkTrees(blockFolder, center)
				forEachLot(center, 2, 0.8, function(x, z, w, d, dir)
					if rng:NextNumber() < 0.6 then
						buildMidrise(blockFolder, x, z, w, d, dir)
					else
						buildShop(blockFolder, x, z, w, d, dir, STORE_SETS.Uptown, 20, 34)
					end
				end)
			elseif district == "Highland" then
				buildSidewalkTrees(blockFolder, center)
				forEachLot(center, 2, 0.92, function(x, z, w, d, dir)
					buildMansion(blockFolder, x, z, w, d, dir)
				end)
				-- Stone "HIGHLAND PARK" monument on a corner of every block
				local corner = Vector3.new(center.X + INNER - 4, LOT_TOP, center.Z + INNER - 4)
				makePart("Monument", Vector3.new(8, 3.4, 1.6), CFrame.lookAt(corner + Vector3.new(0, 1.7, 0), corner + Vector3.new(5, 1.7, 5)), Color3.fromRGB(205, 195, 180), Enum.Material.Limestone, blockFolder)
				local plate = makePart("MonumentPlate", Vector3.new(7, 1.6, 0.2), CFrame.lookAt(corner + Vector3.new(0, 2, 0), corner + Vector3.new(5, 2, 5)) * CFrame.new(0, 0, -0.85), Color3.fromRGB(30, 35, 40), Enum.Material.Metal, blockFolder)
				local gui = Instance.new("SurfaceGui")
				gui.Face = Enum.NormalId.Front
				gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
				gui.PixelsPerStud = 30
				gui.Parent = plate
				local text = Instance.new("TextLabel")
				text.Size = UDim2.fromScale(1, 1)
				text.BackgroundTransparency = 1
				text.Text = "HIGHLAND PARK"
				text.TextColor3 = GOLD
				text.Font = Enum.Font.Garamond
				text.TextScaled = true
				text.Parent = gui
			elseif district == "Suburbs" then
				buildBlockFence(blockFolder, center, false)
				forEachLot(center, 3, 0.55, function(x, z, w, d, dir)
					if dir then
						buildHouse(blockFolder, x, z, w, d, dir)
					else
						buildGarden(blockFolder, x, z)
					end
				end)
			elseif district == "Southside" then
				buildBlockFence(blockFolder, center, true)
				forEachLot(center, 3, 0.62, function(x, z, w, d, dir)
					if not dir then
						buildCourt(blockFolder, x, z)
						return
					end
					local roll = rng:NextNumber()
					if roll < 0.35 then
						buildHouse(blockFolder, x, z, w, d, dir, true)
					elseif roll < 0.7 then
						buildApartment(blockFolder, x, z, w, d, dir)
					else
						local height = buildShop(blockFolder, x, z, w, d, dir, STORE_SETS.Southside, 14, 20)
						if rng:NextNumber() < 0.5 then
							buildMural(blockFolder, { X = x, Z = z, W = w, D = d }, dir, height)
						end
					end
				end)
				-- Street grit: dumpsters, a burning barrel, graffiti on the chain-link, potholes
				for _ = 1, 2 do
					local sx = if chance(0.5) then 1 else -1
					local sz = if chance(0.5) then 1 else -1
					local spot = Vector3.new(center.X + sx * (INNER - 6), LOT_TOP, center.Z + sz * detailRng:NextNumber(-20, 20))
					dumpster(blockFolder, CFrame.lookAt(spot, spot - Vector3.new(sx, 0, 0)))
				end
				if chance(0.7) then
					burnBarrel(blockFolder, Vector3.new(center.X + detailRng:NextNumber(-50, 50), LOT_TOP, center.Z + (if chance(0.5) then 1 else -1) * (INNER - 4)))
				end
				for _, sz in { -1, 1 } do
					if chance(0.7) then
						local sx = if chance(0.5) then 1 else -1
						graffiti(blockFolder, CFrame.new(center.X + sx * (INNER / 2 + 2), LOT_TOP + 2.5, center.Z + sz * (INNER - 0.3)), 12)
					end
				end
				for _ = 1, 3 do
					local spot = Vector3.new(center.X + detailRng:NextNumber(-60, 60), GROUND_TOP + 0.02, center.Z + (if chance(0.5) then 1 else -1) * (HALF - 4))
					makePart("Pothole", Vector3.new(0.1, 2.6, 3.4), CFrame.new(spot) * CFrame.Angles(0, detailRng:NextNumber(0, 3), math.rad(90)), Color3.fromRGB(35, 35, 38), Enum.Material.Asphalt, blockFolder, { Shape = Enum.PartType.Cylinder, CanCollide = false })
				end

			elseif district == "Industrial" then
				forEachLot(center, 2, 0.7, function(x, z, w, d, dir)
					buildWarehouse(blockFolder, x, z, w, d, dir)
				end)
				if rng:NextNumber() < 0.5 then
					buildRails(blockFolder, center)
				end
			elseif district == "FairGrounds" then
				-- Lone Star Stadium and Lone Star Thrills are built by LandmarkService
				if j % 2 == 0 then
					scratch(buildStadium, center)
				else
					scratch(buildFairRides, center)
				end
			elseif district == "Prairie" then
				buildPrairie(blockFolder, center)
			end
			if not isPlotBlock then
				streetLife(blockFolder, center, district, i, j)
			end
		end
	end

	-- Parent once at the end: much faster than adding parts to the world one by one
	mapFolder.Parent = workspace
	local okRiver, riverErr = pcall(carveRiver, mapFolder)
	if not okRiver then
		warn("[MapService] river failed:", riverErr)
	end
	print(string.format("[MapService] City built: %d parts (seed %d)", partCount, MAP.Seed))
end

return MapService
