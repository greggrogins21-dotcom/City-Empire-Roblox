-- HomeService
-- Location: ServerScriptService > Services > HomeService (ModuleScript)
-- Buying homes and furnishing them (tycoon style).
--   * Buy homes at Lone Star Realty (an interior in Uptown). Bigger homes = more furniture spots.
--   * The HOME button takes you inside your active home. Each player gets their own copy,
--     built far outside the city, with glowing empty spots you can furnish.
--   * Furniture costs cash once; picking it up puts it in storage so you can place it again free.
--   * Comfort (home base + furniture) boosts business income: +1% per 20 Comfort, max +30%.
-- Saved in data.Homes = { Owned = {id=true}, Active = id, Furniture = {[homeId] = {[spot]=id}}, Storage = {[id]=count} }

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Format = require(Shared:WaitForChild("Format"))
local HomeData = require(Shared:WaitForChild("HomeData"))
local FurnitureModels = require(Shared:WaitForChild("FurnitureModels"))
local CarModels = require(Shared:WaitForChild("CarModels"))
local RemoteService = require(script.Parent:WaitForChild("RemoteService"))
local GameEvents = require(script.Parent:WaitForChild("GameEvents"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local EconomyService = require(script.Parent:WaitForChild("EconomyService"))
local TravelService = require(script.Parent:WaitForChild("TravelService"))

local HomeService = {}

local HOME_ORIGIN = Vector3.new(12000, 0, 0)
local HOME_SPACING = 320

local instances = {} -- [player] = { Model, Origin, HomeId, Slots = {Vector3}, Placed = {[spot]=Model} }
local usedIndexes = {}
local returnSpots = {}
local folder

local function notify(player, message)
	RemoteService:FireClient(player, "Notify", message)
end

local function homesOf(player)
	local data = DataService:GetData(player)
	if not data then
		return nil
	end
	data.Homes = data.Homes or {}
	local homes = data.Homes
	homes.Owned = homes.Owned or {}
	if data.Unlocks.Mansion == true then
		homes.Owned.Mansion = true
	end
	homes.Furniture = homes.Furniture or {}
	homes.Storage = homes.Storage or {}
	return homes, data
end

-- Comfort of the active home -> IncomeBonus attribute (BusinessService reads it)
local function comfortOf(homes)
	local home = homes.Active and HomeData.GetHome(homes.Active)
	if not home then
		return 0
	end
	local comfort = home.BaseComfort
	for _ in (homes.Decor and homes.Decor[home.Id]) or {} do
		comfort += HomeData.DecorComfort(home)
	end
	for _, furnitureId in homes.Furniture[home.Id] or {} do
		local item = HomeData.GetFurniture(furnitureId)
		if item then
			comfort += item.Comfort
		end
	end
	return comfort
end

local function refreshBonus(player)
	local homes = homesOf(player)
	if homes then
		local comfort = comfortOf(homes)
		player:SetAttribute("Comfort", comfort)
		player:SetAttribute("IncomeBonus", HomeData.BonusFor(comfort))
	end
end

----------------------------------------------------------------------
-- Building a player's home
----------------------------------------------------------------------
local function part(model, name, size, cframe, color, material, props)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if props then
		for key, value in props do
			p[key] = value
		end
	end
	p.Parent = model
	return p
end

local buildBackdrop -- defined below

local STYLE = {
	Trailer = { Floor = Color3.fromRGB(200, 190, 160), FloorMat = Enum.Material.SmoothPlastic, Wall = Color3.fromRGB(150, 105, 60), WallMat = Enum.Material.WoodPlanks, Light = Color3.fromRGB(255, 235, 200), Backdrop = "TrailerPark" },
	Ranch = { Floor = Color3.fromRGB(140, 95, 60), FloorMat = Enum.Material.WoodPlanks, Wall = Color3.fromRGB(165, 115, 70), WallMat = Enum.Material.Wood, Light = Color3.fromRGB(255, 215, 160), Backdrop = "Pasture" },
	Villa = { Floor = Color3.fromRGB(200, 120, 80), FloorMat = Enum.Material.Slate, Wall = Color3.fromRGB(240, 228, 205), WallMat = Enum.Material.Plaster, Light = Color3.fromRGB(255, 225, 180), Backdrop = "Lake" },
	Penthouse = { Floor = Color3.fromRGB(28, 28, 32), FloorMat = Enum.Material.Marble, Wall = Color3.fromRGB(30, 30, 34), WallMat = Enum.Material.Marble, Light = Color3.fromRGB(235, 225, 255), Backdrop = "Night", GlassSides = true },
	Studio = { Floor = Color3.fromRGB(170, 120, 80), FloorMat = Enum.Material.WoodPlanks, Wall = Color3.fromRGB(165, 85, 65), WallMat = Enum.Material.Brick, Light = Color3.fromRGB(255, 220, 170) },
	House = { Floor = Color3.fromRGB(150, 105, 70), FloorMat = Enum.Material.WoodPlanks, Wall = Color3.fromRGB(235, 225, 205), WallMat = Enum.Material.Plaster, Light = Color3.fromRGB(255, 230, 190) },
	Loft = { Floor = Color3.fromRGB(150, 150, 152), FloorMat = Enum.Material.Concrete, Wall = Color3.fromRGB(90, 90, 96), WallMat = Enum.Material.Concrete, Light = Color3.fromRGB(240, 240, 255) },
	Mansion = { Floor = Color3.fromRGB(238, 234, 226), FloorMat = Enum.Material.Marble, Wall = Color3.fromRGB(245, 238, 222), WallMat = Enum.Material.Plaster, Light = Color3.fromRGB(255, 235, 190) },
}

-- Scenery outside the windows: a big sky panel plus things in the distance
function buildBackdrop(model, kind, W, H, D, at, home)
	local far = D / 2 + 28
	local function sky(color, transparency)
		part(model, "Sky", Vector3.new(W + 80, H + 40, 1), at(0, H / 2, far + 4), color, Enum.Material.Neon, { Transparency = transparency or 0.2 })
	end
	local rng = Random.new(#home.Id * 31)
	if kind == "Pasture" then
		sky(Color3.fromRGB(130, 190, 245), 0.1)
		part(model, "Sun", Vector3.new(8, 8, 1), at(-W * 0.3, H * 0.85, far + 3), Color3.fromRGB(255, 245, 200), Enum.Material.Neon, { Shape = Enum.PartType.Ball })
		part(model, "Pasture", Vector3.new(W + 80, 1, 40), at(0, -1, D / 2 + 20), Color3.fromRGB(110, 160, 70), Enum.Material.Grass)
		for k = -2, 2 do
			part(model, "Hill", Vector3.new(30, 30, 30), at(k * 30, -12, far), Color3.fromRGB(90, 140, 70), Enum.Material.Grass, { Shape = Enum.PartType.Ball })
		end
		-- Split-rail fence, a red barn, a windmill and a few longhorns
		for x = -W / 2 - 10, W / 2 + 10, 8 do
			part(model, "FencePost", Vector3.new(0.6, 3, 0.6), at(x, 1, D / 2 + 8), Color3.fromRGB(120, 85, 55), Enum.Material.Wood)
		end
		part(model, "FenceRail", Vector3.new(W + 20, 0.4, 0.3), at(0, 2, D / 2 + 8), Color3.fromRGB(120, 85, 55), Enum.Material.Wood)
		part(model, "Barn", Vector3.new(14, 10, 8), at(W * 0.3, 4, far - 6), Color3.fromRGB(170, 40, 35), Enum.Material.WoodPlanks)
		part(model, "BarnRoof", Vector3.new(15, 1, 9), at(W * 0.3, 9.5, far - 6), Color3.fromRGB(70, 60, 55), Enum.Material.Metal)
		part(model, "BarnDoor", Vector3.new(5, 6, 0.3), at(W * 0.3, 2.5, far - 10.1), Color3.fromRGB(240, 235, 225), Enum.Material.WoodPlanks)
		part(model, "Windmill", Vector3.new(0.8, 16, 0.8), at(-W * 0.25, 7, far - 8), Color3.fromRGB(150, 150, 155), Enum.Material.Metal)
		for k = 0, 5 do
			part(model, "WindmillBlade", Vector3.new(0.4, 4, 0.2), at(-W * 0.25, 15, far - 8.6) * CFrame.Angles(0, 0, k / 6 * math.pi * 2) * CFrame.new(0, 2, 0), Color3.fromRGB(200, 200, 205), Enum.Material.Metal)
		end
		for k = 0, 3 do
			local x = -W * 0.1 + k * 9
			local z = D / 2 + 14 + (k % 2) * 4
			part(model, "CowBody", Vector3.new(5, 2.4, 2.4), at(x, 2.6, z), Color3.fromRGB(150, 90, 50), Enum.Material.SmoothPlastic)
			part(model, "CowHead", Vector3.new(1.6, 1.6, 1.6), at(x - 3, 3.2, z), Color3.fromRGB(150, 90, 50), Enum.Material.SmoothPlastic)
			part(model, "CowHorns", Vector3.new(0.3, 0.3, 4.2), at(x - 3.2, 4.1, z), Color3.fromRGB(240, 235, 220), Enum.Material.SmoothPlastic)
			for _, dx in { -1.8, 1.8 } do
				for _, dz in { -0.8, 0.8 } do
					part(model, "CowLeg", Vector3.new(0.5, 1.6, 0.5), at(x + dx, 0.8, z + dz), Color3.fromRGB(120, 70, 40), Enum.Material.SmoothPlastic)
				end
			end
		end
	elseif kind == "Lake" then
		sky(Color3.fromRGB(255, 175, 120), 0.15)
		part(model, "Sun", Vector3.new(12, 12, 1), at(W * 0.2, H * 0.5, far + 3), Color3.fromRGB(255, 225, 150), Enum.Material.Neon, { Shape = Enum.PartType.Ball })
		part(model, "Terrace", Vector3.new(W + 10, 1, 10), at(0, -0.5, D / 2 + 6), Color3.fromRGB(220, 200, 175), Enum.Material.Sandstone)
		part(model, "Balustrade", Vector3.new(W + 10, 2.6, 0.6), at(0, 1.3, D / 2 + 10.8), Color3.fromRGB(240, 232, 215), Enum.Material.Limestone)
		part(model, "Lake", Vector3.new(W + 80, 0.5, 50), at(0, -2, far - 14), Color3.fromRGB(70, 130, 180), Enum.Material.Glass, { Transparency = 0.1, Reflectance = 0.3 })
		part(model, "FarShore", Vector3.new(W + 80, 6, 4), at(0, -1, far + 1), Color3.fromRGB(60, 100, 60), Enum.Material.Grass)
		for k = 0, 9 do
			part(model, "FarTree", Vector3.new(6, 6, 6), at(-W / 2 - 20 + k * (W + 40) / 9, 4, far), Color3.fromRGB(50, 90, 50), Enum.Material.Grass, { Shape = Enum.PartType.Ball })
		end
		for k = 0, 2 do
			local x = -W * 0.3 + k * W * 0.3
			part(model, "BoatHull", Vector3.new(6, 1.2, 2), at(x, -1.2, far - 10 - k * 4), Color3.fromRGB(245, 245, 240), Enum.Material.SmoothPlastic)
			part(model, "BoatSail", Vector3.new(0.2, 7, 4), at(x, 3, far - 10 - k * 4) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(255, 255, 250), Enum.Material.Fabric)
		end
		for _, x in { -W / 2 + 4, W / 2 - 4 } do
			part(model, "TerracePot", Vector3.new(2.4, 2, 2.4), at(x, 1, D / 2 + 6), Color3.fromRGB(190, 100, 60), Enum.Material.Concrete)
			part(model, "Cypress", Vector3.new(10, 3, 3), at(x, 7, D / 2 + 6) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(40, 90, 45), Enum.Material.Grass, { Shape = Enum.PartType.Cylinder })
		end
	elseif kind == "Night" then
		-- Downtown Dallas at night, far below: lit windows, Reunion Tower's glowing ball
		sky(Color3.fromRGB(20, 20, 50), 0.05)
		part(model, "Moon", Vector3.new(6, 6, 1), at(-W * 0.35, H + 8, far + 3), Color3.fromRGB(235, 235, 255), Enum.Material.Neon, { Shape = Enum.PartType.Ball })
		local windowColors = { Color3.fromRGB(255, 220, 140), Color3.fromRGB(180, 210, 255), Color3.fromRGB(255, 240, 200) }
		for side = -1, 1 do
			local zBase = if side == 0 then far - 6 else 0
			for k = 0, 9 do
				local h = rng:NextNumber(14, H + 30)
				local offset = -W / 2 - 30 + k * (W + 60) / 9
				local center = if side == 0 then Vector3.new(offset, h / 2 - 20, zBase) else Vector3.new(side * (W / 2 + 30), h / 2 - 20, -D / 2 + k * D / 9)
				local tower = part(model, "Tower", Vector3.new(10, h, 10), at(center.X, center.Y, center.Z), Color3.fromRGB(25, 25, 40), Enum.Material.SmoothPlastic)
				local _ = tower
				for row = 0, math.floor(h / 6) - 1 do
					if rng:NextNumber() < 0.6 then
						local faceOffset = if side == 0 then Vector3.new(0, 0, -5.1) else Vector3.new(-side * 5.1, 0, 0)
						local size = if side == 0 then Vector3.new(7, 1.2, 0.2) else Vector3.new(0.2, 1.2, 7)
						part(model, "LitWindows", size, at(center.X + faceOffset.X, center.Y - h / 2 + 3 + row * 6, center.Z + faceOffset.Z), windowColors[rng:NextInteger(1, #windowColors)], Enum.Material.Neon)
					end
				end
			end
		end
		part(model, "ReunionShaft", Vector3.new(3, 40, 3), at(W * 0.25, 0, far - 12), Color3.fromRGB(60, 60, 70), Enum.Material.Concrete)
		part(model, "ReunionBall", Vector3.new(12, 12, 12), at(W * 0.25, 24, far - 12), Color3.fromRGB(255, 255, 255), Enum.Material.Neon, { Shape = Enum.PartType.Ball, Transparency = 0.3 })
		-- Terrace with a sky pool right outside the back window
		part(model, "SkyTerrace", Vector3.new(W, 1, 14), at(0, -0.5, D / 2 + 7.5), Color3.fromRGB(40, 40, 46), Enum.Material.Marble)
		part(model, "SkyPool", Vector3.new(W - 20, 0.3, 8), at(0, 0.15, D / 2 + 8), Color3.fromRGB(40, 160, 255), Enum.Material.Neon, { Transparency = 0.25 })
		part(model, "SkyRail", Vector3.new(W, 3, 0.3), at(0, 1.5, D / 2 + 14.6), Color3.fromRGB(150, 180, 220), Enum.Material.Glass, { Transparency = 0.6 })
	elseif kind == "TrailerPark" then
		sky(Color3.fromRGB(235, 190, 140), 0.15)
		part(model, "Dirt", Vector3.new(W + 80, 1, 40), at(0, -1, D / 2 + 20), Color3.fromRGB(170, 140, 100), Enum.Material.Ground)
		local trailerColors = { Color3.fromRGB(230, 225, 210), Color3.fromRGB(180, 200, 220), Color3.fromRGB(220, 200, 150) }
		for k = 0, 3 do
			local x = -W / 2 - 6 + k * (W + 12) / 3
			part(model, "OtherTrailer", Vector3.new(16, 7, 7), at(x, 3.5, D / 2 + 18 + (k % 2) * 6), trailerColors[(k % #trailerColors) + 1], Enum.Material.Metal)
			part(model, "TrailerStripe", Vector3.new(16.1, 0.8, 7.1), at(x, 4, D / 2 + 18 + (k % 2) * 6), Color3.fromRGB(150, 90, 50), Enum.Material.SmoothPlastic)
		end
		part(model, "WaterTowerLegs", Vector3.new(2, 24, 2), at(W * 0.35, 8, far - 4), Color3.fromRGB(120, 120, 125), Enum.Material.Metal)
		local tank = part(model, "WaterTower", Vector3.new(8, 12, 12), at(W * 0.35, 22, far - 4) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(220, 225, 230), Enum.Material.Metal, { Shape = Enum.PartType.Cylinder })
		local label = Instance.new("SurfaceGui")
		label.Face = Enum.NormalId.Front
		label.Parent = tank
		local text = Instance.new("TextLabel")
		text.Size = UDim2.fromScale(1, 1)
		text.BackgroundTransparency = 1
		text.Text = "DALLAS"
		text.TextScaled = true
		text.Font = Enum.Font.GothamBlack
		text.TextColor3 = Color3.fromRGB(40, 70, 140)
		text.Parent = label
		part(model, "Clothesline", Vector3.new(14, 0.1, 0.1), at(-W * 0.2, 5, D / 2 + 6), Color3.fromRGB(230, 230, 230), Enum.Material.SmoothPlastic)
		for k = 0, 3 do
			part(model, "Laundry", Vector3.new(2, 2.4, 0.1), at(-W * 0.2 - 5 + k * 3.2, 3.8, D / 2 + 6), ({ Color3.fromRGB(220, 60, 60), Color3.fromRGB(60, 110, 210), Color3.fromRGB(240, 240, 230), Color3.fromRGB(240, 200, 60) })[k + 1], Enum.Material.Fabric)
		end
	else
		-- Default: sunset skyline
		sky(Color3.fromRGB(255, 160, 100), 0.2)
		part(model, "Sun", Vector3.new(10, 10, 1), at(W * 0.25, H * 0.7, D / 2 + 29), Color3.fromRGB(255, 230, 150), Enum.Material.Neon, { Shape = Enum.PartType.Ball })
		for x = -W / 2 - 15, W / 2 + 15, 7 do
			local h = rng:NextNumber(6, H + 10)
			part(model, "Skyline", Vector3.new(6.5, h, 1), at(x, h / 2 - 4, D / 2 + 25), Color3.fromRGB(40, 30, 60), Enum.Material.SmoothPlastic)
		end
	end
end

-- Floors for each kind of room: { color, material } (anything else uses the home's own floor)
local ROOM_FLOORS = {
	Kitchen = { Color3.fromRGB(232, 230, 225), Enum.Material.Marble },
	Bathroom = { Color3.fromRGB(220, 232, 238), Enum.Material.CeramicTiles },
	["Spa Bath"] = { Color3.fromRGB(70, 70, 76), Enum.Material.Marble },
	Garage = { Color3.fromRGB(120, 122, 128), Enum.Material.Concrete },
	["Car Gallery"] = { Color3.fromRGB(25, 25, 30), Enum.Material.Marble },
	Gym = { Color3.fromRGB(45, 45, 50), Enum.Material.Rubber },
	Pool = { Color3.fromRGB(240, 236, 228), Enum.Material.Marble },
	["Sky Pool"] = { Color3.fromRGB(30, 30, 36), Enum.Material.Marble },
	Theater = { Color3.fromRGB(60, 20, 30), Enum.Material.Carpet },
	Courtyard = { Color3.fromRGB(215, 200, 175), Enum.Material.Cobblestone },
	Library = { Color3.fromRGB(90, 60, 38), Enum.Material.WoodPlanks },
	["Game Room"] = { Color3.fromRGB(40, 50, 90), Enum.Material.Carpet },
	Bedroom = { Color3.fromRGB(190, 175, 160), Enum.Material.Carpet },
	["Master Bedroom"] = { Color3.fromRGB(170, 150, 135), Enum.Material.Carpet },
	["Master Suite"] = { Color3.fromRGB(200, 195, 185), Enum.Material.Carpet },
	Foyer = { Color3.fromRGB(240, 236, 228), Enum.Material.Marble },
	["Grand Hall"] = { Color3.fromRGB(240, 236, 228), Enum.Material.Marble },
}
local GOLD = Color3.fromRGB(235, 190, 70)
local WHITE = Color3.fromRGB(245, 245, 242)
local DARK = Color3.fromRGB(30, 30, 35)

-- Built-in features for each kind of room (everything relative to the room's rectangle)
local function decorateRoom(model, room, at, home, style, isBackRow)
	local H = home.Size.Y
	local x0, z0 = room.X, room.Z
	local W, D = room.W, room.D
	local name = room.Name
	local function chandelier(x, z, radius, tiers)
		part(model, "ChandelierChain", Vector3.new(0.3, 3, 0.3), at(x, H - 1.5, z), GOLD, Enum.Material.Metal)
		for tier = 0, tiers - 1 do
			local r = radius - tier * 1.4
			for n = 0, 9 do
				local angle = n / 10 * math.pi * 2
				part(model, "Crystal", Vector3.new(0.4, 1.4, 0.4), at(x + math.cos(angle) * r, H - 4 + tier * 1.4, z + math.sin(angle) * r), Color3.fromRGB(255, 248, 225), Enum.Material.Neon, { CanCollide = false })
			end
		end
		local glow = part(model, "ChandelierGlow", Vector3.new(1.6, 1.6, 1.6), at(x, H - 4.4, z), Color3.fromRGB(255, 240, 200), Enum.Material.Neon, { Shape = Enum.PartType.Ball, CanCollide = false })
		local light = Instance.new("PointLight")
		light.Range = 30
		light.Brightness = 1.3
		light.Color = Color3.fromRGB(255, 235, 190)
		light.Parent = glow
	end
	local function rug(color)
		part(model, "Rug", Vector3.new(math.min(W - 14, 18), 0.06, math.min(D - 14, 12)), at(x0, 0.03, z0), color, Enum.Material.Fabric)
	end

	if name == "Kitchen" then
		local backZ = room.MaxZ - 1.6
		local length = W - 4
		part(model, "Cabinets", Vector3.new(length, 3.4, 2.6), at(x0, 1.7, backZ), Color3.fromRGB(70, 60, 55), Enum.Material.Wood)
		part(model, "Countertop", Vector3.new(length + 0.3, 0.3, 2.9), at(x0, 3.55, backZ), Color3.fromRGB(240, 238, 232), Enum.Material.Marble)
		for k = 0, math.floor(length / 3) - 1 do
			part(model, "CabinetHandle", Vector3.new(0.8, 0.12, 0.12), at(x0 - length / 2 + 1.5 + k * 3, 2.9, backZ - 1.36), Color3.fromRGB(200, 200, 205), Enum.Material.Metal)
		end
		part(model, "Stovetop", Vector3.new(3.6, 0.1, 2.2), at(x0 - length * 0.2, 3.72, backZ), DARK, Enum.Material.Glass)
		for k = 0, 3 do
			part(model, "Burner", Vector3.new(0.1, 0.9, 0.9), at(x0 - length * 0.2 - 0.9 + (k % 2) * 1.8, 3.78, backZ - 0.5 + math.floor(k / 2) * 1), Color3.fromRGB(80, 80, 86), Enum.Material.Metal, { Shape = Enum.PartType.Cylinder, CFrame = at(x0 - length * 0.2 - 0.9 + (k % 2) * 1.8, 3.78, backZ - 0.5 + math.floor(k / 2) * 1) * CFrame.Angles(0, 0, math.rad(90)) })
		end
		part(model, "Sink", Vector3.new(2.6, 0.2, 1.8), at(x0 + length * 0.2, 3.62, backZ), Color3.fromRGB(190, 195, 200), Enum.Material.Metal)
		part(model, "Faucet", Vector3.new(0.25, 1.2, 0.25), at(x0 + length * 0.2, 4.3, backZ + 0.9), Color3.fromRGB(200, 200, 205), Enum.Material.Metal)
		part(model, "BuiltInFridge", Vector3.new(3.4, 7.5, 2.8), at(room.MaxX - 2.2, 3.75, backZ - 0.1), Color3.fromRGB(200, 202, 208), Enum.Material.Metal)
		if not isBackRow then
			part(model, "UpperCabinets", Vector3.new(length - 4, 2.6, 1.4), at(x0, 7.6, room.MaxZ - 0.9), Color3.fromRGB(70, 60, 55), Enum.Material.Wood)
		end
		if D >= 20 and W >= 18 then
			-- Island with stools and pendant lights
			part(model, "Island", Vector3.new(math.min(W * 0.45, 14), 3.4, 3.6), at(x0, 1.7, z0 + 1), Color3.fromRGB(240, 238, 232), Enum.Material.Marble)
			for k = -1, 1 do
				part(model, "Stool", Vector3.new(1.4, 0.4, 1.4), at(x0 + k * 3, 2.6, z0 - 1.6), Color3.fromRGB(40, 40, 44), Enum.Material.Leather)
				part(model, "StoolLeg", Vector3.new(0.3, 2.4, 0.3), at(x0 + k * 3, 1.2, z0 - 1.6), Color3.fromRGB(200, 200, 205), Enum.Material.Metal)
				local pendant = part(model, "Pendant", Vector3.new(1.2, 0.8, 1.2), at(x0 + k * 3, H - 3, z0 + 1), GOLD, Enum.Material.Neon)
				local _ = pendant
			end
		end
	elseif name == "Bathroom" or name == "Spa Bath" then
		local backZ = room.MaxZ - 2.4
		if name == "Spa Bath" then
			FurnitureModels.Build("HotTub", CFrame.new(at(x0 - W * 0.2, 0, backZ - 2)), model)
		else
			part(model, "Tub", Vector3.new(7, 2.4, 3.6), at(x0 - W * 0.2, 1.2, backZ), WHITE, Enum.Material.SmoothPlastic)
			part(model, "TubWater", Vector3.new(6.2, 0.2, 2.8), at(x0 - W * 0.2, 2.25, backZ), Color3.fromRGB(150, 210, 240), Enum.Material.Glass, { Transparency = 0.3 })
		end
		-- Glass shower in the corner
		part(model, "ShowerBase", Vector3.new(5, 0.3, 5), at(room.MaxX - 3, 0.15, room.MaxZ - 3), Color3.fromRGB(230, 230, 232), Enum.Material.Marble)
		part(model, "ShowerGlass", Vector3.new(0.2, 8, 5), at(room.MaxX - 5.5, 4.15, room.MaxZ - 3), Color3.fromRGB(210, 230, 240), Enum.Material.Glass, { Transparency = 0.6 })
		part(model, "ShowerGlass", Vector3.new(5, 8, 0.2), at(room.MaxX - 3, 4.15, room.MaxZ - 5.5), Color3.fromRGB(210, 230, 240), Enum.Material.Glass, { Transparency = 0.6 })
		part(model, "ShowerHead", Vector3.new(0.8, 0.3, 0.8), at(room.MaxX - 3, 8, room.MaxZ - 1.2), Color3.fromRGB(200, 200, 205), Enum.Material.Metal)
		-- Vanity with a mirror on the side wall, and a toilet
		part(model, "Vanity", Vector3.new(2.4, 3.2, 6), at(room.MinX + 1.5, 1.6, z0), Color3.fromRGB(240, 238, 232), Enum.Material.Marble)
		part(model, "Basin", Vector3.new(1.6, 0.2, 1.8), at(room.MinX + 1.5, 3.25, z0), Color3.fromRGB(250, 250, 250), Enum.Material.SmoothPlastic)
		part(model, "BathMirror", Vector3.new(0.2, 4, 5), at(room.MinX + 0.4, 6.4, z0), Color3.fromRGB(205, 220, 230), Enum.Material.Glass, { Reflectance = 0.6 })
		part(model, "MirrorLight", Vector3.new(0.3, 0.3, 5), at(room.MinX + 0.5, 8.7, z0), Color3.fromRGB(255, 245, 225), Enum.Material.Neon)
		part(model, "Toilet", Vector3.new(1.8, 1.6, 2.4), at(room.MinX + 1.6, 0.8, room.MinZ + 3), WHITE, Enum.Material.SmoothPlastic)
		part(model, "ToiletTank", Vector3.new(1.8, 1.8, 0.8), at(room.MinX + 0.9, 2.2, room.MinZ + 3), WHITE, Enum.Material.SmoothPlastic)
		part(model, "TowelRack", Vector3.new(3, 0.2, 0.2), at(x0, 5, room.MinZ + 0.4), Color3.fromRGB(200, 200, 205), Enum.Material.Metal)
		part(model, "Towel", Vector3.new(2.4, 2.2, 0.15), at(x0, 4, room.MinZ + 0.5), Color3.fromRGB(240, 240, 235), Enum.Material.Fabric)
	elseif name == "Garage" or name == "Car Gallery" then
		local gallery = name == "Car Gallery"
		local count = math.max(1, math.floor(W / 14))
		local paints = { Color3.fromRGB(200, 30, 35), Color3.fromRGB(25, 25, 30), GOLD, Color3.fromRGB(30, 90, 180) }
		local specs = { { "Hyper", "Hyper", Vector3.new(7, 1.7, 13.5) }, { "Coupe", "Coupe", Vector3.new(6.8, 1.8, 13) }, { "SUV", "SUV", Vector3.new(7.4, 3, 15) } }
		for k = 1, count do
			local x = room.MinX + W * (k - 0.5) / count
			local spec = specs[(k - 1) % #specs + 1]
			if gallery then
				part(model, "Turntable", Vector3.new(0.4, 16, 16), at(x, 0.2, z0) * CFrame.Angles(0, 0, math.rad(90)), DARK, Enum.Material.Metal, { Shape = Enum.PartType.Cylinder })
				part(model, "TurntableRing", Vector3.new(0.42, 16.6, 16.6), at(x, 0.15, z0) * CFrame.Angles(0, 0, math.rad(90)), GOLD, Enum.Material.Neon, { Shape = Enum.PartType.Cylinder })
				local spot = part(model, "CarSpotlight", Vector3.new(1.6, 0.3, 1.6), at(x, H - 0.3, z0), Color3.fromRGB(255, 250, 240), Enum.Material.Neon)
				local light = Instance.new("SpotLight")
				light.Face = Enum.NormalId.Bottom
				light.Range = H + 6
				light.Brightness = 3
				light.Parent = spot
			else
				for _, side in { -1, 1 } do
					part(model, "ParkingLine", Vector3.new(0.3, 0.05, 16), at(x + side * 5, 0.03, z0), Color3.fromRGB(240, 200, 50))
				end
			end
			local car = Instance.new("Model")
			car.Name = "HomeCar"
			CarModels.Build({ Id = spec[1], Style = spec[2], Size = spec[3], Color = paints[(k - 1) % #paints + 1] }, car, nil, at(x, if gallery then 0.4 else 0.1, z0) * CFrame.Angles(0, if gallery then math.rad(30) else 0, 0))
			car.Parent = model
		end
		if not gallery then
			part(model, "GarageDoor", Vector3.new(W - 6, H * 0.7, 0.4), at(x0, H * 0.35, room.MinZ + 0.3), Color3.fromRGB(190, 192, 196), Enum.Material.Metal)
			part(model, "Pegboard", Vector3.new(0.3, 6, D - 10), at(room.MinX + 0.4, 6, z0), Color3.fromRGB(170, 130, 90), Enum.Material.Cardboard)
			part(model, "ToolChest", Vector3.new(2.4, 5, 5), at(room.MinX + 1.6, 2.5, room.MaxZ - 5), Color3.fromRGB(200, 30, 30), Enum.Material.Metal)
		end
	elseif name == "Pool" or name == "Sky Pool" then
		local poolW, poolD = W - 14, D - 16
		part(model, "PoolEdge", Vector3.new(poolW + 3, 0.6, poolD + 3), at(x0, 0.3, z0 + 2), Color3.fromRGB(235, 232, 225), Enum.Material.Marble)
		part(model, "PoolWater", Vector3.new(poolW, 0.4, poolD), at(x0, 0.55, z0 + 2), Color3.fromRGB(60, 175, 235), Enum.Material.Glass, { Transparency = 0.25, CanCollide = false })
		local glow = part(model, "PoolGlow", Vector3.new(poolW, 0.2, poolD), at(x0, 0.25, z0 + 2), Color3.fromRGB(60, 200, 255), Enum.Material.Neon)
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(80, 200, 255)
		light.Range = 30
		light.Parent = glow
		for k = 0, math.floor(poolW / 7) - 1 do
			local lx = x0 - poolW / 2 + 3.5 + k * 7
			part(model, "Lounger", Vector3.new(2.4, 0.5, 6), at(lx, 1.2, room.MinZ + 4.5) * CFrame.Angles(math.rad(-8), 0, 0), WHITE, Enum.Material.Fabric)
			part(model, "LoungerBase", Vector3.new(2.2, 0.8, 5.6), at(lx, 0.4, room.MinZ + 4.5), Color3.fromRGB(140, 100, 70), Enum.Material.Wood)
		end
		for _, sx in { -1, 1 } do
			part(model, "IndoorPalm", Vector3.new(1, 9, 1), at(x0 + sx * (W / 2 - 3), 4.5, room.MinZ + 3), Color3.fromRGB(120, 90, 60), Enum.Material.Wood)
			part(model, "PalmLeaves", Vector3.new(6, 6, 6), at(x0 + sx * (W / 2 - 3), 9.4, room.MinZ + 3), Color3.fromRGB(60, 140, 60), Enum.Material.Grass, { Shape = Enum.PartType.Ball })
		end
	elseif name == "Theater" then
		-- Big screen on the front wall, three rows of recliners on risers facing it
		part(model, "ScreenFrame", Vector3.new(W - 6, H * 0.5, 0.4), at(x0, H * 0.45, room.MinZ + 0.4), DARK, Enum.Material.Metal)
		part(model, "Screen", Vector3.new(W - 7.4, H * 0.5 - 1.4, 0.2), at(x0, H * 0.45, room.MinZ + 0.65), Color3.fromRGB(120, 170, 255), Enum.Material.Neon)
		for row = 0, 2 do
			local z = room.MinZ + D * 0.42 + row * 5.5
			local y = row * 1
			if row > 0 then
				part(model, "Riser", Vector3.new(W - 4, y, 5.5), at(x0, y / 2, z), Color3.fromRGB(50, 18, 26), Enum.Material.Carpet)
			end
			for k = 0, math.floor((W - 8) / 4.5) - 1 do
				local x = room.MinX + 4 + k * 4.5 + 2.25
				part(model, "Recliner", Vector3.new(3.6, 1.6, 3.6), at(x, y + 0.8, z), Color3.fromRGB(150, 25, 40), Enum.Material.Leather)
				part(model, "ReclinerBack", Vector3.new(3.6, 3, 0.8), at(x, y + 2.6, z + 1.6), Color3.fromRGB(150, 25, 40), Enum.Material.Leather)
			end
		end
		part(model, "PopcornMachine", Vector3.new(2.4, 5, 2.4), at(room.MaxX - 2.5, 2.5, room.MaxZ - 3), Color3.fromRGB(220, 40, 40), Enum.Material.Metal)
		part(model, "PopcornGlass", Vector3.new(2.2, 2.2, 2.2), at(room.MaxX - 2.5, 3.8, room.MaxZ - 3), Color3.fromRGB(255, 240, 180), Enum.Material.Neon, { Transparency = 0.3 })
		for _, sx in { -1, 1 } do
			part(model, "AisleGlow", Vector3.new(0.3, 0.2, D - 6), at(x0 + sx * (W / 2 - 1), 0.15, z0), Color3.fromRGB(255, 80, 120), Enum.Material.Neon)
		end
	elseif name == "Grand Hall" or name == "Foyer" then
		part(model, "MedallionRing", Vector3.new(0.06, 16, 16), at(x0, 0.04, z0 - D * 0.15) * CFrame.Angles(0, 0, math.rad(90)), GOLD, Enum.Material.Metal, { Shape = Enum.PartType.Cylinder })
		part(model, "Medallion", Vector3.new(0.07, 15, 15), at(x0, 0.05, z0 - D * 0.15) * CFrame.Angles(0, 0, math.rad(90)), DARK, Enum.Material.Marble, { Shape = Enum.PartType.Cylinder })
		for n = 0, 4 do
			part(model, "MedallionStar", Vector3.new(1.6, 0.1, 6.2), at(x0, 0.08, z0 - D * 0.15) * CFrame.Angles(0, n / 5 * math.pi * 2, 0) * CFrame.new(0, 0, -2.6), GOLD, Enum.Material.Metal)
		end
		chandelier(x0, z0 - D * 0.15, 5, 3)
		if name == "Grand Hall" then
			-- Double staircase up the back to a balcony landing
			local landingY = math.min(H - 8, 12)
			part(model, "Landing", Vector3.new(W - 6, 1, 8), at(x0, landingY - 0.5, room.MaxZ - 4), Color3.fromRGB(240, 236, 228), Enum.Material.Marble)
			part(model, "LandingRail", Vector3.new(W - 6, 3, 0.3), at(x0, landingY + 1.5, room.MaxZ - 8), Color3.fromRGB(200, 225, 240), Enum.Material.Glass, { Transparency = 0.5 })
			part(model, "LandingRailTop", Vector3.new(W - 6, 0.3, 0.5), at(x0, landingY + 3.1, room.MaxZ - 8), GOLD, Enum.Material.Metal)
			for _, sx in { -1, 1 } do
				local steps = math.floor(landingY)
				for k = 0, steps - 1 do
					part(model, "Stair", Vector3.new(5, 1, 1.2), at(x0 + sx * (W / 2 - 4.5), 0.5 + k, room.MaxZ - 8 - steps * 1.2 + k * 1.2), Color3.fromRGB(245, 242, 235), Enum.Material.Marble)
					part(model, "StairRunner", Vector3.new(3, 0.06, 1.2), at(x0 + sx * (W / 2 - 4.5), 1.03 + k, room.MaxZ - 8 - steps * 1.2 + k * 1.2), Color3.fromRGB(130, 20, 35), Enum.Material.Carpet)
				end
			end
			for _, sx in { -1, 1 } do
				for _, dz in { -0.3, 0.15 } do
					part(model, "Column", Vector3.new(2.4, H, 2.4), at(x0 + sx * (W / 2 - 9), H / 2, z0 + D * dz), Color3.fromRGB(250, 246, 236), Enum.Material.Marble)
					part(model, "ColumnGold", Vector3.new(2.8, 0.5, 2.8), at(x0 + sx * (W / 2 - 9), 0.25, z0 + D * dz), GOLD, Enum.Material.Metal)
				end
			end
		end
	elseif name == "Grand Living" then
		part(model, "LoungeRug", Vector3.new(30, 0.08, 30), at(x0, 0.04, z0), Color3.fromRGB(70, 60, 80), Enum.Material.Carpet)
		for k = 0, 3 do
			local angle = k / 4 * math.pi * 2
			local pos = at(x0 + math.cos(angle) * 10, 0, z0 + math.sin(angle) * 10).Position
			FurnitureModels.Build("Couch", CFrame.lookAt(pos, at(x0, 0, z0).Position), model)
		end
		part(model, "FireTable", Vector3.new(7, 1.4, 3.5), at(x0, 0.7, z0), DARK, Enum.Material.Marble)
		local flame = part(model, "FireTableFlame", Vector3.new(5.6, 0.8, 0.8), at(x0, 1.8, z0), Color3.fromRGB(255, 140, 50), Enum.Material.Neon, { Transparency = 0.2 })
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 150, 70)
		light.Range = 20
		light.Parent = flame
		chandelier(x0, z0, 6, 3)
	elseif name == "Courtyard" then
		part(model, "FountainBasin", Vector3.new(1.4, 14, 14), at(x0, 0.7, z0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(235, 228, 210), Enum.Material.Limestone, { Shape = Enum.PartType.Cylinder })
		part(model, "FountainWater", Vector3.new(0.2, 13, 13), at(x0, 1.35, z0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(80, 170, 220), Enum.Material.Glass, { Shape = Enum.PartType.Cylinder, Transparency = 0.3, CanCollide = false })
		part(model, "FountainPillar", Vector3.new(4, 1.4, 1.4), at(x0, 3, z0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(235, 228, 210), Enum.Material.Limestone, { Shape = Enum.PartType.Cylinder })
		part(model, "FountainBowl", Vector3.new(0.8, 5, 5), at(x0, 5.2, z0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(235, 228, 210), Enum.Material.Limestone, { Shape = Enum.PartType.Cylinder })
		part(model, "FountainSpray", Vector3.new(2.6, 0.8, 0.8), at(x0, 6.8, z0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(190, 230, 255), Enum.Material.Neon, { Shape = Enum.PartType.Cylinder, Transparency = 0.4, CanCollide = false })
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local tx, tz = x0 + sx * (W / 2 - 5), z0 + sz * (D / 2 - 5)
				part(model, "OlivePot", Vector3.new(2.6, 2.4, 2.6), at(tx, 1.2, tz), Color3.fromRGB(190, 100, 60), Enum.Material.Concrete)
				part(model, "OliveTrunk", Vector3.new(0.6, 5, 0.6), at(tx, 4.6, tz), Color3.fromRGB(110, 90, 70), Enum.Material.Wood)
				part(model, "OliveLeaves", Vector3.new(4.4, 4.4, 4.4), at(tx, 8, tz), Color3.fromRGB(110, 140, 90), Enum.Material.Grass, { Shape = Enum.PartType.Ball })
			end
		end
		part(model, "Skylight", Vector3.new(W - 8, 0.2, D - 8), at(x0, H - 0.1, z0), Color3.fromRGB(180, 220, 255), Enum.Material.Neon, { Transparency = 0.3 })
	elseif name == "Great Room" then
		part(model, "FireplaceStone", Vector3.new(4, H, 16), at(room.MinX + 2, H / 2, z0), Color3.fromRGB(140, 130, 120), Enum.Material.Cobblestone)
		part(model, "Hearth", Vector3.new(6, 1, 14), at(room.MinX + 4, 0.5, z0), Color3.fromRGB(110, 100, 95), Enum.Material.Slate)
		part(model, "FireOpening", Vector3.new(0.4, 4, 8), at(room.MinX + 4.05, 3, z0), Color3.fromRGB(20, 15, 12))
		local fire = part(model, "Fire", Vector3.new(1.2, 2.2, 6), at(room.MinX + 3.8, 2.1, z0), Color3.fromRGB(255, 130, 40), Enum.Material.Neon)
		local fireLight = Instance.new("PointLight")
		fireLight.Color = Color3.fromRGB(255, 140, 60)
		fireLight.Range = 24
		fireLight.Brightness = 1.6
		fireLight.Parent = fire
		part(model, "Mantel", Vector3.new(2, 0.6, 12), at(room.MinX + 4.2, 6, z0), Color3.fromRGB(100, 65, 38), Enum.Material.Wood)
		part(model, "Skull", Vector3.new(1.4, 2, 1.4), at(room.MinX + 4.2, 10, z0), Color3.fromRGB(240, 235, 220))
		part(model, "Horns", Vector3.new(0.5, 0.5, 9), at(room.MinX + 4.3, 10.8, z0), Color3.fromRGB(235, 225, 200))
		for x = room.MinX + 6, room.MaxX - 6, 9 do
			part(model, "LogBeam", Vector3.new(1.6, 1.6, D), at(x, H - 1, z0), Color3.fromRGB(110, 72, 42), Enum.Material.Wood)
		end
		part(model, "WheelRim", Vector3.new(0.4, 7, 7), at(x0, H - 4, z0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(90, 60, 35), Enum.Material.Wood, { Shape = Enum.PartType.Cylinder })
		for k = 0, 7 do
			local angle = k / 8 * math.pi * 2
			part(model, "Candle", Vector3.new(0.4, 0.8, 0.4), at(x0 + math.cos(angle) * 3.4, H - 3.4, z0 + math.sin(angle) * 3.4), Color3.fromRGB(255, 220, 150), Enum.Material.Neon)
		end
		part(model, "CowhideRug", Vector3.new(12, 0.06, 8), at(x0 + 4, 0.03, z0), Color3.fromRGB(240, 235, 225), Enum.Material.Fabric)
	elseif name == "Library" then
		part(model, "Bookcase", Vector3.new(W - 4, H - 2, 1.8), at(x0, (H - 2) / 2, room.MaxZ - 1.2), Color3.fromRGB(80, 50, 30), Enum.Material.Wood)
		local bookColors = { Color3.fromRGB(150, 30, 40), Color3.fromRGB(30, 60, 120), Color3.fromRGB(40, 100, 60), Color3.fromRGB(200, 170, 90), Color3.fromRGB(90, 60, 40) }
		for row = 0, math.floor((H - 4) / 3) - 1 do
			part(model, "BookShelf", Vector3.new(W - 4.4, 0.2, 1.6), at(x0, 1.5 + row * 3, room.MaxZ - 1.5), Color3.fromRGB(60, 38, 22), Enum.Material.Wood)
			for k = 0, math.floor((W - 6) / 1.2) - 1 do
				if (k + row) % 7 ~= 0 then
					part(model, "Book", Vector3.new(0.9, 2.2, 1.2), at(room.MinX + 3 + k * 1.2, 2.75 + row * 3, room.MaxZ - 1.6), bookColors[(k * 3 + row) % #bookColors + 1])
				end
			end
		end
		part(model, "ReadingRug", Vector3.new(14, 0.06, 10), at(x0, 0.03, z0), Color3.fromRGB(120, 40, 40), Enum.Material.Fabric)
		chandelier(x0, z0, 3.5, 1)
	elseif name == "Bar Lounge" then
		part(model, "Bar", Vector3.new(W - 10, 3.6, 2.6), at(x0, 1.8, room.MaxZ - 5), Color3.fromRGB(40, 25, 20), Enum.Material.Wood)
		part(model, "BarTop", Vector3.new(W - 9.6, 0.3, 3), at(x0, 3.75, room.MaxZ - 5), Color3.fromRGB(20, 20, 22), Enum.Material.Marble)
		part(model, "BarGlow", Vector3.new(W - 10, 0.3, 0.2), at(x0, 1, room.MaxZ - 6.35), GOLD, Enum.Material.Neon)
		part(model, "BottleWall", Vector3.new(W - 10, 6, 0.6), at(x0, 6, room.MaxZ - 0.8), Color3.fromRGB(30, 20, 18), Enum.Material.Wood)
		for k = 0, math.floor((W - 12) / 1.4) - 1 do
			part(model, "Bottle", Vector3.new(0.5, 1.4, 0.5), at(room.MinX + 6 + k * 1.4, 5 + (k % 2) * 2.4, room.MaxZ - 1.3), ({ Color3.fromRGB(120, 60, 20), Color3.fromRGB(40, 120, 60), Color3.fromRGB(200, 200, 220) })[k % 3 + 1], Enum.Material.Glass)
		end
		for k = 0, math.floor((W - 12) / 4) - 1 do
			part(model, "BarStool", Vector3.new(1.4, 0.4, 1.4), at(room.MinX + 7 + k * 4, 2.6, room.MaxZ - 8), Color3.fromRGB(150, 25, 40), Enum.Material.Leather)
			part(model, "BarStoolLeg", Vector3.new(0.3, 2.4, 0.3), at(room.MinX + 7 + k * 4, 1.2, room.MaxZ - 8), GOLD, Enum.Material.Metal)
		end
	elseif name == "Gym" then
		part(model, "MirrorWall", Vector3.new(0.2, H - 4, D - 6), at(room.MinX + 0.3, (H - 4) / 2 + 1, z0), Color3.fromRGB(205, 220, 230), Enum.Material.Glass, { Reflectance = 0.6 })
		part(model, "GymMat", Vector3.new(W - 12, 0.1, D - 14), at(x0, 0.05, z0), Color3.fromRGB(30, 120, 200), Enum.Material.Rubber)
	elseif name == "Game Room" then
		for _, sx in { -1, 1 } do
			part(model, "NeonStrip", Vector3.new(0.3, 0.3, D - 4), at(x0 + sx * (W / 2 - 0.6), H - 1, z0), Color3.fromRGB(0, 220, 255), Enum.Material.Neon)
		end
		part(model, "Dartboard", Vector3.new(0.3, 2.6, 2.6), at(room.MinX + 0.4, 6, z0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(30, 30, 30), Enum.Material.SmoothPlastic, { Shape = Enum.PartType.Cylinder })
	elseif name == "Dining Room" then
		chandelier(x0, z0, 3.5, 2)
	elseif string.find(name, "Bed") or string.find(name, "Suite") then
		rug(Color3.fromRGB(150, 120, 100))
		if name == "Master Suite" then
			chandelier(x0, z0, 3.5, 1)
		end
	else
		-- Living rooms, dens and lounges: a rug and a pendant light
		rug(Color3.fromRGB(110, 60, 50))
	end
end

-- Framed abstract paintings and a wall sconce or two in every room
local ART_COLORS = {
	{ Color3.fromRGB(230, 90, 70), Color3.fromRGB(250, 210, 120) },
	{ Color3.fromRGB(40, 90, 160), Color3.fromRGB(120, 200, 230) },
	{ Color3.fromRGB(60, 130, 90), Color3.fromRGB(230, 220, 160) },
	{ Color3.fromRGB(120, 60, 140), Color3.fromRGB(240, 150, 190) },
	{ Color3.fromRGB(30, 30, 36), Color3.fromRGB(235, 190, 70) },
}
local function roomArt(model, room, at, home, isBackRow, seed)
	local rng = Random.new(seed)
	local H = home.Size.Y
	local y = math.min(H - 3.5, 7.5)
	local function painting(cframe, width)
		local frame = part(model, "ArtFrame", Vector3.new(width + 0.5, width * 0.7 + 0.5, 0.25), cframe, Color3.fromRGB(70, 50, 30):Lerp(Color3.fromRGB(235, 190, 70), rng:NextNumber()), Enum.Material.Wood)
		local canvas = part(model, "ArtCanvas", Vector3.new(width, width * 0.7, 0.1), cframe * CFrame.new(0, 0, -0.15), Color3.fromRGB(255, 255, 255), Enum.Material.SmoothPlastic)
		local _ = frame
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Front
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 25
		gui.Parent = canvas
		local palette = ART_COLORS[rng:NextInteger(1, #ART_COLORS)]
		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BorderSizePixel = 0
		bg.BackgroundColor3 = Color3.new(1, 1, 1)
		bg.Parent = gui
		local gradient = Instance.new("UIGradient")
		gradient.Color = ColorSequence.new(palette[1], palette[2])
		gradient.Rotation = rng:NextInteger(0, 180)
		gradient.Parent = bg
		for _ = 1, rng:NextInteger(2, 5) do
			local shape = Instance.new("Frame")
			local size = rng:NextNumber(0.15, 0.5)
			shape.Size = UDim2.fromScale(size, size * 1.4)
			shape.Position = UDim2.fromScale(rng:NextNumber(0, 0.8), rng:NextNumber(0, 0.7))
			shape.BackgroundColor3 = if rng:NextNumber() < 0.5 then Color3.new(1, 1, 1) else palette[1]:Lerp(Color3.new(0, 0, 0), 0.4)
			shape.BackgroundTransparency = 0.2
			shape.BorderSizePixel = 0
			shape.Parent = bg
			if rng:NextNumber() < 0.6 then
				local round = Instance.new("UICorner")
				round.CornerRadius = UDim.new(1, 0)
				round.Parent = shape
			end
		end
	end
	local width = math.clamp(math.floor(math.min(room.W, room.D) * 0.18), 3, 7)
	if not isBackRow then
		-- On the back wall of the room, off-center so it misses the doorway
		painting(at(room.X + room.W * 0.25, y, room.MaxZ - 0.65) * CFrame.Angles(0, 0, 0), width)
	end
	-- On a side wall too, if the room is big enough
	if room.D >= 18 then
		painting(at(room.MinX + 0.65, y, room.Z - room.D * 0.25) * CFrame.Angles(0, math.rad(-90), 0), width)
	end
	-- Wall sconces beside the painting
	if room.W >= 16 then
		local sconce = part(model, "Sconce", Vector3.new(0.6, 1, 0.4), at(room.X - room.W * 0.2, y + 1, room.MaxZ - 0.45), Color3.fromRGB(255, 225, 170), Enum.Material.Neon)
		local light = Instance.new("PointLight")
		light.Range = 10
		light.Brightness = 0.6
		light.Color = Color3.fromRGB(255, 215, 160)
		light.Parent = sconce
	end
end

local function buildShell(model, home, origin)
	local size = home.Size
	local W, H, D = size.X, size.Y, size.Z
	local style = STYLE[home.Id]
	local at = function(x, y, z)
		return CFrame.new(origin + Vector3.new(x, y, z))
	end
	part(model, "Floor", Vector3.new(W, 1, D), at(0, -0.5, 0), style.Floor, style.FloorMat)
	part(model, "Ceiling", Vector3.new(W, 1, D), at(0, H + 0.5, 0), Color3.fromRGB(240, 236, 228), Enum.Material.Plaster)
	if style.GlassSides then
		for _, sx in { -1, 1 } do
			part(model, "SideGlass", Vector3.new(1, H, D), at(sx * (W / 2 + 0.5), H / 2, 0), Color3.fromRGB(150, 180, 220), Enum.Material.Glass, { Transparency = 0.65 })
			for z = -D / 2 + 10, D / 2 - 10, 12 do
				part(model, "SideFrame", Vector3.new(1.2, H, 0.5), at(sx * (W / 2 + 0.5), H / 2, z), Color3.fromRGB(20, 20, 24), Enum.Material.Metal)
			end
		end
	else
		part(model, "WallLeft", Vector3.new(1, H, D), at(-W / 2 - 0.5, H / 2, 0), style.Wall, style.WallMat)
		part(model, "WallRight", Vector3.new(1, H, D), at(W / 2 + 0.5, H / 2, 0), style.Wall, style.WallMat)
	end
	part(model, "WallFrontL", Vector3.new(W / 2 - 3, H, 1), at(-(W / 4 + 1.5), H / 2, -D / 2 - 0.5), style.Wall, style.WallMat)
	part(model, "WallFrontR", Vector3.new(W / 2 - 3, H, 1), at(W / 4 + 1.5, H / 2, -D / 2 - 0.5), style.Wall, style.WallMat)
	part(model, "WallFrontTop", Vector3.new(6, H - 8, 1), at(0, 8 + (H - 8) / 2, -D / 2 - 0.5), style.Wall, style.WallMat)
	-- Back wall: windows looking out over the scenery
	part(model, "WallBackBottom", Vector3.new(W, 3, 1), at(0, 1.5, D / 2 + 0.5), style.Wall, style.WallMat)
	part(model, "WallBackTop", Vector3.new(W, 2, 1), at(0, H - 1, D / 2 + 0.5), style.Wall, style.WallMat)
	local windowHeight = H - 5
	part(model, "Window", Vector3.new(W, windowHeight, 0.3), at(0, 3 + windowHeight / 2, D / 2 + 0.5), Color3.fromRGB(190, 215, 235), Enum.Material.Glass, { Transparency = 0.6 })
	for x = -W / 2 + 8, W / 2 - 8, 8 do
		part(model, "WindowFrame", Vector3.new(0.4, windowHeight, 0.6), at(x, 3 + windowHeight / 2, D / 2 + 0.4), Color3.fromRGB(40, 40, 45), Enum.Material.Metal)
	end
	buildBackdrop(model, style.Backdrop or "Sunset", W, H, D, at, home)

	-- Rooms: their own floors, interior walls with doorways, lights, name plates and built-ins
	local trim = style.Wall:Lerp(Color3.new(0, 0, 0), 0.4)
	local innerWall = if style.GlassSides then Color3.fromRGB(45, 42, 40) else style.Wall:Lerp(Color3.new(1, 1, 1), 0.15)
	local innerMat = if style.GlassSides then Enum.Material.Marble else style.WallMat
	local doorWidth = if home.Tier >= 3 then 10 else 7
	local doorHeight = math.min(10, H - 2)
	for _, wall in HomeData.Walls(home) do
		local segment = (wall.Length - doorWidth) / 2
		for _, sign in { -1, 1 } do
			local offset = sign * (doorWidth / 2 + segment / 2)
			local size3 = if wall.AlongX then Vector3.new(segment, H, 1) else Vector3.new(1, H, segment)
			local pos = if wall.AlongX then Vector3.new(wall.X + offset, H / 2, wall.Z) else Vector3.new(wall.X, H / 2, wall.Z + offset)
			part(model, "InnerWall", size3, at(pos.X, pos.Y, pos.Z), innerWall, innerMat)
			-- Door frame posts
			local postPos = if wall.AlongX then Vector3.new(wall.X + sign * doorWidth / 2, doorHeight / 2, wall.Z) else Vector3.new(wall.X, doorHeight / 2, wall.Z + sign * doorWidth / 2)
			part(model, "DoorFrame", if wall.AlongX then Vector3.new(0.5, doorHeight, 1.3) else Vector3.new(1.3, doorHeight, 0.5), at(postPos.X, postPos.Y, postPos.Z), trim, Enum.Material.Wood)
		end
		local headerSize = if wall.AlongX then Vector3.new(doorWidth, H - doorHeight, 1) else Vector3.new(1, H - doorHeight, doorWidth)
		part(model, "DoorHeader", headerSize, at(wall.X, doorHeight + (H - doorHeight) / 2, wall.Z), innerWall, innerMat)
		part(model, "DoorFrame", if wall.AlongX then Vector3.new(doorWidth + 1, 0.5, 1.3) else Vector3.new(1.3, 0.5, doorWidth + 1), at(wall.X, doorHeight + 0.25, wall.Z), trim, Enum.Material.Wood)
	end
	for _, room in HomeData.RoomList(home) do
		local floor = ROOM_FLOORS[room.Name]
		if floor then
			part(model, "RoomFloor", Vector3.new(room.W - 0.2, 0.05, room.D - 0.2), at(room.X, 0.02, room.Z), floor[1], floor[2])
		end
		-- Ceiling lights spread over the room
		local countX = math.max(1, math.floor(room.W / 20))
		local countZ = math.max(1, math.floor(room.D / 20))
		for i = 1, countX do
			for j = 1, countZ do
				local lx = room.MinX + room.W * (i - 0.5) / countX
				local lz = room.MinZ + room.D * (j - 0.5) / countZ
				local panel = part(model, "CeilingLight", Vector3.new(4, 0.3, 4), at(lx, H - 0.15, lz), Color3.fromRGB(255, 248, 235), Enum.Material.Neon)
				local light = Instance.new("SurfaceLight")
				light.Face = Enum.NormalId.Bottom
				light.Range = 22
				light.Brightness = 1.1
				light.Angle = 120
				light.Color = style.Light
				light.Parent = panel
			end
		end
		-- Name plate over the room's front doorway side
		local plate = part(model, "RoomName", Vector3.new(math.min(room.W - 4, 10), 1.4, 0.2), at(room.X, H - 2.2, room.MaxZ - 0.7), Color3.fromRGB(25, 25, 30), Enum.Material.SmoothPlastic)
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Front
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 30
		gui.LightInfluence = 0
		gui.Parent = plate
		local text = Instance.new("TextLabel")
		text.Size = UDim2.fromScale(1, 1)
		text.BackgroundTransparency = 1
		text.Text = string.upper(room.Name)
		text.TextColor3 = Color3.fromRGB(240, 200, 110)
		text.Font = Enum.Font.Michroma
		text.TextScaled = true
		text.Parent = gui
		decorateRoom(model, room, at, home, style, room.MaxZ >= D / 2 - 0.5)
		local noArt = { Pool = true, ["Sky Pool"] = true, Garage = true, ["Car Gallery"] = true, Theater = true, Library = true, Kitchen = true, ["Bar Lounge"] = true, Bathroom = true, ["Spa Bath"] = true, ["Grand Hall"] = true, Gym = true }
		if not noArt[room.Name] then
			roomArt(model, room, at, home, room.MaxZ >= D / 2 - 0.5, math.floor(room.X * 7 + room.Z * 13 + #room.Name))
		end
	end
	part(model, "Baseboard", Vector3.new(0.3, 0.6, D), at(-W / 2 + 0.15, 0.3, 0), trim, Enum.Material.Wood)
	part(model, "Baseboard", Vector3.new(0.3, 0.6, D), at(W / 2 - 0.15, 0.3, 0), trim, Enum.Material.Wood)
	-- Front door (exit) with a mat
	local door = part(model, "ExitDoor", Vector3.new(6, 8, 0.4), at(0, 4, -D / 2 - 0.3), Color3.fromRGB(90, 60, 40), Enum.Material.Wood)
	part(model, "DoorKnob", Vector3.new(0.4, 0.4, 0.4), at(2, 4, -D / 2 + 0), GOLD, Enum.Material.Metal, { Shape = Enum.PartType.Ball })
	part(model, "WelcomeMat", Vector3.new(5, 0.1, 3), at(0, 0.08, -D / 2 + 2), Color3.fromRGB(120, 80, 50), Enum.Material.Fabric)
	return door
end

local function spotMarker(model, cframe, spotIndex)
	local marker = part(model, "FurnitureSpot", Vector3.new(8, 0.15, 8), cframe * CFrame.new(0, 0.08, 0), Color3.fromRGB(120, 220, 255), Enum.Material.Neon, { Transparency = 0.75, CanCollide = false })
	marker:SetAttribute("Spot", spotIndex)
	local p = Instance.new("ProximityPrompt")
	p.ActionText = "Furnish"
	p.ObjectText = "Empty spot"
	p.HoldDuration = 0
	p.MaxActivationDistance = 8
	p.RequiresLineOfSight = false
	p.Parent = marker
	return marker, p
end

local placeFurniture -- forward declaration

local function spotCFrame(instance, spotIndex)
	local spot = instance.Slots[spotIndex]
	local world = instance.Origin + spot
	local center = instance.Origin + ((instance.Looks and instance.Looks[spotIndex]) or Vector3.zero)
	local look = Vector3.new(center.X, world.Y, center.Z)
	if (look - world).Magnitude < 1 then
		return CFrame.new(world)
	end
	-- Furniture faces into the room (toward the middle)
	return CFrame.lookAt(world, look)
end

local function ownInteriorRoot(player, homes, instance)
	if not homes or not instance or not homes.Owned[instance.HomeId] or homes.Active ~= instance.HomeId
		or player:GetAttribute("Interior") ~= "Home" or player:GetAttribute("VisitingHome") ~= nil
	then
		return nil
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid and humanoid.Health > 0 and character:FindFirstChild("HumanoidRootPart") or nil
end

local function showSpot(player, instance, spotIndex)
	local homes = homesOf(player)
	if not homes then
		return
	end
	local existing = instance.Placed[spotIndex]
	if existing then
		existing:Destroy()
		instance.Placed[spotIndex] = nil
	end
	local furnitureId = (homes.Furniture[instance.HomeId] or {})[tostring(spotIndex)]
	local cframe = spotCFrame(instance, spotIndex)
	if furnitureId then
		local model = FurnitureModels.Build(furnitureId, cframe, instance.Model)
		local item = HomeData.GetFurniture(furnitureId)
		local pick = Instance.new("ProximityPrompt")
		pick.ActionText = "Pick Up"
		pick.ObjectText = item and item.Name or furnitureId
		pick.HoldDuration = 0.6
		pick.MaxActivationDistance = 9
		pick.RequiresLineOfSight = false
		pick.KeyboardKeyCode = Enum.KeyCode.F
		pick.Parent = model.PrimaryPart
		pick.Triggered:Connect(function(who)
			if who == player then
				HomeService:PickUp(player, spotIndex)
			end
		end)
		if furnitureId == "Bed" then
			local sleep = Instance.new("ProximityPrompt")
			sleep.ActionText = "Sleep"
			sleep.ObjectText = "King Bed"
			sleep.HoldDuration = 1.5
			sleep.MaxActivationDistance = 9
			sleep.RequiresLineOfSight = false
			sleep.Parent = model.PrimaryPart
			sleep.Triggered:Connect(function(who)
				local humanoid = who.Character and who.Character:FindFirstChildOfClass("Humanoid")
				local root = if who == player and instances[player] == instance
					then ownInteriorRoot(player, homesOf(player), instance) else nil
				if root and humanoid and (root.Position - cframe.Position).Magnitude <= 13 then
					humanoid.Health = humanoid.MaxHealth
					notify(player, "You took a nap. Fully rested and healed!")
				end
			end)
		end
		instance.Placed[spotIndex] = model
	else
		local marker, p = spotMarker(instance.Model, cframe, spotIndex)
		p.Triggered:Connect(function(who)
			if who == player then
				RemoteService:FireClient(player, "OpenFurniture", spotIndex)
			end
		end)
		instance.Placed[spotIndex] = marker
	end
end
placeFurniture = showSpot

local function sendGuestsHome(owner)
	for _, guest in Players:GetPlayers() do
		if guest ~= owner and guest:GetAttribute("VisitingHome") == owner.UserId then
			HomeService:Leave(guest)
			notify(guest, owner.DisplayName .. " closed up the house. Thanks for visiting!")
		end
	end
end

local function destroyInstance(player)
	local instance = instances[player]
	sendGuestsHome(player)
	if instance then
		instance.Model:Destroy()
		usedIndexes[instance.Index] = nil
		instances[player] = nil
	end
end


----------------------------------------------------------------------
-- Decor upgrades (tycoon style): the Design Board by the front door sells upgrades that
-- dress every room of the home at once. Saved in data.Homes.Decor[homeId] = { [decorId] = true }
----------------------------------------------------------------------
local LIVING = { ["Living Room"] = true, ["Great Room"] = true, ["Grand Living"] = true, Lounge = true, Den = true, ["Game Room"] = true, Foyer = true, ["Grand Hall"] = true, ["Dining Room"] = true }
local BEDROOMS = { Bedroom = true, ["Master Bedroom"] = true, ["Master Suite"] = true }
local WET = { Pool = true, ["Sky Pool"] = true, Courtyard = true }
local BUSY_WALLS = { Pool = true, ["Sky Pool"] = true, Garage = true, ["Car Gallery"] = true, Theater = true, Library = true, Gym = true, Bathroom = true, ["Spa Bath"] = true, Kitchen = true, Courtyard = true }
local PAINT = {
	{ Color3.fromRGB(230, 90, 60), Color3.fromRGB(250, 200, 80), Color3.fromRGB(40, 70, 120) },
	{ Color3.fromRGB(60, 150, 170), Color3.fromRGB(240, 240, 230), Color3.fromRGB(200, 60, 110) },
	{ Color3.fromRGB(240, 170, 60), Color3.fromRGB(120, 60, 140), Color3.fromRGB(30, 30, 35) },
	{ Color3.fromRGB(90, 160, 90), Color3.fromRGB(230, 220, 190), Color3.fromRGB(190, 100, 50) },
}

local DECOR_BUILD = {}

DECOR_BUILD.Floors = function(model, home, at, rooms)
	-- Re-finish the room floors and add a gold inlay border
	local byPos = {}
	for _, child in model:GetChildren() do
		if child.Name == "RoomFloor" then
			byPos[string.format("%.1f_%.1f", child.Position.X, child.Position.Z)] = child
		end
	end
	for _, room in rooms do
		if not WET[room.Name] then
			local color, material
			if BEDROOMS[room.Name] then
				color, material = Color3.fromRGB(95, 60, 38), Enum.Material.WoodPlanks
			elseif room.Name == "Kitchen" or room.Name == "Bathroom" or room.Name == "Spa Bath" then
				color, material = Color3.fromRGB(40, 40, 44), Enum.Material.Marble
			elseif room.Name == "Gym" or room.Name == "Garage" or room.Name == "Car Gallery" then
				color, material = Color3.fromRGB(150, 152, 158), Enum.Material.Concrete
			else
				color, material = Color3.fromRGB(245, 243, 238), Enum.Material.Marble
			end
			part(model, "DecorFloor", Vector3.new(room.W - 0.3, 0.04, room.D - 0.3), at(room.X, 0.035, room.Z), color, material, { Reflectance = if material == Enum.Material.Marble then 0.15 else 0 })
			local gold = Color3.fromRGB(215, 170, 70)
			local inset = 2
			part(model, "FloorInlay", Vector3.new(room.W - inset * 2, 0.05, 0.4), at(room.X, 0.04, room.MinZ + inset), gold, Enum.Material.Metal, { CanCollide = false })
			part(model, "FloorInlay", Vector3.new(room.W - inset * 2, 0.05, 0.4), at(room.X, 0.04, room.MaxZ - inset), gold, Enum.Material.Metal, { CanCollide = false })
			part(model, "FloorInlay", Vector3.new(0.4, 0.05, room.D - inset * 2), at(room.MinX + inset, 0.04, room.Z), gold, Enum.Material.Metal, { CanCollide = false })
			part(model, "FloorInlay", Vector3.new(0.4, 0.05, room.D - inset * 2), at(room.MaxX - inset, 0.04, room.Z), gold, Enum.Material.Metal, { CanCollide = false })
		end
	end
	for _, floorPart in byPos do
		floorPart.Transparency = 1
	end
end

local function pottedPlant(model, at, x, z, tall)
	part(model, "Pot", Vector3.new(2.4, 2.2, 2.4), at(x, 1.1, z), Color3.fromRGB(235, 232, 225), Enum.Material.Marble, { Shape = Enum.PartType.Cylinder, CFrame = at(x, 1.1, z) * CFrame.Angles(0, 0, math.rad(90)) })
	part(model, "Soil", Vector3.new(2.1, 0.2, 2.1), at(x, 2.2, z), Color3.fromRGB(70, 50, 35), Enum.Material.Ground, { CanCollide = false })
	local h = if tall then 6 else 3.5
	part(model, "PlantStem", Vector3.new(0.3, h, 0.3), at(x, 2.2 + h / 2, z), Color3.fromRGB(90, 70, 45), Enum.Material.Wood, { CanCollide = false })
	for k = 0, 6 do
		local angle = k / 7 * math.pi * 2
		part(model, "Leaf", Vector3.new(0.2, 0.8, 2.6), at(x + math.cos(angle) * 1, 2.2 + h * (0.55 + (k % 3) * 0.15), z + math.sin(angle) * 1) * CFrame.Angles(0, -angle + math.pi / 2, 0) * CFrame.Angles(math.rad(35), 0, 0), Color3.fromRGB(50, 120 + k * 6, 55), Enum.Material.Grass, { CanCollide = false })
	end
	part(model, "Foliage", Vector3.new(2.6, 2.6, 2.6), at(x, 2.2 + h, z), Color3.fromRGB(60, 135, 60), Enum.Material.Grass, { Shape = Enum.PartType.Ball, CanCollide = false })
end

DECOR_BUILD.Greenery = function(model, home, at, rooms)
	local H = home.Size.Y
	for _, room in rooms do
		if room.Name ~= "Garage" and room.Name ~= "Car Gallery" then
			pottedPlant(model, at, room.MinX + 2.2, room.MinZ + 2.2, true)
			if room.W >= 24 then
				pottedPlant(model, at, room.MaxX - 2.2, room.MinZ + 2.2, false)
			end
			-- A hanging fern by the back corner
			local x, z = room.MaxX - 3, room.MaxZ - 3
			part(model, "HangerCord", Vector3.new(0.1, 3, 0.1), at(x, H - 1.5, z), Color3.fromRGB(200, 190, 170), Enum.Material.Fabric, { CanCollide = false })
			part(model, "HangingPot", Vector3.new(1.6, 1.2, 1.6), at(x, H - 3.4, z), Color3.fromRGB(190, 120, 80), Enum.Material.Slate, { CanCollide = false })
			for k = 0, 5 do
				local angle = k / 6 * math.pi * 2
				part(model, "Fern", Vector3.new(0.15, 2.4, 0.6), at(x + math.cos(angle) * 0.9, H - 4.6, z + math.sin(angle) * 0.9) * CFrame.Angles(math.cos(angle) * 0.5, 0, math.sin(angle) * 0.5), Color3.fromRGB(70, 150, 70), Enum.Material.Grass, { CanCollide = false })
			end
		end
	end
end

DECOR_BUILD.Walls = function(model, home, at, rooms, style)
	local H = home.Size.Y
	local wood = Color3.fromRGB(120, 80, 50)
	for _, room in rooms do
		if not BUSY_WALLS[room.Name] then
			local length = room.D - 8
			local x = room.MinX + 0.75
			part(model, "SlatBacker", Vector3.new(0.2, H - 3, length), at(x - 0.2, (H - 3) / 2 + 0.5, room.Z), Color3.fromRGB(30, 28, 26), Enum.Material.SmoothPlastic, { CanCollide = false })
			for z = room.Z - length / 2 + 0.6, room.Z + length / 2 - 0.6, 1.3 do
				part(model, "WoodSlat", Vector3.new(0.35, H - 3, 0.6), at(x, (H - 3) / 2 + 0.5, z), wood, Enum.Material.Wood, { CanCollide = false })
			end
			part(model, "SlatLight", Vector3.new(0.3, 0.2, length), at(x + 0.3, H - 2.4, room.Z), Color3.fromRGB(255, 220, 160), Enum.Material.Neon, { CanCollide = false })
		end
		-- Crown molding all round
		local trim = Color3.fromRGB(245, 242, 235)
		part(model, "Crown", Vector3.new(room.W, 0.6, 0.6), at(room.X, H - 0.3, room.MinZ + 0.3), trim, Enum.Material.SmoothPlastic, { CanCollide = false })
		part(model, "Crown", Vector3.new(room.W, 0.6, 0.6), at(room.X, H - 0.3, room.MaxZ - 0.3), trim, Enum.Material.SmoothPlastic, { CanCollide = false })
		part(model, "Crown", Vector3.new(0.6, 0.6, room.D), at(room.MinX + 0.3, H - 0.3, room.Z), trim, Enum.Material.SmoothPlastic, { CanCollide = false })
		part(model, "Crown", Vector3.new(0.6, 0.6, room.D), at(room.MaxX - 0.3, H - 0.3, room.Z), trim, Enum.Material.SmoothPlastic, { CanCollide = false })
	end
end

DECOR_BUILD.Art = function(model, home, at, rooms)
	local H = home.Size.Y
	for index, room in rooms do
		if not BUSY_WALLS[room.Name] then
			-- A big framed canvas on the right wall (back half)
			local x = room.MaxX - 0.6
			local z = room.Z + room.D / 4
			local y = math.min(H * 0.55, 8)
			local w = math.min(9, room.D / 2 - 3)
			local colors = PAINT[(index % #PAINT) + 1]
			part(model, "ArtFrame", Vector3.new(0.4, 5.6, w + 0.6), at(x, y, z), Color3.fromRGB(205, 165, 70), Enum.Material.Metal)
			part(model, "Canvas", Vector3.new(0.45, 5, w), at(x - 0.02, y, z), colors[2], Enum.Material.SmoothPlastic)
			part(model, "Paint", Vector3.new(0.5, 2.2, w * 0.45), at(x - 0.04, y + 0.8, z - w * 0.2), colors[1], Enum.Material.SmoothPlastic)
			part(model, "Paint", Vector3.new(0.5, 1.4, w * 0.6), at(x - 0.05, y - 1.2, z + w * 0.12), colors[3], Enum.Material.SmoothPlastic)
			part(model, "PaintDot", Vector3.new(0.52, 1.4, 1.4), at(x - 0.06, y + 0.6, z + w * 0.28), colors[1]:Lerp(colors[3], 0.5), Enum.Material.SmoothPlastic, { Shape = Enum.PartType.Cylinder, CFrame = at(x - 0.06, y + 0.6, z + w * 0.28) })
			local lamp = part(model, "PictureLight", Vector3.new(0.6, 0.3, w * 0.6), at(x - 0.6, y + 3.1, z), Color3.fromRGB(205, 165, 70), Enum.Material.Metal, { CanCollide = false })
			local glow = Instance.new("SpotLight")
			glow.Face = Enum.NormalId.Bottom
			glow.Range = 8
			glow.Brightness = 1
			glow.Parent = lamp
			-- A sculpture on a pedestal in the front-right corner
			if room.W >= 22 and room.D >= 22 then
				local px, pz = room.MaxX - 5.5, room.MinZ + 2.5
				part(model, "Pedestal", Vector3.new(2, 3.4, 2), at(px, 1.7, pz), Color3.fromRGB(240, 240, 236), Enum.Material.Marble)
				if index % 2 == 0 then
					part(model, "Sculpture", Vector3.new(1.6, 1.6, 1.6), at(px, 4.3, pz), Color3.fromRGB(220, 175, 70), Enum.Material.Metal, { Shape = Enum.PartType.Ball, Reflectance = 0.3 })
					part(model, "Sculpture", Vector3.new(0.4, 2.6, 0.4), at(px, 4.5, pz) * CFrame.Angles(0.5, 0.3, 0.4), Color3.fromRGB(30, 30, 34), Enum.Material.Metal)
				else
					for k = 0, 3 do
						part(model, "Sculpture", Vector3.new(1.4 - k * 0.25, 0.6, 1.4 - k * 0.25), at(px, 3.7 + k * 0.6, pz) * CFrame.Angles(0, k * 0.5, 0), Color3.fromRGB(60, 140, 170):Lerp(Color3.new(1, 1, 1), k * 0.15), Enum.Material.Glass, { Transparency = 0.15 })
					end
				end
			end
		end
	end
end

DECOR_BUILD.Lighting = function(model, home, at, rooms, style)
	local H = home.Size.Y
	local gold = Color3.fromRGB(215, 170, 70)
	local function chandelier(x, z, radius)
		part(model, "ChainDecor", Vector3.new(0.25, 2.4, 0.25), at(x, H - 1.2, z), gold, Enum.Material.Metal, { CanCollide = false })
		part(model, "Canopy", Vector3.new(radius * 1.6, 0.3, radius * 1.6), at(x, H - 2.5, z), gold, Enum.Material.Metal, { CanCollide = false })
		for tier = 0, 1 do
			local r = radius - tier * 1.2
			for n = 0, 11 do
				local angle = n / 12 * math.pi * 2
				part(model, "Crystal", Vector3.new(0.35, 1.2, 0.35), at(x + math.cos(angle) * r, H - 3.6 - tier * 1.1, z + math.sin(angle) * r), Color3.fromRGB(255, 250, 235), Enum.Material.Glass, { Transparency = 0.2, Reflectance = 0.4, CanCollide = false })
				if n % 3 == 0 then
					part(model, "Candle", Vector3.new(0.3, 0.5, 0.3), at(x + math.cos(angle) * r, H - 2.8 - tier * 1.1, z + math.sin(angle) * r), Color3.fromRGB(255, 230, 170), Enum.Material.Neon, { CanCollide = false })
				end
			end
		end
		local core = part(model, "ChandelierCore", Vector3.new(1.2, 1.2, 1.2), at(x, H - 4, z), Color3.fromRGB(255, 240, 200), Enum.Material.Neon, { Shape = Enum.PartType.Ball, CanCollide = false })
		local light = Instance.new("PointLight")
		light.Range = 26
		light.Brightness = 1.1
		light.Color = Color3.fromRGB(255, 230, 180)
		light.Parent = core
	end
	for _, room in rooms do
		if room.Name ~= "Garage" and room.Name ~= "Car Gallery" and room.Name ~= "Gym" then
			if room.W >= 34 then
				chandelier(room.X - room.W / 4, room.Z + room.D * 0.18, 2.6)
				chandelier(room.X + room.W / 4, room.Z + room.D * 0.18, 2.6)
			else
				chandelier(room.X, room.Z + room.D * 0.22, 2.2)
			end
		end
		-- Brass sconces by the room's front corners
		for _, sx in { -1, 1 } do
			local x = if sx < 0 then room.MinX + 0.7 else room.MaxX - 0.7
			local z = room.MinZ + 4
			part(model, "Sconce", Vector3.new(0.5, 1.2, 0.8), at(x, 7, z), gold, Enum.Material.Metal, { CanCollide = false })
			local bulb = part(model, "SconceGlow", Vector3.new(0.7, 1, 0.7), at(x - sx * 0.4, 7.9, z), Color3.fromRGB(255, 225, 170), Enum.Material.Neon, { CanCollide = false })
			local light = Instance.new("PointLight")
			light.Range = 10
			light.Brightness = 0.6
			light.Parent = bulb
		end
	end
end

DECOR_BUILD.Smart = function(model, home, at, rooms, style)
	local H = home.Size.Y
	local led = if home.Tier >= 3 then Color3.fromRGB(120, 90, 255) else Color3.fromRGB(80, 200, 255)
	for _, room in rooms do
		-- LED cove strips around the ceiling
		part(model, "LEDStrip", Vector3.new(room.W - 1.6, 0.18, 0.18), at(room.X, H - 1, room.MinZ + 0.8), led, Enum.Material.Neon, { CanCollide = false })
		part(model, "LEDStrip", Vector3.new(room.W - 1.6, 0.18, 0.18), at(room.X, H - 1, room.MaxZ - 0.8), led, Enum.Material.Neon, { CanCollide = false })
		part(model, "LEDStrip", Vector3.new(0.18, 0.18, room.D - 1.6), at(room.MinX + 0.8, H - 1, room.Z), led, Enum.Material.Neon, { CanCollide = false })
		part(model, "LEDStrip", Vector3.new(0.18, 0.18, room.D - 1.6), at(room.MaxX - 0.8, H - 1, room.Z), led, Enum.Material.Neon, { CanCollide = false })
		-- A big wall TV in living rooms and bedrooms (right wall, front half)
		if LIVING[room.Name] or BEDROOMS[room.Name] then
			local x = room.MaxX - 0.55
			local z = room.Z - room.D / 4
			local w = math.min(8, room.D / 2 - 3)
			part(model, "TVFrame", Vector3.new(0.3, w * 0.6, w), at(x, 6.2, z), Color3.fromRGB(15, 15, 18), Enum.Material.SmoothPlastic)
			local screen = part(model, "TVScreen", Vector3.new(0.32, w * 0.6 - 0.4, w - 0.4), at(x - 0.02, 6.2, z), Color3.fromRGB(40, 80, 140), Enum.Material.Neon, { Transparency = 0.15, CanCollide = false })
			screen:SetAttribute("Decor", "TV")
			part(model, "SoundBar", Vector3.new(0.6, 0.5, w * 0.7), at(x - 0.3, 6.2 - w * 0.3 - 0.6, z), Color3.fromRGB(25, 25, 28), Enum.Material.SmoothPlastic, { CanCollide = false })
		end
	end
	-- A smart panel and a robot vacuum by the front door
	local D = home.Size.Z
	local panel = part(model, "SmartPanel", Vector3.new(1.4, 2, 0.2), at(-5, 5, -D / 2 + 0.15), Color3.fromRGB(20, 20, 25), Enum.Material.SmoothPlastic)
	part(model, "PanelScreen", Vector3.new(1.1, 1.6, 0.05), at(-5, 5, -D / 2 + 0.27), led, Enum.Material.Neon, { CanCollide = false })
	part(model, "RoboVac", Vector3.new(0.5, 2, 2), at(-5, 0.25, -D / 2 + 4) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(30, 30, 34), Enum.Material.SmoothPlastic, { Shape = Enum.PartType.Cylinder, CanCollide = false })
	panel:SetAttribute("Decor", "Smart")
end

local function applyDecor(instance, decorId)
	local build = DECOR_BUILD[decorId]
	if not build or not instance.Model.Parent then
		return
	end
	local home = HomeData.GetHome(instance.HomeId)
	local folder = Instance.new("Model")
	folder.Name = "Decor_" .. decorId
	folder.Parent = instance.Model
	local origin = instance.Origin
	local at = function(x, y, z)
		return CFrame.new(origin + Vector3.new(x, y, z))
	end
	local target = if decorId == "Floors" then instance.Model else folder
	local ok, err = pcall(build, target, home, at, HomeData.RoomList(home), STYLE[home.Id])
	if not ok then
		warn("[HomeService] decor failed:", decorId, err)
	end
end

-- The Design Board: one button per upgrade, by the front door
local function labelButton(button, title, line, owned)
	local gui = button:FindFirstChildOfClass("SurfaceGui")
	if not gui then
		gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Back
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		gui.LightInfluence = 0
		gui.Parent = button
		local name = Instance.new("TextLabel")
		name.Name = "Title"
		name.Size = UDim2.fromScale(1, 0.55)
		name.BackgroundTransparency = 1
		name.TextColor3 = Color3.fromRGB(255, 255, 255)
		name.Font = Enum.Font.GothamBlack
		name.TextScaled = true
		name.Parent = gui
		local price = Instance.new("TextLabel")
		price.Name = "Line"
		price.Position = UDim2.fromScale(0, 0.55)
		price.Size = UDim2.fromScale(1, 0.45)
		price.BackgroundTransparency = 1
		price.Font = Enum.Font.GothamBold
		price.TextScaled = true
		price.Parent = gui
	end
	gui.Title.Text = title
	gui.Line.Text = line
	gui.Line.TextColor3 = if owned then Color3.fromRGB(120, 255, 140) else Color3.fromRGB(255, 220, 110)
	button.Color = if owned then Color3.fromRGB(30, 110, 60) else Color3.fromRGB(35, 40, 55)
end

local buyDecor -- defined below

local function buildDesignBoard(player, instance, homes)
	local home = HomeData.GetHome(instance.HomeId)
	local W, D = home.Size.X, home.Size.Z
	local origin = instance.Origin
	local board = Instance.new("Model")
	board.Name = "DesignBoard"
	board.Parent = instance.Model
	local cx = math.min(W / 2 - 12, 16)
	local z = -D / 2 + 0.45
	local back = part(board, "Board", Vector3.new(20, 9.6, 0.3), CFrame.new(origin + Vector3.new(cx, 5.6, z)), Color3.fromRGB(20, 20, 26), Enum.Material.SmoothPlastic)
	local header = part(board, "Header", Vector3.new(20, 1.4, 0.4), CFrame.new(origin + Vector3.new(cx, 11.1, z + 0.05)), Color3.fromRGB(215, 170, 70), Enum.Material.Metal)
	labelButton(header, "DESIGN BOARD", "", false)
	header.Color = Color3.fromRGB(215, 170, 70)
	header.SurfaceGui.Title.Size = UDim2.fromScale(1, 1)
	header.SurfaceGui.Title.TextColor3 = Color3.fromRGB(25, 20, 10)
	back:SetAttribute("Owner", player.UserId)
	instance.DecorButtons = {}
	local owned = (homes.Decor and homes.Decor[home.Id]) or {}
	for index, decor in HomeData.Decor do
		local col = (index - 1) % 3
		local row = math.floor((index - 1) / 3)
		local position = origin + Vector3.new(cx - 6.4 + col * 6.4, 8.2 - row * 4.6, z + 0.3)
		local button = part(board, "DecorButton", Vector3.new(6, 4, 0.3), CFrame.new(position), Color3.fromRGB(35, 40, 55), Enum.Material.SmoothPlastic)
		local price = HomeData.DecorPrice(home, decor)
		labelButton(button, decor.Name, if owned[decor.Id] then "OWNED" else Format.Money(price), owned[decor.Id])
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = if owned[decor.Id] then "Owned" else "Buy " .. Format.Money(price)
		prompt.ObjectText = decor.Name .. " - " .. decor.Blurb
		prompt.HoldDuration = 0.4
		prompt.MaxActivationDistance = 9
		prompt.RequiresLineOfSight = false
		prompt.Enabled = not owned[decor.Id]
		prompt.Parent = button
		prompt.Triggered:Connect(function(who)
			if who == player then
				local ok, message = buyDecor(player, decor.Id)
				notify(player, message)
			end
		end)
		instance.DecorButtons[decor.Id] = { Button = button, Prompt = prompt }
	end
end

buyDecor = function(player, decorId)
	local homes, data = homesOf(player)
	local instance = instances[player]
	local decor = HomeData.GetDecor(decorId)
	local root = ownInteriorRoot(player, homes, instance)
	local entry = instance and instance.DecorButtons and instance.DecorButtons[decorId]
	if not decor or not root or not entry or (root.Position - entry.Button.Position).Magnitude > 13 then
		return false, "Use your home's design board to decorate."
	end
	local home = HomeData.GetHome(instance.HomeId)
	homes.Decor = homes.Decor or {}
	homes.Decor[home.Id] = homes.Decor[home.Id] or {}
	if homes.Decor[home.Id][decorId] then
		return false, "You already have " .. decor.Name .. "."
	end
	local price = HomeData.DecorPrice(home, decor)
	if not EconomyService:RemoveCash(player, price, "Decor: " .. decor.Name) then
		return false, "You need " .. Format.Money(price) .. " cash for " .. decor.Name .. "."
	end
	homes.Decor[home.Id][decorId] = true
	applyDecor(instance, decorId)
	if entry then
		labelButton(entry.Button, decor.Name, "OWNED", true)
		entry.Prompt.Enabled = false
	end
	refreshBonus(player)
	GameEvents.Fire(player, "BuyDecor", 1)
	local count = 0
	for _ in homes.Decor[home.Id] do
		count += 1
	end
	if count == #HomeData.Decor then
		GameEvents.Fire(player, "FullyDecorated", 1)
		return true, "Your " .. home.Name .. " is fully decorated! Comfort is maxed out."
	end
	return true, string.format("%s installed! +%d comfort (%d/%d upgrades)", decor.Name, HomeData.DecorComfort(home), count, #HomeData.Decor)
end

local function buildInstance(player, homeId)
	destroyInstance(player)
	local home = HomeData.GetHome(homeId)
	local index = 1
	while usedIndexes[index] do
		index += 1
	end
	usedIndexes[index] = true
	local origin = HOME_ORIGIN + Vector3.new(0, 0, index * HOME_SPACING)
	local model = Instance.new("Model")
	model.Name = player.Name .. "_Home"
	model.Parent = folder
	local door = buildShell(model, home, origin)
	local leave = Instance.new("ProximityPrompt")
	leave.ActionText = "Leave Home"
	leave.ObjectText = home.Name
	leave.HoldDuration = 0
	leave.MaxActivationDistance = 9
	leave.RequiresLineOfSight = false
	leave.Parent = door
	leave.Triggered:Connect(function(who)
		local root = who.Character and who.Character:FindFirstChild("HumanoidRootPart")
		if root and (root.Position - door.Position).Magnitude <= 13
			and (who == player or who:GetAttribute("VisitingHome") == player.UserId)
		then
			HomeService:Leave(who)
		end
	end)
	local slots, looks = HomeData.SlotLayout(home)
	local instance = {
		Model = model,
		Origin = origin,
		HomeId = homeId,
		Index = index,
		Slots = slots,
		Looks = looks,
		Placed = {},
		Spawn = CFrame.new(origin + Vector3.new(0, 3.5, -home.Size.Z / 2 + 5)) * CFrame.Angles(0, math.pi, 0),
	}
	instances[player] = instance
	for spotIndex = 1, #instance.Slots do
		showSpot(player, instance, spotIndex)
	end
	local homes = homesOf(player)
	if homes then
		for _, decor in HomeData.Decor do
			if homes.Decor and homes.Decor[homeId] and homes.Decor[homeId][decor.Id] then
				applyDecor(instance, decor.Id)
			end
		end
		local okBoard, errBoard = pcall(buildDesignBoard, player, instance, homes)
		if not okBoard then
			warn("[HomeService] design board failed:", errBoard)
		end
	end
	return instance
end

----------------------------------------------------------------------
-- Actions
----------------------------------------------------------------------
function HomeService:GoHome(player)
	local homes = homesOf(player)
	if not homes or not homes.Active or not homes.Owned[homes.Active] or not HomeData.GetHome(homes.Active) then
		return false, "You don't own a home yet. Visit Lone Star Realty in Uptown!"
	end
	local character, root, reason = TravelService:Check(player)
	if not character then
		return false, reason
	end
	local instance = instances[player]
	if not instance or instance.HomeId ~= homes.Active then
		instance = buildInstance(player, homes.Active)
	end
	returnSpots[player] = root.CFrame
	player:SetAttribute("Interior", "Home")
	player:SetAttribute("Indoors", true)
	character:PivotTo(instance.Spawn)
	TravelService:Record(player)
	local home = HomeData.GetHome(homes.Active)
	RemoteService:FireClient(player, "InteriorEntered", home.Name, "Home")
	return true, "Welcome home!"
end

-- Studio only: walk through any home's floor plan without owning it (nothing is saved)
function HomeService:Preview(player, homeId)
	if not game:GetService("RunService"):IsStudio() then
		return false, "Studio only."
	end
	local home = HomeData.GetHome(homeId)
	local character = player.Character
	if not home or not character or player:GetAttribute("Indoors") then
		return false, "Pick a home id, and step outside first."
	end
	local instance = buildInstance(player, home.Id)
	local root = character:FindFirstChild("HumanoidRootPart")
	returnSpots[player] = root and root.CFrame or CFrame.new(0, 5, 30)
	player:SetAttribute("Interior", "Home")
	player:SetAttribute("Indoors", true)
	player:SetAttribute("VisitingHome", -1) -- marks a preview: furnishing is blocked
	character:PivotTo(instance.Spawn)
	return true, "Previewing the " .. home.Name
end

function HomeService:Leave(player)
	if player:GetAttribute("Interior") ~= "Home" or not returnSpots[player] then
		return
	end
	local spot = returnSpots[player] or CFrame.new(0, 5, 30)
	returnSpots[player] = nil
	if player:GetAttribute("VisitingHome") == nil then
		sendGuestsHome(player) -- the owner leaving sends everyone out too
	end
	player:SetAttribute("VisitingHome", nil)
	player:SetAttribute("Interior", nil)
	player:SetAttribute("Indoors", false)
	if player.Character then
		player.Character:PivotTo(spot + Vector3.new(0, 1, 0))
	end
end

function HomeService:PickUp(player, spotIndex)
	local homes = homesOf(player)
	local instance = instances[player]
	local root = ownInteriorRoot(player, homes, instance)
	if not root or not instance.Slots[spotIndex]
		or (root.Position - spotCFrame(instance, spotIndex).Position).Magnitude > 13
	then
		return false, "Go home first."
	end
	local placed = homes.Furniture[instance.HomeId]
	local furnitureId = placed and placed[tostring(spotIndex)]
	if not furnitureId then
		return false, "Nothing there."
	end
	placed[tostring(spotIndex)] = nil
	homes.Storage[furnitureId] = (homes.Storage[furnitureId] or 0) + 1
	showSpot(player, instance, spotIndex)
	refreshBonus(player)
	notify(player, "Picked up and put in storage. Place it again anytime for free.")
	return true
end

local function furnish(player, furnitureId, spotIndex)
	local homes = homesOf(player)
	local instance = instances[player]
	local item = HomeData.GetFurniture(furnitureId)
	local root = ownInteriorRoot(player, homes, instance)
	if not root then
		return false, "Go home to place furniture."
	end
	spotIndex = tonumber(spotIndex)
	if not item or not spotIndex or not instance.Slots[spotIndex] then
		return false, "That spot doesn't exist."
	end
	if (root.Position - spotCFrame(instance, spotIndex).Position).Magnitude > 13 then
		return false, "Move closer to that furniture spot."
	end
	homes.Furniture[instance.HomeId] = homes.Furniture[instance.HomeId] or {}
	local placed = homes.Furniture[instance.HomeId]
	if placed[tostring(spotIndex)] then
		return false, "Something's already there."
	end
	local home = HomeData.GetHome(instance.HomeId)
	if item.Tier > home.Tier then
		return false, item.Name .. " needs a bigger home."
	end
	local fromStorage = (homes.Storage[furnitureId] or 0) > 0
	if fromStorage then
		homes.Storage[furnitureId] -= 1
		if homes.Storage[furnitureId] <= 0 then
			homes.Storage[furnitureId] = nil
		end
	elseif not EconomyService:RemoveCash(player, item.Price, "Furniture: " .. item.Name) then
		return false, "You need " .. Format.Money(item.Price) .. "."
	end
	placed[tostring(spotIndex)] = furnitureId
	showSpot(player, instance, spotIndex)
	refreshBonus(player)
	GameEvents.Fire(player, "Furnish")
	return true, string.format("%s placed! Comfort is now %d (+%d%% business income).", item.Name, player:GetAttribute("Comfort") or 0, math.floor((player:GetAttribute("IncomeBonus") or 0) * 100 + 0.5))
end

local function listFor(player)
	local homes, data = homesOf(player)
	if not homes then
		return nil
	end
	local list = {}
	for _, home in HomeData.Homes do
		table.insert(list, { Id = home.Id, Owned = homes.Owned[home.Id] == true, Active = homes.Active == home.Id })
	end
	local placedCount = 0
	for _ in (homes.Active and homes.Furniture[homes.Active]) or {} do
		placedCount += 1
	end
	return {
		Homes = list,
		Level = data.Level,
		Active = homes.Active,
		Comfort = player:GetAttribute("Comfort") or 0,
		Bonus = player:GetAttribute("IncomeBonus") or 0,
		Storage = homes.Storage,
		Placed = placedCount,
		GuestsAllowed = data.Settings.HomeGuests,
	}
end

-- Players who are home right now (and can be visited)
local function acceptsGuests(owner, instance)
	local homes, data = homesOf(owner)
	return data and data.Settings.HomeGuests == true and ownInteriorRoot(owner, homes, instance) ~= nil
end

local function visitable(player)
	local list = {}
	for owner, instance in instances do
		if owner ~= player and owner.Parent == Players and acceptsGuests(owner, instance) then
			local home = HomeData.GetHome(instance.HomeId)
			table.insert(list, { UserId = owner.UserId, Name = owner.DisplayName, Home = home and home.Name or "Home" })
		end
	end
	return list
end

function HomeService:Visit(player, userId)
	local owner = Players:GetPlayerByUserId(tonumber(userId) or 0)
	local instance = owner and instances[owner]
	if not owner or owner == player or not instance or not acceptsGuests(owner, instance) then
		return false, "That home isn't open for visitors."
	end
	local character, root, reason = TravelService:Check(player)
	if not character then
		return false, reason
	end
	returnSpots[player] = root.CFrame
	player:SetAttribute("VisitingHome", owner.UserId)
	player:SetAttribute("Interior", "Home")
	player:SetAttribute("Indoors", true)
	character:PivotTo(instance.Spawn)
	TravelService:Record(player)
	local home = HomeData.GetHome(instance.HomeId)
	RemoteService:FireClient(player, "InteriorEntered", owner.DisplayName .. "'s " .. (home and home.Name or "Home"), "Home")
	notify(owner, player.DisplayName .. " came over to visit!")
	GameEvents.Fire(player, "VisitHome")
	return true, "Welcome to " .. owner.DisplayName .. "'s place!"
end

local function handleAction(player, action, a, b)
	local homes, data = homesOf(player)
	if not homes then
		return false, "Your save is still loading."
	end
	if action == "List" then
		return true, listFor(player)
	elseif action == "BuyHome" then
		local home = HomeData.GetHome(a)
		if not home then
			return false, "Unknown home."
		end
		if player:GetAttribute("Interior") ~= "Realty" then
			return false, "Visit Lone Star Realty to buy a home."
		end
		if homes.Owned[home.Id] then
			return false, "You already own this home."
		end
		if data.Level < home.RequiredLevel then
			return false, string.format("%s needs level %d.", home.Name, home.RequiredLevel)
		end
		if not EconomyService:RemoveCash(player, home.Price, "Home: " .. home.Name) then
			return false, "You need " .. Format.Money(home.Price) .. " cash."
		end
		homes.Owned[home.Id] = true
		homes.Active = home.Id -- move straight in
		refreshBonus(player)
		GameEvents.Fire(player, "BuyHome")
		return true, "Congratulations! You own the " .. home.Name .. ". Press HOME to go inside."
	elseif action == "MoveIn" then
		local home = HomeData.GetHome(a)
		if not home or not homes.Owned[home.Id] then
			return false, "You don't own that home."
		end
		if player:GetAttribute("Interior") == "Home" then
			return false, "Leave the home before moving."
		end
		homes.Active = home.Id
		refreshBonus(player)
		return true, "You moved into the " .. home.Name .. "."
	elseif action == "GoHome" then
		local ok, message = HomeService:GoHome(player)
		if not ok then
			notify(player, message)
		end
		return ok, message
	elseif action == "Furnish" then
		return furnish(player, a, b)
	elseif action == "BuyDecor" then
		return buyDecor(player, a)
	elseif action == "Visitable" then
		return true, visitable(player)
	elseif action == "SetGuests" then
		data.Settings.HomeGuests = a
		if not a then
			sendGuestsHome(player)
		end
		return true, if a then "Visitors are welcome when you're home." else "Your home is private."
	elseif action == "Visit" then
		local ok, message = HomeService:Visit(player, a)
		if not ok then
			notify(player, message)
		end
		return ok, message
	end
	return false, "Unknown action."
end

----------------------------------------------------------------------
function HomeService:Init() end

function HomeService:Start()
	folder = Instance.new("Folder")
	folder.Name = "Homes"
	folder.Parent = workspace

	RemoteService:SetFunction("HomeAction", handleAction)
	DataService:OnPlayerLoaded(function(player)
		refreshBonus(player)
	end)
	local function hook(player)
		player.CharacterAdded:Connect(function()
			if returnSpots[player] then
				if player:GetAttribute("VisitingHome") == nil then
					sendGuestsHome(player)
				end
				player:SetAttribute("Interior", nil)
				player:SetAttribute("Indoors", false)
				RemoteService:FireClient(player, "InteriorEntered", nil, nil)
			end
			player:SetAttribute("VisitingHome", nil)
			returnSpots[player] = nil
		end)
	end
	for _, player in Players:GetPlayers() do
		hook(player)
	end
	Players.PlayerAdded:Connect(hook)
	Players.PlayerRemoving:Connect(function(player)
		destroyInstance(player)
		returnSpots[player] = nil
	end)
	local _ = Config
	local _ = placeFurniture
	print(string.format("[HomeService] Ready: %d homes, %d pieces of furniture", #HomeData.Homes, #HomeData.Furniture))
end

return HomeService
