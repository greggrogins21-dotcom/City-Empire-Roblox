-- LandmarkService
-- Location: ServerScriptService > Services > LandmarkService (ModuleScript)
-- Dallas's big landmarks, built on their own city blocks (MapService leaves these blocks empty):
--   REUNION TOWER       (Downtown)    three-shaft tower, glowing ball, elevator up to a walkable
--                                     observation deck with a lounge and telescopes
--   BIG D BANK TOWER    (Downtown)    300-stud skyscraper outlined in green neon; its lobby door
--                                     leads into the bank interior (InteriorService)
--   LONE STAR STADIUM   (Fair Grounds) walk-in stadium: field, end zones, goal posts, stands,
--                                     giant steel arches and a hanging jumbotron
--   LONE STAR THRILLS   (Fair Grounds) theme park: rideable Texas Star Ferris wheel, Big D Drop
--                                     tower, carousel, roller coaster, food stands, giant cowboy
--   EMPIRE SKY TOWER    (Downtown)    the tallest tower: walk-in lobby, Sky Deck (floor 50) and the
--                                     private Sky Penthouse + helipad on top (unlocks late game)
-- Rides and visits report to GameEvents so missions can use them.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CityLayout = require(Shared:WaitForChild("CityLayout"))
local RemoteService = require(script.Parent:WaitForChild("RemoteService"))
local GameEvents = require(script.Parent:WaitForChild("GameEvents"))
local FurnitureModels = require(Shared:WaitForChild("FurnitureModels"))
local BusinessModels = require(Shared:WaitForChild("BusinessModels"))
local CarModels = require(Shared:WaitForChild("CarModels"))

local LandmarkService = {}

local TOP = CityLayout.GroundTop + 0.1 -- ground level inside a block

LandmarkService.Positions = {
	Reunion = CityLayout.GetBlockCenter(-2, -1),
	BankTower = CityLayout.GetBlockCenter(1, -1),
	Stadium = CityLayout.GetBlockCenter(5, 0),
	Park = CityLayout.GetBlockCenter(5, 1),
	SkyTower = CityLayout.GetBlockCenter(-1, 1),
}

local parent

local function notify(player, message)
	RemoteService:FireClient(player, "Notify", message)
end

local function P(name, size, cframe, color, material, props)
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = if typeof(cframe) == "Vector3" then CFrame.new(cframe) else cframe
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if props then
		for key, value in props do
			part[key] = value
		end
	end
	part.Parent = parent
	return part
end

-- Standing cylinder (height along Y)
local function column(name, diameter, height, bottom, color, material, props)
	return P(name, Vector3.new(height, diameter, diameter), CFrame.new(bottom + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)), color, material, props)
	-- (Roblox cylinders run along X, so we tip them up)
end

local function disc(name, diameter, thickness, center, color, material, props)
	local part = column(name, diameter, thickness, center - Vector3.new(0, thickness / 2, 0), color, material, props)
	return part
end

-- A beam from point a to point b
local function beam(name, a, b, thickness, color, material, props)
	return P(name, Vector3.new(thickness, thickness, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), color, material, props)
end

local function surfaceText(part, face, text, color, font)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 20
	gui.LightInfluence = 0
	gui.Parent = part
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = color
	label.Font = font or Enum.Font.GothamBlack
	label.TextScaled = true
	label.Parent = gui
	return label
end

local function floatingName(part, text, color, distance, offsetY)
	local tag = Instance.new("BillboardGui")
	tag.Size = UDim2.fromOffset(360, 60)
	tag.StudsOffset = Vector3.new(0, offsetY or 0, 0)
	tag.MaxDistance = distance or 600
	tag.LightInfluence = 0
	tag.Parent = part
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = color
	label.TextStrokeTransparency = 0.2
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.Parent = tag
end

local function prompt(part, action, object, hold, distance)
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.ObjectText = object
	p.HoldDuration = hold or 0
	p.MaxActivationDistance = distance or 10
	p.RequiresLineOfSight = false
	p.Parent = part
	return p
end

local function light(part, color, range, brightness)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range or 16
	l.Brightness = brightness or 1.2
	l.Parent = part
	return l
end

local function humanoidOf(player)
	return player.Character and player.Character:FindFirstChildOfClass("Humanoid")
end

local function isWanted(player)
	return (player:GetAttribute("WantedStars") or 0) > 0
end

----------------------------------------------------------------------
-- REUNION TOWER
----------------------------------------------------------------------
local deckSpawn, baseSpawn

local function buildReunionTower()
	local center = LandmarkService.Positions.Reunion
	local base = Vector3.new(center.X, TOP, center.Z)
	local concrete = Color3.fromRGB(222, 218, 210)

	disc("TowerPlaza", 66, 0.3, base + Vector3.new(0, 0.3, 0), Color3.fromRGB(200, 195, 186), Enum.Material.Pavement)
	disc("PlazaRing", 50, 0.32, base + Vector3.new(0, 0.32, 0), Color3.fromRGB(170, 160, 150), Enum.Material.Granite)
	disc("PlazaInner", 40, 0.34, base + Vector3.new(0, 0.34, 0), Color3.fromRGB(210, 205, 196), Enum.Material.Pavement)

	-- Three concrete shafts around a glass elevator core
	local height = 178
	for n = 0, 2 do
		local angle = math.rad(90 + n * 120)
		column("Shaft", 7, height, base + Vector3.new(math.cos(angle) * 5.5, 0, math.sin(angle) * 5.5), concrete, Enum.Material.Concrete)
	end
	column("ElevatorCore", 6, height, base, Color3.fromRGB(120, 160, 190), Enum.Material.Glass, { Transparency = 0.3 })
	for n = 0, 2 do
		local angle = math.rad(30 + n * 120)
		P("ElevatorLight", Vector3.new(0.4, height - 4, 0.4), base + Vector3.new(math.cos(angle) * 3.1, height / 2, math.sin(angle) * 3.1), Color3.fromRGB(255, 240, 200), Enum.Material.Neon)
	end

	-- Ground lobby: open pavilion with a glowing elevator door
	for _, offset in { Vector3.new(11, 0, 11), Vector3.new(-11, 0, 11), Vector3.new(11, 0, -11), Vector3.new(-11, 0, -11) } do
		column("LobbyPillar", 1.6, 12, base + offset, concrete, Enum.Material.Concrete)
	end
	P("LobbyRoof", Vector3.new(26, 1, 26), base + Vector3.new(0, 12.5, 0), concrete, Enum.Material.Concrete)
	P("LobbyRoofTrim", Vector3.new(26.4, 0.3, 26.4), base + Vector3.new(0, 11.9, 0), Color3.fromRGB(255, 220, 140), Enum.Material.Neon)
	local door = P("ElevatorDoor", Vector3.new(4, 8, 0.4), base + Vector3.new(0, 4, 3.3), Color3.fromRGB(200, 170, 90), Enum.Material.Metal)
	P("ElevatorFrame", Vector3.new(5, 0.4, 0.6), base + Vector3.new(0, 8.3, 3.3), Color3.fromRGB(40, 40, 45), Enum.Material.Metal)
	local up = prompt(door, "Ride Elevator to the Top", "Reunion Tower", 0.3, 10)
	baseSpawn = CFrame.new(base + Vector3.new(0, 3, 9))

	-- Sign out front
	local sign = P("TowerSign", Vector3.new(18, 4, 1.2), base + Vector3.new(0, 2, 26), Color3.fromRGB(40, 45, 55), Enum.Material.Granite)
	surfaceText(sign, Enum.NormalId.Back, "REUNION TOWER", Color3.fromRGB(255, 225, 150))
	surfaceText(sign, Enum.NormalId.Front, "REUNION TOWER", Color3.fromRGB(255, 225, 150))

	-- The ball: a glowing glass sphere covered in rings of lights
	local ballY = base.Y + height + 14
	local ballCenter = Vector3.new(base.X, ballY, base.Z)
	disc("BallCollar", 24, 3, ballCenter - Vector3.new(0, 15, 0), concrete, Enum.Material.Concrete)
	local ball = P("TowerBall", Vector3.new(38, 38, 38), ballCenter, Color3.fromRGB(55, 62, 80), Enum.Material.Glass, { Shape = Enum.PartType.Ball, Transparency = 0.62, CanCollide = false, CastShadow = false })
	floatingName(ball, "REUNION TOWER", Color3.fromRGB(255, 225, 150), 900, 28)
	for ring = -3, 3 do
		local lat = math.rad(ring * 22)
		local ringRadius = 19.3 * math.cos(lat)
		local y = 19.3 * math.sin(lat)
		local count = math.max(8, math.floor(22 * math.cos(lat)))
		for n = 0, count - 1 do
			local angle = n / count * math.pi * 2
			P("BallLight", Vector3.new(1, 1, 1), ballCenter + Vector3.new(math.cos(angle) * ringRadius, y, math.sin(angle) * ringRadius), Color3.fromRGB(255, 240, 200), Enum.Material.Neon, { Shape = Enum.PartType.Ball, CanCollide = false, CastShadow = false })
		end
	end
	P("Antenna", Vector3.new(1, 14, 1), ballCenter + Vector3.new(0, 25, 0), Color3.fromRGB(200, 200, 205), Enum.Material.Metal)
	P("Beacon", Vector3.new(1.6, 1.6, 1.6), ballCenter + Vector3.new(0, 32.5, 0), Color3.fromRGB(255, 40, 40), Enum.Material.Neon, { Shape = Enum.PartType.Ball })

	-- Observation deck inside the ball
	local floorTop = ballY - 6
	disc("DeckFloor", 32, 1, Vector3.new(base.X, floorTop, base.Z), Color3.fromRGB(120, 85, 55), Enum.Material.WoodPlanks)
	disc("DeckCarpet", 20, 0.1, Vector3.new(base.X, floorTop + 0.1, base.Z), Color3.fromRGB(110, 25, 35), Enum.Material.Carpet)
	disc("DeckCeiling", 32, 1, Vector3.new(base.X, floorTop + 14, base.Z), Color3.fromRGB(230, 225, 215), Enum.Material.Plaster, { Transparency = 0.6 })
	-- Invisible wall all the way round (so nobody falls out), plus a real railing to look over
	for n = 0, 23 do
		local angle = n / 24 * math.pi * 2
		local spot = Vector3.new(base.X + math.cos(angle) * 15.4, floorTop + 6, base.Z + math.sin(angle) * 15.4)
		P("DeckWall", Vector3.new(4.4, 12, 0.6), CFrame.lookAt(spot, Vector3.new(base.X, spot.Y, base.Z)), Color3.new(1, 1, 1), Enum.Material.Glass, { Transparency = 1 })
		local railSpot = Vector3.new(base.X + math.cos(angle) * 14.6, floorTop + 3.3, base.Z + math.sin(angle) * 14.6)
		P("Railing", Vector3.new(4.1, 0.3, 0.3), CFrame.lookAt(railSpot, Vector3.new(base.X, railSpot.Y, base.Z)), Color3.fromRGB(200, 170, 90), Enum.Material.Metal)
		P("RailGlass", Vector3.new(4.1, 3, 0.15), CFrame.lookAt(railSpot - Vector3.new(0, 1.5, 0), Vector3.new(base.X, railSpot.Y - 1.5, base.Z)), Color3.fromRGB(200, 225, 240), Enum.Material.Glass, { Transparency = 0.7 })
	end
	-- Elevator core with the "Ride Down" door
	column("DeckCore", 6, 14, Vector3.new(base.X, floorTop, base.Z), Color3.fromRGB(60, 60, 66), Enum.Material.Metal)
	local downDoor = P("DeckElevatorDoor", Vector3.new(3.6, 7.5, 0.3), Vector3.new(base.X, floorTop + 3.75, base.Z + 3.1), Color3.fromRGB(200, 170, 90), Enum.Material.Metal)
	local down = prompt(downDoor, "Ride Elevator Down", "Reunion Tower", 0.3, 10)
	deckSpawn = CFrame.new(Vector3.new(base.X, floorTop + 3, base.Z + 7)) * CFrame.Angles(0, math.pi, 0)
	-- Lounge: round tables with seats, a bar and telescopes at the glass
	for n = 0, 3 do
		local angle = math.rad(45 + n * 90)
		local spot = Vector3.new(base.X + math.cos(angle) * 9.5, floorTop, base.Z + math.sin(angle) * 9.5)
		disc("LoungeTable", 3.2, 0.3, spot + Vector3.new(0, 3.1, 0), Color3.fromRGB(245, 245, 240), Enum.Material.Marble)
		column("TableLeg", 0.4, 3, spot, Color3.fromRGB(40, 40, 45), Enum.Material.Metal)
		for side = -1, 1, 2 do
			local seatSpot = spot + Vector3.new(math.cos(angle + math.pi / 2) * 2.4 * side, 1.5, math.sin(angle + math.pi / 2) * 2.4 * side)
			local seatPart = Instance.new("Seat")
			seatPart.Anchored = true
			seatPart.Size = Vector3.new(2.2, 1, 2.2)
			seatPart.CFrame = CFrame.lookAt(seatSpot, spot + Vector3.new(0, 1.5, 0))
			seatPart.Color = Color3.fromRGB(110, 25, 35)
			seatPart.Material = Enum.Material.Leather
			seatPart.Parent = parent
		end
		local lamp = P("TableLamp", Vector3.new(0.5, 0.5, 0.5), spot + Vector3.new(0, 3.6, 0), Color3.fromRGB(255, 210, 150), Enum.Material.Neon, { Shape = Enum.PartType.Ball })
		light(lamp, Color3.fromRGB(255, 210, 150), 10, 0.8)
	end
	for n = 0, 2 do
		local angle = math.rad(n * 120 + 15)
		local spot = Vector3.new(base.X + math.cos(angle) * 12.5, floorTop, base.Z + math.sin(angle) * 12.5)
		column("TelescopeStand", 0.4, 3.2, spot, Color3.fromRGB(50, 50, 55), Enum.Material.Metal)
		local scope = P("Telescope", Vector3.new(0.9, 0.9, 2.4), CFrame.lookAt(spot + Vector3.new(0, 3.6, 0), spot + Vector3.new(math.cos(angle) * 10, 5, math.sin(angle) * 10)), Color3.fromRGB(200, 170, 90), Enum.Material.Metal)
		local look = prompt(scope, "Look Through", "Telescope", 0, 6)
		look.Triggered:Connect(function(player)
			local sights = { "You can see the whole skyline... and the Lone Star Stadium out east!", "The Trinity River winds past the city. Somebody's fishing down there.", "Is that the Texas Star Ferris wheel lit up at the Fair Grounds?", "Highland Park mansions, Deep Ellum neon... this city's got it all." }
			notify(player, sights[math.random(1, #sights)])
		end)
	end
	P("DeckBar", Vector3.new(8, 3.4, 2), CFrame.new(base.X - 7, floorTop + 1.7, base.Z - 3) * CFrame.Angles(0, math.rad(30), 0), Color3.fromRGB(60, 35, 25), Enum.Material.Wood)
	local barGlow = P("DeckBarGlow", Vector3.new(8, 0.2, 0.2), CFrame.new(base.X - 7, floorTop + 3.3, base.Z - 3) * CFrame.Angles(0, math.rad(30), 0) * CFrame.new(0, 0, -1.1), Color3.fromRGB(255, 200, 120), Enum.Material.Neon)
	light(barGlow, Color3.fromRGB(255, 200, 120), 18, 1)

	up.Triggered:Connect(function(player)
		local humanoid = humanoidOf(player)
		if not humanoid or humanoid.Health <= 0 or humanoid.SeatPart then
			return
		end
		if isWanted(player) then
			notify(player, "Security won't let you up while the cops are after you.")
			return
		end
		player.Character:PivotTo(deckSpawn)
		notify(player, "Welcome to the top of Reunion Tower! 560 feet over Dallas.")
		GameEvents.Fire(player, "ObservationDeck")
	end)
	down.Triggered:Connect(function(player)
		if player.Character then
			player.Character:PivotTo(baseSpawn)
		end
	end)
end

----------------------------------------------------------------------
-- EMPIRE SKY TOWER (Downtown, south-west of the plaza)
-- The tallest building in Dallas. Walk into a furnished marble lobby, ride an elevator up to
-- the public Sky Deck (floor 50, everyone) or the private Sky Penthouse at the very top
-- (unlocks at level 30, or by owning the Big D Sky Penthouse home). The penthouse is a real
-- furnished floor 380 studs up with glass walls looking over the whole city, and stairs up to
-- a rooftop helipad.
----------------------------------------------------------------------
local PENTHOUSE_LEVEL = 30
local skySpawns = {}

local function penthouseAccess(player)
	local module = script.Parent:FindFirstChild("DataService")
	local DataService = module and require(module)
	local data = DataService and DataService:GetData(player)
	if not data then
		return false
	end
	if (data.Level or 1) >= PENTHOUSE_LEVEL then
		return true
	end
	local homes = data.Homes
	return homes ~= nil and homes.Owned ~= nil and homes.Owned.Penthouse == true
end

local function canRide(player)
	local humanoid = humanoidOf(player)
	if not humanoid or humanoid.Health <= 0 or humanoid.SeatPart then
		return false
	end
	if isWanted(player) then
		notify(player, "Building security won't let you up while the cops are after you.")
		return false
	end
	return true
end

local function buildSkyTower()
	local C = LandmarkService.Positions.SkyTower
	local function at(x, y, z)
		return Vector3.new(C.X + x, TOP + y, C.Z + z)
	end
	local function cf(x, y, z, yaw)
		return CFrame.new(at(x, y, z)) * CFrame.Angles(0, yaw or 0, 0)
	end
	local function furniture(id, cframe)
		return FurnitureModels.Build(id, cframe, parent)
	end
	local function person(cframe, look)
		return BusinessModels.Person(parent, cframe, look)
	end
	local MARBLE = Color3.fromRGB(240, 237, 230)
	local DARK = Color3.fromRGB(28, 30, 36)
	local GOLD = Color3.fromRGB(235, 190, 70)
	local GLASS = Color3.fromRGB(120, 165, 200)
	local TOWER_GLASS = Color3.fromRGB(60, 95, 130)
	local LOBBY_H, DECK_Y, CROWN_Y, CROWN_H = 26, 200, 380, 30

	------------------------------------------------------------------
	-- Plaza: pavers, fountain, flags, drop-off lane with a limo and a doorman
	------------------------------------------------------------------
	P("Plaza", Vector3.new(122, 0.3, 122), at(0, 0.15, 0), Color3.fromRGB(205, 200, 192), Enum.Material.Slate)
	P("DropOffLane", Vector3.new(60, 0.32, 9), at(0, 0.17, -44), Color3.fromRGB(55, 55, 60), Enum.Material.Asphalt)
	local limoModel = Instance.new("Model")
	limoModel.Name = "Limo"
	CarModels.Build({ Id = "Limo", Style = "Limo", Size = Vector3.new(7, 2.4, 17), Color = Color3.fromRGB(20, 20, 24) }, limoModel, nil, cf(8, 0.3, -44, math.rad(90)))
	limoModel.Parent = parent
	person(CFrame.lookAt(at(-4, 0.3, -36.5), at(-4, 0.3, -46)), { Shirt = Color3.fromRGB(120, 20, 30), Pants = DARK, Hat = Color3.fromRGB(120, 20, 30), Name = "Doorman" })
	-- Fountain
	local fountain = at(-42, 0.3, -50)
	disc("FountainBasin", 18, 1.6, fountain + Vector3.new(0, 1.6, 0), MARBLE, Enum.Material.Marble)
	disc("FountainWater", 16.6, 0.2, fountain + Vector3.new(0, 1.55, 0), Color3.fromRGB(70, 160, 220), Enum.Material.Glass, { Transparency = 0.25, CanCollide = false })
	column("FountainPillar", 2, 5, fountain, MARBLE, Enum.Material.Marble)
	disc("FountainBowl", 7, 0.8, fountain + Vector3.new(0, 5.4, 0), MARBLE, Enum.Material.Marble)
	column("FountainSpray", 1.2, 4, fountain + Vector3.new(0, 5.4, 0), Color3.fromRGB(200, 235, 255), Enum.Material.Neon, { Transparency = 0.45, CanCollide = false })
	-- Flags
	for k, color in { Color3.fromRGB(190, 30, 45), Color3.fromRGB(30, 60, 140), GOLD } do
		local base = at(-14 + k * 7, 0.3, -56)
		column("FlagPole", 0.5, 26, base, Color3.fromRGB(210, 210, 215), Enum.Material.Metal)
		P("Flag", Vector3.new(0.15, 4, 6.5), CFrame.new(base + Vector3.new(0, 23.5, 3.3)), color, Enum.Material.Fabric)
	end
	-- Monument sign
	local monument = P("Monument", Vector3.new(22, 5, 2.4), at(34, 2.8, -54), Color3.fromRGB(40, 42, 48), Enum.Material.Granite)
	surfaceText(monument, Enum.NormalId.Front, "EMPIRE SKY TOWER", GOLD, Enum.Font.Michroma)
	-- Planters with trees along the sides of the plaza
	for _, x in { -56, 56 } do
		for z = -50, 50, 20 do
			P("Planter", Vector3.new(5, 2, 5), at(x, 1.3, z), Color3.fromRGB(180, 175, 168), Enum.Material.Concrete)
			column("TreeTrunk", 0.8, 7, at(x, 2.3, z), Color3.fromRGB(100, 70, 45), Enum.Material.Wood)
			P("TreeTop", Vector3.new(7, 7, 7), at(x, 11, z), Color3.fromRGB(70, 130, 60), Enum.Material.Grass, { Shape = Enum.PartType.Ball })
		end
	end

	------------------------------------------------------------------
	-- Lobby (walk-in): glass front, marble floor, reception, lounge, cafe, elevators
	------------------------------------------------------------------
	local L = 64
	P("LobbyFloor", Vector3.new(L, 0.4, L), at(0, 0.5, 0), MARBLE, Enum.Material.Marble)
	P("LobbyCeiling", Vector3.new(L + 2, 2, L + 2), at(0, LOBBY_H + 1, 0), Color3.fromRGB(235, 232, 225), Enum.Material.Plaster)
	P("CanopyFront", Vector3.new(26, 1, 10), at(0, 13, -L / 2 - 5), DARK, Enum.Material.Metal)
	P("CanopyLight", Vector3.new(24, 0.2, 0.3), at(0, 12.4, -L / 2 - 9.8), GOLD, Enum.Material.Neon)
	-- Front glass with a 10-stud entrance, sides glass, back wall stone
	for _, sx in { -1, 1 } do
		P("FrontGlass", Vector3.new(L / 2 - 5, LOBBY_H, 0.4), at(sx * (L / 4 + 2.5), LOBBY_H / 2 + 0.5, -L / 2), GLASS, Enum.Material.Glass, { Transparency = 0.45 })
		P("SideGlass", Vector3.new(0.4, LOBBY_H, L), at(sx * L / 2, LOBBY_H / 2 + 0.5, 0), GLASS, Enum.Material.Glass, { Transparency = 0.45 })
		for k = 0, 3 do
			P("Mullion", Vector3.new(0.6, LOBBY_H, 0.7), at(sx * (5 + k * 9), LOBBY_H / 2 + 0.5, -L / 2), DARK, Enum.Material.Metal)
			P("Mullion", Vector3.new(0.7, LOBBY_H, 0.6), at(sx * L / 2, LOBBY_H / 2 + 0.5, -L / 2 + 8 + k * 16), DARK, Enum.Material.Metal)
		end
	end
	P("EntranceHeader", Vector3.new(10, LOBBY_H - 12, 0.4), at(0, 12 + (LOBBY_H - 12) / 2 + 0.5, -L / 2), GLASS, Enum.Material.Glass, { Transparency = 0.45 })
	P("BackWall", Vector3.new(L, LOBBY_H, 1), at(0, LOBBY_H / 2 + 0.5, L / 2), Color3.fromRGB(60, 55, 52), Enum.Material.Marble)
	local entranceSign = P("EntranceSign", Vector3.new(24, 3, 0.4), at(0, 15.5, -L / 2 - 0.6), DARK, Enum.Material.Metal)
	surfaceText(entranceSign, Enum.NormalId.Front, "EMPIRE SKY TOWER", GOLD, Enum.Font.Michroma)
	-- Gold star medallion in the floor
	disc("MedallionRing", 16, 0.06, at(0, 0.76, -8), GOLD, Enum.Material.Metal)
	disc("Medallion", 15, 0.07, at(0, 0.77, -8), DARK, Enum.Material.Marble)
	for n = 0, 4 do
		P("MedallionStar", Vector3.new(1.6, 0.1, 6.2), CFrame.new(at(0, 0.8, -8)) * CFrame.Angles(0, n / 5 * math.pi * 2, 0) * CFrame.new(0, 0, -2.6), GOLD, Enum.Material.Metal)
	end
	-- Grand chandelier
	column("ChandelierChain", 0.3, 5, at(0, LOBBY_H - 5, -8), GOLD, Enum.Material.Metal)
	for tier = 0, 2 do
		local radius = 6 - tier * 1.8
		local ring = disc("ChandelierRing", radius * 2, 0.4, at(0, LOBBY_H - 9 + tier * 1.8, -8), GOLD, Enum.Material.Metal, { CanCollide = false })
		local _ = ring
		for n = 0, 13 - tier * 4 do
			local angle = n / (14 - tier * 4) * math.pi * 2
			P("Crystal", Vector3.new(0.5, 1.6, 0.5), at(math.cos(angle) * radius, LOBBY_H - 10 + tier * 1.8, -8 + math.sin(angle) * radius), Color3.fromRGB(255, 248, 225), Enum.Material.Neon, { CanCollide = false })
		end
	end
	local core = P("ChandelierCore", Vector3.new(2.4, 2.4, 2.4), at(0, LOBBY_H - 10.5, -8), Color3.fromRGB(255, 240, 200), Enum.Material.Neon, { Shape = Enum.PartType.Ball, CanCollide = false })
	light(core, Color3.fromRGB(255, 235, 190), 50, 1.6)
	-- Reception desk with a receptionist and the tower logo
	for k = -2, 2 do
		P("ReceptionDesk", Vector3.new(4.6, 3.6, 2), CFrame.new(at(k * 4.4, 2.3, 10 - math.abs(k) * 0.9)) * CFrame.Angles(0, math.rad(-k * 10), 0), Color3.fromRGB(70, 45, 30), Enum.Material.Wood)
		P("ReceptionTop", Vector3.new(4.8, 0.3, 2.3), CFrame.new(at(k * 4.4, 4.2, 10 - math.abs(k) * 0.9)) * CFrame.Angles(0, math.rad(-k * 10), 0), MARBLE, Enum.Material.Marble)
	end
	P("ReceptionGlow", Vector3.new(22, 0.3, 0.2), at(0, 1, 8.6), GOLD, Enum.Material.Neon)
	P("Monitor", Vector3.new(2.4, 1.6, 0.2), at(-3, 5.3, 10.5), DARK)
	person(CFrame.lookAt(at(2, 0.7, 12.5), at(2, 0.7, 0)), { Shirt = Color3.fromRGB(30, 30, 36), Pants = DARK, Name = "Receptionist" })
	-- Security turnstiles in front of the elevators, with a guard
	for _, x in { -12, -7, 7, 12 } do
		P("Turnstile", Vector3.new(1, 3.6, 4), at(x, 2.3, 20), Color3.fromRGB(190, 190, 195), Enum.Material.Metal)
		P("TurnstileGlass", Vector3.new(2.4, 2.4, 0.2), at(x + (if x < 0 then 1.7 else -1.7), 2.8, 20), Color3.fromRGB(200, 225, 240), Enum.Material.Glass, { Transparency = 0.5, CanCollide = false })
	end
	person(CFrame.lookAt(at(-16, 0.7, 21), at(-16, 0.7, 0)), { Shirt = Color3.fromRGB(40, 50, 70), Pants = DARK, Hat = Color3.fromRGB(40, 50, 70), Name = "Security" })
	-- Elevator bank on the back wall
	local elevators = {}
	for k, info in { { -12, "SKY DECK", "Deck" }, { 0, "PENTHOUSE", "Penthouse" }, { 12, "SKY DECK", "Deck" } } do
		local x = info[1]
		P("ElevatorFrame", Vector3.new(8, 12, 0.6), at(x, 6.5, L / 2 - 0.6), DARK, Enum.Material.Metal)
		local door = P("ElevatorDoor", Vector3.new(6.4, 10.4, 0.4), at(x, 5.7, L / 2 - 0.9), GOLD, Enum.Material.Metal)
		P("DoorSeam", Vector3.new(0.1, 10.4, 0.45), at(x, 5.7, L / 2 - 0.9), Color3.fromRGB(150, 120, 50), Enum.Material.Metal)
		local display = P("FloorDisplay", Vector3.new(6, 1.4, 0.2), at(x, 13.6, L / 2 - 0.8), Color3.fromRGB(15, 15, 18))
		surfaceText(display, Enum.NormalId.Front, info[2], if info[3] == "Penthouse" then GOLD else Color3.fromRGB(120, 220, 255), Enum.Font.Michroma)
		elevators[k] = { Door = door, Kind = info[3] }
	end
	local directory = P("Directory", Vector3.new(7, 9, 0.4), at(-24, 6, L / 2 - 0.8), DARK, Enum.Material.Metal)
	surfaceText(directory, Enum.NormalId.Front, "FLOOR 100  PENTHOUSE\nFLOOR 50   SKY DECK\nFLOORS 2-49  OFFICES\nLOBBY", Color3.fromRGB(230, 230, 230), Enum.Font.Code)
	-- Lounge on the left: sofas, coffee table, rug, lamp, cactus and an aquarium wall
	furniture("Rug", cf(-21, 0.7, -16))
	furniture("Couch", cf(-21, 0.7, -22, math.pi))
	furniture("Couch", cf(-21, 0.7, -10))
	furniture("CoffeeTable", cf(-21, 0.7, -16))
	furniture("Lamp", cf(-28, 0.7, -16))
	furniture("Aquarium", cf(-27.5, 0.7, 2, math.rad(-90)))
	furniture("Cactus", cf(-28, 0.7, -27))
	-- Water wall
	P("WaterWallStone", Vector3.new(0.8, 16, 14), at(-L / 2 + 0.8, 8.5, 18), Color3.fromRGB(50, 50, 56), Enum.Material.Slate)
	P("WaterWall", Vector3.new(0.2, 14, 12), at(-L / 2 + 1.3, 8.5, 18), Color3.fromRGB(130, 210, 255), Enum.Material.Neon, { Transparency = 0.4 })
	-- Cafe on the right
	local cafeSign = P("CafeSign", Vector3.new(0.3, 2, 10), at(L / 2 - 0.6, 12, -14), DARK)
	surfaceText(cafeSign, Enum.NormalId.Left, "SKY CAFE", GOLD, Enum.Font.Michroma)
	furniture("Kitchen", cf(27.5, 0.7, -14, math.rad(90)))
	furniture("Fridge", cf(27.5, 0.7, -4, math.rad(90)))
	furniture("Dining", cf(17, 0.7, -22))
	furniture("Dining", cf(17, 0.7, -8))
	person(CFrame.lookAt(at(30, 0.7, -14), at(20, 0.7, -14)), { Shirt = Color3.fromRGB(40, 120, 80), Pants = DARK, Name = "Barista" })
	-- Art panels and plants
	for k, color in { Color3.fromRGB(200, 80, 60), Color3.fromRGB(60, 110, 180), Color3.fromRGB(230, 190, 70) } do
		P("ArtFrame", Vector3.new(7, 5, 0.3), at(-24 + (k - 1) * 9 + (if k == 2 then 15 else 0), 13, L / 2 - 0.7), GOLD, Enum.Material.Metal)
		P("Art", Vector3.new(6.2, 4.2, 0.2), at(-24 + (k - 1) * 9 + (if k == 2 then 15 else 0), 13, L / 2 - 0.85), color, Enum.Material.SmoothPlastic)
	end
	for _, x in { -28, 28 } do
		furniture("Cactus", cf(x, 0.7, 27))
	end

	------------------------------------------------------------------
	-- Tower shaft: two sections with floor bands, fins and neon corners
	------------------------------------------------------------------
	local function shaft(width, bottom, top, accent)
		local height = top - bottom
		P("TowerGlass", Vector3.new(width, height, width), at(0, bottom + height / 2, 0), TOWER_GLASS, Enum.Material.Glass, { Reflectance = 0.35 })
		local y = bottom + 10
		while y < top - 2 do
			P("FloorBand", Vector3.new(width + 0.6, 1, width + 0.6), at(0, y, 0), Color3.fromRGB(45, 50, 60), Enum.Material.Metal)
			y += 10
		end
		for _, side in { -1, 1 } do
			for k = -1, 1 do
				P("Fin", Vector3.new(0.7, height, 1.2), at(k * width * 0.3, bottom + height / 2, side * (width / 2 + 0.5)), Color3.fromRGB(80, 85, 95), Enum.Material.Metal)
				P("Fin", Vector3.new(1.2, height, 0.7), at(side * (width / 2 + 0.5), bottom + height / 2, k * width * 0.3), Color3.fromRGB(80, 85, 95), Enum.Material.Metal)
			end
		end
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				P("CornerNeon", Vector3.new(0.6, height, 0.6), at(sx * (width / 2 + 0.3), bottom + height / 2, sz * (width / 2 + 0.3)), accent, Enum.Material.Neon)
			end
		end
	end
	shaft(52, LOBBY_H + 2, DECK_Y, Color3.fromRGB(255, 210, 120))
	-- Podium roof garden
	for _, sx in { -1, 1 } do
		P("RoofGarden", Vector3.new(4, 1, L - 4), at(sx * 29, LOBBY_H + 2.5, 0), Color3.fromRGB(80, 140, 65), Enum.Material.Grass)
	end
	-- SKY DECK (floor 50): a ledge all the way around the narrower upper section
	P("DeckFloor", Vector3.new(54, 1, 54), at(0, DECK_Y + 0.5, 0), Color3.fromRGB(150, 110, 75), Enum.Material.WoodPlanks)
	for _, side in { -1, 1 } do
		P("DeckRail", Vector3.new(54, 4, 0.3), at(0, DECK_Y + 3, side * 27), Color3.fromRGB(200, 230, 245), Enum.Material.Glass, { Transparency = 0.55 })
		P("DeckRail", Vector3.new(0.3, 4, 54), at(side * 27, DECK_Y + 3, 0), Color3.fromRGB(200, 230, 245), Enum.Material.Glass, { Transparency = 0.55 })
		P("DeckRailTop", Vector3.new(54.4, 0.3, 0.5), at(0, DECK_Y + 5.1, side * 27), GOLD, Enum.Material.Metal)
		P("DeckRailTop", Vector3.new(0.5, 0.3, 54.4), at(side * 27, DECK_Y + 5.1, 0), GOLD, Enum.Material.Metal)
	end
	shaft(40, DECK_Y + 1, CROWN_Y, Color3.fromRGB(170, 120, 255))
	local deckDown = P("DeckElevator", Vector3.new(6, 9, 0.4), at(-6, DECK_Y + 5.5, -20.3), GOLD, Enum.Material.Metal)
	local deckUp = P("DeckElevatorUp", Vector3.new(6, 9, 0.4), at(6, DECK_Y + 5.5, -20.3), GOLD, Enum.Material.Metal)
	local deckSign = P("DeckSign", Vector3.new(16, 2, 0.3), at(0, DECK_Y + 12, -20.4), DARK)
	surfaceText(deckSign, Enum.NormalId.Front, "SKY DECK  -  FLOOR 50", GOLD, Enum.Font.Michroma)
	for _, x in { -18, 18 } do
		P("Bench", Vector3.new(6, 0.6, 2), at(x, DECK_Y + 2, -24), Color3.fromRGB(120, 85, 55), Enum.Material.Wood)
		P("BenchBack", Vector3.new(6, 1.6, 0.4), at(x, DECK_Y + 2.9, -23), Color3.fromRGB(120, 85, 55), Enum.Material.Wood)
	end
	for _, spot in { at(-23, DECK_Y + 1, 14), at(23, DECK_Y + 1, -8) } do
		column("TelescopeStand", 0.4, 3.2, spot, DARK, Enum.Material.Metal)
		local scope = P("Telescope", Vector3.new(0.9, 0.9, 2.4), CFrame.lookAt(spot + Vector3.new(0, 3.6, 0), spot + Vector3.new(if spot.X < C.X then -10 else 10, 2, 0)), GOLD, Enum.Material.Metal)
		local look = prompt(scope, "Look Through", "Telescope", 0, 6)
		look.Triggered:Connect(function(player)
			local sights = { "Reunion Tower's ball glows to the north-west. You're even higher than it!", "You can see every plot on Empire Row... and yours looks good.", "Cars crawl through Downtown like ants.", "The Texas Star is spinning way out east at the Fair Grounds." }
			notify(player, sights[math.random(1, #sights)])
		end)
	end
	P("DeckBar", Vector3.new(2, 3.4, 10), at(23, DECK_Y + 2.7, 12), Color3.fromRGB(60, 35, 25), Enum.Material.Wood)
	P("DeckBarTop", Vector3.new(2.4, 0.3, 10.4), at(23, DECK_Y + 4.5, 12), MARBLE, Enum.Material.Marble)
	person(CFrame.lookAt(at(24.8, DECK_Y + 1, 12), at(10, DECK_Y + 1, 12)), { Shirt = DARK, Pants = DARK, Name = "Bartender" })

	------------------------------------------------------------------
	-- SKY PENTHOUSE (floor 100): a 72 x 72 glass crown over the city
	------------------------------------------------------------------
	local W = 72
	local y0 = CROWN_Y + 1.2 -- penthouse floor
	-- Steel braces holding the overhanging crown
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			beam("Brace", at(sx * 20, CROWN_Y - 40, sz * 20), at(sx * 34, CROWN_Y, sz * 20), 1.6, DARK, Enum.Material.Metal)
			beam("Brace", at(sx * 20, CROWN_Y - 40, sz * 20), at(sx * 20, CROWN_Y, sz * 34), 1.6, DARK, Enum.Material.Metal)
		end
	end
	P("CrownFloor", Vector3.new(W, 1.2, W), at(0, CROWN_Y + 0.6, 0), Color3.fromRGB(22, 22, 26), Enum.Material.Marble)
	P("CrownCeiling", Vector3.new(W, 1.2, W), at(0, y0 + CROWN_H + 0.6, 0), Color3.fromRGB(235, 232, 225), Enum.Material.Plaster)
	for _, side in { -1, 1 } do
		P("PenthouseGlass", Vector3.new(W, CROWN_H, 0.4), at(0, y0 + CROWN_H / 2, side * W / 2), Color3.fromRGB(170, 200, 230), Enum.Material.Glass, { Transparency = 0.6 })
		P("PenthouseGlass", Vector3.new(0.4, CROWN_H, W), at(side * W / 2, y0 + CROWN_H / 2, 0), Color3.fromRGB(170, 200, 230), Enum.Material.Glass, { Transparency = 0.6 })
		for k = -3, 3 do
			P("Mullion", Vector3.new(0.6, CROWN_H, 0.8), at(k * 10, y0 + CROWN_H / 2, side * W / 2), DARK, Enum.Material.Metal)
			P("Mullion", Vector3.new(0.8, CROWN_H, 0.6), at(side * W / 2, y0 + CROWN_H / 2, k * 10), DARK, Enum.Material.Metal)
		end
		-- "EMPIRE" crown lettering, seen from all over the city
		local signA = P("CrownSign", Vector3.new(40, 6, 0.4), at(0, y0 + CROWN_H - 4, side * (W / 2 + 0.5)), DARK, Enum.Material.Metal)
		surfaceText(signA, if side < 0 then Enum.NormalId.Front else Enum.NormalId.Back, "EMPIRE", GOLD, Enum.Font.Michroma)
		local signB = P("CrownSign", Vector3.new(0.4, 6, 40), at(side * (W / 2 + 0.5), y0 + CROWN_H - 4, 0), DARK, Enum.Material.Metal)
		surfaceText(signB, if side < 0 then Enum.NormalId.Left else Enum.NormalId.Right, "EMPIRE", GOLD, Enum.Font.Michroma)
	end
	P("CrownBand", Vector3.new(W + 1, 0.6, W + 1), at(0, y0 + CROWN_H + 1.5, 0), Color3.fromRGB(170, 120, 255), Enum.Material.Neon)
	-- Cove lights around the ceiling
	for _, side in { -1, 1 } do
		P("CoveLight", Vector3.new(W - 2, 0.3, 0.4), at(0, y0 + CROWN_H - 1, side * (W / 2 - 1.2)), GOLD, Enum.Material.Neon)
		P("CoveLight", Vector3.new(0.4, 0.3, W - 2), at(side * (W / 2 - 1.2), y0 + CROWN_H - 1, 0), GOLD, Enum.Material.Neon)
	end
	-- Elevator core at the back with the ride-down door and stairs to the helipad
	P("Core", Vector3.new(14, CROWN_H, 8), at(0, y0 + CROWN_H / 2, 22), Color3.fromRGB(55, 50, 48), Enum.Material.Marble)
	local downDoor = P("PenthouseElevator", Vector3.new(6, 10, 0.4), at(-3, y0 + 5, 17.8), GOLD, Enum.Material.Metal)
	local stairs = P("HelipadStairs", Vector3.new(4, 10, 0.4), at(4.5, y0 + 5, 17.8), Color3.fromRGB(40, 40, 46), Enum.Material.Metal)
	local stairSign = P("StairSign", Vector3.new(4, 1, 0.2), at(4.5, y0 + 11, 17.6), DARK)
	surfaceText(stairSign, Enum.NormalId.Front, "ROOF / HELIPAD", GOLD, Enum.Font.Michroma)
	local welcome = P("WelcomeSign", Vector3.new(12, 2.4, 0.3), at(0, y0 + 16, 17.7), DARK, Enum.Material.Metal)
	surfaceText(welcome, Enum.NormalId.Front, "SKY PENTHOUSE", GOLD, Enum.Font.Michroma)
	person(CFrame.lookAt(at(-9, y0, 15), at(-9, y0, 0)), { Shirt = Color3.fromRGB(20, 20, 24), Pants = Color3.fromRGB(20, 20, 24), Name = "Butler" })
	-- Sunken lounge: four sofas facing a coffee table under a chandelier
	local lounge = at(0, y0, -4)
	P("LoungeRug", Vector3.new(26, 0.08, 26), at(0, y0 + 0.04, -4), Color3.fromRGB(70, 60, 80), Enum.Material.Carpet)
	for k = 0, 3 do
		local angle = k / 4 * math.pi * 2
		local pos = lounge + Vector3.new(math.cos(angle) * 9, 0, math.sin(angle) * 9)
		furniture("Couch", CFrame.lookAt(pos, lounge))
	end
	furniture("CoffeeTable", CFrame.new(lounge))
	column("LoungeChain", 0.3, 6, at(0, y0 + CROWN_H - 6, -4), GOLD, Enum.Material.Metal)
	for tier = 0, 1 do
		local radius = 5 - tier * 2
		for n = 0, 11 - tier * 4 do
			local angle = n / (12 - tier * 4) * math.pi * 2
			P("Crystal", Vector3.new(0.5, 2, 0.5), at(math.cos(angle) * radius, y0 + CROWN_H - 9 + tier * 2, -4 + math.sin(angle) * radius), Color3.fromRGB(255, 248, 225), Enum.Material.Neon, { CanCollide = false })
		end
	end
	local loungeGlow = P("LoungeGlow", Vector3.new(2, 2, 2), at(0, y0 + CROWN_H - 9, -4), Color3.fromRGB(255, 240, 200), Enum.Material.Neon, { Shape = Enum.PartType.Ball, CanCollide = false })
	light(loungeGlow, Color3.fromRGB(255, 235, 190), 40, 1.4)
	-- Front-left: piano, bar, longhorn
	furniture("Piano", cf(-24, y0, -24, math.pi))
	furniture("HomeBar", cf(-30, y0, -8, math.rad(-90)))
	furniture("Jukebox", cf(-30, y0, 4, math.rad(-90)))
	furniture("Longhorn", cf(-12, y0, -30, math.pi))
	-- Front-right: long dining table for ten under its own chandelier
	P("DiningTable", Vector3.new(16, 0.4, 5), at(24, y0 + 3, -24), Color3.fromRGB(25, 25, 28), Enum.Material.Marble)
	for _, x in { -6, 6 } do
		P("DiningLeg", Vector3.new(1, 3, 3.6), at(24 + x, y0 + 1.5, -24), GOLD, Enum.Material.Metal)
	end
	for k = -2, 2 do
		for _, side in { -1, 1 } do
			local chair = at(24 + k * 3.2, y0, -24 + side * 3.6)
			P("DiningSeat", Vector3.new(2, 0.4, 2), chair + Vector3.new(0, 2, 0), Color3.fromRGB(240, 238, 232), Enum.Material.Leather)
			P("DiningBack", Vector3.new(2, 2.8, 0.3), chair + Vector3.new(0, 3.6, side * 0.9), Color3.fromRGB(240, 238, 232), Enum.Material.Leather)
			P("DiningChairLeg", Vector3.new(0.3, 2, 0.3), chair + Vector3.new(0, 1, 0), GOLD, Enum.Material.Metal)
		end
	end
	local diningLight = P("DiningChandelier", Vector3.new(8, 0.6, 2), at(24, y0 + CROWN_H - 8, -24), GOLD, Enum.Material.Neon)
	light(diningLight, Color3.fromRGB(255, 230, 180), 24, 1.2)
	-- Hypercar on a gold turntable
	disc("CarTurntable", 17, 0.4, at(7, y0 + 0.4, -26), Color3.fromRGB(20, 20, 24), Enum.Material.Metal)
	disc("CarTurntableRing", 17.6, 0.35, at(7, y0 + 0.35, -26), GOLD, Enum.Material.Neon)
	local supercar = Instance.new("Model")
	supercar.Name = "PenthouseCar"
	CarModels.Build({ Id = "Hyper", Style = "Hyper", Size = Vector3.new(7, 1.7, 13.5), Color = Color3.fromRGB(235, 190, 70) }, supercar, nil, cf(7, 0.5, -26, math.rad(60)))
	supercar.Parent = parent
	-- Back-left: master suite behind a partition
	P("Partition", Vector3.new(22, 12, 1), at(-24, y0 + 6, 12), Color3.fromRGB(55, 50, 48), Enum.Material.Wood)
	furniture("Bed", cf(-24, y0, 28))
	furniture("TV", cf(-24, y0, 14.5, math.pi))
	furniture("Rug", cf(-24, y0, 22))
	furniture("Lamp", cf(-32, y0, 30))
	furniture("Vault", cf(-12, y0, 31))
	-- Back-right: indoor infinity pool along the glass, hot tub and loungers
	P("PoolEdge", Vector3.new(20, 1, 14), at(25.5, y0 + 0.5, 27), MARBLE, Enum.Material.Marble)
	P("PoolWater", Vector3.new(18, 0.4, 12), at(25.5, y0 + 1.05, 27.5), Color3.fromRGB(60, 180, 240), Enum.Material.Glass, { Transparency = 0.25, CanCollide = false })
	local poolGlow = P("PoolGlow", Vector3.new(18, 0.2, 12), at(25.5, y0 + 0.75, 27.5), Color3.fromRGB(60, 200, 255), Enum.Material.Neon)
	light(poolGlow, Color3.fromRGB(80, 200, 255), 24, 1)
	furniture("HotTub", cf(11, y0, 31))
	for _, x in { 16, 22, 28 } do
		P("Lounger", Vector3.new(2.4, 0.5, 6), CFrame.new(at(x, y0 + 1.2, 14)) * CFrame.Angles(math.rad(-8), 0, 0), Color3.fromRGB(245, 243, 238), Enum.Material.Fabric)
		P("LoungerBase", Vector3.new(2.2, 0.8, 5.6), at(x, y0 + 0.4, 14), DARK, Enum.Material.Metal)
	end
	-- Right side: gym and pool table; left side: aquarium and trophy case
	furniture("Gym", cf(30, y0, 2, math.rad(90)))
	furniture("PoolTable", cf(20, y0, 0))
	furniture("Aquarium", cf(-30, y0, 16, math.rad(-90)))
	furniture("TrophyCase", cf(-12, y0, 14.5, math.pi))
	for _, spot in { { -33, -33 }, { 33, -33 }, { 33, 8 }, { -33, -18 } } do
		furniture("Cactus", cf(spot[1], y0, spot[2]))
	end
	furniture("Neon", cf(12, y0, 14.5))

	------------------------------------------------------------------
	-- Roof: helipad with a parked helicopter, a spire and a beacon
	------------------------------------------------------------------
	local roofY = y0 + CROWN_H + 1.2
	local pad = at(-6, roofY, -8)
	disc("Helipad", 40, 0.4, pad + Vector3.new(0, 0.4, 0), Color3.fromRGB(45, 48, 52), Enum.Material.Asphalt)
	disc("HelipadRing", 36, 0.42, pad + Vector3.new(0, 0.41, 0), Color3.fromRGB(240, 200, 50), Enum.Material.SmoothPlastic)
	disc("HelipadInner", 33, 0.44, pad + Vector3.new(0, 0.42, 0), Color3.fromRGB(45, 48, 52), Enum.Material.Asphalt)
	for _, dx in { -4, 4 } do
		P("HelipadH", Vector3.new(2, 0.1, 12), pad + Vector3.new(dx, 0.5, 0), Color3.fromRGB(245, 245, 245))
	end
	P("HelipadH", Vector3.new(6, 0.1, 2), pad + Vector3.new(0, 0.5, 0), Color3.fromRGB(245, 245, 245))
	for n = 0, 11 do
		local angle = n / 12 * math.pi * 2
		P("PadLight", Vector3.new(0.8, 0.5, 0.8), pad + Vector3.new(math.cos(angle) * 19, 0.6, math.sin(angle) * 19), Color3.fromRGB(80, 255, 120), Enum.Material.Neon)
	end
	-- Helicopter
	local heli = pad + Vector3.new(8, 0.4, 6)
	P("HeliBody", Vector3.new(6, 5, 10), heli + Vector3.new(0, 3.8, 0), Color3.fromRGB(20, 20, 24), Enum.Material.SmoothPlastic)
	P("HeliNose", Vector3.new(5.4, 4, 3), heli + Vector3.new(0, 3.4, -6), Color3.fromRGB(150, 190, 220), Enum.Material.Glass, { Transparency = 0.25 })
	P("HeliStripe", Vector3.new(6.05, 0.6, 10), heli + Vector3.new(0, 3, 0), GOLD, Enum.Material.Metal)
	P("HeliTail", Vector3.new(1.4, 1.4, 12), heli + Vector3.new(0, 5, 11), Color3.fromRGB(20, 20, 24), Enum.Material.SmoothPlastic)
	P("HeliTailFin", Vector3.new(0.4, 4, 2.4), heli + Vector3.new(0, 6.6, 16.6), Color3.fromRGB(20, 20, 24), Enum.Material.SmoothPlastic)
	P("HeliTailRotor", Vector3.new(0.2, 4, 0.5), heli + Vector3.new(1, 6, 16.6), Color3.fromRGB(60, 60, 66), Enum.Material.Metal)
	column("HeliMast", 0.8, 1.4, heli + Vector3.new(0, 6.3, 0), Color3.fromRGB(60, 60, 66), Enum.Material.Metal)
	for n = 0, 1 do
		P("HeliRotor", Vector3.new(26, 0.2, 1), CFrame.new(heli + Vector3.new(0, 7.8, 0)) * CFrame.Angles(0, n * math.pi / 2 + 0.4, 0), Color3.fromRGB(50, 50, 56), Enum.Material.Metal)
	end
	for _, sx in { -1, 1 } do
		P("HeliSkid", Vector3.new(0.5, 0.5, 11), heli + Vector3.new(sx * 2.8, 0.5, 0), Color3.fromRGB(150, 150, 155), Enum.Material.Metal)
		for _, dz in { -3, 3 } do
			P("HeliStrut", Vector3.new(0.4, 1.4, 0.4), heli + Vector3.new(sx * 2.6, 1.2, dz), Color3.fromRGB(150, 150, 155), Enum.Material.Metal)
		end
	end
	local roofHatch = P("RoofHatch", Vector3.new(6, 4, 6), at(20, roofY + 2, 22), Color3.fromRGB(55, 50, 48), Enum.Material.Marble)
	local hatchDoor = P("RoofHatchDoor", Vector3.new(3.6, 3.4, 0.3), at(20, roofY + 1.9, 18.9), DARK, Enum.Material.Metal)
	local _ = roofHatch
	for _, side in { -1, 1 } do
		P("RoofRail", Vector3.new(W, 3, 0.3), at(0, roofY + 1.5, side * (W / 2 - 0.2)), Color3.fromRGB(200, 230, 245), Enum.Material.Glass, { Transparency = 0.55 })
		P("RoofRail", Vector3.new(0.3, 3, W), at(side * (W / 2 - 0.2), roofY + 1.5, 0), Color3.fromRGB(200, 230, 245), Enum.Material.Glass, { Transparency = 0.55 })
	end
	column("Spire", 2.4, 70, at(26, roofY, 26), Color3.fromRGB(200, 205, 212), Enum.Material.Metal)
	local beacon = P("Beacon", Vector3.new(3, 3, 3), at(26, roofY + 71.5, 26), Color3.fromRGB(255, 40, 40), Enum.Material.Neon, { Shape = Enum.PartType.Ball })
	light(beacon, Color3.fromRGB(255, 60, 60), 40, 2)
	floatingName(beacon, "EMPIRE SKY TOWER", GOLD, 1400, 6)

	------------------------------------------------------------------
	-- Elevators and stairs
	------------------------------------------------------------------
	skySpawns.Lobby = CFrame.new(at(0, 3.6, 26)) * CFrame.Angles(0, 0, 0)
	skySpawns.Deck = CFrame.lookAt(at(0, DECK_Y + 4, -24), at(0, DECK_Y + 4, -60))
	skySpawns.Penthouse = CFrame.lookAt(at(-3, y0 + 3.5, 12), at(-3, y0 + 3.5, -20))
	skySpawns.Helipad = CFrame.lookAt(at(-6, roofY + 3.5, -18), at(-6, roofY + 3.5, -40))

	local function goPenthouse(player)
		if not canRide(player) then
			return
		end
		if not penthouseAccess(player) then
			notify(player, string.format("The Sky Penthouse is private. It unlocks at level %d, or when you own the Big D Sky Penthouse.", PENTHOUSE_LEVEL))
			return
		end
		player.Character:PivotTo(skySpawns.Penthouse)
		notify(player, "Welcome to the Sky Penthouse. Floor 100. The whole city is yours.")
		GameEvents.Fire(player, "SkyPenthouse")
	end
	local function goDeck(player)
		if not canRide(player) then
			return
		end
		player.Character:PivotTo(skySpawns.Deck)
		notify(player, "Sky Deck, floor 50. Mind the edge!")
		GameEvents.Fire(player, "SkyDeck")
	end
	local function goLobby(player)
		if player.Character then
			player.Character:PivotTo(skySpawns.Lobby)
		end
	end
	for _, elevator in elevators do
		if elevator.Kind == "Penthouse" then
			local p = prompt(elevator.Door, "Ride to the Penthouse", "Floor 100", 0.4, 10)
			p.Triggered:Connect(goPenthouse)
		else
			local p = prompt(elevator.Door, "Ride to the Sky Deck", "Floor 50", 0.4, 10)
			p.Triggered:Connect(goDeck)
		end
	end
	prompt(deckDown, "Ride Down to the Lobby", "Elevator", 0.3, 10).Triggered:Connect(goLobby)
	prompt(deckUp, "Ride to the Penthouse", "Floor 100", 0.4, 10).Triggered:Connect(goPenthouse)
	prompt(downDoor, "Ride Down to the Lobby", "Elevator", 0.3, 10).Triggered:Connect(goLobby)
	prompt(stairs, "Climb to the Helipad", "Roof", 0.3, 8).Triggered:Connect(function(player)
		if player.Character and penthouseAccess(player) then
			player.Character:PivotTo(skySpawns.Helipad)
			GameEvents.Fire(player, "Helipad")
		end
	end)
	prompt(hatchDoor, "Back Down to the Penthouse", "Stairs", 0.3, 8).Triggered:Connect(function(player)
		if player.Character then
			player.Character:PivotTo(skySpawns.Penthouse)
		end
	end)
end

----------------------------------------------------------------------
-- BIG D BANK TOWER
----------------------------------------------------------------------
local function buildBankTower()
	local center = LandmarkService.Positions.BankTower
	local base = Vector3.new(center.X, TOP, center.Z)
	local glass = Color3.fromRGB(40, 62, 72)
	local green = Color3.fromRGB(40, 255, 110)
	local W, H = 54, 300

	P("BankPlaza", Vector3.new(120, 0.3, 120), base + Vector3.new(0, 0.15, 0), Color3.fromRGB(205, 200, 192), Enum.Material.Pavement)
	P("Tower", Vector3.new(W, H, W), base + Vector3.new(0, H / 2, 0), glass, Enum.Material.Glass, { Reflectance = 0.3 })
	-- Window mullions on every face
	for i = -2, 2 do
		local offset = i * 10
		P("Mullion", Vector3.new(0.6, H, W + 0.4), base + Vector3.new(offset, H / 2, 0), Color3.fromRGB(150, 160, 165), Enum.Material.Metal)
		P("Mullion", Vector3.new(W + 0.4, H, 0.6), base + Vector3.new(0, H / 2, offset), Color3.fromRGB(150, 160, 165), Enum.Material.Metal)
	end
	-- Setback crown: two smaller blocks and a spire
	P("Upper", Vector3.new(40, 30, 40), base + Vector3.new(0, H + 15, 0), glass, Enum.Material.Glass, { Reflectance = 0.3 })
	P("Crown", Vector3.new(26, 18, 26), base + Vector3.new(0, H + 39, 0), glass, Enum.Material.Glass, { Reflectance = 0.3 })
	P("Spire", Vector3.new(2, 50, 2), base + Vector3.new(0, H + 73, 0), Color3.fromRGB(200, 205, 210), Enum.Material.Metal)
	P("SpireBeacon", Vector3.new(2.4, 2.4, 2.4), base + Vector3.new(0, H + 99, 0), Color3.fromRGB(255, 40, 40), Enum.Material.Neon, { Shape = Enum.PartType.Ball })
	-- The famous green outline: neon along every corner and every setback edge
	local function outline(size, centerY, height)
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				P("GreenEdge", Vector3.new(0.8, height, 0.8), base + Vector3.new(sx * size / 2, centerY, sz * size / 2), green, Enum.Material.Neon, { CanCollide = false })
			end
		end
		local topY = centerY + height / 2
		for _, s in { -1, 1 } do
			P("GreenEdge", Vector3.new(size + 0.8, 0.8, 0.8), base + Vector3.new(0, topY, s * size / 2), green, Enum.Material.Neon, { CanCollide = false })
			P("GreenEdge", Vector3.new(0.8, 0.8, size + 0.8), base + Vector3.new(s * size / 2, topY, 0), green, Enum.Material.Neon, { CanCollide = false })
		end
	end
	outline(W + 0.6, H / 2 + 6, H - 12)
	outline(40.6, H + 15, 30)
	outline(26.6, H + 39, 18)
	local towerTop = P("NameAnchor", Vector3.new(1, 1, 1), base + Vector3.new(0, H + 110, 0), green, Enum.Material.Neon, { Transparency = 1, CanCollide = false })
	floatingName(towerTop, "BIG D BANK TOWER", Color3.fromRGB(120, 255, 160), 1200, 0)

	-- Lobby: a light glass band at street level, canopy, gold sign and the door into the bank
	P("Lobby", Vector3.new(W + 1, 14, W + 1), base + Vector3.new(0, 7, 0), Color3.fromRGB(170, 200, 210), Enum.Material.Glass, { Transparency = 0.2 })
	P("Canopy", Vector3.new(20, 1, 8), base + Vector3.new(0, 15, W / 2 + 4), Color3.fromRGB(35, 40, 48), Enum.Material.Metal)
	P("CanopyLight", Vector3.new(20, 0.2, 0.3), base + Vector3.new(0, 14.4, W / 2 + 7.9), Color3.fromRGB(255, 230, 170), Enum.Material.Neon)
	local sign = P("BankSign", Vector3.new(26, 3, 0.5), base + Vector3.new(0, 17.6, W / 2 + 0.8), Color3.fromRGB(25, 30, 38), Enum.Material.Metal)
	surfaceText(sign, Enum.NormalId.Back, "BIG D BANK", Color3.fromRGB(240, 200, 90), Enum.Font.Garamond)
	local door = P("Door", Vector3.new(7, 11, 0.6), base + Vector3.new(0, 5.5, W / 2 + 0.8), Color3.fromRGB(200, 220, 230), Enum.Material.Glass, { Transparency = 0.15 })
	door:SetAttribute("StoreName", "Big D Bank")
	door:SetAttribute("OutX", 0)
	door:SetAttribute("OutZ", 1)
	door:SetAttribute("District", "Downtown")
	P("DoorFrame", Vector3.new(8, 0.6, 1), base + Vector3.new(0, 11.3, W / 2 + 0.8), Color3.fromRGB(200, 170, 90), Enum.Material.Metal)

	-- Front plaza: fountain, flagpoles with the Texas flag, planters, monument sign
	local fountain = base + Vector3.new(0, 0, W / 2 + 22)
	disc("FountainBasin", 16, 1.6, fountain + Vector3.new(0, 1.6, 0), Color3.fromRGB(190, 185, 178), Enum.Material.Granite)
	disc("FountainWater", 14.4, 0.2, fountain + Vector3.new(0, 1.5, 0), Color3.fromRGB(90, 170, 220), Enum.Material.Glass, { Transparency = 0.3 })
	column("FountainSpout", 1.2, 5, fountain, Color3.fromRGB(200, 195, 186), Enum.Material.Granite)
	P("FountainJet", Vector3.new(0.6, 4, 0.6), fountain + Vector3.new(0, 7, 0), Color3.fromRGB(200, 235, 255), Enum.Material.Neon, { Transparency = 0.4, CanCollide = false })
	for index, x in { -16, 0, 16 } do
		local poleBase = base + Vector3.new(x, 0, W / 2 + 40)
		column("Flagpole", 0.5, 26, poleBase, Color3.fromRGB(210, 210, 215), Enum.Material.Metal)
		if index == 2 then
			P("FlagBlue", Vector3.new(0.15, 4, 2.6), poleBase + Vector3.new(0, 24, 1.5), Color3.fromRGB(0, 40, 104))
			P("FlagWhite", Vector3.new(0.15, 2, 5), poleBase + Vector3.new(0, 25, 5.3), Color3.fromRGB(245, 245, 245))
			P("FlagRed", Vector3.new(0.15, 2, 5), poleBase + Vector3.new(0, 23, 5.3), Color3.fromRGB(191, 10, 48))
			P("FlagStar", Vector3.new(0.2, 1, 1), poleBase + Vector3.new(0, 24, 1.5), Color3.fromRGB(245, 245, 245), Enum.Material.SmoothPlastic, { Shape = Enum.PartType.Ball })
		else
			P("Banner", Vector3.new(0.15, 6, 3.6), poleBase + Vector3.new(0, 22, 2), Color3.fromRGB(30, 120, 70), Enum.Material.Fabric)
		end
	end
	for _, x in { -40, 40 } do
		for _, z in { 0, 20 } do
			P("Planter", Vector3.new(8, 2.4, 8), base + Vector3.new(x, 1.2, W / 2 + 8 + z), Color3.fromRGB(150, 145, 140), Enum.Material.Granite)
			P("Shrub", Vector3.new(7, 3, 7), base + Vector3.new(x, 3.5, W / 2 + 8 + z), Color3.fromRGB(70, 130, 60), Enum.Material.Grass, { Shape = Enum.PartType.Ball })
		end
	end
	local monument = P("Monument", Vector3.new(16, 5, 1.6), base + Vector3.new(30, 2.5, W / 2 + 32), Color3.fromRGB(40, 45, 50), Enum.Material.Granite)
	surfaceText(monument, Enum.NormalId.Back, "BIG D BANK TOWER", Color3.fromRGB(120, 255, 160))
end

----------------------------------------------------------------------
-- LONE STAR STADIUM
----------------------------------------------------------------------
local stadiumField = nil -- { Center, HalfX, HalfZ }

local function buildStadium()
	local center = LandmarkService.Positions.Stadium
	local base = Vector3.new(center.X, TOP, center.Z)
	local navy = Color3.fromRGB(0, 45, 105)
	local silver = Color3.fromRGB(190, 195, 205)

	-- Field: grass, yard lines, end zones with lettering, midfield star, goal posts
	P("Turf", Vector3.new(84, 0.3, 40), base + Vector3.new(0, 0.15, 0), Color3.fromRGB(55, 150, 60), Enum.Material.Grass)
	for n = -5, 5 do
		P("YardLine", Vector3.new(0.35, 0.32, 36), base + Vector3.new(n * 6, 0.17, 0), Color3.fromRGB(245, 245, 245), Enum.Material.SmoothPlastic)
	end
	for _, s in { -1, 1 } do
		local zone = P("EndZone", Vector3.new(9, 0.33, 36), base + Vector3.new(s * 35.5, 0.17, 0), navy, Enum.Material.Grass)
		surfaceText(zone, Enum.NormalId.Top, "LONE STAR", Color3.fromRGB(245, 245, 245))
		-- Goal post
		local postBase = base + Vector3.new(s * 41, 0, 0)
		column("GoalPost", 0.8, 7, postBase, Color3.fromRGB(250, 220, 40), Enum.Material.Metal)
		P("Crossbar", Vector3.new(0.6, 0.6, 12), postBase + Vector3.new(0, 7, 0), Color3.fromRGB(250, 220, 40), Enum.Material.Metal)
		for _, z in { -6, 6 } do
			P("Upright", Vector3.new(0.5, 12, 0.5), postBase + Vector3.new(0, 13, z), Color3.fromRGB(250, 220, 40), Enum.Material.Metal)
		end
	end
	for n = 0, 4 do
		local angle = n / 5 * math.pi * 2
		P("MidStar", Vector3.new(1.4, 0.36, 5), CFrame.new(base + Vector3.new(0, 0.18, 0)) * CFrame.Angles(0, angle, 0) * CFrame.new(0, 0, -2.2), Color3.fromRGB(245, 245, 245), Enum.Material.SmoothPlastic)
	end
	P("Sideline", Vector3.new(84, 0.31, 2), base + Vector3.new(0, 0.16, 21), navy, Enum.Material.SmoothPlastic)
	P("Sideline", Vector3.new(84, 0.31, 2), base + Vector3.new(0, 0.16, -21), navy, Enum.Material.SmoothPlastic)
	stadiumField = { Center = base, HalfX = 40, HalfZ = 19 }

	-- Stands: 8 stepped tiers in an oval; gaps at both ends are the tunnels onto the field
	local segments = 40
	for n = 0, segments - 1 do
		local angle = n / segments * math.pi * 2
		local isTunnel = n == 0 or n == segments / 2
		if not isTunnel then
			for tier = 0, 7 do
				local rx, rz = 46 + tier * 2.6, 24 + tier * 2.6
				local spot = Vector3.new(base.X + math.cos(angle) * rx, 0, base.Z + math.sin(angle) * rz)
				local nextAngle = angle + math.pi * 2 / segments
				local nextSpot = Vector3.new(base.X + math.cos(nextAngle) * rx, 0, base.Z + math.sin(nextAngle) * rz)
				local h = 1.4 + tier * 1.8
				local mid = (spot + nextSpot) / 2
				P("Stand", Vector3.new((nextSpot - spot).Magnitude + 0.5, h, 2.8), CFrame.lookAt(mid + Vector3.new(0, base.Y + h / 2, 0), Vector3.new(base.X, base.Y + h / 2, base.Z)), if tier % 2 == 0 then navy else silver, Enum.Material.SmoothPlastic)
			end
		end
		-- Outer wall with a glass band and a canopy ring on top
		local rx, rz = 68, 46
		local spot = Vector3.new(base.X + math.cos(angle) * rx, 0, base.Z + math.sin(angle) * rz)
		local nextAngle = angle + math.pi * 2 / segments
		local nextSpot = Vector3.new(base.X + math.cos(nextAngle) * rx, 0, base.Z + math.sin(nextAngle) * rz)
		local mid = (spot + nextSpot) / 2
		local length = (nextSpot - spot).Magnitude + 0.6
		local face = CFrame.lookAt(mid, Vector3.new(base.X, 0, base.Z))
		if not isTunnel then
			P("OuterWall", Vector3.new(length, 14, 2), face + Vector3.new(0, base.Y + 7, 0), Color3.fromRGB(215, 210, 200), Enum.Material.Concrete)
		else
			P("Gate", Vector3.new(length, 4, 2), face + Vector3.new(0, base.Y + 12, 0), Color3.fromRGB(215, 210, 200), Enum.Material.Concrete)
		end
		P("GlassBand", Vector3.new(length, 12, 1.6), face + Vector3.new(0, base.Y + 20, 0), Color3.fromRGB(120, 160, 190), Enum.Material.Glass, { Transparency = 0.25, Reflectance = 0.2 })
		P("Canopy", Vector3.new(length, 1, 14), face * CFrame.new(0, base.Y + 26.5, -6), Color3.fromRGB(235, 235, 240), Enum.Material.Metal)
		if n % 4 == 0 then
			local flood = P("Floodlight", Vector3.new(4, 1.6, 0.6), face * CFrame.new(0, base.Y + 25, -12) * CFrame.Angles(math.rad(-35), 0, 0), Color3.fromRGB(255, 250, 230), Enum.Material.Neon)
			light(flood, Color3.fromRGB(255, 250, 230), 40, 1)
		end
	end

	-- Two giant steel arches spanning the stadium (the signature look)
	for _, z in { -18, 18 } do
		local points = {}
		for k = 0, 20 do
			local t = k / 20
			local x = -69 + t * 138
			local y = 82 * (1 - ((x / 69) ^ 2))
			table.insert(points, base + Vector3.new(x, y, z))
		end
		for k = 1, #points - 1 do
			beam("Arch", points[k], points[k + 1], 3, Color3.fromRGB(180, 185, 192), Enum.Material.DiamondPlate)
		end
	end

	-- Jumbotron hanging over midfield from the arches
	local screenY = base.Y + 50
	local jumbo = P("Jumbotron", Vector3.new(36, 13, 8), Vector3.new(base.X, screenY, base.Z), Color3.fromRGB(20, 20, 24), Enum.Material.Metal)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 14
		gui.LightInfluence = 0
		gui.Parent = jumbo
		local frame = Instance.new("Frame")
		frame.Size = UDim2.fromScale(1, 1)
		frame.BackgroundColor3 = Color3.fromRGB(5, 20, 50)
		frame.Parent = gui
		local label = Instance.new("TextLabel")
		label.Name = "Score"
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Text = "LONE STAR STADIUM\nHOME 21  -  14 AWAY"
		label.TextColor3 = Color3.fromRGB(255, 255, 255)
		label.Font = Enum.Font.GothamBlack
		label.TextScaled = true
		label.Parent = frame
	end
	for _, x in { -15, 15 } do
		for _, z in { -3, 3 } do
			beam("Cable", Vector3.new(base.X + x, screenY + 6.5, base.Z + z), Vector3.new(base.X + x * 1.4, base.Y + 77, base.Z + z * 6), 0.3, Color3.fromRGB(60, 60, 65), Enum.Material.Metal)
		end
	end
	local anchor = P("NameAnchor", Vector3.new(1, 1, 1), Vector3.new(base.X, base.Y + 95, base.Z), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, { Transparency = 1, CanCollide = false })
	floatingName(anchor, "LONE STAR STADIUM", Color3.fromRGB(150, 200, 255), 1200, 0)
	-- Entrance sign facing the city (west gate)
	local gateSign = P("GateSign", Vector3.new(1, 5, 26), Vector3.new(base.X - 69.5, base.Y + 16.5, base.Z), navy, Enum.Material.Metal)
	surfaceText(gateSign, Enum.NormalId.Left, "LONE STAR STADIUM", Color3.fromRGB(255, 255, 255))
end

----------------------------------------------------------------------
-- LONE STAR THRILLS (theme park)
----------------------------------------------------------------------
local function motorHinge(anchorPart, spinPart, axisUp, speed)
	-- Both attachments sit at the spinning part's center; the hinge turns around their X axis
	local a0 = Instance.new("Attachment")
	a0.CFrame = anchorPart.CFrame:ToObjectSpace(spinPart.CFrame)
	a0.Parent = anchorPart
	local a1 = Instance.new("Attachment")
	a1.Parent = spinPart
	local _ = axisUp
	local hinge = Instance.new("HingeConstraint")
	hinge.Attachment0 = a0
	hinge.Attachment1 = a1
	hinge.ActuatorType = Enum.ActuatorType.Motor
	hinge.AngularVelocity = speed
	hinge.MotorMaxTorque = 1e12
	hinge.MotorMaxAcceleration = 0.6
	hinge.Parent = spinPart
	return hinge
end

local function weldTo(root, part)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = part
	weld.Parent = part
	part.Anchored = false
	part.Massless = true
end

local rideSeats = {} -- [Seat] = event name

local function rideSeat(cframe, color, eventName, owner)
	local seatPart = Instance.new("Seat")
	seatPart.Name = "RideSeat"
	seatPart.Size = Vector3.new(2, 0.8, 2)
	seatPart.CFrame = cframe
	seatPart.Color = color
	seatPart.Material = Enum.Material.Leather
	seatPart.Parent = parent
	if owner then
		weldTo(owner, seatPart)
	else
		seatPart.Anchored = true
	end
	rideSeats[seatPart] = eventName
	return seatPart
end

local function seatPlayerOnRide(player, seats)
	local humanoid = humanoidOf(player)
	if not humanoid or humanoid.Health <= 0 or humanoid.SeatPart then
		return false
	end
	local best, bestY = nil, math.huge
	for _, s in seats do
		if s.Parent and not s.Occupant and s.Position.Y < bestY then
			best, bestY = s, s.Position.Y
		end
	end
	if not best then
		notify(player, "This ride is full right now. Try again in a moment!")
		return false
	end
	best:Sit(humanoid)
	return true
end

local function buildPark()
	local center = LandmarkService.Positions.Park
	local base = Vector3.new(center.X, TOP, center.Z)
	local colors = { Color3.fromRGB(240, 70, 90), Color3.fromRGB(255, 200, 40), Color3.fromRGB(60, 170, 230), Color3.fromRGB(130, 220, 90), Color3.fromRGB(180, 90, 220) }

	P("ParkGround", Vector3.new(124, 0.3, 124), base + Vector3.new(0, 0.15, 0), Color3.fromRGB(205, 190, 160), Enum.Material.Pavement)
	P("MainPath", Vector3.new(124, 0.32, 10), base + Vector3.new(0, 0.16, 0), Color3.fromRGB(190, 110, 90), Enum.Material.Brick)
	P("CrossPath", Vector3.new(10, 0.32, 124), base + Vector3.new(0, 0.16, 0), Color3.fromRGB(190, 110, 90), Enum.Material.Brick)

	-- Fence with an entrance gate on the city side (west)
	for _, side in { { Vector3.new(0, 0, -62), Vector3.new(1, 0, 0) }, { Vector3.new(0, 0, 62), Vector3.new(1, 0, 0) }, { Vector3.new(62, 0, 0), Vector3.new(0, 0, 1) } } do
		for k = -6, 5 do
			local spot = base + side[1] + side[2] * (k * 10 + 5)
			P("Fence", if side[2].X ~= 0 then Vector3.new(10, 4, 0.4) else Vector3.new(0.4, 4, 10), spot + Vector3.new(0, 2, 0), Color3.fromRGB(40, 40, 45), Enum.Material.Metal, { Transparency = 0.2 })
		end
	end
	for k = -6, 5 do
		if math.abs(k * 10 + 5) > 8 then
			P("Fence", Vector3.new(0.4, 4, 10), base + Vector3.new(-62, 2, k * 10 + 5), Color3.fromRGB(40, 40, 45), Enum.Material.Metal, { Transparency = 0.2 })
		end
	end
	for _, z in { -9, 9 } do
		P("GateTower", Vector3.new(6, 18, 6), base + Vector3.new(-62, 9, z), colors[1], Enum.Material.SmoothPlastic)
		P("GateTop", Vector3.new(7, 3, 7), base + Vector3.new(-62, 19.5, z), colors[2], Enum.Material.SmoothPlastic)
		P("Flag", Vector3.new(0.2, 2.5, 4), base + Vector3.new(-62, 23, z + 2), colors[3], Enum.Material.Fabric)
		P("FlagPole", Vector3.new(0.3, 6, 0.3), base + Vector3.new(-62, 23, z), Color3.fromRGB(220, 220, 220), Enum.Material.Metal)
	end
	local arch = P("GateArch", Vector3.new(3, 5, 24), base + Vector3.new(-62, 16, 0), Color3.fromRGB(30, 30, 40), Enum.Material.SmoothPlastic)
	surfaceText(arch, Enum.NormalId.Left, "LONE STAR THRILLS", Color3.fromRGB(255, 220, 60))
	surfaceText(arch, Enum.NormalId.Right, "LONE STAR THRILLS", Color3.fromRGB(255, 220, 60))
	local anchor = P("NameAnchor", Vector3.new(1, 1, 1), base + Vector3.new(0, 80, 0), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, { Transparency = 1, CanCollide = false })
	floatingName(anchor, "LONE STAR THRILLS", Color3.fromRGB(255, 220, 60), 1200, 0)

	-- TEXAS STAR Ferris wheel: spins on a motor; gondolas swing freely and stay upright
	local hubPosition = base + Vector3.new(10, 36, -32)
	local radius = 27
	for _, sz in { -1, 1 } do
		for _, sx in { -1, 1 } do
			beam("WheelLeg", base + Vector3.new(10 + sx * 5, 0, -32 + sz * 16), hubPosition + Vector3.new(sx * 3, 0, 0), 1.6, Color3.fromRGB(230, 230, 235), Enum.Material.Metal)
		end
	end
	local axle = P("Axle", Vector3.new(10, 1.6, 1.6), hubPosition, Color3.fromRGB(150, 150, 155), Enum.Material.Metal, { Shape = Enum.PartType.Cylinder })
	local hub = P("WheelHub", Vector3.new(4, 4, 4), hubPosition, Color3.fromRGB(240, 60, 80), Enum.Material.Metal, { Anchored = false, Shape = Enum.PartType.Ball, CanCollide = false })
	local rimPoints = {}
	for k = 0, 23 do
		local angle = k / 24 * math.pi * 2
		rimPoints[k] = hubPosition + Vector3.new(0, math.sin(angle) * radius, math.cos(angle) * radius)
	end
	for k = 0, 23 do
		local a, b = rimPoints[k], rimPoints[(k + 1) % 24]
		for _, x in { -1.6, 1.6 } do
			weldTo(hub, beam("Rim", a + Vector3.new(x, 0, 0), b + Vector3.new(x, 0, 0), 0.7, Color3.fromRGB(255, 50, 80), Enum.Material.Neon, { CanCollide = false }))
		end
		if k % 2 == 0 then
			weldTo(hub, beam("Spoke", hubPosition, a, 0.4, Color3.fromRGB(245, 245, 245), Enum.Material.Metal, { CanCollide = false }))
		end
	end
	local wheelSeats = {}
	for k = 0, 11 do
		local angle = k / 12 * math.pi * 2
		local pivot = hubPosition + Vector3.new(0, math.sin(angle) * radius, math.cos(angle) * radius)
		local cabin = P("Gondola", Vector3.new(4, 0.6, 4), pivot - Vector3.new(0, 4.5, 0), colors[k % #colors + 1], Enum.Material.SmoothPlastic, { Anchored = false, CanCollide = false })
		local roof = P("GondolaRoof", Vector3.new(4.4, 0.4, 4.4), pivot - Vector3.new(0, 0.6, 0), colors[k % #colors + 1], Enum.Material.SmoothPlastic, { CanCollide = false })
		weldTo(cabin, roof)
		for _, offset in { Vector3.new(1.9, 0, 1.9), Vector3.new(-1.9, 0, 1.9), Vector3.new(1.9, 0, -1.9), Vector3.new(-1.9, 0, -1.9) } do
			weldTo(cabin, P("GondolaPost", Vector3.new(0.2, 3.6, 0.2), pivot - Vector3.new(0, 2.6, 0) + offset, Color3.fromRGB(230, 230, 230), Enum.Material.Metal, { CanCollide = false }))
		end
		local s = rideSeat(CFrame.new(pivot - Vector3.new(0, 3.8, 0)) * CFrame.Angles(0, math.rad(-90), 0), Color3.fromRGB(40, 40, 45), "RideWheel", cabin)
		cabin.Massless = false
		table.insert(wheelSeats, s)
		-- Free-swinging hinge from the rim to the gondola roof
		local a0 = Instance.new("Attachment")
		a0.Position = hub.CFrame:PointToObjectSpace(pivot)
		a0.Parent = hub
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(0, 4.5, 0)
		a1.Parent = cabin
		local hinge = Instance.new("HingeConstraint")
		hinge.Attachment0 = a0
		hinge.Attachment1 = a1
		hinge.Parent = cabin
	end
	hub.CustomPhysicalProperties = PhysicalProperties.new(100, 0.3, 0.5)
	motorHinge(axle, hub, false, 0.12)
	-- Boarding platform under the wheel
	local platform = P("BoardingDeck", Vector3.new(8, 1, 10), base + Vector3.new(10, 0.5, -32), Color3.fromRGB(200, 60, 80), Enum.Material.WoodPlanks)
	local board = prompt(platform, "Ride the Texas Star", "Ferris Wheel", 0.3, 12)
	board.Triggered:Connect(function(player)
		seatPlayerOnRide(player, wheelSeats)
	end)
	local wheelSign = P("WheelSign", Vector3.new(0.6, 3, 14), base + Vector3.new(-1, 3, -45), Color3.fromRGB(30, 30, 40), Enum.Material.Metal)
	surfaceText(wheelSign, Enum.NormalId.Left, "TEXAS STAR", Color3.fromRGB(255, 80, 110))
	task.defer(function()
		hub:SetNetworkOwner(nil)
		for _, s in wheelSeats do
			local root = s.AssemblyRootPart
			if root and not root.Anchored then
				root:SetNetworkOwner(nil) -- the server runs the gondolas, so they move smoothly for everyone
			end
		end
	end)

	-- BIG D DROP tower: the car climbs slowly... then drops!
	local dropBase = base + Vector3.new(-30, 0, 36)
	P("DropTower", Vector3.new(6, 90, 6), dropBase + Vector3.new(0, 45, 0), Color3.fromRGB(35, 35, 45), Enum.Material.Metal)
	for _, offset in { Vector3.new(3.1, 0, 0), Vector3.new(-3.1, 0, 0), Vector3.new(0, 0, 3.1), Vector3.new(0, 0, -3.1) } do
		P("DropLights", Vector3.new(0.3, 86, 0.3), dropBase + offset + Vector3.new(0, 45, 0), Color3.fromRGB(80, 220, 255), Enum.Material.Neon, { CanCollide = false })
	end
	P("DropCap", Vector3.new(9, 4, 9), dropBase + Vector3.new(0, 92, 0), Color3.fromRGB(240, 70, 90), Enum.Material.SmoothPlastic)
	disc("DropFloor", 16, 0.6, dropBase + Vector3.new(0, 0.6, 0), Color3.fromRGB(60, 60, 70), Enum.Material.DiamondPlate)
	local carModel = Instance.new("Model")
	carModel.Name = "DropCar"
	local carRing = P("DropRing", Vector3.new(12, 1.4, 12), dropBase + Vector3.new(0, 3, 0), Color3.fromRGB(255, 200, 40), Enum.Material.Metal, { CanCollide = false })
	carRing.Parent = carModel
	carModel.PrimaryPart = carRing
	local dropSeats = {}
	for n = 0, 5 do
		local angle = n / 6 * math.pi * 2
		local spot = dropBase + Vector3.new(math.cos(angle) * 5, 4.2, math.sin(angle) * 5)
		local s = rideSeat(CFrame.lookAt(spot, spot + Vector3.new(math.cos(angle), 0, math.sin(angle))), colors[n % #colors + 1], "RideDrop", nil)
		s.Parent = carModel
		local restraint = P("Restraint", Vector3.new(1.8, 2.2, 0.3), CFrame.lookAt(spot + Vector3.new(math.cos(angle) * 0.9, 1.6, math.sin(angle) * 0.9), spot + Vector3.new(math.cos(angle) * 3, 1.6, math.sin(angle) * 3)), Color3.fromRGB(40, 40, 45), Enum.Material.Metal, { CanCollide = false })
		restraint.Parent = carModel
		table.insert(dropSeats, s)
	end
	carModel.Parent = parent
	local dropSign = P("DropSign", Vector3.new(14, 3, 0.6), dropBase + Vector3.new(0, 1.5, -9), Color3.fromRGB(30, 30, 40), Enum.Material.Metal)
	surfaceText(dropSign, Enum.NormalId.Front, "BIG D DROP", Color3.fromRGB(80, 220, 255))
	local dropBoard = prompt(dropSign, "Ride Big D Drop", "Drop Tower", 0.3, 12)
	local dropRunning = false
	dropBoard.Triggered:Connect(function(player)
		if dropRunning then
			notify(player, "The Big D Drop is mid-ride. Wait for it to come back down!")
			return
		end
		seatPlayerOnRide(player, dropSeats)
	end)
	local bottomCFrame = carModel:GetPivot()
	task.spawn(function()
		local height = Instance.new("NumberValue")
		height.Changed:Connect(function(value)
			carModel:PivotTo(bottomCFrame + Vector3.new(0, value, 0))
		end)
		while true do
			task.wait(1)
			local riders = {}
			for _, s in dropSeats do
				if s.Occupant then
					table.insert(riders, s.Occupant)
				end
			end
			if #riders > 0 then
				task.wait(4) -- a few seconds for friends to hop on
				dropRunning = true
				for _, s in dropSeats do
					local hum = s.Occupant
					local rider = hum and Players:GetPlayerFromCharacter(hum.Parent)
					if rider then
						notify(rider, "Hold on tight! The Big D Drop is climbing...")
					end
				end
				local up = TweenService:Create(height, TweenInfo.new(9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { Value = 80 })
				up:Play()
				up.Completed:Wait()
				task.wait(2.5)
				local down = TweenService:Create(height, TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Value = 0 })
				down:Play()
				down.Completed:Wait()
				local bounce = TweenService:Create(height, TweenInfo.new(0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.Out, 0, true), { Value = 4 })
				bounce:Play()
				bounce.Completed:Wait()
				height.Value = 0
				for _, s in dropSeats do
					local hum = s.Occupant
					local rider = hum and Players:GetPlayerFromCharacter(hum.Parent)
					if rider then
						GameEvents.Fire(rider, "RideDrop")
						notify(rider, "WHOA! You survived the Big D Drop!")
					end
				end
				dropRunning = false
				task.wait(3)
			end
		end
	end)

	-- Carousel with horses you can ride (spins on a motor)
	local carouselBase = base + Vector3.new(-30, 0, -30)
	disc("CarouselBase", 22, 1.2, carouselBase + Vector3.new(0, 1.2, 0), Color3.fromRGB(240, 230, 210), Enum.Material.Wood)
	local pole = column("CarouselPole", 2, 16, carouselBase + Vector3.new(0, 1.2, 0), Color3.fromRGB(255, 200, 40), Enum.Material.Metal)
	local spin = disc("CarouselDeck", 20, 0.6, carouselBase + Vector3.new(0, 1.9, 0), Color3.fromRGB(180, 40, 60), Enum.Material.WoodPlanks)
	spin.Anchored = false
	spin.CanCollide = false -- it turns around the pole, so it must not bump into it
	local roofParts = {}
	for k = 0, 3 do
		table.insert(roofParts, disc("CarouselRoof", 24 - k * 6, 1.4, carouselBase + Vector3.new(0, 16 + k * 1.4, 0), colors[k % #colors + 1], Enum.Material.Fabric))
	end
	local carouselSeats = {}
	for n = 0, 7 do
		local angle = n / 8 * math.pi * 2
		local spot = carouselBase + Vector3.new(math.cos(angle) * 7, 0, math.sin(angle) * 7)
		local tangent = Vector3.new(-math.sin(angle), 0, math.cos(angle))
		weldTo(spin, P("HorsePole", Vector3.new(0.3, 12, 0.3), spot + Vector3.new(0, 8, 0), Color3.fromRGB(255, 215, 80), Enum.Material.Metal, { CanCollide = false }))
		local body = P("Horse", Vector3.new(1.4, 1.8, 3.6), CFrame.lookAt(spot + Vector3.new(0, 4.4, 0), spot + Vector3.new(0, 4.4, 0) + tangent), colors[n % #colors + 1], Enum.Material.SmoothPlastic, { CanCollide = false })
		weldTo(spin, body)
		weldTo(spin, P("HorseHead", Vector3.new(1, 2, 1.4), body.CFrame * CFrame.new(0, 1.3, -1.9) * CFrame.Angles(math.rad(-25), 0, 0), Color3.fromRGB(245, 245, 245), Enum.Material.SmoothPlastic, { CanCollide = false }))
		local s = rideSeat(CFrame.lookAt(spot + Vector3.new(0, 5.6, 0), spot + Vector3.new(0, 5.6, 0) + tangent), Color3.fromRGB(150, 30, 40), "RideCarousel", spin)
		table.insert(carouselSeats, s)
	end
	spin.Massless = false
	spin.CustomPhysicalProperties = PhysicalProperties.new(50, 0.3, 0.5)
	motorHinge(pole, spin, false, 0.6) -- tipped-up cylinders: their X axis already points up
	local carouselBoard = prompt(pole, "Ride the Carousel", "Carousel", 0.3, 14)
	carouselBoard.Triggered:Connect(function(player)
		seatPlayerOnRide(player, carouselSeats)
	end)
	task.defer(function()
		spin:SetNetworkOwner(nil)
	end)
	local _ = roofParts

	-- Roller coaster "Lone Star Twister": track loops along the back of the park (scenery)
	local track = {}
	for k = 0, 47 do
		local t = k / 48 * math.pi * 2
		local x = 44 + math.cos(t) * 12
		local z = math.sin(t) * 52
		local y = 10 + 14 * math.max(0, math.sin(t * 2)) + 6 * math.sin(t * 3)
		table.insert(track, base + Vector3.new(x, y, z))
	end
	for k = 1, #track do
		local a, b = track[k], track[k % #track + 1]
		local dir = (b - a).Unit
		local side = dir:Cross(Vector3.new(0, 1, 0)).Unit
		for _, s in { -1, 1 } do
			beam("Rail", a + side * s * 1.2, b + side * s * 1.2, 0.4, Color3.fromRGB(240, 60, 70), Enum.Material.Metal)
		end
		P("Tie", Vector3.new(3, 0.3, 0.5), CFrame.lookAt(a, b), Color3.fromRGB(60, 60, 65), Enum.Material.Metal)
		if k % 3 == 0 then
			column("Support", 0.9, a.Y - base.Y, Vector3.new(a.X, base.Y, a.Z), Color3.fromRGB(240, 240, 240), Enum.Material.Metal)
		end
	end
	for c = 0, 3 do
		local a, b = track[c + 2], track[c + 3]
		local car = P("CoasterCar", Vector3.new(3.4, 1.8, 3.6), CFrame.lookAt(a + Vector3.new(0, 1.2, 0), b + Vector3.new(0, 1.2, 0)), colors[c % #colors + 1], Enum.Material.SmoothPlastic)
		car.Name = "CoasterCar"
	end
	local coasterSign = P("CoasterSign", Vector3.new(0.6, 3, 16), base + Vector3.new(30, 3, 30), Color3.fromRGB(30, 30, 40), Enum.Material.Metal)
	surfaceText(coasterSign, Enum.NormalId.Left, "LONE STAR TWISTER", Color3.fromRGB(255, 90, 90))

	-- BIG SLIM: a giant waving cowboy statue
	local slim = base + Vector3.new(-48, 0, 40)
	local denim, plaid, skin = Color3.fromRGB(50, 80, 140), Color3.fromRGB(190, 40, 40), Color3.fromRGB(230, 185, 140)
	for _, s in { -1, 1 } do
		P("Boot", Vector3.new(3.4, 4, 5.4), slim + Vector3.new(0, 2, s * 2.4 + 0.6), Color3.fromRGB(110, 70, 35), Enum.Material.Leather)
		P("Leg", Vector3.new(3, 12, 3.4), slim + Vector3.new(0, 10, s * 2.4), denim, Enum.Material.Fabric)
		P("Arm", Vector3.new(2.6, 2.6, 11), slim + Vector3.new(0, 25.5, s * 8.5), plaid, Enum.Material.Fabric)
	end
	P("Belt", Vector3.new(3.8, 1.4, 9), slim + Vector3.new(0, 16.6, 0), Color3.fromRGB(60, 40, 25), Enum.Material.Leather)
	P("Buckle", Vector3.new(0.4, 1.4, 1.8), slim + Vector3.new(-2, 16.6, 0), Color3.fromRGB(240, 200, 70), Enum.Material.Metal)
	P("Torso", Vector3.new(4, 10, 9), slim + Vector3.new(0, 22.3, 0), plaid, Enum.Material.Fabric)
	for k = -1, 1 do
		P("PlaidStripe", Vector3.new(4.1, 0.5, 9.1), slim + Vector3.new(0, 20 + k * 2.6, 0), Color3.fromRGB(245, 240, 220), Enum.Material.Fabric)
	end
	P("Bandana", Vector3.new(4.2, 1, 4), slim + Vector3.new(-0.2, 27.6, 0), Color3.fromRGB(240, 60, 60), Enum.Material.Fabric)
	P("Head", Vector3.new(4.4, 5, 4.4), slim + Vector3.new(0, 30.5, 0), skin, Enum.Material.SmoothPlastic)
	P("Eye", Vector3.new(0.3, 0.7, 0.6), slim + Vector3.new(-2.25, 31.3, -1), Color3.fromRGB(30, 30, 30))
	P("Eye", Vector3.new(0.3, 0.7, 0.6), slim + Vector3.new(-2.25, 31.3, 1), Color3.fromRGB(30, 30, 30))
	P("Smile", Vector3.new(0.3, 0.4, 2.2), slim + Vector3.new(-2.25, 29.5, 0), Color3.fromRGB(150, 50, 50))
	disc("HatBrim", 10, 0.6, slim + Vector3.new(0, 33.4, 0), Color3.fromRGB(240, 230, 200), Enum.Material.Fabric)
	P("HatCrown", Vector3.new(5, 3.4, 5), slim + Vector3.new(0, 35.4, 0), Color3.fromRGB(240, 230, 200), Enum.Material.Fabric)
	P("HatBand", Vector3.new(5.1, 0.6, 5.1), slim + Vector3.new(0, 34.2, 0), Color3.fromRGB(60, 40, 25), Enum.Material.Leather)
	P("WaveArm", Vector3.new(2.6, 9, 2.6), slim + Vector3.new(0, 31, -12.6), plaid, Enum.Material.Fabric)
	P("Hand", Vector3.new(2.4, 2.4, 2.4), slim + Vector3.new(0, 36.5, -12.6), skin, Enum.Material.SmoothPlastic)
	local plaque = P("SlimPlaque", Vector3.new(0.6, 2.4, 9), slim + Vector3.new(-4, 1.2, 0), Color3.fromRGB(60, 45, 30), Enum.Material.Wood)
	surfaceText(plaque, Enum.NormalId.Left, "BIG SLIM - Howdy, folks!", Color3.fromRGB(255, 220, 120))

	-- Food stands, benches, lamps and balloons
	local stands = { "Corn Dog Corral", "Funnel Cake Co.", "Fried Everything", "Lemonade Ranch" }
	for n, name in stands do
		local spot = base + Vector3.new(-14 + (n - 1) * 10, 0, 50)
		P("Stand", Vector3.new(8, 6, 6), spot + Vector3.new(0, 3, 0), colors[n], Enum.Material.WoodPlanks)
		P("StandAwning", Vector3.new(9, 0.4, 3), spot + Vector3.new(0, 6.4, -3.5), Color3.fromRGB(245, 245, 245), Enum.Material.Fabric)
		local sign = P("StandSign", Vector3.new(8, 1.6, 0.3), spot + Vector3.new(0, 7.6, -3), Color3.fromRGB(30, 30, 35))
		surfaceText(sign, Enum.NormalId.Front, name, Color3.fromRGB(255, 220, 90))
	end
	for _, spot in { Vector3.new(-50, 0, -14), Vector3.new(-50, 0, 14), Vector3.new(-10, 0, -14), Vector3.new(-10, 0, 14), Vector3.new(15, 0, 14) } do
		column("LampPost", 0.5, 9, base + spot, Color3.fromRGB(40, 40, 45), Enum.Material.Metal)
		local bulb = P("LampGlobe", Vector3.new(1.4, 1.4, 1.4), base + spot + Vector3.new(0, 9.4, 0), Color3.fromRGB(255, 230, 180), Enum.Material.Neon, { Shape = Enum.PartType.Ball })
		light(bulb, Color3.fromRGB(255, 220, 170), 18, 1)
	end
	for n = 0, 5 do
		local spot = base + Vector3.new(-55 + n * 2, 0, -8)
		beam("BalloonString", spot + Vector3.new(0, 3, 0), spot + Vector3.new(0, 8, 0), 0.05, Color3.fromRGB(240, 240, 240), Enum.Material.SmoothPlastic, { CanCollide = false })
		P("Balloon", Vector3.new(1.6, 2, 1.6), spot + Vector3.new(0, 9, 0), colors[n % #colors + 1], Enum.Material.SmoothPlastic, { Shape = Enum.PartType.Ball, CanCollide = false })
	end
end

----------------------------------------------------------------------
-- Stadium field visits and ride events
----------------------------------------------------------------------
local lastFieldVisit = {}

function LandmarkService:Init() end

function LandmarkService:Start()
	local folder = Instance.new("Folder")
	folder.Name = "Landmarks"
	folder.Parent = workspace
	local function section(name, builder)
		parent = Instance.new("Model")
		parent.Name = name
		parent.Parent = folder
		local ok, err = pcall(builder)
		if not ok then
			warn("[LandmarkService] " .. name .. " failed: " .. tostring(err))
		end
	end
	section("ReunionTower", buildReunionTower)
	section("BankTower", buildBankTower)
	section("SkyTower", buildSkyTower)
	section("Stadium", buildStadium)
	section("ThemePark", buildPark)

	-- Riding the Ferris wheel or carousel counts the moment you sit down
	for seatPart, eventName in rideSeats do
		if eventName ~= "RideDrop" then
			seatPart:GetPropertyChangedSignal("Occupant"):Connect(function()
				local humanoid = seatPart.Occupant
				local rider = humanoid and Players:GetPlayerFromCharacter(humanoid.Parent)
				if rider then
					GameEvents.Fire(rider, eventName)
					notify(rider, if eventName == "RideWheel" then "All aboard the Texas Star! Enjoy the view." else "Yee-haw! Round and round you go.")
				end
			end)
		end
	end

	-- Stepping onto the stadium field
	task.spawn(function()
		while true do
			task.wait(1)
			if stadiumField then
				for _, player in Players:GetPlayers() do
					local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
					if root then
						local offset = root.Position - stadiumField.Center
						if math.abs(offset.X) < stadiumField.HalfX and math.abs(offset.Z) < stadiumField.HalfZ and offset.Y < 8 then
							if not lastFieldVisit[player] or os.clock() - lastFieldVisit[player] > 60 then
								lastFieldVisit[player] = os.clock()
								GameEvents.Fire(player, "StadiumField")
								notify(player, "You're on the field at Lone Star Stadium! The crowd goes wild!")
							end
						end
					end
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastFieldVisit[player] = nil
	end)

	local count = 0
	for _ in folder:GetDescendants() do
		count += 1
	end
	print(string.format("[LandmarkService] Ready: Reunion Tower, Big D Bank Tower, Lone Star Stadium, Lone Star Thrills (%d objects)", count))
	local _ = RunService
end

return LandmarkService
