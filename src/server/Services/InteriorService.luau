-- InteriorService
-- Location: ServerScriptService > Services > InteriorService (ModuleScript)
-- Enterable buildings. Each kind of interior (corner mart, diner, bank, gun store, lounge)
-- is built ONCE, furnished, far outside the city. Every matching shop door in the city gets
-- an "Enter" prompt that teleports you inside; the exit door puts you back on the sidewalk
-- in front of the door you came in. Food is bought here (server-checked), clerks greet you,
-- and mart/diner registers can be robbed.
--
-- Rules: you can't walk in while you have a wanted level (lose the cops first), the cops
-- can't follow you inside, and your wanted level doesn't fade while you hide indoors.
-- Player attributes set here (server-only, the client can't fake them):
--   Indoors (bool), Interior (type name), WellFedUntil (os.time), RushUntil (os.time)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Format = require(Shared:WaitForChild("Format"))
local InteriorData = require(Shared:WaitForChild("InteriorData"))
local HomeData = require(Shared:WaitForChild("HomeData"))
local FurnitureModels = require(Shared:WaitForChild("FurnitureModels"))
local BusinessModels = require(Shared:WaitForChild("BusinessModels"))
local CarModels = require(Shared:WaitForChild("CarModels"))
local WeaponData = require(Shared:WaitForChild("WeaponData"))
local WeaponModels = require(Shared:WaitForChild("WeaponModels"))
local RemoteService = require(script.Parent:WaitForChild("RemoteService"))
local GameEvents = require(script.Parent:WaitForChild("GameEvents"))
local EconomyService = require(script.Parent:WaitForChild("EconomyService"))
local WantedService = require(script.Parent:WaitForChild("WantedService"))
local WeatherService = require(script.Parent:WaitForChild("WeatherService"))
local CombatUtil = require(script.Parent:WaitForChild("CombatUtil"))

local InteriorService = {}

local ROOM = { W = 64, D = 52, H = 16 }
local RESTAURANTS = { Diner = true, Taqueria = true, BBQ = true, Pizzeria = true, BurgerJoint = true, Wok = true, Cafe = true }
local DEFAULT_ROOM = table.freeze({ W = 64, D = 52, H = 16 })
local WALK_SPEED = 16

local rooms = {} -- [typeName] = { Origin, Spawn (CFrame), Folder }
local returnSpots = {} -- [player] = CFrame outside the door they used
local lastBuy = {} -- [player] = os.clock()
local folder

local function notify(player, message)
	RemoteService:FireClient(player, "Notify", message)
end

local function rootOf(player)
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart")
end

local function humanoidOf(player)
	local character = player.Character
	return character and character:FindFirstChildOfClass("Humanoid")
end

----------------------------------------------------------------------
-- Building helpers (all positions are relative to the room's floor center)
----------------------------------------------------------------------
local origin = Vector3.zero
local parent

local function P(name, size, where, color, material, props)
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = CFrame.new(origin) * (if typeof(where) == "Vector3" then CFrame.new(where) else where)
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

local function ball(name, diameter, where, color, material)
	return P(name, Vector3.new(diameter, diameter, diameter), where, color, material, { Shape = Enum.PartType.Ball })
end

local function cyl(name, diameter, height, where, color, material) -- standing cylinder
	return P(name, Vector3.new(height, diameter, diameter), CFrame.new(where) * CFrame.Angles(0, 0, math.rad(90)), color, material, { Shape = Enum.PartType.Cylinder })
end

local function seat(where, color, facing)
	local s = Instance.new("Seat")
	s.Name = "Seat"
	s.Anchored = true
	s.Size = Vector3.new(2.6, 1, 2.6)
	s.CFrame = CFrame.new(origin) * CFrame.new(where) * CFrame.Angles(0, facing or 0, 0)
	s.Color = color
	s.Material = Enum.Material.Leather
	s.TopSurface = Enum.SurfaceType.Smooth
	s.Parent = parent
	return s
end

local function textSign(part, face, text, color, font)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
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

local function ceilingLight(where, color)
	local panel = P("LightPanel", Vector3.new(6, 0.3, 3), where, Color3.fromRGB(255, 250, 240), Enum.Material.Neon)
	local light = Instance.new("SurfaceLight")
	light.Face = Enum.NormalId.Bottom
	light.Range = 22
	light.Brightness = 1.3
	light.Angle = 120
	light.Color = color or Color3.fromRGB(255, 245, 225)
	light.Parent = panel
	return panel
end

local function pointLight(where, color, range, brightness)
	local bulb = ball("Bulb", 0.8, where, color, Enum.Material.Neon)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = range or 16
	light.Brightness = brightness or 1.2
	light.Parent = bulb
	return bulb
end

-- Floor, four walls (doorway in the front wall), ceiling, baseboards, exit door
local function shell(floorColor, floorMaterial, wallColor, wallMaterial, height)
	local W, D, H = ROOM.W, ROOM.D, height or ROOM.H
	P("Floor", Vector3.new(W, 1, D), Vector3.new(0, -0.5, 0), floorColor, floorMaterial)
	P("Ceiling", Vector3.new(W, 1, D), Vector3.new(0, H + 0.5, 0), Color3.fromRGB(235, 232, 225), Enum.Material.Plaster)
	P("WallBack", Vector3.new(W, H, 1), Vector3.new(0, H / 2, D / 2 + 0.5), wallColor, wallMaterial)
	P("WallLeft", Vector3.new(1, H, D), Vector3.new(-W / 2 - 0.5, H / 2, 0), wallColor, wallMaterial)
	P("WallRight", Vector3.new(1, H, D), Vector3.new(W / 2 + 0.5, H / 2, 0), wallColor, wallMaterial)
	P("WallFrontL", Vector3.new(W / 2 - 3, H, 1), Vector3.new(-(W / 4 + 1.5), H / 2, -D / 2 - 0.5), wallColor, wallMaterial)
	P("WallFrontR", Vector3.new(W / 2 - 3, H, 1), Vector3.new(W / 4 + 1.5, H / 2, -D / 2 - 0.5), wallColor, wallMaterial)
	P("WallFrontTop", Vector3.new(6, H - 8, 1), Vector3.new(0, 8 + (H - 8) / 2, -D / 2 - 0.5), wallColor, wallMaterial)
	local trim = wallColor:Lerp(Color3.new(0, 0, 0), 0.45)
	P("Baseboard", Vector3.new(W, 0.6, 0.3), Vector3.new(0, 0.3, D / 2 - 0.15), trim, Enum.Material.Wood)
	P("Baseboard", Vector3.new(0.3, 0.6, D), Vector3.new(-W / 2 + 0.15, 0.3, 0), trim, Enum.Material.Wood)
	P("Baseboard", Vector3.new(0.3, 0.6, D), Vector3.new(W / 2 - 0.15, 0.3, 0), trim, Enum.Material.Wood)

	-- Exit: a glass door with a frame, a doormat and a glowing EXIT sign
	local door = P("ExitDoor", Vector3.new(6, 8, 0.4), Vector3.new(0, 4, -D / 2 - 0.3), Color3.fromRGB(160, 200, 220), Enum.Material.Glass, { Transparency = 0.35 })
	P("DoorFrame", Vector3.new(6.6, 0.4, 0.6), Vector3.new(0, 8.2, -D / 2 - 0.3), Color3.fromRGB(40, 40, 45), Enum.Material.Metal)
	P("DoorBar", Vector3.new(4, 0.25, 0.3), Vector3.new(0, 4, -D / 2), Color3.fromRGB(190, 190, 195), Enum.Material.Metal)
	P("Doormat", Vector3.new(6, 0.1, 3.5), Vector3.new(0, 0.05, -D / 2 + 2), Color3.fromRGB(70, 45, 35), Enum.Material.Fabric)
	local exitSign = P("ExitSign", Vector3.new(2.4, 0.8, 0.2), Vector3.new(0, 9.2, -D / 2 + 0.1), Color3.fromRGB(30, 30, 30))
	textSign(exitSign, Enum.NormalId.Back, "EXIT", Color3.fromRGB(255, 60, 60))
	return door
end

local function clerk(name, look, where, facing)
	local model, humanoid, root = CombatUtil.MakeFighter(name, look, 100)
	if not model then
		return nil
	end
	root.Anchored = true
	humanoid.WalkSpeed = 0
	-- facing 0 = looking toward the entrance (-Z), where customers come from
	model:PivotTo(CFrame.new(origin) * CFrame.new(where + Vector3.new(0, 3, 0)) * CFrame.Angles(0, facing or 0, 0))
	model.Parent = parent
	return model
end

local function shelfUnit(x, z, along, colors, rng)
	-- A two-sided shelf with products: 'along' = length (runs along Z)
	P("ShelfBase", Vector3.new(3, 0.6, along), Vector3.new(x, 0.3, z), Color3.fromRGB(200, 200, 205), Enum.Material.Metal)
	P("ShelfBack", Vector3.new(0.3, 6, along), Vector3.new(x, 3.3, z), Color3.fromRGB(215, 215, 220), Enum.Material.Metal)
	for level = 0, 2 do
		local y = 1.2 + level * 1.8
		P("Shelf", Vector3.new(3, 0.15, along), Vector3.new(x, y, z), Color3.fromRGB(225, 225, 228), Enum.Material.Metal)
		for side = -1, 1, 2 do
			local count = math.floor(along / 1.4)
			for i = 0, count - 1 do
				if rng:NextNumber() < 0.85 then
					local h = rng:NextNumber(0.7, 1.4)
					local color = colors[rng:NextInteger(1, #colors)]
					P("Product", Vector3.new(1, h, 1.1), Vector3.new(x + side * 0.9, y + 0.08 + h / 2, z - along / 2 + 0.7 + i * 1.4), color, Enum.Material.SmoothPlastic)
				end
			end
		end
	end
end

-- An item for sale: a little stand with a floating price tag and a Buy prompt
local itemStands = {} -- [prompt] = { Type, Item }
local function itemStand(typeName, item, where, color)
	local stand = P("ItemStand", Vector3.new(1.6, 1.2, 1.6), where, color or Color3.fromRGB(255, 255, 255), Enum.Material.SmoothPlastic)
	local tag = Instance.new("BillboardGui")
	tag.Size = UDim2.fromOffset(140, 44)
	tag.StudsOffset = Vector3.new(0, 1.8, 0)
	tag.MaxDistance = 28
	tag.Parent = stand
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Color3.fromRGB(25, 25, 30)
	label.BackgroundTransparency = 0.2
	label.TextColor3 = Color3.fromRGB(255, 255, 255)
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.Text = item.Name .. "\n" .. Format.Money(item.Price)
	label.Parent = tag
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = label

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Buy " .. item.Name
	prompt.ObjectText = Format.Money(item.Price)
	prompt.HoldDuration = 0.25
	prompt.MaxActivationDistance = 7
	prompt.RequiresLineOfSight = false
	prompt.Parent = stand
	itemStands[prompt] = { Type = typeName, Item = item }
	return stand
end

local function register(where, typeName)
	local body = P("Register", Vector3.new(1.8, 0.9, 1.4), where, Color3.fromRGB(40, 40, 45), Enum.Material.Metal)
	local screen = P("RegisterScreen", Vector3.new(1.2, 0.8, 0.1), where + Vector3.new(0, 0.9, 0.3), Color3.fromRGB(60, 220, 120), Enum.Material.Neon)
	screen.Name = "RegisterScreen"
	if InteriorData.Types[typeName].Robbable then
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Rob Register"
		prompt.ObjectText = "Cash Register"
		prompt.KeyboardKeyCode = Enum.KeyCode.F
		prompt.HoldDuration = 4
		prompt.MaxActivationDistance = 8
		prompt.RequiresLineOfSight = false
		prompt.Parent = body
		WantedService:AttachRobbery(prompt, body)
	end
	return body
end

----------------------------------------------------------------------
-- The five interiors
----------------------------------------------------------------------
local BUILD = {}

BUILD.Mart = function(rng)
	local D = ROOM.D
	shell(Color3.fromRGB(232, 232, 226), Enum.Material.CeramicTiles, Color3.fromRGB(240, 236, 220), Enum.Material.Plaster)
	for x = -20, 20, 20 do
		for z = -12, 12, 12 do
			ceilingLight(Vector3.new(x, ROOM.H - 0.2, z))
		end
	end
	-- Store title over the back wall (the client renames it to the store you walked into)
	local sign = P("StoreTitle", Vector3.new(26, 3, 0.4), Vector3.new(0, 12.5, D / 2 - 0.2), Color3.fromRGB(180, 30, 40))
	textSign(sign, Enum.NormalId.Front, "LONE STAR MART", Color3.fromRGB(255, 255, 255))
	-- Aisles
	local colors = {
		Color3.fromRGB(220, 60, 50), Color3.fromRGB(240, 200, 60), Color3.fromRGB(60, 140, 220), Color3.fromRGB(80, 180, 90),
		Color3.fromRGB(240, 130, 40), Color3.fromRGB(150, 80, 190), Color3.fromRGB(245, 245, 240), Color3.fromRGB(110, 70, 40),
	}
	for _, x in { -18, -8, 2 } do
		shelfUnit(x, 4, 22, colors, rng)
		local aisleSign = P("AisleSign", Vector3.new(0.2, 1.2, 3), Vector3.new(x, 9, 4), Color3.fromRGB(30, 90, 170))
		textSign(aisleSign, Enum.NormalId.Left, ({ [-18] = "SNACKS", [-8] = "GROCERY", [2] = "HOME" })[x], Color3.new(1, 1, 1))
	end
	-- Drink fridges along the right wall, glowing, with bottles inside
	for i = 0, 4 do
		local z = -12 + i * 6.2
		P("Fridge", Vector3.new(3, 8, 6), Vector3.new(ROOM.W / 2 - 1.5, 4, z), Color3.fromRGB(190, 195, 200), Enum.Material.Metal)
		local inside = P("FridgeLight", Vector3.new(0.2, 7, 5.4), Vector3.new(ROOM.W / 2 - 2.9, 4, z), Color3.fromRGB(210, 235, 255), Enum.Material.Neon, { Transparency = 0.2 })
		inside.Name = "FridgeLight"
		P("FridgeGlass", Vector3.new(0.15, 7.2, 5.6), Vector3.new(ROOM.W / 2 - 3.1, 4, z), Color3.fromRGB(200, 230, 255), Enum.Material.Glass, { Transparency = 0.6 })
		for row = 0, 3 do
			for b = 0, 3 do
				local color = colors[rng:NextInteger(1, #colors)]
				cyl("Bottle", 0.55, 1.2, Vector3.new(ROOM.W / 2 - 3.6, 1.4 + row * 1.7, z - 2 + b * 1.3), color, Enum.Material.Glass)
			end
		end
	end
	-- Checkout counter by the door, with register, candy rack and a lottery-style poster
	P("Counter", Vector3.new(12, 3.6, 3.5), Vector3.new(-16, 1.8, -D / 2 + 9), Color3.fromRGB(150, 40, 45), Enum.Material.Wood)
	P("CounterTop", Vector3.new(12.4, 0.3, 3.9), Vector3.new(-16, 3.75, -D / 2 + 9), Color3.fromRGB(60, 60, 64), Enum.Material.Granite)
	register(Vector3.new(-19, 4.35, -D / 2 + 9), "Mart")
	P("CandyRack", Vector3.new(3, 2.5, 1.2), Vector3.new(-12, 5.2, -D / 2 + 8), Color3.fromRGB(240, 240, 240), Enum.Material.Metal)
	for i = 0, 5 do
		P("Candy", Vector3.new(0.4, 0.5, 0.3), Vector3.new(-13.2 + i * 0.5, 5.4, -D / 2 + 7.3), colors[i + 1], Enum.Material.SmoothPlastic)
	end
	P("CigShelf", Vector3.new(12, 6, 1), Vector3.new(-16, 7, -D / 2 + 12.5), Color3.fromRGB(70, 50, 40), Enum.Material.Wood)
	clerk("Hank the Clerk", { Skin = Color3.fromRGB(224, 172, 105), Shirt = Color3.fromRGB(180, 30, 40), Pants = Color3.fromRGB(40, 45, 60), Outfit = { Hat = "Cap", HatColor = Color3.fromRGB(180, 30, 40), Glasses = true } }, Vector3.new(-16, 0, -D / 2 + 11.5), 0)
	-- What's for sale (stands in front of the counter)
	local items = InteriorData.Types.Mart.Items
	for i, item in items do
		itemStand("Mart", item, Vector3.new(-22 + i * 3.2, 0.6, -D / 2 + 5.5), colors[i])
	end
	-- Freezer chest, mop bucket, security camera, entry mat stripe
	P("Freezer", Vector3.new(8, 3, 4), Vector3.new(16, 1.5, -D / 2 + 10), Color3.fromRGB(235, 240, 245), Enum.Material.Metal)
	P("FreezerGlass", Vector3.new(7.6, 0.2, 3.6), Vector3.new(16, 3.05, -D / 2 + 10), Color3.fromRGB(180, 220, 255), Enum.Material.Glass, { Transparency = 0.4 })
	cyl("MopBucket", 1.6, 1.4, Vector3.new(26, 0.7, D / 2 - 3), Color3.fromRGB(240, 200, 40), Enum.Material.SmoothPlastic)
	P("SecurityCam", Vector3.new(0.8, 0.6, 1.4), Vector3.new(-28, ROOM.H - 1.5, -D / 2 + 2), Color3.fromRGB(230, 230, 230), Enum.Material.Metal)
	pointLight(Vector3.new(-28, ROOM.H - 1.9, -D / 2 + 1.3), Color3.fromRGB(255, 40, 40), 2, 1)
end

BUILD.Diner = function(rng)
	local D = ROOM.D
	shell(Color3.fromRGB(150, 100, 60), Enum.Material.WoodPlanks, Color3.fromRGB(165, 70, 55), Enum.Material.Brick)
	for x = -21, 21, 14 do
		for z = -10, 14, 12 do
			local cord = P("PendantCord", Vector3.new(0.1, 3, 0.1), Vector3.new(x, ROOM.H - 1.5, z), Color3.fromRGB(20, 20, 20))
			cord.Name = "PendantCord"
			P("PendantShade", Vector3.new(1.6, 0.8, 1.6), Vector3.new(x, ROOM.H - 3.2, z), Color3.fromRGB(30, 80, 60), Enum.Material.Metal)
			pointLight(Vector3.new(x, ROOM.H - 3.8, z), Color3.fromRGB(255, 205, 140), 20, 1.3)
		end
	end
	local sign = P("StoreTitle", Vector3.new(24, 3, 0.4), Vector3.new(-6, 12.5, D / 2 - 0.2), Color3.fromRGB(25, 25, 30))
	textSign(sign, Enum.NormalId.Front, "BIG D BBQ", Color3.fromRGB(255, 190, 70))
	-- Neon OPEN sign and a Texas star
	local open = P("OpenSign", Vector3.new(4, 1.4, 0.2), Vector3.new(14, 9, -D / 2 + 0.2), Color3.fromRGB(30, 30, 30))
	textSign(open, Enum.NormalId.Back, "OPEN", Color3.fromRGB(255, 60, 120))
	local star = P("TexasStar", Vector3.new(5, 5, 0.3), CFrame.new(20, 10, D / 2 - 0.2) * CFrame.Angles(0, 0, math.rad(45)), Color3.fromRGB(240, 240, 240), Enum.Material.Metal)
	star.Name = "TexasStar"
	-- Booths along the left wall: red leather seats you can actually sit in, tables with condiments
	for i = 0, 3 do
		local z = -12 + i * 9
		P("BoothTable", Vector3.new(4, 0.4, 3.4), Vector3.new(-26, 3, z), Color3.fromRGB(230, 225, 210), Enum.Material.Marble)
		P("TableLeg", Vector3.new(0.5, 3, 0.5), Vector3.new(-26, 1.5, z), Color3.fromRGB(60, 60, 65), Enum.Material.Metal)
		for side = -1, 1, 2 do
			seat(Vector3.new(-26, 1.6, z + side * 3), Color3.fromRGB(170, 30, 35), if side < 0 then math.pi else 0)
			P("BoothBack", Vector3.new(4, 3.6, 0.8), Vector3.new(-26, 2.5, z + side * 4.2), Color3.fromRGB(150, 25, 30), Enum.Material.Leather)
		end
		cyl("Ketchup", 0.4, 0.9, Vector3.new(-25, 3.65, z), Color3.fromRGB(200, 30, 30))
		cyl("Mustard", 0.4, 0.9, Vector3.new(-25.6, 3.65, z), Color3.fromRGB(240, 200, 30))
		P("Napkins", Vector3.new(0.6, 0.6, 0.4), Vector3.new(-27, 3.5, z), Color3.fromRGB(200, 200, 205), Enum.Material.Metal)
	end
	-- Round tables in the middle with chairs
	for _, spot in { Vector3.new(-8, 0, -6), Vector3.new(6, 0, -6), Vector3.new(-8, 0, 8), Vector3.new(6, 0, 8) } do
		cyl("Table", 4, 0.3, spot + Vector3.new(0, 3, 0), Color3.fromRGB(110, 70, 40), Enum.Material.Wood)
		cyl("TablePost", 0.5, 3, spot + Vector3.new(0, 1.5, 0), Color3.fromRGB(50, 50, 55), Enum.Material.Metal)
		for a = 0, 3 do
			local angle = a * math.pi / 2
			seat(spot + Vector3.new(math.cos(angle) * 3, 1.5, math.sin(angle) * 3), Color3.fromRGB(110, 70, 40), math.pi / 2 - angle)
		end
		cyl("Plate", 1.2, 0.1, spot + Vector3.new(0.6, 3.2, 0.4), Color3.fromRGB(250, 250, 250))
	end
	-- Counter with stools, the kitchen pass-through and the menu board
	P("DinerCounter", Vector3.new(20, 3.6, 3), Vector3.new(16, 1.8, 10), Color3.fromRGB(70, 110, 120), Enum.Material.Metal)
	P("DinerCounterTop", Vector3.new(20.4, 0.3, 3.4), Vector3.new(16, 3.75, 10), Color3.fromRGB(235, 235, 230), Enum.Material.Marble)
	for i = 0, 4 do
		cyl("StoolPost", 0.4, 2, Vector3.new(8 + i * 4, 1, 7), Color3.fromRGB(180, 180, 185), Enum.Material.Metal)
		seat(Vector3.new(8 + i * 4, 2.3, 7), Color3.fromRGB(170, 30, 35), math.pi)
	end
	P("KitchenWall", Vector3.new(24, ROOM.H, 1), Vector3.new(16, ROOM.H / 2, 17), Color3.fromRGB(200, 200, 195), Enum.Material.CeramicTiles)
	P("PassWindow", Vector3.new(10, 3, 1.2), Vector3.new(16, 6, 17), Color3.fromRGB(20, 20, 20), Enum.Material.SmoothPlastic, { Transparency = 0.8 })
	pointLight(Vector3.new(16, 8, 20), Color3.fromRGB(255, 160, 80), 14, 1.5)
	P("Grill", Vector3.new(8, 3, 3), Vector3.new(16, 1.5, 22), Color3.fromRGB(40, 40, 42), Enum.Material.Metal)
	local menu = P("MenuBoard", Vector3.new(12, 5, 0.3), Vector3.new(16, 11.5, 16.4), Color3.fromRGB(25, 25, 25), Enum.Material.Slate)
	local lines = {}
	for _, item in InteriorData.Types.Diner.Items do
		table.insert(lines, item.Name .. "  " .. Format.Money(item.Price))
	end
	textSign(menu, Enum.NormalId.Front, "~ MENU ~\n" .. table.concat(lines, "\n"), Color3.fromRGB(255, 240, 200), Enum.Font.Arcade)
	register(Vector3.new(25, 4.35, 10), "Diner")
	clerk("Dolores", { Skin = Color3.fromRGB(198, 134, 66), Shirt = Color3.fromRGB(255, 180, 200), Pants = Color3.fromRGB(240, 240, 240), Outfit = { Hair = Color3.fromRGB(60, 30, 20) } }, Vector3.new(20, 0, 13), 0)
	clerk("Cook Ray", { Skin = Color3.fromRGB(141, 85, 36), Shirt = Color3.fromRGB(245, 245, 245), Pants = Color3.fromRGB(50, 50, 55), Outfit = { Hat = "Beanie", HatColor = Color3.fromRGB(245, 245, 245) } }, Vector3.new(12, 0, 20), 0)
	for i, item in InteriorData.Types.Diner.Items do
		itemStand("Diner", item, Vector3.new(6 + i * 4, 0.6, 3.5), Color3.fromRGB(255, 220, 160))
	end
	-- Jukebox in the corner
	P("Jukebox", Vector3.new(3, 5, 2), Vector3.new(26, 2.5, -D / 2 + 3), Color3.fromRGB(150, 60, 40), Enum.Material.Wood)
	local glow = P("JukeboxGlow", Vector3.new(2.4, 2, 0.2), Vector3.new(26, 3.5, -D / 2 + 1.95), Color3.fromRGB(255, 120, 200), Enum.Material.Neon)
	glow.Name = "JukeboxGlow"
end

BUILD.Bank = function()
	local D, H = ROOM.D, 24
	shell(Color3.fromRGB(235, 230, 220), Enum.Material.Marble, Color3.fromRGB(225, 215, 195), Enum.Material.Limestone, H)
	for x = -20, 20, 20 do
		for z = -10, 14, 12 do
			ceilingLight(Vector3.new(x, H - 0.2, z), Color3.fromRGB(255, 240, 210))
		end
	end
	-- Gold title
	local sign = P("StoreTitle", Vector3.new(26, 3.5, 0.4), Vector3.new(0, 19, D / 2 - 0.2), Color3.fromRGB(30, 50, 80))
	textSign(sign, Enum.NormalId.Front, "BIG D BANK", Color3.fromRGB(240, 200, 90), Enum.Font.Garamond)
	-- Columns
	for _, x in { -22, -8, 8, 22 } do
		cyl("Column", 2.6, H, Vector3.new(x, H / 2, -8), Color3.fromRGB(240, 236, 228), Enum.Material.Marble)
		P("ColumnBase", Vector3.new(3.4, 1, 3.4), Vector3.new(x, 0.5, -8), Color3.fromRGB(200, 195, 185), Enum.Material.Marble)
		P("ColumnTop", Vector3.new(3.4, 1, 3.4), Vector3.new(x, H - 0.5, -8), Color3.fromRGB(200, 195, 185), Enum.Material.Marble)
	end
	-- Long rug to the tellers
	P("Rug", Vector3.new(8, 0.1, 30), Vector3.new(0, 0.05, -6), Color3.fromRGB(130, 25, 35), Enum.Material.Carpet)
	-- Teller line: counter, glass partitions, windows with tellers
	P("TellerCounter", Vector3.new(44, 4, 3), Vector3.new(0, 2, 10), Color3.fromRGB(90, 55, 35), Enum.Material.Wood)
	P("TellerTop", Vector3.new(44.4, 0.3, 3.4), Vector3.new(0, 4.15, 10), Color3.fromRGB(40, 40, 44), Enum.Material.Granite)
	P("TellerGlass", Vector3.new(44, 5, 0.3), Vector3.new(0, 6.8, 10.8), Color3.fromRGB(200, 225, 240), Enum.Material.Glass, { Transparency = 0.6 })
	for i = -1, 1 do
		local x = i * 13
		P("Divider", Vector3.new(0.3, 5, 3), Vector3.new(x + 6.5, 6.8, 10), Color3.fromRGB(90, 55, 35), Enum.Material.Wood)
		local window = P("TellerWindow", Vector3.new(4, 1.2, 0.3), Vector3.new(x, 10, 10.8), Color3.fromRGB(30, 50, 80))
		textSign(window, Enum.NormalId.Front, "TELLER " .. (i + 2), Color3.fromRGB(240, 200, 90))
		local spot = P("TellerSpot", Vector3.new(3, 0.2, 2), Vector3.new(x, 0.1, 7.5), Color3.fromRGB(240, 200, 90), Enum.Material.Metal)
		game:GetService("CollectionService"):AddTag(spot, Config.Bank.TellerTag)
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Bank with Teller"
		prompt.ObjectText = "Deposit / Withdraw"
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 7
		prompt.RequiresLineOfSight = false
		prompt.Parent = spot
		prompt.Triggered:Connect(function(player)
			if player:GetAttribute("Interior") == "Bank" then
				RemoteService:FireClient(player, "OpenATM")
			end
		end)
		clerk(if i == 0 then "Mr. Whitfield" else "Teller", { Skin = ({ Color3.fromRGB(255, 224, 189), Color3.fromRGB(92, 60, 40), Color3.fromRGB(224, 172, 105) })[i + 2], Shirt = Color3.fromRGB(30, 45, 80), Pants = Color3.fromRGB(30, 30, 35), Outfit = { Glasses = i == 0 } }, Vector3.new(x, 0, 13), 0)
	end
	-- Rope line posts
	for i = 0, 4 do
		cyl("RopePost", 0.5, 3, Vector3.new(-10 + i * 5, 1.5, 2), Color3.fromRGB(220, 180, 70), Enum.Material.Metal)
		if i < 4 then
			P("Rope", Vector3.new(5, 0.3, 0.3), Vector3.new(-7.5 + i * 5, 2.6, 2), Color3.fromRGB(140, 20, 30), Enum.Material.Fabric)
		end
	end
	-- The vault (heists are coming!)
	cyl("VaultFrame", 14, 1.6, Vector3.new(0, 9, D / 2 - 1), Color3.fromRGB(110, 115, 120), Enum.Material.Metal).CFrame =
		CFrame.new(origin + Vector3.new(0, 9, D / 2 - 1)) * CFrame.Angles(0, math.rad(90), 0)
	local vault = P("VaultDoor", Vector3.new(1.2, 12, 12), CFrame.new(0, 9, D / 2 - 2) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(160, 165, 172), Enum.Material.DiamondPlate, { Shape = Enum.PartType.Cylinder })
	for a = 0, 2 do
		P("VaultSpoke", Vector3.new(7, 0.5, 0.5), CFrame.new(0, 9, D / 2 - 2.9) * CFrame.Angles(0, 0, a * math.pi / 3), Color3.fromRGB(220, 200, 120), Enum.Material.Metal)
	end
	-- HeistService hooks this prompt up (crack the vault, grab the cash)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "VaultPrompt"
	prompt.ActionText = "Crack the Vault"
	prompt.ObjectText = "Big D Vault"
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.HoldDuration = 10
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = vault
	-- Security guard, benches, plants
	clerk("Security Guard", { Skin = Color3.fromRGB(141, 85, 36), Shirt = Color3.fromRGB(40, 40, 45), Pants = Color3.fromRGB(40, 40, 45), Outfit = { Hat = "Cap", HatColor = Color3.fromRGB(30, 30, 35) } }, Vector3.new(18, 0, D / 2 - 6), 0)
	for _, x in { -24, 24 } do
		P("Bench", Vector3.new(8, 1, 2.5), Vector3.new(x, 1.5, -16), Color3.fromRGB(90, 55, 35), Enum.Material.Wood)
		cyl("PlantPot", 2.4, 2.4, Vector3.new(x, 1.2, -22), Color3.fromRGB(70, 70, 75), Enum.Material.Slate)
		ball("Plant", 3.4, Vector3.new(x, 3.8, -22), Color3.fromRGB(60, 130, 60), Enum.Material.Grass)
	end
end

BUILD.GunStore = function()
	local D = ROOM.D
	shell(Color3.fromRGB(110, 110, 112), Enum.Material.Concrete, Color3.fromRGB(70, 62, 55), Enum.Material.WoodPlanks)
	for x = -20, 20, 20 do
		for z = -10, 14, 12 do
			ceilingLight(Vector3.new(x, ROOM.H - 0.2, z), Color3.fromRGB(255, 235, 200))
		end
	end
	local sign = P("StoreTitle", Vector3.new(28, 3, 0.4), Vector3.new(0, 13.5, D / 2 - 0.2), Color3.fromRGB(25, 25, 30))
	textSign(sign, Enum.NormalId.Front, "LONE STAR OUTFITTERS", Color3.fromRGB(255, 120, 90))
	-- Texas flag on the right wall
	P("FlagBlue", Vector3.new(0.2, 6, 4), Vector3.new(ROOM.W / 2 - 0.2, 10, 10), Color3.fromRGB(0, 40, 104))
	P("FlagWhite", Vector3.new(0.2, 3, 8), Vector3.new(ROOM.W / 2 - 0.2, 11.5, 16), Color3.fromRGB(245, 245, 245))
	P("FlagRed", Vector3.new(0.2, 3, 8), Vector3.new(ROOM.W / 2 - 0.2, 8.5, 16), Color3.fromRGB(191, 10, 48))
	ball("FlagStar", 1.4, Vector3.new(ROOM.W / 2 - 0.3, 10, 10), Color3.fromRGB(245, 245, 245))
	-- Pegboard wall with every weapon on display and its price tag
	P("Pegboard", Vector3.new(60, 11, 0.4), Vector3.new(0, 7.5, D / 2 - 0.3), Color3.fromRGB(160, 120, 80), Enum.Material.Wood)
	for i, weapon in WeaponData.List do
		-- Two rows of five
		local x = -24 + ((i - 1) % 5) * 12
		local y = if i <= 5 then 10.6 else 6
		WeaponModels.Display(weapon.Id, CFrame.new(origin + Vector3.new(x, y, D / 2 - 1)) * CFrame.Angles(0, math.rad(90), 0), parent)
		local tag = P("PriceTag", Vector3.new(6, 1, 0.2), Vector3.new(x, y - 2.2, D / 2 - 0.6), Color3.fromRGB(245, 240, 225))
		textSign(tag, Enum.NormalId.Front, weapon.Name .. "  " .. Format.Money(weapon.Price) .. "  (Lv " .. weapon.RequiredLevel .. ")", Color3.fromRGB(30, 30, 30), Enum.Font.GothamBold)
	end
	-- Glass display counter with pistols inside
	P("DisplayCounter", Vector3.new(24, 3.4, 3.5), Vector3.new(0, 1.7, 8), Color3.fromRGB(50, 45, 40), Enum.Material.Wood)
	P("DisplayGlass", Vector3.new(24, 0.2, 3.5), Vector3.new(0, 3.5, 8), Color3.fromRGB(200, 225, 240), Enum.Material.Glass, { Transparency = 0.5 })
	for i = 0, 3 do
		WeaponModels.Display("Pistol", CFrame.new(origin + Vector3.new(-9 + i * 6, 3.2, 8)) * CFrame.Angles(0, math.rad(90), math.rad(90)), parent)
	end
	local counterSpot = P("ShopSpot", Vector3.new(6, 0.2, 2.5), Vector3.new(0, 0.1, 4.6), Color3.fromRGB(255, 120, 90), Enum.Material.Neon, { Transparency = 0.4 })
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Browse Weapons"
	prompt.ObjectText = "Earl's Counter"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.Parent = counterSpot
	prompt.Triggered:Connect(function(player)
		if player:GetAttribute("Interior") == "GunStore" then
			RemoteService:FireClient(player, "OpenGunShop")
		end
	end)
	clerk("Earl", { Skin = Color3.fromRGB(255, 224, 189), Shirt = Color3.fromRGB(110, 90, 60), Pants = Color3.fromRGB(50, 60, 90), Outfit = { Hat = "Cowboy", HatColor = Color3.fromRGB(120, 85, 50), Beard = Color3.fromRGB(150, 150, 150), Vest = Color3.fromRGB(70, 50, 30) } }, Vector3.new(0, 0, 11.5), 0)
	-- Ammo shelves on the left wall
	for row = 0, 2 do
		P("AmmoShelf", Vector3.new(2, 0.3, 20), Vector3.new(-ROOM.W / 2 + 1.2, 2 + row * 2.5, 0), Color3.fromRGB(90, 70, 50), Enum.Material.Wood)
		for i = 0, 8 do
			P("AmmoBox", Vector3.new(1.4, 1.2, 1.6), Vector3.new(-ROOM.W / 2 + 1.2, 2.8 + row * 2.5, -8 + i * 2), if (i + row) % 2 == 0 then Color3.fromRGB(70, 90, 50) else Color3.fromRGB(160, 120, 40), Enum.Material.Cardboard)
		end
	end
	-- Small shooting range lane on the right: targets you can practice on
	P("RangeDivider", Vector3.new(0.4, 6, 20), Vector3.new(18, 3, -10), Color3.fromRGB(60, 60, 64), Enum.Material.Metal)
	for i = 0, 1 do
		local z = -18 + i * 7
		P("TargetBoard", Vector3.new(0.3, 4, 3), Vector3.new(ROOM.W / 2 - 1, 5, z), Color3.fromRGB(240, 235, 220))
		cyl("Ring", 2.6, 0.1, Vector3.new(ROOM.W / 2 - 1.2, 5, z), Color3.fromRGB(200, 30, 30)).CFrame = CFrame.new(origin + Vector3.new(ROOM.W / 2 - 1.2, 5, z))
		ball("Bullseye", 0.7, Vector3.new(ROOM.W / 2 - 1.25, 5, z), Color3.fromRGB(200, 30, 30))
	end
	pointLight(Vector3.new(26, 9, -14), Color3.fromRGB(255, 220, 160), 18, 1)
end


BUILD.Realty = function()
	local D = ROOM.D
	shell(Color3.fromRGB(140, 105, 75), Enum.Material.WoodPlanks, Color3.fromRGB(235, 228, 212), Enum.Material.Plaster)
	for x = -20, 20, 20 do
		for z = -10, 14, 12 do
			ceilingLight(Vector3.new(x, ROOM.H - 0.2, z), Color3.fromRGB(255, 240, 215))
		end
	end
	local sign = P("StoreTitle", Vector3.new(26, 3, 0.4), Vector3.new(0, 12.5, D / 2 - 0.2), Color3.fromRGB(20, 40, 90))
	textSign(sign, Enum.NormalId.Front, "LONE STAR REALTY", Color3.fromRGB(240, 200, 90))
	-- Home listings on the walls: a colored "photo" and a price card for each home
	local photoColors = {
		Trailer = Color3.fromRGB(220, 200, 150), Studio = Color3.fromRGB(165, 85, 65), House = Color3.fromRGB(120, 160, 90),
		Ranch = Color3.fromRGB(150, 100, 60), Loft = Color3.fromRGB(70, 90, 120), Villa = Color3.fromRGB(240, 228, 205),
		Mansion = Color3.fromRGB(230, 220, 190), Penthouse = Color3.fromRGB(30, 30, 50),
	}
	-- Two rows of four listings on the back wall
	for i, home in HomeData.Homes do
		local column = (i - 1) % 4
		local row = math.floor((i - 1) / 4)
		local x = -21 + column * 14
		local y = 11.2 - row * 6.4
		P("ListingFrame", Vector3.new(10, 5.6, 0.3), Vector3.new(x, y, D / 2 - 0.25), Color3.fromRGB(60, 45, 30), Enum.Material.Wood)
		P("ListingPhoto", Vector3.new(9, 3.4, 0.2), Vector3.new(x, y + 0.9, D / 2 - 0.45), photoColors[home.Id] or Color3.fromRGB(200, 200, 200), Enum.Material.SmoothPlastic)
		P("PhotoRoof", Vector3.new(5, 1, 0.1), Vector3.new(x, y + 1.9, D / 2 - 0.58), Color3.fromRGB(90, 40, 30))
		P("PhotoHouse", Vector3.new(4, 1.8, 0.1), Vector3.new(x, y + 0.6, D / 2 - 0.58), Color3.fromRGB(245, 240, 225))
		local card = P("ListingCard", Vector3.new(9, 1.6, 0.2), Vector3.new(x, y - 1.8, D / 2 - 0.45), Color3.fromRGB(245, 240, 225))
		textSign(card, Enum.NormalId.Front, string.upper(home.Name) .. "  " .. Format.Money(home.Price), Color3.fromRGB(30, 30, 30), Enum.Font.GothamBold)
	end
	-- Model homes on pedestals
	for i, x in { -14, 0, 14 } do
		P("Pedestal", Vector3.new(4, 3, 4), Vector3.new(x, 1.5, 2), Color3.fromRGB(245, 245, 240), Enum.Material.Marble)
		P("ModelHouse", Vector3.new(3, 2, 2.6), Vector3.new(x, 4, 2), ({ Color3.fromRGB(200, 120, 90), Color3.fromRGB(240, 235, 220), Color3.fromRGB(150, 170, 200) })[i], Enum.Material.SmoothPlastic)
		P("ModelRoof", Vector3.new(3.4, 0.8, 3), Vector3.new(x, 5.4, 2), Color3.fromRGB(80, 40, 30), Enum.Material.SmoothPlastic)
	end
	-- Agent's desk with a computer and the deal-closing spot
	P("Desk", Vector3.new(12, 3.4, 4), Vector3.new(0, 1.7, 12), Color3.fromRGB(70, 45, 28), Enum.Material.Wood)
	P("DeskTop", Vector3.new(12.4, 0.3, 4.4), Vector3.new(0, 3.55, 12), Color3.fromRGB(30, 30, 34), Enum.Material.Granite)
	P("Monitor", Vector3.new(3, 2, 0.2), Vector3.new(-3, 4.9, 13), Color3.fromRGB(20, 20, 24))
	P("MonitorScreen", Vector3.new(2.7, 1.7, 0.1), Vector3.new(-3, 4.9, 12.88), Color3.fromRGB(80, 160, 230), Enum.Material.Neon)
	P("Nameplate", Vector3.new(2.4, 0.5, 0.6), Vector3.new(2, 3.95, 10.4), Color3.fromRGB(235, 190, 70), Enum.Material.Metal)
	for _, x in { -3, 3 } do
		seat(Vector3.new(x, 1.5, 7.5), Color3.fromRGB(110, 25, 35), math.pi)
	end
	local spot = P("DealSpot", Vector3.new(10, 0.2, 3), Vector3.new(0, 0.1, 8.5), Color3.fromRGB(240, 200, 90), Enum.Material.Neon, { Transparency = 0.5 })
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Browse Homes"
	prompt.ObjectText = "Agent Carla"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.Parent = spot
	prompt.Triggered:Connect(function(player)
		if player:GetAttribute("Interior") == "Realty" then
			RemoteService:FireClient(player, "OpenRealty")
		end
	end)
	clerk("Agent Carla", { Skin = Color3.fromRGB(198, 134, 66), Shirt = Color3.fromRGB(30, 50, 100), Pants = Color3.fromRGB(30, 30, 35), Outfit = { Hair = Color3.fromRGB(40, 25, 20), Glasses = true } }, Vector3.new(0, 0, 15), 0)
	for _, x in { -26, 26 } do
		cyl("PlantPot", 2.4, 2.4, Vector3.new(x, 1.2, -18), Color3.fromRGB(70, 70, 75), Enum.Material.Slate)
		ball("Plant", 3.4, Vector3.new(x, 3.8, -18), Color3.fromRGB(60, 130, 60), Enum.Material.Grass)
	end
end

local danceTiles = {}
BUILD.Lounge = function()
	local D = ROOM.D
	shell(Color3.fromRGB(35, 25, 40), Enum.Material.Carpet, Color3.fromRGB(30, 30, 40), Enum.Material.Fabric)
	local sign = P("StoreTitle", Vector3.new(26, 3, 0.4), Vector3.new(0, 13.5, D / 2 - 0.2), Color3.fromRGB(15, 15, 20))
	textSign(sign, Enum.NormalId.Front, "RATTLESNAKE LOUNGE", Color3.fromRGB(80, 255, 200))
	-- Stage with band gear
	P("Stage", Vector3.new(30, 2, 10), Vector3.new(0, 1, D / 2 - 6), Color3.fromRGB(70, 45, 30), Enum.Material.WoodPlanks)
	P("StageEdge", Vector3.new(30, 0.3, 0.4), Vector3.new(0, 2.1, D / 2 - 11), Color3.fromRGB(255, 200, 60), Enum.Material.Neon)
	cyl("BassDrum", 3, 1.6, Vector3.new(0, 3.6, D / 2 - 4), Color3.fromRGB(180, 30, 40)).CFrame = CFrame.new(origin + Vector3.new(0, 3.6, D / 2 - 4)) * CFrame.Angles(0, math.rad(90), 0)
	for _, x in { -2, 2 } do
		cyl("Tom", 1.4, 1, Vector3.new(x, 4.6, D / 2 - 5), Color3.fromRGB(180, 30, 40))
		cyl("Cymbal", 2, 0.1, Vector3.new(x * 1.8, 6, D / 2 - 4), Color3.fromRGB(220, 180, 60), Enum.Material.Metal)
	end
	cyl("MicStand", 0.2, 5, Vector3.new(-8, 4.5, D / 2 - 8), Color3.fromRGB(40, 40, 40), Enum.Material.Metal)
	ball("Mic", 0.5, Vector3.new(-8, 7.1, D / 2 - 8), Color3.fromRGB(60, 60, 60), Enum.Material.Metal)
	P("GuitarBody", Vector3.new(1.8, 2.2, 0.4), CFrame.new(8, 3.8, D / 2 - 7) * CFrame.Angles(0, 0, math.rad(20)), Color3.fromRGB(200, 120, 40), Enum.Material.Wood)
	for _, x in { -13, 13 } do
		P("Speaker", Vector3.new(3, 6, 3), Vector3.new(x, 5, D / 2 - 5), Color3.fromRGB(20, 20, 22), Enum.Material.Fabric)
		cyl("Woofer", 2, 0.2, Vector3.new(x, 4.5, D / 2 - 6.6), Color3.fromRGB(50, 50, 55)).CFrame = CFrame.new(origin + Vector3.new(x, 4.5, D / 2 - 6.6)) * CFrame.Angles(0, math.rad(90), 0)
	end
	-- Light-up dance floor
	for gx = -3, 2 do
		for gz = -2, 2 do
			local tile = P("DanceTile", Vector3.new(3.8, 0.2, 3.8), Vector3.new(gx * 4 + 2, 0.1, gz * 4 + 2), Color3.fromRGB(255, 0, 150), Enum.Material.Neon)
			table.insert(danceTiles, tile)
		end
	end
	local floorSpot = P("DanceSpot", Vector3.new(2, 0.3, 2), Vector3.new(0, 0.15, 2), Color3.fromRGB(255, 255, 255), Enum.Material.Neon, { Transparency = 0.6 })
	local dance = Instance.new("ProximityPrompt")
	dance.ActionText = "Dance"
	dance.ObjectText = "Dance Floor"
	dance.HoldDuration = 0
	dance.MaxActivationDistance = 14
	dance.RequiresLineOfSight = false
	dance:SetAttribute("Dance", true) -- the client plays a dance emote
	dance.Parent = floorSpot
	-- Disco ball and colored spotlights
	cyl("DiscoChain", 0.15, 3, Vector3.new(2, ROOM.H - 1.5, 2), Color3.fromRGB(150, 150, 150), Enum.Material.Metal)
	ball("DiscoBall", 2.6, Vector3.new(2, ROOM.H - 4, 2), Color3.fromRGB(220, 220, 230), Enum.Material.Foil).Reflectance = 0.6
	for i, color in { Color3.fromRGB(255, 60, 180), Color3.fromRGB(60, 200, 255), Color3.fromRGB(255, 200, 60), Color3.fromRGB(120, 255, 120) } do
		pointLight(Vector3.new(-24 + i * 10, ROOM.H - 1, -6), color, 24, 1.6)
	end
	-- Bar along the left wall with stools and bottles
	P("Bar", Vector3.new(3.5, 3.6, 24), Vector3.new(-26, 1.8, -6), Color3.fromRGB(60, 35, 25), Enum.Material.Wood)
	P("BarTop", Vector3.new(3.9, 0.3, 24.4), Vector3.new(-26, 3.75, -6), Color3.fromRGB(25, 25, 28), Enum.Material.Granite)
	P("BarLight", Vector3.new(0.3, 0.3, 24), Vector3.new(-24.2, 3.4, -6), Color3.fromRGB(80, 255, 200), Enum.Material.Neon)
	for i = 0, 4 do
		cyl("StoolPost", 0.4, 2, Vector3.new(-22.5, 1, -15 + i * 4.5), Color3.fromRGB(150, 150, 155), Enum.Material.Metal)
		seat(Vector3.new(-22.5, 2.3, -15 + i * 4.5), Color3.fromRGB(40, 40, 45), math.rad(90))
	end
	for i = 0, 9 do
		cyl("Bottle", 0.5, 1.4, Vector3.new(-31, 5.5, -16 + i * 2.2), ({ Color3.fromRGB(120, 60, 20), Color3.fromRGB(40, 120, 60), Color3.fromRGB(200, 200, 220) })[i % 3 + 1], Enum.Material.Glass)
	end
	P("BottleShelf", Vector3.new(1.6, 0.3, 24), Vector3.new(-31, 4.7, -6), Color3.fromRGB(60, 35, 25), Enum.Material.Wood)
	clerk("DJ Tex", { Skin = Color3.fromRGB(92, 60, 40), Shirt = Color3.fromRGB(30, 30, 35), Pants = Color3.fromRGB(30, 30, 35), Outfit = { Hat = "Cowboy", HatColor = Color3.fromRGB(20, 20, 20), Glasses = true, Chain = true } }, Vector3.new(0, 2, D / 2 - 9), 0)
	clerk("Bartender Lu", { Skin = Color3.fromRGB(255, 224, 189), Shirt = Color3.fromRGB(80, 255, 200), Pants = Color3.fromRGB(30, 30, 35), Outfit = { Hair = Color3.fromRGB(230, 200, 120) } }, Vector3.new(-29, 0, -6), math.rad(-90))
	for i, item in InteriorData.Types.Lounge.Items do
		itemStand("Lounge", item, Vector3.new(-22.5, 0.6, 2 + i * 3), Color3.fromRGB(80, 255, 200))
	end
	-- Lounge seating
	for _, z in { -18, -12 } do
		P("Couch", Vector3.new(8, 1.2, 3), Vector3.new(22, 1.2, z), Color3.fromRGB(120, 30, 80), Enum.Material.Leather)
		P("CouchBack", Vector3.new(8, 3, 1), Vector3.new(22, 2.5, z - 1.8), Color3.fromRGB(100, 25, 70), Enum.Material.Leather)
		seat(Vector3.new(20, 2.1, z), Color3.fromRGB(120, 30, 80), math.pi)
		seat(Vector3.new(24, 2.1, z), Color3.fromRGB(120, 30, 80), math.pi)
	end
end

----------------------------------------------------------------------
-- More walk-in shops (all furnished)
----------------------------------------------------------------------
local function furn(id, x, z, yaw)
	return FurnitureModels.Build(id, CFrame.new(origin) * CFrame.new(x, 0, z) * CFrame.Angles(0, yaw or 0, 0), parent)
end

local function titleSign(text, color, background)
	local sign = P("StoreTitle", Vector3.new(26, 3, 0.4), Vector3.new(0, 12.5, ROOM.D / 2 - 0.2), background or Color3.fromRGB(25, 25, 30))
	textSign(sign, Enum.NormalId.Front, text, color)
end

local function mirror(x, y, z, w, h, facing)
	local frame = P("MirrorFrame", Vector3.new(w + 0.6, h + 0.6, 0.3), CFrame.new(x, y, z) * CFrame.Angles(0, facing or 0, 0), Color3.fromRGB(40, 40, 45), Enum.Material.Metal)
	local glass = P("Mirror", Vector3.new(w, h, 0.1), CFrame.new(x, y, z) * CFrame.Angles(0, facing or 0, 0) * CFrame.new(0, 0, -0.2), Color3.fromRGB(200, 215, 225), Enum.Material.Glass, { Reflectance = 0.6 })
	return frame, glass
end

BUILD.Barber = function()
	local W, D = ROOM.W, ROOM.D
	shell(Color3.fromRGB(240, 240, 238), Enum.Material.SmoothPlastic, Color3.fromRGB(35, 50, 80), Enum.Material.Plaster)
	-- Black and white checkerboard floor
	for gx = -7, 7 do
		for gz = -5, 5 do
			if (gx + gz) % 2 == 0 then
				P("FloorTile", Vector3.new(4, 0.05, 4), Vector3.new(gx * 4, 0.03, gz * 4), Color3.fromRGB(25, 25, 28))
			end
		end
	end
	titleSign("FRESH CUTS", Color3.fromRGB(255, 255, 255), Color3.fromRGB(190, 30, 40))
	for x = -20, 20, 20 do
		for z = -12, 12, 12 do
			ceilingLight(Vector3.new(x, ROOM.H - 0.2, z))
		end
	end
	-- Barber stations along the left wall: chair, mirror, counter with tools
	for k = 0, 3 do
		local z = -14 + k * 9
		local x = -W / 2 + 6
		mirror(-W / 2 + 0.7, 7.5, z, 5, 6, math.rad(-90))
		P("Counter", Vector3.new(2, 3.4, 6), Vector3.new(-W / 2 + 1.5, 1.7, z), Color3.fromRGB(60, 40, 30), Enum.Material.Wood)
		P("CounterTop", Vector3.new(2.2, 0.2, 6.2), Vector3.new(-W / 2 + 1.5, 3.5, z), Color3.fromRGB(230, 230, 228), Enum.Material.Marble)
		cyl("Tonic", 0.4, 1, Vector3.new(-W / 2 + 1.2, 4.1, z - 1.5), Color3.fromRGB(60, 160, 210), Enum.Material.Glass)
		cyl("Comb", 0.5, 1.2, Vector3.new(-W / 2 + 1.2, 4.2, z + 1.5), Color3.fromRGB(80, 210, 160), Enum.Material.Glass)
		P("Clippers", Vector3.new(0.5, 0.4, 1.2), Vector3.new(-W / 2 + 1.8, 3.8, z), Color3.fromRGB(30, 30, 35), Enum.Material.Metal)
		local bulbBar = P("VanityLight", Vector3.new(0.3, 0.4, 5.6), Vector3.new(-W / 2 + 0.8, 11, z), Color3.fromRGB(255, 240, 210), Enum.Material.Neon)
		local _ = bulbBar
		-- Chair: chrome base, red leather seat (sit-able), back, headrest and footrest
		cyl("ChairBase", 2.4, 0.4, Vector3.new(x, 0.2, z), Color3.fromRGB(200, 200, 205), Enum.Material.Metal)
		cyl("ChairPost", 0.6, 1.4, Vector3.new(x, 1.1, z), Color3.fromRGB(200, 200, 205), Enum.Material.Metal)
		seat(Vector3.new(x, 2.3, z), Color3.fromRGB(170, 30, 40), math.rad(-90))
		P("ChairBack", Vector3.new(0.6, 3.4, 2.6), Vector3.new(x + 1.4, 4, z), Color3.fromRGB(170, 30, 40), Enum.Material.Leather)
		P("Headrest", Vector3.new(0.5, 0.9, 1.4), Vector3.new(x + 1.4, 6.2, z), Color3.fromRGB(150, 25, 35), Enum.Material.Leather)
		for _, side in { -1, 1 } do
			P("Armrest", Vector3.new(2.4, 0.3, 0.4), Vector3.new(x, 3.1, z + side * 1.4), Color3.fromRGB(200, 200, 205), Enum.Material.Metal)
		end
		P("Footrest", Vector3.new(0.6, 0.2, 2), Vector3.new(x - 2.2, 0.9, z), Color3.fromRGB(200, 200, 205), Enum.Material.Metal)
	end
	clerk("Smitty", { Skin = Color3.fromRGB(141, 85, 36), Shirt = Color3.fromRGB(240, 240, 240), Pants = Color3.fromRGB(30, 30, 35), Outfit = { Hair = Color3.fromRGB(20, 20, 20), Chain = true } }, Vector3.new(-22, 0, -11), math.rad(-90))
	clerk("Customer", { Skin = Color3.fromRGB(224, 172, 105), Shirt = Color3.fromRGB(60, 100, 200), Pants = Color3.fromRGB(40, 40, 60) }, Vector3.new(-26, 0, 4), math.rad(90))
	-- Barber poles by the door
	for _, x in { -8, 8 } do
		cyl("PoleBase", 1.4, 1, Vector3.new(x, 0.5, -D / 2 + 1.5), Color3.fromRGB(200, 200, 205), Enum.Material.Metal)
		for k = 0, 7 do
			cyl("PoleStripe", 1, 0.8, Vector3.new(x, 1.4 + k * 0.8, -D / 2 + 1.5), ({ Color3.fromRGB(200, 30, 40), Color3.fromRGB(245, 245, 245), Color3.fromRGB(30, 60, 150), Color3.fromRGB(245, 245, 245) })[k % 4 + 1])
		end
		ball("PoleTop", 1.2, Vector3.new(x, 8, -D / 2 + 1.5), Color3.fromRGB(200, 200, 205), Enum.Material.Metal)
	end
	-- Waiting area on the right: sofas, table, TV, products, jukebox
	furn("Couch", W / 2 - 6, -12, math.rad(90))
	furn("Couch", W / 2 - 6, 0, math.rad(90))
	furn("CoffeeTable", W / 2 - 14, -6)
	furn("TV", W / 2 - 3, 12, math.rad(90))
	furn("Jukebox", 12, D / 2 - 4, math.pi)
	local rng = Random.new(77)
	shelfUnit(W / 2 - 16, 14, 10, { Color3.fromRGB(40, 40, 45), Color3.fromRGB(200, 170, 90), Color3.fromRGB(60, 160, 210), Color3.fromRGB(230, 230, 230) }, rng)
	-- Tattoo corner at the back with flash art on the wall
	P("TattooBed", Vector3.new(7, 2.6, 3), Vector3.new(-10, 1.3, D / 2 - 5), Color3.fromRGB(30, 30, 35), Enum.Material.Leather)
	P("InkCart", Vector3.new(2, 3, 2), Vector3.new(-5, 1.5, D / 2 - 5), Color3.fromRGB(200, 200, 205), Enum.Material.Metal)
	for k = 0, 5 do
		P("FlashArt", Vector3.new(3, 3.6, 0.2), Vector3.new(-24 + k * 3.6, 8, D / 2 - 0.15), ({ Color3.fromRGB(240, 200, 60), Color3.fromRGB(200, 40, 50), Color3.fromRGB(60, 150, 90), Color3.fromRGB(60, 100, 200) })[k % 4 + 1], Enum.Material.SmoothPlastic)
	end
	-- Checkout and menu
	P("CheckoutCounter", Vector3.new(8, 3.6, 2.5), Vector3.new(6, 1.8, D / 2 - 6), Color3.fromRGB(60, 40, 30), Enum.Material.Wood)
	register(Vector3.new(4, 4.05, D / 2 - 6), "Barber")
	for i, item in InteriorData.Types.Barber.Items do
		itemStand("Barber", item, Vector3.new(-4 + i * 4, 0.6, -6), Color3.fromRGB(200, 30, 40))
	end
end

BUILD.Boutique = function()
	local W, D = ROOM.W, ROOM.D
	shell(Color3.fromRGB(205, 170, 130), Enum.Material.WoodPlanks, Color3.fromRGB(245, 238, 225), Enum.Material.Plaster)
	titleSign("BOUTIQUE", Color3.fromRGB(70, 90, 180), Color3.fromRGB(245, 238, 225))
	-- Crystal chandelier in the middle
	cyl("ChandelierChain", 0.2, 3, Vector3.new(0, ROOM.H - 1.5, 0), Color3.fromRGB(235, 190, 70), Enum.Material.Metal)
	for k = 0, 9 do
		local angle = k / 10 * math.pi * 2
		P("Crystal", Vector3.new(0.4, 1.2, 0.4), Vector3.new(math.cos(angle) * 2.6, ROOM.H - 4, math.sin(angle) * 2.6), Color3.fromRGB(255, 250, 235), Enum.Material.Neon)
	end
	pointLight(Vector3.new(0, ROOM.H - 4.5, 0), Color3.fromRGB(255, 240, 210), 34, 1.4)
	for x = -20, 20, 20 do
		ceilingLight(Vector3.new(x, ROOM.H - 0.2, -12))
	end
	-- Clothing racks with hanging clothes
	local clothes = { Color3.fromRGB(200, 60, 80), Color3.fromRGB(60, 90, 180), Color3.fromRGB(240, 240, 235), Color3.fromRGB(30, 30, 35), Color3.fromRGB(230, 190, 90), Color3.fromRGB(110, 160, 120), Color3.fromRGB(170, 120, 200) }
	for _, rack in { { -18, -10 }, { -18, 2 }, { 18, -10 }, { 18, 2 } } do
		local x, z = rack[1], rack[2]
		for _, dx in { -4, 4 } do
			cyl("RackPost", 0.3, 6, Vector3.new(x + dx, 3, z), Color3.fromRGB(200, 200, 205), Enum.Material.Metal)
		end
		P("RackBar", Vector3.new(8.4, 0.25, 0.25), Vector3.new(x, 6, z), Color3.fromRGB(200, 200, 205), Enum.Material.Metal)
		for k = 0, 9 do
			P("Garment", Vector3.new(0.35, 3.4, 2), Vector3.new(x - 3.6 + k * 0.8, 4.1, z), clothes[(k % #clothes) + 1], Enum.Material.Fabric)
		end
	end
	-- Mannequins showing outfits
	for k, x in { -6, 0, 6 } do
		P("Plinth", Vector3.new(3, 1, 3), Vector3.new(x, 0.5, -16), Color3.fromRGB(245, 245, 245), Enum.Material.Marble)
		local model = BusinessModels.Person(parent, CFrame.new(origin + Vector3.new(x, 1, -16)) * CFrame.Angles(0, math.pi, 0), { Skin = Color3.fromRGB(240, 240, 240), Shirt = clothes[k * 2], Pants = clothes[k + 3], Hat = if k == 2 then Color3.fromRGB(120, 80, 50) else nil, Name = "Mannequin" })
		local head = model:FindFirstChild("Head")
		local face = head and head:FindFirstChildOfClass("Decal")
		if face then
			face:Destroy()
		end
	end
	-- Jewelry cases with sparkling gems
	for _, x in { -6, 6 } do
		P("CaseBase", Vector3.new(8, 3, 2.6), Vector3.new(x, 1.5, 8), Color3.fromRGB(40, 40, 45), Enum.Material.Wood)
		P("CaseGlass", Vector3.new(8, 1.4, 2.6), Vector3.new(x, 3.7, 8), Color3.fromRGB(210, 230, 240), Enum.Material.Glass, { Transparency = 0.6 })
		for k = 0, 5 do
			ball("Gem", 0.5, Vector3.new(x - 3 + k * 1.2, 3.25, 8), ({ Color3.fromRGB(235, 190, 70), Color3.fromRGB(80, 200, 255), Color3.fromRGB(230, 60, 90), Color3.fromRGB(120, 255, 160) })[k % 4 + 1], Enum.Material.Neon)
		end
	end
	-- Boot wall at the back
	P("BootWall", Vector3.new(28, 10, 0.6), Vector3.new(-14, 6, D / 2 - 0.6), Color3.fromRGB(120, 80, 50), Enum.Material.WoodPlanks)
	for row = 0, 2 do
		P("BootShelf", Vector3.new(26, 0.3, 1.6), Vector3.new(-14, 2.5 + row * 3, D / 2 - 1.4), Color3.fromRGB(80, 50, 30), Enum.Material.Wood)
		for k = 0, 7 do
			local bx = -26 + k * 3.3
			local color = ({ Color3.fromRGB(110, 60, 30), Color3.fromRGB(30, 25, 22), Color3.fromRGB(170, 110, 60), Color3.fromRGB(150, 30, 40) })[(k + row) % 4 + 1]
			P("BootShaft", Vector3.new(0.9, 1.8, 0.9), Vector3.new(bx, 3.6 + row * 3, D / 2 - 1.4), color, Enum.Material.Leather)
			P("BootFoot", Vector3.new(0.9, 0.6, 1.8), Vector3.new(bx, 2.95 + row * 3, D / 2 - 1.8), color, Enum.Material.Leather)
		end
	end
	-- Fitting rooms with curtains
	for k = 0, 1 do
		local x = 14 + k * 8
		P("FittingWall", Vector3.new(0.4, 9, 7), Vector3.new(x - 3.8, 4.5, D / 2 - 4), Color3.fromRGB(245, 238, 225), Enum.Material.Plaster)
		P("Curtain", Vector3.new(7, 8, 0.2), Vector3.new(x, 4.6, D / 2 - 7.4), ({ Color3.fromRGB(150, 30, 60), Color3.fromRGB(40, 70, 140) })[k + 1], Enum.Material.Fabric)
	end
	mirror(W / 2 - 0.7, 6, -4, 5, 9, math.rad(90))
	furn("Couch", W / 2 - 6, 12, math.rad(90))
	furn("Rug", 0, -4)
	furn("Cactus", -W / 2 + 4, -D / 2 + 4)
	-- Checkout
	P("Checkout", Vector3.new(2.5, 3.6, 8), Vector3.new(-W / 2 + 5, 1.8, 16), Color3.fromRGB(40, 40, 45), Enum.Material.Wood)
	register(Vector3.new(-W / 2 + 5, 4.05, 14), "Boutique")
	clerk("Belle", { Skin = Color3.fromRGB(255, 205, 160), Shirt = Color3.fromRGB(70, 90, 180), Pants = Color3.fromRGB(30, 30, 35), Outfit = { Hair = Color3.fromRGB(230, 190, 120), Glasses = true } }, Vector3.new(-W / 2 + 2.5, 0, 16), math.rad(-90))
	for i, item in InteriorData.Types.Boutique.Items do
		itemStand("Boutique", item, Vector3.new(-6 + i * 4, 0.6, 14), Color3.fromRGB(70, 90, 180))
	end
end

BUILD.Spa = function()
	local W, D = ROOM.W, ROOM.D
	shell(Color3.fromRGB(235, 230, 220), Enum.Material.Marble, Color3.fromRGB(170, 190, 165), Enum.Material.Plaster)
	titleSign("GOLDEN SPUR SPA", Color3.fromRGB(235, 190, 70), Color3.fromRGB(60, 80, 60))
	for x = -20, 20, 20 do
		for z = -12, 12, 12 do
			ceilingLight(Vector3.new(x, ROOM.H - 0.2, z), Color3.fromRGB(255, 225, 185))
		end
	end
	-- Massage tables with rolled towels
	for _, z in { -10, 2 } do
		P("MassageTable", Vector3.new(3, 0.6, 7), Vector3.new(-20, 2.8, z), Color3.fromRGB(245, 243, 238), Enum.Material.Fabric)
		P("TableBase", Vector3.new(2.6, 2.5, 6), Vector3.new(-20, 1.25, z), Color3.fromRGB(140, 100, 70), Enum.Material.Wood)
		cyl("Towel", 0.8, 2.4, Vector3.new(-20, 3.5, z - 2.6), Color3.fromRGB(255, 255, 255), Enum.Material.Fabric).CFrame = CFrame.new(origin + Vector3.new(-20, 3.5, z - 2.6))
		for k = 0, 2 do
			pointLight(Vector3.new(-25 + k * 0.6, 1.8, z + 3), Color3.fromRGB(255, 190, 110), 6, 0.6).Size = Vector3.new(0.4, 0.4, 0.4)
		end
		P("Partition", Vector3.new(10, 8, 0.4), Vector3.new(-22, 4, z + 6), Color3.fromRGB(200, 185, 150), Enum.Material.Fabric)
	end
	-- Hot tub and plants
	furn("HotTub", 16, 8)
	furn("Cactus", 24, 18)
	furn("Cactus", -W / 2 + 4, 18)
	-- Wooden sauna with a glass door and benches
	P("SaunaBack", Vector3.new(14, 11, 0.6), Vector3.new(18, 5.5, D / 2 - 0.8), Color3.fromRGB(170, 120, 70), Enum.Material.WoodPlanks)
	P("SaunaSide", Vector3.new(0.6, 11, 10), Vector3.new(11, 5.5, D / 2 - 5.5), Color3.fromRGB(170, 120, 70), Enum.Material.WoodPlanks)
	P("SaunaSide", Vector3.new(0.6, 11, 10), Vector3.new(25, 5.5, D / 2 - 5.5), Color3.fromRGB(170, 120, 70), Enum.Material.WoodPlanks)
	P("SaunaFront", Vector3.new(14, 11, 0.4), Vector3.new(18, 5.5, D / 2 - 10.5), Color3.fromRGB(210, 230, 240), Enum.Material.Glass, { Transparency = 0.5, CanCollide = false })
	for row = 0, 1 do
		P("SaunaBench", Vector3.new(13, 0.5, 2.4), Vector3.new(18, 2 + row * 2.4, D / 2 - 2.4 - row * 2.4), Color3.fromRGB(200, 150, 90), Enum.Material.WoodPlanks)
	end
	P("SaunaStones", Vector3.new(2, 1.4, 2), Vector3.new(13, 0.7, D / 2 - 8), Color3.fromRGB(90, 85, 80), Enum.Material.Cobblestone)
	-- Zen water wall and reception
	P("WaterWallStone", Vector3.new(14, 12, 0.6), Vector3.new(-14, 6, D / 2 - 0.8), Color3.fromRGB(60, 60, 64), Enum.Material.Slate)
	P("WaterWall", Vector3.new(12, 10, 0.2), Vector3.new(-14, 6, D / 2 - 1.2), Color3.fromRGB(150, 220, 255), Enum.Material.Neon, { Transparency = 0.45 })
	P("Reception", Vector3.new(10, 3.6, 2.5), Vector3.new(0, 1.8, 6), Color3.fromRGB(140, 100, 70), Enum.Material.Wood)
	P("ReceptionTop", Vector3.new(10.4, 0.3, 2.9), Vector3.new(0, 3.75, 6), Color3.fromRGB(240, 238, 232), Enum.Material.Marble)
	clerk("Serena", { Skin = Color3.fromRGB(198, 134, 86), Shirt = Color3.fromRGB(245, 245, 245), Pants = Color3.fromRGB(170, 190, 165), Outfit = { Hair = Color3.fromRGB(40, 30, 25) } }, Vector3.new(0, 0, 9), 0)
	-- Lounge chairs in robes area
	for k = 0, 2 do
		P("Lounger", Vector3.new(2.6, 0.5, 6), CFrame.new(-6 + k * 5, 1.4, -14) * CFrame.Angles(math.rad(-10), 0, 0), Color3.fromRGB(245, 243, 238), Enum.Material.Fabric)
		P("LoungerBase", Vector3.new(2.4, 1, 5.6), Vector3.new(-6 + k * 5, 0.5, -14), Color3.fromRGB(140, 100, 70), Enum.Material.Wood)
	end
	for i, item in InteriorData.Types.Spa.Items do
		itemStand("Spa", item, Vector3.new(-6 + i * 4, 0.6, 1), Color3.fromRGB(235, 190, 70))
	end
end

BUILD.Laundromat = function()
	local W, D = ROOM.W, ROOM.D
	shell(Color3.fromRGB(200, 205, 200), Enum.Material.SmoothPlastic, Color3.fromRGB(210, 225, 215), Enum.Material.Plaster)
	for gx = -7, 7 do
		for gz = -5, 5 do
			if (gx + gz) % 2 == 0 then
				P("FloorTile", Vector3.new(4, 0.05, 4), Vector3.new(gx * 4, 0.03, gz * 4), Color3.fromRGB(150, 170, 160))
			end
		end
	end
	titleSign("CORNER LAUNDROMAT", Color3.fromRGB(40, 120, 190), Color3.fromRGB(240, 240, 235))
	for x = -20, 20, 20 do
		for z = -12, 12, 12 do
			ceilingLight(Vector3.new(x, ROOM.H - 0.2, z), Color3.fromRGB(235, 245, 255))
		end
	end
	-- Washers along the left wall, stacked dryers along the right wall
	for k = 0, 7 do
		local z = -18 + k * 4.6
		P("Washer", Vector3.new(3.6, 4, 4), Vector3.new(-W / 2 + 2.2, 2, z), Color3.fromRGB(245, 245, 245), Enum.Material.SmoothPlastic)
		local door = P("WasherDoor", Vector3.new(0.3, 2.4, 2.4), CFrame.new(-W / 2 + 4.05, 2, z) * CFrame.Angles(0, 0, 0), Color3.fromRGB(170, 200, 220), Enum.Material.Glass, { Shape = Enum.PartType.Cylinder, Transparency = 0.3 })
		local _ = door
		P("WasherPanel", Vector3.new(0.2, 0.6, 3), Vector3.new(-W / 2 + 4.05, 3.7, z), Color3.fromRGB(40, 40, 45))
		for level = 0, 1 do
			P("Dryer", Vector3.new(3.6, 4, 4), Vector3.new(W / 2 - 2.2, 2 + level * 4.1, z), Color3.fromRGB(225, 225, 228), Enum.Material.Metal)
			P("DryerDoor", Vector3.new(0.3, 2.6, 2.6), CFrame.new(W / 2 - 4.05, 2 + level * 4.1, z), Color3.fromRGB(60, 60, 66), Enum.Material.Glass, { Shape = Enum.PartType.Cylinder, Transparency = 0.2 })
		end
	end
	-- Folding tables, chairs, carts
	for _, z in { -8, 6 } do
		P("FoldingTable", Vector3.new(14, 0.4, 4), Vector3.new(0, 3.2, z), Color3.fromRGB(240, 240, 238), Enum.Material.SmoothPlastic)
		for _, x in { -6, 6 } do
			P("TableLeg", Vector3.new(0.4, 3, 3.4), Vector3.new(x, 1.5, z), Color3.fromRGB(180, 180, 185), Enum.Material.Metal)
		end
		for k = 0, 3 do
			P("FoldedShirt", Vector3.new(1.6, 0.4, 1.4), Vector3.new(-4 + k * 2.4, 3.6, z), ({ Color3.fromRGB(200, 60, 60), Color3.fromRGB(60, 100, 200), Color3.fromRGB(245, 245, 240), Color3.fromRGB(240, 200, 60) })[k + 1], Enum.Material.Fabric)
		end
	end
	for k = 0, 5 do
		seat(Vector3.new(-10 + k * 4, 1.6, D / 2 - 3), ({ Color3.fromRGB(240, 140, 40), Color3.fromRGB(60, 140, 200) })[k % 2 + 1], math.pi)
		P("ChairBack", Vector3.new(2.6, 2.4, 0.3), Vector3.new(-10 + k * 4, 3, D / 2 - 1.6), ({ Color3.fromRGB(240, 140, 40), Color3.fromRGB(60, 140, 200) })[k % 2 + 1])
	end
	for _, spot in { { -14, -2 }, { 14, 14 } } do
		P("CartBasket", Vector3.new(3, 2.2, 2.4), Vector3.new(spot[1], 2.4, spot[2]), Color3.fromRGB(190, 190, 195), Enum.Material.DiamondPlate)
		P("CartLaundry", Vector3.new(2.6, 0.8, 2), Vector3.new(spot[1], 3.6, spot[2]), Color3.fromRGB(230, 230, 240), Enum.Material.Fabric)
		P("CartFrame", Vector3.new(0.3, 1.4, 0.3), Vector3.new(spot[1], 0.7, spot[2]), Color3.fromRGB(150, 150, 155), Enum.Material.Metal)
	end
	-- Vending machines, change machine (register), TV and a bulletin board
	P("VendingMachine", Vector3.new(4, 8, 3), Vector3.new(16, 4, D / 2 - 2), Color3.fromRGB(200, 40, 40), Enum.Material.SmoothPlastic)
	P("VendingGlass", Vector3.new(2.6, 5, 0.2), Vector3.new(15.4, 4.6, D / 2 - 3.55), Color3.fromRGB(200, 230, 255), Enum.Material.Neon, { Transparency = 0.4 })
	P("ChangeMachine", Vector3.new(3, 6, 2), Vector3.new(22, 3, D / 2 - 1.6), Color3.fromRGB(120, 120, 128), Enum.Material.Metal)
	register(Vector3.new(22, 6.5, D / 2 - 1.6), "Laundromat")
	furn("TV", -20, D / 2 - 3, math.pi)
	P("BulletinBoard", Vector3.new(8, 5, 0.3), Vector3.new(-2, 8, D / 2 - 0.6), Color3.fromRGB(170, 130, 90), Enum.Material.Cardboard)
	for k = 0, 4 do
		P("Flyer", Vector3.new(1.4, 1.8, 0.1), Vector3.new(-5 + k * 1.6, 8 + (k % 2) * 0.8, D / 2 - 0.8), ({ Color3.fromRGB(255, 250, 200), Color3.fromRGB(200, 240, 255), Color3.fromRGB(255, 210, 220) })[k % 3 + 1])
	end
	clerk("Miss Odessa", { Skin = Color3.fromRGB(92, 60, 40), Shirt = Color3.fromRGB(150, 70, 180), Pants = Color3.fromRGB(40, 40, 50), Outfit = { Hair = Color3.fromRGB(200, 200, 200), Glasses = true } }, Vector3.new(8, 0, D / 2 - 5), math.pi)
	for i, item in InteriorData.Types.Laundromat.Items do
		itemStand("Laundromat", item, Vector3.new(10 + i * 3.5, 0.6, D / 2 - 6), Color3.fromRGB(200, 40, 40))
	end
end

BUILD.AutoShop = function()
	local W, D = ROOM.W, ROOM.D
	shell(Color3.fromRGB(150, 150, 152), Enum.Material.Concrete, Color3.fromRGB(200, 200, 195), Enum.Material.Brick, 20)
	titleSign("TRINITY TIRES & AUTO", Color3.fromRGB(255, 200, 40), Color3.fromRGB(30, 30, 35))
	for x = -20, 20, 20 do
		for z = -12, 12, 12 do
			ceilingLight(Vector3.new(x, 19.8, z), Color3.fromRGB(235, 245, 255))
		end
	end
	-- Roll-up garage doors on the back wall
	for _, x in { -14, 14 } do
		P("GarageDoor", Vector3.new(18, 14, 0.4), Vector3.new(x, 7, D / 2 - 0.2), Color3.fromRGB(180, 182, 186), Enum.Material.Metal)
		for k = 1, 6 do
			P("DoorRib", Vector3.new(18, 0.2, 0.5), Vector3.new(x, k * 2, D / 2 - 0.4), Color3.fromRGB(140, 142, 146), Enum.Material.Metal)
		end
	end
	-- Car up on a two-post lift
	local liftZ = 6
	for _, x in { -14 - 5, -14 + 5 } do
		P("LiftPost", Vector3.new(1.4, 12, 1.4), Vector3.new(x, 6, liftZ), Color3.fromRGB(220, 40, 40), Enum.Material.Metal)
		P("LiftArm", Vector3.new(4, 0.5, 1), Vector3.new(x + (if x < -14 then 2 else -2), 5.6, liftZ), Color3.fromRGB(60, 60, 65), Enum.Material.Metal)
	end
	local carModel = Instance.new("Model")
	carModel.Name = "LiftCar"
	CarModels.Build({ Id = "Muscle", Style = "Muscle", Size = Vector3.new(7, 2.4, 14), Color = Color3.fromRGB(30, 80, 160) }, carModel, nil, CFrame.new(origin + Vector3.new(-14, 5.9, liftZ)))
	carModel.Parent = parent
	-- Second bay: a car with its hood up and a mechanic
	local car2 = Instance.new("Model")
	car2.Name = "BayCar"
	CarModels.Build({ Id = "Truck", Style = "Truck", Size = Vector3.new(7.4, 3.1, 15), Color = Color3.fromRGB(180, 40, 30) }, car2, nil, CFrame.new(origin + Vector3.new(14, 0.1, liftZ)))
	car2.Parent = parent
	BusinessModels.Person(parent, CFrame.new(origin + Vector3.new(10, 0, liftZ - 9)) * CFrame.Angles(0, math.pi, 0), { Shirt = Color3.fromRGB(40, 60, 110), Pants = Color3.fromRGB(40, 60, 110), Hat = Color3.fromRGB(200, 40, 40), Name = "Mechanic" })
	-- Tire racks
	for row = 0, 2 do
		P("TireRack", Vector3.new(1.6, 0.3, 16), Vector3.new(-W / 2 + 1.5, 1 + row * 3.4, -12), Color3.fromRGB(80, 80, 86), Enum.Material.Metal)
		for k = 0, 6 do
			P("Tire", Vector3.new(1.2, 2.8, 2.8), CFrame.new(-W / 2 + 1.5, 2.5 + row * 3.4, -18.5 + k * 2.2), Color3.fromRGB(25, 25, 25), Enum.Material.Rubber, { Shape = Enum.PartType.Cylinder })
		end
	end
	-- Tool chests, workbench, compressor and oil drums
	for k = 0, 1 do
		P("ToolChest", Vector3.new(5, 5, 2.2), Vector3.new(W / 2 - 2, 2.5, -16 + k * 6), Color3.fromRGB(200, 30, 30), Enum.Material.Metal)
		for drawer = 0, 3 do
			P("Drawer", Vector3.new(0.1, 0.8, 4.4), Vector3.new(W / 2 - 3.15, 1 + drawer * 1.1, -16 + k * 6), Color3.fromRGB(170, 170, 175), Enum.Material.Metal)
		end
	end
	P("Workbench", Vector3.new(3, 3.4, 10), Vector3.new(W / 2 - 2, 1.7, -2), Color3.fromRGB(120, 85, 55), Enum.Material.WoodPlanks)
	P("Vise", Vector3.new(1, 1, 1.4), Vector3.new(W / 2 - 2.5, 3.9, -4), Color3.fromRGB(60, 90, 140), Enum.Material.Metal)
	cyl("Compressor", 2, 4, Vector3.new(W / 2 - 3, 2, 2), Color3.fromRGB(240, 200, 40), Enum.Material.Metal).CFrame = CFrame.new(origin + Vector3.new(W / 2 - 3, 1.2, 2))
	for k = 0, 2 do
		cyl("OilDrum", 2.4, 3.6, Vector3.new(-W / 2 + 3 + k * 2.6, 1.8, 18), ({ Color3.fromRGB(30, 90, 160), Color3.fromRGB(200, 40, 40), Color3.fromRGB(40, 40, 45) })[k + 1], Enum.Material.Metal)
	end
	local poster = P("Poster", Vector3.new(0.2, 4, 6), Vector3.new(W / 2 - 0.6, 10, -10), Color3.fromRGB(255, 200, 40))
	textSign(poster, Enum.NormalId.Left, "OIL CHANGE\n$29.99", Color3.fromRGB(30, 30, 30))
	-- Customer counter with chairs
	P("ServiceCounter", Vector3.new(10, 3.6, 2.5), Vector3.new(0, 1.8, -12), Color3.fromRGB(60, 60, 66), Enum.Material.DiamondPlate)
	register(Vector3.new(3, 4.05, -12), "AutoShop")
	clerk("Gus", { Skin = Color3.fromRGB(255, 205, 160), Shirt = Color3.fromRGB(40, 60, 110), Pants = Color3.fromRGB(40, 60, 110), Outfit = { Hat = "Cap", HatColor = Color3.fromRGB(200, 40, 40) } }, Vector3.new(0, 0, -9.5), 0)
	for k = 0, 2 do
		seat(Vector3.new(-14 + k * 3, 1.6, -20), Color3.fromRGB(40, 40, 45), 0)
	end
	for i, item in InteriorData.Types.AutoShop.Items do
		itemStand("AutoShop", item, Vector3.new(-6 + i * 4, 0.6, -16), Color3.fromRGB(255, 200, 40))
	end
end

BUILD.Gym = function()
	local W, D = ROOM.W, ROOM.D
	shell(Color3.fromRGB(45, 45, 50), Enum.Material.Rubber, Color3.fromRGB(70, 75, 85), Enum.Material.Concrete, 18)
	titleSign("IRON LONGHORN GYM", Color3.fromRGB(255, 80, 60), Color3.fromRGB(20, 20, 24))
	for x = -20, 20, 20 do
		for z = -12, 12, 12 do
			ceilingLight(Vector3.new(x, 17.8, z), Color3.fromRGB(235, 245, 255))
		end
	end
	P("MirrorWall", Vector3.new(0.2, 9, 30), Vector3.new(-W / 2 + 0.6, 6, -4), Color3.fromRGB(205, 220, 230), Enum.Material.Glass, { Reflectance = 0.6 })
	-- Dumbbell rack along the mirror
	P("DumbbellRack", Vector3.new(3, 2.6, 22), Vector3.new(-W / 2 + 3, 1.3, -4), Color3.fromRGB(30, 30, 34), Enum.Material.Metal)
	for k = 0, 9 do
		for _, dx in { -0.6, 0.6 } do
			P("Dumbbell", Vector3.new(0.6, 0.9, 0.9), CFrame.new(-W / 2 + 3 + dx, 2.9, -14 + k * 2.2), Color3.fromRGB(60, 60, 66), Enum.Material.Metal, { Shape = Enum.PartType.Cylinder })
		end
	end
	-- Benches with loaded barbells
	for k = 0, 2 do
		local x = -14 + k * 9
		P("Bench", Vector3.new(1.6, 1.8, 5.5), Vector3.new(x, 0.9, -12), Color3.fromRGB(150, 25, 30), Enum.Material.Leather)
		for _, side in { -1, 1 } do
			P("RackPost", Vector3.new(0.4, 5, 0.4), Vector3.new(x + side * 2.6, 2.5, -14.2), Color3.fromRGB(40, 40, 45), Enum.Material.Metal)
		end
		P("Barbell", Vector3.new(7.4, 0.25, 0.25), Vector3.new(x, 4.4, -14.2), Color3.fromRGB(200, 200, 205), Enum.Material.Metal)
		for _, side in { -1, 1 } do
			P("Plate", Vector3.new(0.4, 2.4, 2.4), CFrame.new(x + side * 3.2, 4.4, -14.2), Color3.fromRGB(25, 25, 28), Enum.Material.Rubber, { Shape = Enum.PartType.Cylinder })
		end
	end
	-- Treadmills along the back
	for k = 0, 4 do
		local x = -16 + k * 6
		P("TreadmillBase", Vector3.new(3, 0.8, 6.5), Vector3.new(x, 0.4, D / 2 - 6), Color3.fromRGB(30, 30, 34), Enum.Material.Metal)
		P("TreadBelt", Vector3.new(2.4, 0.1, 5.6), Vector3.new(x, 0.85, D / 2 - 6), Color3.fromRGB(15, 15, 15), Enum.Material.Rubber)
		P("TreadmillConsole", Vector3.new(3, 1.6, 0.8), CFrame.new(x, 4.4, D / 2 - 3.2) * CFrame.Angles(math.rad(-25), 0, 0), Color3.fromRGB(40, 40, 45), Enum.Material.Metal)
		P("TreadmillScreen", Vector3.new(2, 0.8, 0.1), CFrame.new(x, 4.5, D / 2 - 3.65) * CFrame.Angles(math.rad(-25), 0, 0), Color3.fromRGB(80, 200, 255), Enum.Material.Neon)
		for _, side in { -1, 1 } do
			P("TreadmillArm", Vector3.new(0.3, 3.6, 0.3), Vector3.new(x + side * 1.4, 2.4, D / 2 - 3.4), Color3.fromRGB(180, 180, 185), Enum.Material.Metal)
		end
	end
	-- Boxing ring with ropes and corner posts
	local ring = Vector3.new(14, 0, 2)
	P("RingPlatform", Vector3.new(16, 2.4, 16), ring + Vector3.new(0, 1.2, 0), Color3.fromRGB(240, 240, 238), Enum.Material.Fabric)
	P("RingApron", Vector3.new(16.2, 1.6, 16.2), ring + Vector3.new(0, 0.8, 0), Color3.fromRGB(180, 30, 35), Enum.Material.Fabric)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			P("RingPost", Vector3.new(0.8, 5, 0.8), ring + Vector3.new(sx * 7.6, 4.9, sz * 7.6), if sx == sz then Color3.fromRGB(200, 30, 35) else Color3.fromRGB(30, 60, 160), Enum.Material.Metal)
		end
	end
	for level = 0, 2 do
		local y = 3.8 + level * 1.2
		for _, side in { -1, 1 } do
			P("Rope", Vector3.new(15.2, 0.2, 0.2), ring + Vector3.new(0, y, side * 7.6), Color3.fromRGB(240, 240, 240), Enum.Material.Fabric)
			P("Rope", Vector3.new(0.2, 0.2, 15.2), ring + Vector3.new(side * 7.6, y, 0), Color3.fromRGB(240, 240, 240), Enum.Material.Fabric)
		end
	end
	BusinessModels.Person(parent, CFrame.new(origin + ring + Vector3.new(-2, 2.4, 0)) * CFrame.Angles(0, math.rad(90), 0), { Shirt = Color3.fromRGB(200, 30, 35), Pants = Color3.fromRGB(30, 30, 35), Name = "Boxer" })
	BusinessModels.Person(parent, CFrame.new(origin + ring + Vector3.new(2, 2.4, 0)) * CFrame.Angles(0, math.rad(-90), 0), { Shirt = Color3.fromRGB(30, 60, 160), Pants = Color3.fromRGB(30, 30, 35), Name = "Boxer" })
	-- Heavy bags hanging along the right wall
	for k = 0, 2 do
		local z = -16 + k * 6
		P("BagChain", Vector3.new(0.15, 5, 0.15), Vector3.new(W / 2 - 4, 15.5, z), Color3.fromRGB(150, 150, 155), Enum.Material.Metal)
		P("HeavyBag", Vector3.new(4.5, 2.2, 2.2), CFrame.new(W / 2 - 4, 10.5, z) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(150, 25, 30), Enum.Material.Leather, { Shape = Enum.PartType.Cylinder })
	end
	-- Lockers and the smoothie bar
	for k = 0, 7 do
		P("Locker", Vector3.new(2.2, 7, 2), Vector3.new(-W / 2 + 2.5 + k * 2.3, 3.5, D / 2 - 1.6), Color3.fromRGB(60, 90, 140), Enum.Material.Metal)
	end
	P("SmoothieBar", Vector3.new(10, 3.6, 2.5), Vector3.new(0, 1.8, -16), Color3.fromRGB(40, 120, 80), Enum.Material.Wood)
	clerk("Coach Ray", { Skin = Color3.fromRGB(141, 85, 36), Shirt = Color3.fromRGB(200, 30, 35), Pants = Color3.fromRGB(30, 30, 35), Outfit = { Hat = "Cap", HatColor = Color3.fromRGB(30, 30, 35) } }, Vector3.new(0, 0, -13.5), 0)
	for i, item in InteriorData.Types.Gym.Items do
		itemStand("Gym", item, Vector3.new(-6 + i * 4, 0.6, -19.5), Color3.fromRGB(255, 80, 60))
	end
end

BUILD.Hotel = function()
	local W, D = ROOM.W, ROOM.D
	shell(Color3.fromRGB(240, 236, 228), Enum.Material.Marble, Color3.fromRGB(200, 180, 150), Enum.Material.Plaster, 22)
	titleSign("LONE STAR GRAND HOTEL", Color3.fromRGB(235, 190, 70), Color3.fromRGB(30, 30, 35))
	-- Medallion floor and a grand chandelier
	cyl("MedallionRing", 18, 0.06, Vector3.new(0, 0.03, -4), Color3.fromRGB(235, 190, 70), Enum.Material.Metal)
	cyl("Medallion", 17, 0.07, Vector3.new(0, 0.04, -4), Color3.fromRGB(30, 30, 35), Enum.Material.Marble)
	cyl("ChandelierChain", 0.3, 4, Vector3.new(0, 20, -4), Color3.fromRGB(235, 190, 70), Enum.Material.Metal)
	for tier = 0, 2 do
		local radius = 5.5 - tier * 1.6
		for n = 0, 11 - tier * 3 do
			local angle = n / (12 - tier * 3) * math.pi * 2
			P("Crystal", Vector3.new(0.5, 1.6, 0.5), Vector3.new(math.cos(angle) * radius, 15.5 + tier * 1.6, -4 + math.sin(angle) * radius), Color3.fromRGB(255, 248, 225), Enum.Material.Neon)
		end
	end
	pointLight(Vector3.new(0, 15, -4), Color3.fromRGB(255, 235, 190), 50, 1.6)
	-- Columns
	for _, sx in { -1, 1 } do
		for _, z in { -14, 4 } do
			P("Column", Vector3.new(2.6, 22, 2.6), Vector3.new(sx * 14, 11, z), Color3.fromRGB(250, 246, 236), Enum.Material.Marble)
			P("ColumnBase", Vector3.new(3.2, 0.8, 3.2), Vector3.new(sx * 14, 0.4, z), Color3.fromRGB(235, 190, 70), Enum.Material.Metal)
		end
	end
	-- Front desk with a key wall behind it
	P("FrontDesk", Vector3.new(18, 3.8, 3), Vector3.new(0, 1.9, D / 2 - 7), Color3.fromRGB(70, 45, 30), Enum.Material.Wood)
	P("FrontDeskTop", Vector3.new(18.4, 0.3, 3.4), Vector3.new(0, 3.95, D / 2 - 7), Color3.fromRGB(240, 238, 232), Enum.Material.Marble)
	P("KeyWall", Vector3.new(14, 6, 0.4), Vector3.new(0, 7, D / 2 - 0.4), Color3.fromRGB(90, 60, 38), Enum.Material.Wood)
	for row = 0, 2 do
		for k = 0, 9 do
			P("KeySlot", Vector3.new(0.9, 0.9, 0.1), Vector3.new(-5.4 + k * 1.2, 5.2 + row * 1.6, D / 2 - 0.65), Color3.fromRGB(235, 190, 70), Enum.Material.Metal)
		end
	end
	P("DeskBell", Vector3.new(0.6, 0.4, 0.6), Vector3.new(3, 4.3, D / 2 - 7.6), Color3.fromRGB(235, 190, 70), Enum.Material.Metal)
	clerk("Mr. Beaumont", { Skin = Color3.fromRGB(255, 205, 160), Shirt = Color3.fromRGB(30, 30, 40), Pants = Color3.fromRGB(30, 30, 40), Outfit = { Hair = Color3.fromRGB(200, 200, 200), Glasses = true } }, Vector3.new(0, 0, D / 2 - 4), 0)
	-- Lobby lounge: sofas, coffee tables, piano, plants
	furn("Couch", -22, -10, math.rad(90))
	furn("Couch", -22, 2, math.rad(90))
	furn("CoffeeTable", -14, -4)
	furn("Rug", -16, -4)
	furn("Piano", 20, 10, math.pi)
	furn("Couch", 22, -12, math.rad(-90))
	furn("Lamp", 26, -4)
	for _, spot in { { -28, -22 }, { 28, -22 }, { -28, 20 }, { 28, 20 } } do
		furn("Cactus", spot[1], spot[2])
	end
	-- Elevators on the side walls
	for _, z in { -6, 6 } do
		P("ElevatorDoor", Vector3.new(0.4, 10, 6), Vector3.new(W / 2 - 0.3, 5, z + 10), Color3.fromRGB(235, 190, 70), Enum.Material.Metal)
	end
	-- Luggage cart and a bellhop
	P("CartBase", Vector3.new(4, 0.3, 2.4), Vector3.new(8, 1.2, -16), Color3.fromRGB(235, 190, 70), Enum.Material.Metal)
	for _, dx in { -1.8, 1.8 } do
		P("CartPole", Vector3.new(0.2, 6, 0.2), Vector3.new(8 + dx, 4.2, -16), Color3.fromRGB(235, 190, 70), Enum.Material.Metal)
	end
	P("CartTop", Vector3.new(4, 0.2, 0.3), Vector3.new(8, 7.2, -16), Color3.fromRGB(235, 190, 70), Enum.Material.Metal)
	for k, color in { Color3.fromRGB(120, 40, 40), Color3.fromRGB(40, 60, 120), Color3.fromRGB(60, 60, 60) } do
		P("Suitcase", Vector3.new(2.6, 2 - k * 0.3, 1.2), Vector3.new(8, 1.4 + k * 1.6, -16), color, Enum.Material.Leather)
	end
	BusinessModels.Person(parent, CFrame.new(origin + Vector3.new(4, 0, -16)), { Shirt = Color3.fromRGB(150, 25, 35), Pants = Color3.fromRGB(30, 30, 35), Hat = Color3.fromRGB(150, 25, 35), Name = "Bellhop" })
	for i, item in InteriorData.Types.Hotel.Items do
		itemStand("Hotel", item, Vector3.new(-6 + i * 4, 0.6, D / 2 - 11), Color3.fromRGB(235, 190, 70))
	end
end

BUILD.Cinema = function()
	local W, D = ROOM.W, ROOM.D
	shell(Color3.fromRGB(60, 20, 30), Enum.Material.Carpet, Color3.fromRGB(35, 20, 30), Enum.Material.Fabric, 20)
	-- Concession lobby at the front
	P("Concession", Vector3.new(18, 3.6, 3), Vector3.new(-12, 1.8, -12), Color3.fromRGB(180, 30, 40), Enum.Material.SmoothPlastic)
	P("ConcessionTop", Vector3.new(18.4, 0.3, 3.4), Vector3.new(-12, 3.75, -12), Color3.fromRGB(240, 238, 232), Enum.Material.Marble)
	P("PopcornMachine", Vector3.new(3, 4, 2.4), Vector3.new(-18, 5.9, -12), Color3.fromRGB(220, 40, 40), Enum.Material.Metal)
	P("PopcornGlass", Vector3.new(2.8, 2.8, 2.2), Vector3.new(-18, 6, -12), Color3.fromRGB(255, 240, 180), Enum.Material.Neon, { Transparency = 0.3 })
	local menu = P("ConcessionMenu", Vector3.new(16, 3, 0.3), Vector3.new(-12, 10, -9.6), Color3.fromRGB(20, 20, 24))
	textSign(menu, Enum.NormalId.Back, "POPCORN  SODA  CANDY  NACHOS", Color3.fromRGB(255, 220, 90))
	register(Vector3.new(-8, 4.35, -12), "Cinema")
	clerk("Tommy", { Skin = Color3.fromRGB(224, 172, 105), Shirt = Color3.fromRGB(180, 30, 40), Pants = Color3.fromRGB(30, 30, 35), Outfit = { Hat = "Cap", HatColor = Color3.fromRGB(180, 30, 40) } }, Vector3.new(-12, 0, -9), math.pi)
	for i, item in InteriorData.Types.Cinema.Items do
		itemStand("Cinema", item, Vector3.new(-16 + i * 4, 0.6, -18), Color3.fromRGB(255, 200, 60))
	end
	-- Movie posters on the front wall
	for k, color in { Color3.fromRGB(200, 60, 40), Color3.fromRGB(40, 90, 180), Color3.fromRGB(240, 190, 60), Color3.fromRGB(60, 150, 90) } do
		local poster = P("Poster", Vector3.new(4, 6, 0.2), Vector3.new(8 + (k - 1) * 5.5, 7, -D / 2 + 0.2), color)
		textSign(poster, Enum.NormalId.Back, ({ "LONE STAR\nHEIST", "TRINITY\nDRIFT", "BIG D\nBLUES", "HIGHLAND\nHEARTS" })[k], Color3.fromRGB(255, 255, 255), Enum.Font.Bangers)
		P("PosterLight", Vector3.new(4.4, 0.2, 0.3), Vector3.new(8 + (k - 1) * 5.5, 10.3, -D / 2 + 0.4), Color3.fromRGB(255, 240, 200), Enum.Material.Neon)
	end
	-- The auditorium: a big glowing screen and rows of seats you can sit in
	P("ScreenFrame", Vector3.new(44, 14, 0.4), Vector3.new(0, 10, D / 2 - 0.4), Color3.fromRGB(15, 15, 18))
	local screen = P("Screen", Vector3.new(42, 12, 0.2), Vector3.new(0, 10, D / 2 - 0.65), Color3.fromRGB(120, 170, 255), Enum.Material.Neon)
	textSign(screen, Enum.NormalId.Front, "NOW SHOWING: DALLAS EMPIRE", Color3.fromRGB(255, 255, 255), Enum.Font.Bangers)
	for row = 0, 3 do
		local z = D / 2 - 16 - row * 4.5
		local y = row * 0.9
		if row > 0 then
			P("Riser", Vector3.new(44, y, 4.5), Vector3.new(0, y / 2, z), Color3.fromRGB(50, 15, 25), Enum.Material.Carpet)
		end
		for k = 0, 8 do
			local x = -18 + k * 4.5
			seat(Vector3.new(x, y + 1.3, z), Color3.fromRGB(170, 25, 40), math.pi)
			P("SeatBack", Vector3.new(2.8, 2.6, 0.5), Vector3.new(x, y + 2.6, z - 1.5), Color3.fromRGB(150, 20, 35), Enum.Material.Fabric)
		end
	end
	for _, sx in { -1, 1 } do
		P("AisleGlow", Vector3.new(0.3, 0.2, 30), Vector3.new(sx * 24, 0.15, 6), Color3.fromRGB(255, 80, 120), Enum.Material.Neon)
	end
	pointLight(Vector3.new(0, 18, 0), Color3.fromRGB(120, 100, 180), 30, 0.6)
end

BUILD.Arcade = function()
	local W, D = ROOM.W, ROOM.D
	shell(Color3.fromRGB(25, 20, 45), Enum.Material.Carpet, Color3.fromRGB(40, 25, 70), Enum.Material.SmoothPlastic)
	titleSign("PIXEL PALACE", Color3.fromRGB(0, 230, 255), Color3.fromRGB(20, 15, 35))
	local neon = { Color3.fromRGB(0, 230, 255), Color3.fromRGB(255, 60, 200), Color3.fromRGB(120, 255, 120), Color3.fromRGB(255, 200, 60) }
	for k = 0, 7 do
		P("FloorNeon", Vector3.new(0.3, 0.05, D - 4), Vector3.new(-28 + k * 8, 0.03, 0), neon[k % #neon + 1], Enum.Material.Neon)
	end
	-- Rows of arcade cabinets
	for row = 0, 1 do
		for k = 0, 6 do
			local x = -21 + k * 7
			local z = -6 + row * 12
			local facing = if row == 0 then 0 else math.pi
			local cf = CFrame.new(x, 0, z) * CFrame.Angles(0, facing, 0)
			P("Cabinet", Vector3.new(2.6, 6, 2.2), cf * CFrame.new(0, 3, 0), Color3.fromRGB(20, 20, 28))
			P("CabinetScreen", Vector3.new(2, 1.6, 0.1), cf * CFrame.new(0, 4.5, -1.12) * CFrame.Angles(math.rad(-10), 0, 0), neon[(k + row) % #neon + 1], Enum.Material.Neon)
			P("CabinetMarquee", Vector3.new(2.6, 0.8, 2.2), cf * CFrame.new(0, 6.4, 0), neon[(k + row + 1) % #neon + 1], Enum.Material.Neon)
			P("ControlPanel", Vector3.new(2.6, 0.3, 1), cf * CFrame.new(0, 3.3, -1.4) * CFrame.Angles(math.rad(15), 0, 0), Color3.fromRGB(60, 60, 70))
		end
	end
	-- Claw machines, air hockey and a racing game
	for k = 0, 2 do
		local x = -W / 2 + 4
		local z = -16 + k * 5
		P("ClawBase", Vector3.new(3.4, 3, 3.4), Vector3.new(x, 1.5, z), neon[k + 1])
		P("ClawGlass", Vector3.new(3.4, 3.6, 3.4), Vector3.new(x, 4.8, z), Color3.fromRGB(200, 230, 255), Enum.Material.Glass, { Transparency = 0.6 })
		for p = 0, 3 do
			ball("Plushie", 0.9, Vector3.new(x - 0.8 + (p % 2) * 1.4, 3.5, z - 0.6 + math.floor(p / 2) * 1.2), neon[(p + k) % #neon + 1], Enum.Material.Fabric)
		end
	end
	P("AirHockey", Vector3.new(5, 3, 9), Vector3.new(18, 1.5, -18), Color3.fromRGB(30, 30, 40))
	P("AirHockeySurface", Vector3.new(4.6, 0.1, 8.6), Vector3.new(18, 3.05, -18), Color3.fromRGB(240, 240, 255), Enum.Material.Neon)
	for _, dz in { -3, 3 } do
		cyl("Paddle", 1, 0.4, Vector3.new(18, 3.3, -18 + dz), Color3.fromRGB(220, 30, 30))
	end
	for k = 0, 1 do
		local x = W / 2 - 5 - k * 6
		P("RacerSeat", Vector3.new(3, 2, 3.4), Vector3.new(x, 1, 18), Color3.fromRGB(20, 20, 24), Enum.Material.Leather)
		P("RacerScreen", Vector3.new(4, 3.4, 1), Vector3.new(x, 4.2, 14.6), Color3.fromRGB(20, 20, 28))
		P("RacerGlow", Vector3.new(3.4, 2.6, 0.1), Vector3.new(x, 4.2, 15.12), neon[k + 1], Enum.Material.Neon)
		P("RacerWheel", Vector3.new(0.2, 1.4, 1.4), CFrame.new(x, 3, 16) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(40, 40, 44), Enum.Material.Rubber, { Shape = Enum.PartType.Cylinder })
	end
	-- Prize counter with a wall of prizes
	P("PrizeCounter", Vector3.new(14, 3.6, 2.6), Vector3.new(-10, 1.8, D / 2 - 5), Color3.fromRGB(255, 60, 200))
	P("PrizeWall", Vector3.new(20, 8, 0.6), Vector3.new(-10, 7, D / 2 - 0.6), Color3.fromRGB(30, 20, 50))
	for k = 0, 11 do
		ball("Prize", 1.2, Vector3.new(-18 + (k % 6) * 3.2, 5 + math.floor(k / 6) * 3, D / 2 - 1.2), neon[k % #neon + 1], Enum.Material.Fabric)
	end
	register(Vector3.new(-5, 4.05, D / 2 - 5), "Arcade")
	clerk("Zee", { Skin = Color3.fromRGB(198, 134, 86), Shirt = Color3.fromRGB(0, 230, 255), Pants = Color3.fromRGB(30, 30, 35), Outfit = { Hair = Color3.fromRGB(255, 60, 200), Glasses = true } }, Vector3.new(-10, 0, D / 2 - 2.5), 0)
	for i, item in InteriorData.Types.Arcade.Items do
		itemStand("Arcade", item, Vector3.new(-12 + i * 4, 0.6, D / 2 - 9), Color3.fromRGB(0, 230, 255))
	end
	local glow = P("CeilingGlow", Vector3.new(W - 4, 0.2, D - 4), Vector3.new(0, ROOM.H - 0.2, 0), Color3.fromRGB(80, 60, 150), Enum.Material.Neon, { Transparency = 0.6 })
	local _ = glow
	pointLight(Vector3.new(0, ROOM.H - 2, 0), Color3.fromRGB(150, 110, 255), 40, 1)
end

----------------------------------------------------------------------
-- Entering and leaving
----------------------------------------------------------------------
local function setInside(player, typeName, storeName)
	player:SetAttribute("Interior", typeName)
	player:SetAttribute("InteriorStore", storeName)
	player:SetAttribute("Indoors", typeName ~= nil)
end

function InteriorService:EnterType(player, typeName, storeName)
	local room = rooms[typeName]
	local character = player.Character
	if not room or not character then
		return false
	end
	setInside(player, typeName, storeName or room.Title)
	character:PivotTo(room.Spawn)
	local info = InteriorData.Types[typeName]
	RemoteService:FireClient(player, "InteriorEntered", storeName or info.Title, typeName)
	GameEvents.Fire(player, "Enter_" .. typeName)
	if RESTAURANTS[typeName] then
		GameEvents.Fire(player, "Enter_Restaurant")
	end
	local line = info.Greeting[math.random(1, #info.Greeting)]
	task.delay(0.8, function()
		notify(player, info.Clerk .. ': "' .. line .. '"')
	end)
	return true
end

local function enterFromDoor(player, door, storeName, typeName)
	local root = rootOf(player)
	local humanoid = humanoidOf(player)
	if not root or not humanoid or humanoid.Health <= 0 or player:GetAttribute("Indoors") then
		return
	end
	if (root.Position - door.Position).Magnitude > Config.Interiors.UseDistance + 6 then
		return
	end
	if humanoid.SeatPart then
		notify(player, "Get out of the car first.")
		return
	end
	if WantedService:GetStars(player) > 0 then
		notify(player, "The doors are locked tight. Lose the cops first!")
		return
	end
	local out = Vector3.new(door:GetAttribute("OutX") or 0, 0, door:GetAttribute("OutZ") or 1)
	local outside = door.Position * Vector3.new(1, 0, 1) + Vector3.new(0, door.Position.Y - 0.8, 0) + out * 6
	returnSpots[player] = CFrame.lookAt(outside, outside + out)
	InteriorService:EnterType(player, typeName, storeName)
end

function InteriorService:Leave(player)
	local character = player.Character
	if not character then
		return
	end
	local spot = returnSpots[player] or CFrame.new(0, 5, 30)
	setInside(player, nil, nil)
	returnSpots[player] = nil
	character:PivotTo(spot + Vector3.new(0, 1, 0))
	RemoteService:FireClient(player, "InteriorEntered", nil, nil)
end

----------------------------------------------------------------------
-- Buying food
----------------------------------------------------------------------
local function priceOf(item)
	if item.Cold and WeatherService:Get() == "HeatWave" then
		return math.floor(item.Price / 2)
	end
	return item.Price
end

local function buy(player, typeName, item)
	if player:GetAttribute("Interior") ~= typeName then
		return
	end
	local now = os.clock()
	if lastBuy[player] and now - lastBuy[player] < 1 then
		return
	end
	lastBuy[player] = now
	local humanoid = humanoidOf(player)
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	local price = priceOf(item)
	if not EconomyService:RemoveCash(player, price, "Bought " .. item.Name) then
		notify(player, "You need " .. Format.Money(price) .. " for that.")
		return
	end
	GameEvents.Fire(player, "Eat")
	local extras = {}
	if item.Heal then
		humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + item.Heal)
	end
	if item.WellFed then
		local untilTime = math.max(player:GetAttribute("WellFedUntil") or 0, os.time()) + item.WellFed
		player:SetAttribute("WellFedUntil", math.min(untilTime, os.time() + 1800))
		table.insert(extras, "Well Fed: +10% job cash for " .. math.floor(item.WellFed / 60) .. " min")
	end
	if item.Rush then
		player:SetAttribute("RushUntil", os.time() + item.Rush)
		humanoid.WalkSpeed = WALK_SPEED * 1.3
		table.insert(extras, "Sugar Rush: faster for " .. item.Rush .. "s")
		task.delay(item.Rush + 0.5, function()
			if os.time() >= (player:GetAttribute("RushUntil") or 0) and humanoid.Parent then
				humanoid.WalkSpeed = WALK_SPEED
			end
		end)
	end
	notify(player, "Enjoy your " .. item.Name .. "! -" .. Format.Money(price) .. (if #extras > 0 then "  (" .. table.concat(extras, ", ") .. ")" else ""))
end

----------------------------------------------------------------------
-- Hooking up the city's shop doors
----------------------------------------------------------------------
----------------------------------------------------------------------
-- Storefront blade signs: every enterable store gets its own colors and a 3D icon
-- hanging out over the sidewalk, so each shop looks different from the street
----------------------------------------------------------------------
local STORE_LOOKS = {
	["Big D BBQ"] = { Color3.fromRGB(120, 40, 20), Color3.fromRGB(255, 140, 40), "flame" },
	["Hot Chicken Shack"] = { Color3.fromRGB(200, 40, 30), Color3.fromRGB(255, 220, 60), "drumstick" },
	["Wing Shack"] = { Color3.fromRGB(230, 120, 20), Color3.fromRGB(255, 255, 255), "drumstick" },
	["Taqueria El Sol"] = { Color3.fromRGB(30, 140, 90), Color3.fromRGB(255, 200, 40), "taco" },
	["Southside Fried Fish"] = { Color3.fromRGB(30, 80, 150), Color3.fromRGB(255, 220, 120), "fish" },
	["Reunion Diner"] = { Color3.fromRGB(190, 30, 50), Color3.fromRGB(240, 240, 240), "burger" },
	["Longhorn Grill"] = { Color3.fromRGB(80, 50, 30), Color3.fromRGB(240, 220, 180), "horns" },
	["Tex-Mex Express"] = { Color3.fromRGB(220, 90, 30), Color3.fromRGB(60, 160, 80), "taco" },
	["Pecan Street Pizza"] = { Color3.fromRGB(180, 30, 30), Color3.fromRGB(255, 210, 90), "pizza" },
	["Uptown Steakhouse"] = { Color3.fromRGB(40, 30, 30), Color3.fromRGB(235, 190, 70), "horns" },
	["Magnolia Bistro"] = { Color3.fromRGB(240, 235, 225), Color3.fromRGB(110, 140, 90), "flower" },
	["Mural Coffee Co."] = { Color3.fromRGB(90, 60, 40), Color3.fromRGB(240, 220, 190), "cup" },
	["Kolache Korner"] = { Color3.fromRGB(240, 200, 120), Color3.fromRGB(160, 60, 40), "donut" },
	["Lone Star Mart"] = { Color3.fromRGB(30, 90, 170), Color3.fromRGB(255, 255, 255), "star" },
	["Southside Market"] = { Color3.fromRGB(60, 140, 60), Color3.fromRGB(255, 255, 255), "star" },
	["Red River Pharmacy"] = { Color3.fromRGB(240, 240, 240), Color3.fromRGB(40, 170, 80), "cross" },
	["Fresh Cuts Barber"] = { Color3.fromRGB(30, 50, 120), Color3.fromRGB(200, 30, 40), "pole" },
	["Two-Step Tattoo"] = { Color3.fromRGB(20, 20, 24), Color3.fromRGB(230, 60, 90), "star" },
	["Bluebonnet Boutique"] = { Color3.fromRGB(70, 90, 180), Color3.fromRGB(255, 255, 255), "flower" },
	["McKinney Ave Jewelers"] = { Color3.fromRGB(20, 20, 26), Color3.fromRGB(150, 220, 255), "diamond" },
	["Cowtown Boots Co."] = { Color3.fromRGB(110, 70, 40), Color3.fromRGB(240, 200, 120), "boot" },
	["Ellum Vintage"] = { Color3.fromRGB(150, 90, 160), Color3.fromRGB(255, 230, 150), "star" },
	["Ellum Records"] = { Color3.fromRGB(20, 20, 24), Color3.fromRGB(230, 50, 60), "record" },
	["Golden Spur Spa"] = { Color3.fromRGB(80, 110, 80), Color3.fromRGB(235, 190, 70), "flower" },
	["Corner Laundromat"] = { Color3.fromRGB(240, 240, 240), Color3.fromRGB(40, 120, 190), "washer" },
	["Trinity Tires"] = { Color3.fromRGB(30, 30, 34), Color3.fromRGB(255, 200, 40), "tire" },
	["Iron Longhorn Gym"] = { Color3.fromRGB(20, 20, 24), Color3.fromRGB(255, 80, 60), "dumbbell" },
	["Uptown Fitness Club"] = { Color3.fromRGB(240, 240, 240), Color3.fromRGB(30, 140, 200), "dumbbell" },
	["Southside Boxing Gym"] = { Color3.fromRGB(150, 20, 30), Color3.fromRGB(255, 255, 255), "dumbbell" },
	["Lone Star Grand Hotel"] = { Color3.fromRGB(30, 30, 40), Color3.fromRGB(235, 190, 70), "star" },
	["The Crescent Hotel"] = { Color3.fromRGB(235, 228, 210), Color3.fromRGB(40, 60, 100), "star" },
	["Big D Cinema"] = { Color3.fromRGB(150, 20, 30), Color3.fromRGB(255, 220, 90), "film" },
	["Pixel Palace Arcade"] = { Color3.fromRGB(40, 25, 70), Color3.fromRGB(0, 230, 255), "joystick" },
	["Rattlesnake Lounge"] = { Color3.fromRGB(20, 40, 30), Color3.fromRGB(80, 255, 200), "note" },
	["The Blue Note Room"] = { Color3.fromRGB(20, 30, 80), Color3.fromRGB(120, 180, 255), "note" },
	["Live Music Hall"] = { Color3.fromRGB(60, 20, 60), Color3.fromRGB(255, 120, 220), "note" },
	["Neon Armadillo"] = { Color3.fromRGB(20, 20, 24), Color3.fromRGB(255, 80, 200), "note" },
	["Sky Lounge"] = { Color3.fromRGB(30, 40, 70), Color3.fromRGB(180, 200, 255), "note" },
	["Quick Cash Loans"] = { Color3.fromRGB(30, 110, 60), Color3.fromRGB(255, 230, 90), "dollar" },
}
local TYPE_LOOKS = {
	Mart = { Color3.fromRGB(30, 90, 170), Color3.fromRGB(255, 255, 255), "star" },
	Diner = { Color3.fromRGB(180, 40, 40), Color3.fromRGB(255, 220, 120), "burger" },
	Bank = { Color3.fromRGB(30, 60, 40), Color3.fromRGB(235, 190, 70), "dollar" },
	GunStore = { Color3.fromRGB(60, 50, 40), Color3.fromRGB(255, 120, 90), "star" },
	Lounge = { Color3.fromRGB(20, 20, 30), Color3.fromRGB(80, 255, 200), "note" },
	Realty = { Color3.fromRGB(20, 40, 90), Color3.fromRGB(240, 200, 90), "house" },
}

local function storefrontIcon(kind, at, accent, main)
	-- at(x, y, z, rx, ry, rz) builds a CFrame relative to the icon's center
	local function p(name, size, cframe, color, material, shape)
		local part = Instance.new("Part")
		part.Name = name
		part.Anchored = true
		part.CanCollide = false
		part.Size = size
		part.CFrame = cframe
		part.Color = color
		part.Material = material or Enum.Material.SmoothPlastic
		if shape then
			part.Shape = shape
		end
		part.Parent = parent
		return part
	end
	local CYL, BALL = Enum.PartType.Cylinder, Enum.PartType.Ball
	if kind == "pizza" then
		local slice = Instance.new("WedgePart")
		slice.Anchored = true
		slice.CanCollide = false
		slice.Size = Vector3.new(0.4, 3.4, 3)
		slice.CFrame = at(0, 0, 0) * CFrame.Angles(0, math.rad(90), 0)
		slice.Color = Color3.fromRGB(250, 200, 80)
		slice.Parent = parent
		p("Crust", Vector3.new(0.6, 0.6, 3.2), at(0, -1.7, 0), Color3.fromRGB(200, 140, 60))
		for k = 0, 2 do
			p("Pepperoni", Vector3.new(0.5, 0.6, 0.6), at(0.25, -0.8 + k * 0.6, -0.6 + (k % 2) * 0.9), Color3.fromRGB(190, 40, 30), nil, CYL)
		end
	elseif kind == "record" then
		p("Vinyl", Vector3.new(0.2, 3.4, 3.4), at(0, 0, 0), Color3.fromRGB(15, 15, 18), Enum.Material.SmoothPlastic, CYL)
		p("Label", Vector3.new(0.25, 1.2, 1.2), at(0, 0, 0), accent, nil, CYL)
	elseif kind == "boot" then
		p("BootShaft", Vector3.new(0.9, 2.4, 1.4), at(0, 0.4, 0.4), Color3.fromRGB(120, 70, 35), Enum.Material.Leather)
		p("BootFoot", Vector3.new(0.9, 0.9, 2.6), at(0, -1.2, -0.2), Color3.fromRGB(120, 70, 35), Enum.Material.Leather)
		p("BootStitch", Vector3.new(0.95, 0.2, 1.4), at(0, 1, 0.4), accent, Enum.Material.Neon)
	elseif kind == "diamond" then
		p("Diamond", Vector3.new(1.8, 1.8, 1.8), at(0, 0, 0) * CFrame.Angles(math.rad(45), 0, math.rad(45)), Color3.fromRGB(170, 230, 255), Enum.Material.Neon)
	elseif kind == "tire" then
		p("Tire", Vector3.new(1.2, 3.2, 3.2), at(0, 0, 0), Color3.fromRGB(25, 25, 25), Enum.Material.Rubber, CYL)
		p("Rim", Vector3.new(1.3, 1.6, 1.6), at(0, 0, 0), Color3.fromRGB(200, 200, 205), Enum.Material.Metal, CYL)
	elseif kind == "dumbbell" then
		p("Bar", Vector3.new(0.4, 0.4, 3.4), at(0, 0, 0), Color3.fromRGB(200, 200, 205), Enum.Material.Metal)
		for _, z in { -1.4, 1.4 } do
			p("Weight", Vector3.new(0.7, 1.8, 1.8), at(0, 0, z) * CFrame.Angles(0, math.rad(90), 0), accent, Enum.Material.Metal, CYL)
		end
	elseif kind == "joystick" then
		p("StickBase", Vector3.new(1.6, 0.6, 2), at(0, -1, 0), Color3.fromRGB(30, 30, 36))
		p("Stick", Vector3.new(0.3, 1.6, 0.3), at(0, 0, 0), Color3.fromRGB(40, 40, 44))
		p("StickBall", Vector3.new(1, 1, 1), at(0, 0.9, 0), Color3.fromRGB(230, 30, 30), Enum.Material.Neon, BALL)
	elseif kind == "film" then
		p("Reel", Vector3.new(0.4, 3.2, 3.2), at(0, 0, 0), Color3.fromRGB(60, 60, 66), Enum.Material.Metal, CYL)
		for k = 0, 4 do
			local angle = k / 5 * math.pi * 2
			p("ReelHole", Vector3.new(0.45, 0.8, 0.8), at(0, math.cos(angle) * 0.9, math.sin(angle) * 0.9), Color3.fromRGB(20, 20, 22), nil, CYL)
		end
	elseif kind == "washer" then
		p("Washer", Vector3.new(0.8, 2.6, 2.4), at(0, 0, 0), Color3.fromRGB(245, 245, 245))
		p("WasherDoor", Vector3.new(0.85, 1.5, 1.5), at(0, -0.2, 0), Color3.fromRGB(120, 190, 240), Enum.Material.Glass, CYL)
	elseif kind == "cup" then
		p("Cup", Vector3.new(2.4, 1.8, 1.8), at(0, 0, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(245, 245, 240), nil, CYL)
		p("Sleeve", Vector3.new(0.9, 1.9, 1.9), at(0, -0.1, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(140, 90, 50), Enum.Material.Cardboard, CYL)
		p("Steam", Vector3.new(0.8, 0.8, 0.8), at(0, 1.8, 0), Color3.fromRGB(255, 255, 255), Enum.Material.Neon, BALL).Transparency = 0.4
	elseif kind == "taco" then
		p("Shell", Vector3.new(0.5, 3, 3), at(0, 0, 0), Color3.fromRGB(240, 190, 80), nil, CYL)
		p("Filling", Vector3.new(0.4, 2.4, 0.8), at(0, 0.9, 0), Color3.fromRGB(80, 170, 60))
		p("Tomato", Vector3.new(0.45, 1.6, 0.5), at(0, 1.2, 0.4), Color3.fromRGB(220, 50, 40))
	elseif kind == "burger" then
		p("Bun", Vector3.new(0.9, 2.6, 2.6), at(0, -0.6, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(220, 160, 80), nil, CYL)
		p("Patty", Vector3.new(0.5, 2.8, 2.8), at(0, 0, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(100, 55, 35), nil, CYL)
		p("Lettuce", Vector3.new(0.2, 3, 3), at(0, 0.3, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(90, 180, 70), nil, CYL)
		p("BunTop", Vector3.new(2.6, 2.6, 2.6), at(0, 0.6, 0), Color3.fromRGB(225, 165, 85), nil, BALL)
	elseif kind == "drumstick" then
		p("Meat", Vector3.new(2, 2, 2), at(0, 0.4, 0), Color3.fromRGB(190, 110, 40), nil, BALL)
		p("Bone", Vector3.new(0.4, 1.6, 0.4), at(0, -1.2, 0), Color3.fromRGB(245, 240, 225))
	elseif kind == "fish" then
		p("FishBody", Vector3.new(0.8, 1.4, 3), at(0, 0, 0), accent)
		local tail = Instance.new("WedgePart")
		tail.Anchored = true
		tail.CanCollide = false
		tail.Size = Vector3.new(0.4, 1.6, 1.2)
		tail.CFrame = at(0, 0, 2)
		tail.Color = accent
		tail.Parent = parent
	elseif kind == "flame" then
		p("Flame", Vector3.new(1.8, 1.8, 1.8), at(0, -0.4, 0), Color3.fromRGB(255, 120, 30), Enum.Material.Neon, BALL)
		p("FlameTip", Vector3.new(1, 1, 1), at(0, 0.8, 0), Color3.fromRGB(255, 220, 60), Enum.Material.Neon, BALL)
	elseif kind == "horns" then
		p("Skull", Vector3.new(1, 1.4, 1.2), at(0, 0, 0), Color3.fromRGB(240, 235, 220))
		p("Horns", Vector3.new(0.4, 0.4, 4), at(0, 0.6, 0), Color3.fromRGB(235, 225, 200))
	elseif kind == "flower" then
		for k = 0, 4 do
			local angle = k / 5 * math.pi * 2
			p("Petal", Vector3.new(0.9, 0.9, 0.9), at(0, math.cos(angle) * 0.8, math.sin(angle) * 0.8), accent, nil, BALL)
		end
		p("FlowerCenter", Vector3.new(0.8, 0.8, 0.8), at(0, 0, 0), Color3.fromRGB(250, 210, 60), Enum.Material.Neon, BALL)
	elseif kind == "donut" then
		p("Donut", Vector3.new(0.8, 2.6, 2.6), at(0, 0, 0), Color3.fromRGB(220, 160, 90), nil, CYL)
		p("Frosting", Vector3.new(0.85, 2.2, 2.2), at(0, 0, 0), Color3.fromRGB(240, 130, 180), nil, CYL)
		p("Hole", Vector3.new(0.9, 0.8, 0.8), at(0, 0, 0), main, nil, CYL)
	elseif kind == "cross" then
		p("CrossV", Vector3.new(0.5, 2.8, 0.9), at(0, 0, 0), accent, Enum.Material.Neon)
		p("CrossH", Vector3.new(0.5, 0.9, 2.8), at(0, 0, 0), accent, Enum.Material.Neon)
	elseif kind == "pole" then
		for k = 0, 5 do
			p("PoleStripe", Vector3.new(0.5, 1.4, 1.4), at(0, -1.25 + k * 0.5, 0) * CFrame.Angles(0, 0, math.rad(90)), ({ Color3.fromRGB(200, 30, 40), Color3.fromRGB(245, 245, 245), Color3.fromRGB(30, 60, 150) })[k % 3 + 1], nil, CYL)
		end
	elseif kind == "dollar" or kind == "note" or kind == "star" or kind == "house" then
		local glyph = p("Glyph", Vector3.new(0.3, 2.6, 2.6), at(0, 0, 0), main)
		glyph.Transparency = 1
		for _, face in { Enum.NormalId.Left, Enum.NormalId.Right } do
			local gui = Instance.new("SurfaceGui")
			gui.Face = face
			gui.LightInfluence = 0
			gui.Parent = glyph
			local text = Instance.new("TextLabel")
			text.Size = UDim2.fromScale(1, 1)
			text.BackgroundTransparency = 1
			text.Text = ({ dollar = "$", note = "♪", star = "★", house = "⌂" })[kind]
			text.TextColor3 = accent
			text.Font = Enum.Font.GothamBlack
			text.TextScaled = true
			text.Parent = gui
		end
	end
end

local function storefrontSign(door, storeName, typeName)
	local look = STORE_LOOKS[storeName] or TYPE_LOOKS[typeName]
	if not look then
		return
	end
	local main, accent, icon = look[1], look[2], look[3]
	local out = Vector3.new(door:GetAttribute("OutX") or 0, 0, door:GetAttribute("OutZ") or 1)
	if out.Magnitude < 0.5 then
		out = Vector3.new(0, 0, 1)
	end
	out = out.Unit
	local side = Vector3.new(-out.Z, 0, out.X)
	local anchor = Vector3.new(door.Position.X, door.Position.Y - door.Size.Y / 2, door.Position.Z) - side * 5.5
	-- The blade sign sticks out from the wall, so it can be read from up and down the street
	local frame = CFrame.fromMatrix(anchor + out * 2.2 + Vector3.new(0, 11.5, 0), out, Vector3.new(0, 1, 0))
	local savedParent = parent
	parent = door.Parent
	local function part(name, size, cframe, color, material)
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide = false
		p.Size = size
		p.CFrame = cframe
		p.Color = color
		p.Material = material or Enum.Material.SmoothPlastic
		p.Parent = parent
		return p
	end
	part("BladeBracket", Vector3.new(4, 0.3, 0.3), frame * CFrame.new(0, 3.4, 0), Color3.fromRGB(40, 40, 45), Enum.Material.Metal)
	local blade = part("BladeSign", Vector3.new(3.2, 5.4, 0.4), frame * CFrame.new(0.4, 0.4, 0), main)
	part("BladeTrim", Vector3.new(3.4, 5.6, 0.3), frame * CFrame.new(0.4, 0.4, 0), accent, Enum.Material.Neon)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		gui.LightInfluence = 0
		gui.Parent = blade
		local text = Instance.new("TextLabel")
		text.Size = UDim2.fromScale(1, 1)
		text.BackgroundTransparency = 1
		text.Text = string.gsub(string.upper(storeName), " ", "\n")
		text.TextColor3 = accent
		text.Font = Enum.Font.GothamBlack
		text.TextScaled = true
		text.Parent = gui
	end
	-- 3D icon on top of the blade sign
	local iconCenter = frame * CFrame.new(0.4, 5.3, 0)
	storefrontIcon(icon, function(x, y, z)
		-- icons are built with X = across the street-facing direction
		return iconCenter * CFrame.fromMatrix(Vector3.zero, Vector3.new(0, 0, 1), Vector3.new(0, 1, 0)) * CFrame.new(x, y, z)
	end, accent, main)
	-- A matching awning stripe and two planters by the door
	local base = Vector3.new(door.Position.X, door.Position.Y - door.Size.Y / 2, door.Position.Z)
	for _, s in { -1, 1 } do
		local pot = part("DoorPlanter", Vector3.new(1.8, 1.6, 1.8), CFrame.new(base + out * 1.6 + side * (s * 4.2) + Vector3.new(0, 0.8, 0)), main, Enum.Material.Concrete)
		pot.CanCollide = true
		local bush = part("DoorBush", Vector3.new(2, 2, 2), CFrame.new(base + out * 1.6 + side * (s * 4.2) + Vector3.new(0, 2.4, 0)), Color3.fromRGB(70, 140, 60), Enum.Material.Grass)
		bush.Shape = Enum.PartType.Ball
	end
	parent = savedParent
end

local function markDoor(door, storeName, typeName)
	local ok, err = pcall(storefrontSign, door, storeName, typeName)
	if not ok then
		warn("[InteriorService] storefront sign failed for " .. tostring(storeName) .. ": " .. tostring(err))
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Enter"
	prompt.ObjectText = storeName
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.Parent = door
	prompt.Triggered:Connect(function(player)
		enterFromDoor(player, door, storeName, typeName)
	end)

	-- Floating label so players can tell which doors open
	local tag = Instance.new("BillboardGui")
	local important = typeName == "GunStore" or typeName == "Bank" or typeName == "Realty"
	tag.Size = UDim2.fromOffset(if important then 260 else 150, 34)
	tag.StudsOffset = Vector3.new(0, 6, 0)
	tag.MaxDistance = if important then 260 else 60
	tag.Parent = door
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextStrokeTransparency = 0.3
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.TextColor3 = ({ GunStore = Color3.fromRGB(255, 120, 90), Bank = Color3.fromRGB(240, 200, 90), Mart = Color3.fromRGB(120, 220, 255), Diner = Color3.fromRGB(255, 200, 120), Lounge = Color3.fromRGB(80, 255, 200), Realty = Color3.fromRGB(240, 200, 90), Barber = Color3.fromRGB(255, 120, 120), Boutique = Color3.fromRGB(170, 180, 255), Spa = Color3.fromRGB(170, 230, 170), Laundromat = Color3.fromRGB(150, 210, 255), AutoShop = Color3.fromRGB(255, 200, 40), Gym = Color3.fromRGB(255, 90, 70), Hotel = Color3.fromRGB(240, 200, 90), Cinema = Color3.fromRGB(255, 120, 140), Arcade = Color3.fromRGB(0, 230, 255) })[typeName] or Color3.new(1, 1, 1)
	label.Text = ({ GunStore = "🔫 GUN STORE", Bank = "🏦 BANK", Mart = "🛒 OPEN", Diner = "🍖 OPEN", Lounge = "🎵 OPEN", Realty = "🏠 HOMES FOR SALE", Barber = "💈 OPEN", Boutique = "👢 OPEN", Spa = "🌿 OPEN", Laundromat = "🧺 OPEN", AutoShop = "🔧 OPEN", Gym = "🥊 GYM", Hotel = "🛎 HOTEL", Cinema = "🎬 MOVIES", Arcade = "🕹 ARCADE" })[typeName] or "OPEN"
	label.Parent = tag
end

-- Every shop door in the city (the generated map plus the landmark buildings)
local function allDoors()
	local doors = {}
	for _, name in { "Map", "Landmarks" } do
		local root = workspace:FindFirstChild(name)
		if root then
			for _, part in root:GetDescendants() do
				if part:IsA("BasePart") and part.Name == "Door" then
					table.insert(doors, part)
				end
			end
		end
	end
	return doors
end

local function hookDoors()
	local counts = {}
	local spares = {} -- [district] = a door with no interior, we can re-sign it if a must-have store is missing
	for _, door in allDoors() do
		local storeName = door:GetAttribute("StoreName")
		local typeName = storeName and InteriorData.TypeFor(storeName)
		if typeName then
			markDoor(door, storeName, typeName)
			counts[typeName] = (counts[typeName] or 0) + 1
		elseif storeName then
			local district = door:GetAttribute("District")
			if district and not spares[district] then
				spares[district] = door
			end
		end
	end
	-- Make sure the city always has at least one gun store and one realty office
	for _, need in { { "GunStore", "Lone Star Outfitters", "Southside" }, { "Realty", "Lone Star Luxury", "Uptown" } } do
		local typeName, newName, district = need[1], need[2], need[3]
		local spare = spares[district]
		if not counts[typeName] and spare then
			local oldName = spare:GetAttribute("StoreName")
			spare:SetAttribute("StoreName", newName)
			local sign = spare.Parent:FindFirstChild("Sign_" .. oldName)
			local gui = sign and sign:FindFirstChildWhichIsA("SurfaceGui")
			local label = gui and gui:FindFirstChildOfClass("TextLabel")
			if label then
				label.Text = newName
			end
			markDoor(spare, newName, typeName)
			counts[typeName] = 1
		end
	end
	return counts
end

-- The nearest door of a type (used by DevService teleports and future waypoints)
function InteriorService:FindDoor(typeName, near)
	local best, bestDistance = nil, math.huge
	for _, door in allDoors() do
		do
			local storeName = door:GetAttribute("StoreName")
			if storeName and InteriorData.TypeFor(storeName) == typeName then
				local distance = (door.Position - (near or Vector3.zero)).Magnitude
				if distance < bestDistance then
					best, bestDistance = door, distance
				end
			end
		end
	end
	return best
end

----------------------------------------------------------------------
-- THEMED RESTAURANTS (bigger rooms, see InteriorData Room sizes)
-- Each food store's look matches what it is: a taco shop is a Mexican taqueria, etc.
----------------------------------------------------------------------
local function menuBoard(typeName, where, color, font, title)
	local lines = {}
	for _, item in InteriorData.Types[typeName].Items do
		table.insert(lines, item.Name .. "  " .. Format.Money(item.Price))
	end
	local board = P("MenuBoard", Vector3.new(14, 7, 0.3), where, Color3.fromRGB(25, 25, 25), Enum.Material.Slate)
	textSign(board, Enum.NormalId.Front, (title or "~ MENU ~") .. "\n" .. table.concat(lines, "\n"), color, font or Enum.Font.Arcade)
	return board
end

local function storeTitle(text, where, bg, color, font)
	local sign = P("StoreTitle", Vector3.new(26, 3.4, 0.4), where, bg)
	textSign(sign, Enum.NormalId.Front, text, color, font)
	return sign
end

local function standsRow(typeName, x0, z, color)
	for i, item in InteriorData.Types[typeName].Items do
		itemStand(typeName, item, Vector3.new(x0 + (i - 1) * 4, 0.6, z), color)
	end
end

-- Strings of little flags across the ceiling (papel picado, bunting)
local function bunting(y, z, width, colors)
	P("BuntingString", Vector3.new(width, 0.08, 0.08), Vector3.new(0, y, z), Color3.fromRGB(240, 240, 240))
	for x = -width / 2 + 1, width / 2 - 1, 2 do
		local flag = P("Flag", Vector3.new(1.4, 1.6, 0.05), Vector3.new(x, y - 0.9, z), colors[(math.floor(x / 2) % #colors) + 1], Enum.Material.Fabric)
		flag.CanCollide = false
	end
end

local function cafeTable(spot, top, chair, round)
	if round then
		cyl("Table", 4, 0.3, spot + Vector3.new(0, 3, 0), top, Enum.Material.Wood)
	else
		P("Table", Vector3.new(4.5, 0.3, 3.5), spot + Vector3.new(0, 3, 0), top, Enum.Material.Wood)
	end
	cyl("TablePost", 0.5, 3, spot + Vector3.new(0, 1.5, 0), Color3.fromRGB(50, 50, 55), Enum.Material.Metal)
	for a = 0, 3 do
		local angle = a * math.pi / 2
		seat(spot + Vector3.new(math.cos(angle) * 3, 1.5, math.sin(angle) * 3), chair, math.pi / 2 - angle)
	end
end

-- Mexican taqueria: talavera tiles, papel picado, pinatas, a spinning al pastor trompo, salsa bar
BUILD.Taqueria = function(rng)
	local W, D, H = ROOM.W, ROOM.D, ROOM.H
	shell(Color3.fromRGB(190, 110, 70), Enum.Material.Slate, Color3.fromRGB(235, 170, 90), Enum.Material.Plaster, H)
	-- Talavera tile floor pattern
	for x = -W / 2 + 4, W / 2 - 4, 8 do
		for z = -D / 2 + 4, D / 2 - 4, 8 do
			P("Talavera", Vector3.new(3.4, 0.05, 3.4), CFrame.new(x, 0.03, z) * CFrame.Angles(0, math.rad(45), 0), if (x + z) % 16 == 0 then Color3.fromRGB(30, 80, 170) else Color3.fromRGB(240, 235, 220), Enum.Material.SmoothPlastic)
		end
	end
	-- Painted wall bands and arches
	P("WallBand", Vector3.new(W, 1.2, 0.3), Vector3.new(0, 5, D / 2 - 0.1), Color3.fromRGB(30, 130, 110), Enum.Material.SmoothPlastic)
	for _, sx in { -1, 1 } do
		P("WallBand", Vector3.new(0.3, 1.2, D), Vector3.new(sx * (W / 2 - 0.1), 5, 0), Color3.fromRGB(30, 130, 110), Enum.Material.SmoothPlastic)
		for z = -D / 2 + 10, D / 2 - 10, 12 do
			P("Arch", Vector3.new(0.4, 9, 6), Vector3.new(sx * (W / 2 - 0.15), 7, z), Color3.fromRGB(200, 120, 60), Enum.Material.Brick)
			P("ArchInside", Vector3.new(0.45, 7, 4), Vector3.new(sx * (W / 2 - 0.2), 6.5, z), Color3.fromRGB(250, 210, 140), Enum.Material.Plaster)
		end
	end
	-- Sunset mural with cactus on the back wall
	local mural = P("Mural", Vector3.new(30, 9, 0.2), Vector3.new(-18, 11, D / 2 - 0.15), Color3.new(1, 1, 1))
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.Parent = mural
	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BorderSizePixel = 0
	bg.BackgroundColor3 = Color3.new(1, 1, 1)
	bg.Parent = gui
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 120, 60)), ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 200, 90)), ColorSequenceKeypoint.new(1, Color3.fromRGB(240, 90, 120)) })
	gradient.Rotation = 90
	gradient.Parent = bg
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 0.5)
	text.Position = UDim2.fromScale(0, 0.25)
	text.BackgroundTransparency = 1
	text.Text = "¡VIVA LOS TACOS!"
	text.TextColor3 = Color3.fromRGB(255, 255, 255)
	text.TextStrokeTransparency = 0
	text.Font = Enum.Font.Bangers
	text.TextScaled = true
	text.Parent = bg
	for _, x in { -30, -8 } do
		P("CactusArt", Vector3.new(1.6, 6, 0.2), Vector3.new(x, 9, D / 2 - 0.3), Color3.fromRGB(60, 140, 70))
		P("CactusArm", Vector3.new(3, 0.9, 0.2), Vector3.new(x + 1, 10, D / 2 - 0.3), Color3.fromRGB(60, 140, 70))
	end
	storeTitle("TAQUERIA", Vector3.new(14, H - 3, D / 2 - 0.25), Color3.fromRGB(30, 130, 110), Color3.fromRGB(255, 230, 120), Enum.Font.Bangers)
	-- Papel picado across the ceiling, pinatas hanging
	local picado = { Color3.fromRGB(240, 60, 120), Color3.fromRGB(255, 190, 40), Color3.fromRGB(60, 180, 230), Color3.fromRGB(120, 210, 90), Color3.fromRGB(170, 90, 220), Color3.fromRGB(255, 120, 40) }
	for z = -D / 2 + 8, D / 2 - 8, 8 do
		bunting(H - 2, z, W - 4, picado)
	end
	for _, spot in { Vector3.new(-20, H - 5, -6), Vector3.new(4, H - 5, 6), Vector3.new(24, H - 5, -14) } do
		P("PinataRope", Vector3.new(0.1, 3, 0.1), spot + Vector3.new(0, 2.5, 0), Color3.fromRGB(200, 180, 130))
		ball("PinataBody", 2.6, spot, picado[rng:NextInteger(1, #picado)], Enum.Material.Fabric)
		for n = 0, 4 do
			local a = n / 5 * math.pi * 2
			P("PinataSpike", Vector3.new(0.6, 0.6, 2), CFrame.new(spot + Vector3.new(math.cos(a) * 1.4, 0, math.sin(a) * 1.4)) * CFrame.Angles(0, -a, 0) * CFrame.Angles(0, math.pi / 2, 0), picado[(n % #picado) + 1], Enum.Material.Fabric)
		end
	end
	-- Colorful painted tables and chairs
	local tableColors = { Color3.fromRGB(230, 70, 60), Color3.fromRGB(40, 140, 200), Color3.fromRGB(250, 200, 50), Color3.fromRGB(60, 170, 100) }
	local k = 0
	for x = -30, 2, 11 do
		for z = -18, 10, 11 do
			k += 1
			cafeTable(Vector3.new(x, 0, z), tableColors[(k % #tableColors) + 1], tableColors[((k + 1) % #tableColors) + 1], false)
			cyl("SalsaBottle", 0.4, 1, Vector3.new(x + 0.8, 3.65, z), Color3.fromRGB(200, 30, 30))
			cyl("SalsaVerde", 0.4, 1, Vector3.new(x + 1.4, 3.65, z), Color3.fromRGB(60, 160, 60))
		end
	end
	-- Taco counter with the trompo (al pastor spit), a tortilla comal and the salsa bar
	P("TacoCounter", Vector3.new(26, 3.8, 3.5), Vector3.new(22, 1.9, 12), Color3.fromRGB(40, 110, 150), Enum.Material.CeramicTiles)
	P("CounterTop", Vector3.new(26.4, 0.3, 3.9), Vector3.new(22, 3.95, 12), Color3.fromRGB(210, 120, 60), Enum.Material.Wood)
	P("KitchenWall", Vector3.new(30, H, 1), Vector3.new(22, H / 2, 20), Color3.fromRGB(240, 235, 225), Enum.Material.CeramicTiles)
	local spit = cyl("TrompoSpit", 0.3, 6, Vector3.new(14, 6, 16), Color3.fromRGB(180, 180, 185), Enum.Material.Metal)
	local _ = spit
	local meat = cyl("AlPastor", 2.2, 3.6, Vector3.new(14, 6, 16), Color3.fromRGB(190, 80, 40), Enum.Material.SmoothPlastic)
	ball("Pineapple", 1.2, Vector3.new(14, 8.4, 16), Color3.fromRGB(240, 200, 60), Enum.Material.SmoothPlastic)
	pointLight(Vector3.new(14, 6, 17.5), Color3.fromRGB(255, 120, 40), 12, 1.6)
	task.spawn(function()
		local base = meat.CFrame
		local a = 0
		while meat.Parent do
			a += 0.08
			meat.CFrame = base * CFrame.Angles(a, 0, 0)
			task.wait(0.05)
		end
	end)
	P("Comal", Vector3.new(6, 0.4, 3), Vector3.new(22, 4.3, 16), Color3.fromRGB(30, 30, 32), Enum.Material.Metal)
	for i = 0, 5 do
		cyl("Tortilla", 1.2, 0.08, Vector3.new(20 + i * 0.8, 4.55, 16), Color3.fromRGB(240, 220, 160))
	end
	P("SalsaBar", Vector3.new(3, 3.6, 12), Vector3.new(38, 1.8, -4), Color3.fromRGB(200, 120, 60), Enum.Material.Wood)
	for i = 0, 4 do
		local salsa = { Color3.fromRGB(200, 30, 30), Color3.fromRGB(60, 160, 60), Color3.fromRGB(240, 140, 40), Color3.fromRGB(240, 240, 230), Color3.fromRGB(120, 40, 30) }
		cyl("SalsaBowl", 1.6, 0.6, Vector3.new(38, 3.9, -9 + i * 2.4), Color3.fromRGB(230, 230, 225), Enum.Material.SmoothPlastic)
		cyl("Salsa", 1.3, 0.62, Vector3.new(38, 3.95, -9 + i * 2.4), salsa[i + 1], Enum.Material.SmoothPlastic)
	end
	-- Cactus and agave pots, a sombrero on the wall, a guitar
	for _, spot in { Vector3.new(-38, 0, -26), Vector3.new(38, 0, -26), Vector3.new(-38, 0, 26) } do
		cyl("TerracottaPot", 3, 2.4, spot + Vector3.new(0, 1.2, 0), Color3.fromRGB(200, 100, 60), Enum.Material.Brick)
		cyl("Cactus", 1.4, 6, spot + Vector3.new(0, 5, 0), Color3.fromRGB(60, 140, 70), Enum.Material.Grass)
		P("CactusArm", Vector3.new(0.9, 2.5, 0.9), spot + Vector3.new(1, 5.5, 0), Color3.fromRGB(60, 140, 70), Enum.Material.Grass)
	end
	-- Sombrero hung on the wall
	P("SombreroBrim", Vector3.new(0.3, 6, 6), Vector3.new(W / 2 - 0.5, 11, 4), Color3.fromRGB(230, 200, 120), Enum.Material.Fabric, { Shape = Enum.PartType.Cylinder })
	ball("SombreroCrown", 2.6, Vector3.new(W / 2 - 1.2, 11, 4), Color3.fromRGB(220, 60, 60), Enum.Material.Fabric)
	menuBoard("Taqueria", Vector3.new(22, 13, 19.4), Color3.fromRGB(255, 230, 150), Enum.Font.Bangers, "~ TACOS & MAS ~")
	register(Vector3.new(33, 4.55, 12), "Taqueria")
	clerk("Lupita", { Skin = Color3.fromRGB(198, 134, 66), Shirt = Color3.fromRGB(240, 60, 120), Pants = Color3.fromRGB(30, 30, 40), Outfit = { Hair = Color3.fromRGB(30, 20, 15) } }, Vector3.new(28, 0, 15), 0)
	clerk("Chef Memo", { Skin = Color3.fromRGB(160, 100, 50), Shirt = Color3.fromRGB(245, 245, 245), Pants = Color3.fromRGB(40, 40, 45), Outfit = { Hat = "Beanie", HatColor = Color3.fromRGB(200, 40, 40) } }, Vector3.new(17, 0, 17), 0)
	standsRow("Taqueria", 14, 6, Color3.fromRGB(255, 200, 120))
	for x = -W / 2 + 10, W / 2 - 10, 18 do
		ceilingLight(Vector3.new(x, H - 0.2, -4), Color3.fromRGB(255, 220, 170))
	end
end

-- Texas BBQ smokehouse: plank walls, a smoking pit, picnic tables with checkered cloths
BUILD.BBQ = function()
	local W, D, H = ROOM.W, ROOM.D, ROOM.H
	shell(Color3.fromRGB(110, 75, 45), Enum.Material.WoodPlanks, Color3.fromRGB(120, 85, 55), Enum.Material.WoodPlanks, H)
	-- Exposed rafters
	for x = -W / 2 + 6, W / 2 - 6, 10 do
		P("Rafter", Vector3.new(1, 1.2, D), Vector3.new(x, H - 1, 0), Color3.fromRGB(80, 55, 35), Enum.Material.Wood)
	end
	storeTitle("SMOKEHOUSE BBQ", Vector3.new(-10, H - 4, D / 2 - 0.25), Color3.fromRGB(40, 25, 15), Color3.fromRGB(255, 170, 60), Enum.Font.Bangers)
	-- Longhorn skull and a big Texas flag
	P("SkullHead", Vector3.new(2.4, 3, 0.8), Vector3.new(14, H - 5, D / 2 - 0.5), Color3.fromRGB(235, 225, 205), Enum.Material.SmoothPlastic)
	P("Horns", Vector3.new(12, 0.8, 0.6), Vector3.new(14, H - 3.8, D / 2 - 0.5), Color3.fromRGB(240, 230, 210), Enum.Material.SmoothPlastic)
	P("FlagBlue", Vector3.new(0.2, 8, 6), Vector3.new(-W / 2 + 0.3, 11, -8), Color3.fromRGB(30, 60, 140), Enum.Material.Fabric)
	P("FlagWhite", Vector3.new(0.2, 4, 12), Vector3.new(-W / 2 + 0.3, 13, 1), Color3.fromRGB(240, 240, 240), Enum.Material.Fabric)
	P("FlagRed", Vector3.new(0.2, 4, 12), Vector3.new(-W / 2 + 0.3, 9, 1), Color3.fromRGB(190, 30, 45), Enum.Material.Fabric)
	P("FlagStar", Vector3.new(0.25, 2.4, 2.4), CFrame.new(-W / 2 + 0.4, 11, -8) * CFrame.Angles(math.rad(45), 0, 0), Color3.fromRGB(240, 240, 240), Enum.Material.Fabric)
	-- Long picnic tables with red checkered cloths and benches
	for _, x in { -26, -12, 2 } do
		for _, z in { -16, -2, 12 } do
			P("PicnicTable", Vector3.new(4, 0.4, 9), Vector3.new(x, 3, z), Color3.fromRGB(150, 100, 60), Enum.Material.WoodPlanks)
			P("Checkered", Vector3.new(4.2, 0.05, 9.2), Vector3.new(x, 3.23, z), Color3.fromRGB(200, 40, 40), Enum.Material.Fabric)
			for c = -4, 4, 2 do
				P("Check", Vector3.new(4.25, 0.06, 0.9), Vector3.new(x, 3.24, z + c), Color3.fromRGB(245, 245, 245), Enum.Material.Fabric)
			end
			P("TableLegs", Vector3.new(3.6, 2.8, 0.4), Vector3.new(x, 1.4, z), Color3.fromRGB(110, 75, 45), Enum.Material.Wood)
			for _, side in { -1, 1 } do
				P("Bench", Vector3.new(1.4, 0.4, 9), Vector3.new(x + side * 3, 1.8, z), Color3.fromRGB(140, 95, 55), Enum.Material.WoodPlanks)
				seat(Vector3.new(x + side * 3, 1.8, z - 2), Color3.fromRGB(140, 95, 55), if side < 0 then math.pi / 2 else -math.pi / 2)
				seat(Vector3.new(x + side * 3, 1.8, z + 2), Color3.fromRGB(140, 95, 55), if side < 0 then math.pi / 2 else -math.pi / 2)
			end
			P("ButcherPaper", Vector3.new(2.4, 0.05, 2), Vector3.new(x, 3.28, z - 1.5), Color3.fromRGB(200, 160, 120), Enum.Material.Fabric)
			P("Brisket", Vector3.new(1.6, 0.5, 0.9), Vector3.new(x, 3.5, z - 1.5), Color3.fromRGB(90, 45, 30), Enum.Material.SmoothPlastic)
		end
	end
	-- The smoker: a big black barrel pit with a chimney and real smoke
	local pit = cyl("SmokerBarrel", 4, 9, Vector3.new(26, 3, 20), Color3.fromRGB(30, 30, 32), Enum.Material.Metal)
	pit.CFrame = CFrame.new(origin + Vector3.new(26, 3, 20))
	pit.Size = Vector3.new(9, 4, 4)
	P("SmokerLegs", Vector3.new(8, 1.2, 3), Vector3.new(26, 0.6, 20), Color3.fromRGB(40, 40, 42), Enum.Material.Metal)
	local chimney = cyl("SmokerChimney", 1.2, 8, Vector3.new(31, 8, 20), Color3.fromRGB(30, 30, 32), Enum.Material.Metal)
	local smoke = Instance.new("Smoke")
	smoke.Color = Color3.fromRGB(200, 200, 200)
	smoke.Opacity = 0.15
	smoke.RiseVelocity = 3
	smoke.Size = 2
	smoke.Parent = chimney
	pointLight(Vector3.new(26, 3, 17.5), Color3.fromRGB(255, 100, 30), 12, 2)
	-- Meat counter with a glass case
	P("MeatCounter", Vector3.new(18, 3.8, 3.5), Vector3.new(20, 1.9, 11), Color3.fromRGB(90, 60, 40), Enum.Material.WoodPlanks)
	P("MeatGlass", Vector3.new(18, 1.6, 3.5), Vector3.new(20, 4.6, 11), Color3.fromRGB(200, 230, 240), Enum.Material.Glass, { Transparency = 0.6 })
	for i = 0, 5 do
		P("MeatCut", Vector3.new(2, 0.6, 1.2), Vector3.new(13 + i * 2.6, 4.1, 11), if i % 2 == 0 then Color3.fromRGB(110, 50, 30) else Color3.fromRGB(170, 70, 50), Enum.Material.SmoothPlastic)
	end
	P("KitchenWall", Vector3.new(30, H, 1), Vector3.new(24, H / 2, 24), Color3.fromRGB(100, 70, 45), Enum.Material.WoodPlanks)
	-- Sweet tea barrels and stacked firewood
	for i = 0, 1 do
		cyl("TeaBarrel", 3, 4, Vector3.new(-38, 2, -20 + i * 4), Color3.fromRGB(130, 90, 50), Enum.Material.Wood)
	end
	for i = 0, 5 do
		cyl("Firewood", 1, 5, Vector3.new(36, 0.5 + math.floor(i / 3) * 1, 10 + (i % 3) * 1.1), Color3.fromRGB(110, 75, 45), Enum.Material.Wood).CFrame = CFrame.new(origin + Vector3.new(36, 0.5 + math.floor(i / 3), 10 + (i % 3) * 1.1)) * CFrame.Angles(0, math.rad(90), 0)
	end
	menuBoard("BBQ", Vector3.new(16, 13, 23.4), Color3.fromRGB(255, 200, 120), Enum.Font.Bangers, "~ BY THE POUND ~")
	register(Vector3.new(30, 4.4, 11), "BBQ")
	clerk("Big Earl", { Skin = Color3.fromRGB(141, 85, 36), Shirt = Color3.fromRGB(60, 40, 30), Pants = Color3.fromRGB(40, 50, 80), Outfit = { Hat = "Cowboy", HatColor = Color3.fromRGB(150, 110, 70) } }, Vector3.new(24, 0, 14), 0)
	standsRow("BBQ", 12, 5, Color3.fromRGB(230, 180, 130))
	for x = -W / 2 + 10, W / 2 - 10, 16 do
		pointLight(Vector3.new(x, H - 3, 0), Color3.fromRGB(255, 190, 120), 26, 1.2)
	end
end

-- Pizzeria: checkered floor, a glowing brick oven, red-and-white tablecloths
BUILD.Pizzeria = function()
	local W, D, H = ROOM.W, ROOM.D, ROOM.H
	shell(Color3.fromRGB(240, 240, 235), Enum.Material.SmoothPlastic, Color3.fromRGB(170, 90, 60), Enum.Material.Brick, H)
	for x = -W / 2 + 2, W / 2 - 2, 4 do
		for z = -D / 2 + 2, D / 2 - 2, 4 do
			if (x + z) % 8 == 0 then
				P("FloorCheck", Vector3.new(4, 0.05, 4), Vector3.new(x, 0.03, z), Color3.fromRGB(30, 30, 32), Enum.Material.SmoothPlastic)
			end
		end
	end
	storeTitle("PIZZERIA", Vector3.new(-12, H - 4, D / 2 - 0.25), Color3.fromRGB(30, 120, 60), Color3.fromRGB(255, 255, 255), Enum.Font.Garamond)
	-- Italian flag stripes on the side walls
	for k, color in { Color3.fromRGB(30, 140, 70), Color3.fromRGB(245, 245, 245), Color3.fromRGB(200, 40, 40) } do
		P("FlagStripe", Vector3.new(0.2, 1.2, D - 4), Vector3.new(-W / 2 + 0.2, 6 + k * 1.2, 0), color, Enum.Material.SmoothPlastic)
		P("FlagStripe", Vector3.new(0.2, 1.2, D - 4), Vector3.new(W / 2 - 0.2, 6 + k * 1.2, 0), color, Enum.Material.SmoothPlastic)
	end
	-- Tables with checkered cloths and candle bottles, hanging plants
	for x = -30, 6, 12 do
		for z = -18, 12, 10 do
			cafeTable(Vector3.new(x, 0, z), Color3.fromRGB(200, 40, 40), Color3.fromRGB(110, 70, 40), true)
			cyl("Candle", 0.5, 1.2, Vector3.new(x, 3.75, z), Color3.fromRGB(40, 100, 50), Enum.Material.Glass)
			ball("Flame", 0.3, Vector3.new(x, 4.5, z), Color3.fromRGB(255, 200, 80), Enum.Material.Neon)
		end
	end
	for x = -30, 30, 15 do
		P("PlantHook", Vector3.new(0.1, 3, 0.1), Vector3.new(x, H - 1.5, -24), Color3.fromRGB(40, 40, 40))
		cyl("HangingPot", 2, 1.5, Vector3.new(x, H - 3.6, -24), Color3.fromRGB(200, 110, 70), Enum.Material.Brick)
		ball("Ivy", 2.6, Vector3.new(x, H - 4.4, -24), Color3.fromRGB(70, 140, 60), Enum.Material.Grass)
	end
	-- The brick oven with a fire glow, a pizza peel and pies on the counter
	P("OvenBase", Vector3.new(10, 4, 6), Vector3.new(24, 2, 22), Color3.fromRGB(160, 80, 50), Enum.Material.Brick)
	ball("OvenDome", 9, Vector3.new(24, 5, 22), Color3.fromRGB(170, 85, 55), Enum.Material.Brick)
	P("OvenMouth", Vector3.new(4, 2.5, 0.5), Vector3.new(24, 5, 17.6), Color3.fromRGB(255, 120, 30), Enum.Material.Neon)
	pointLight(Vector3.new(24, 5, 16), Color3.fromRGB(255, 120, 40), 16, 2)
	P("PizzaCounter", Vector3.new(24, 3.8, 3.5), Vector3.new(20, 1.9, 11), Color3.fromRGB(240, 240, 235), Enum.Material.Marble)
	for i = 0, 3 do
		cyl("PizzaPie", 2.6, 0.2, Vector3.new(12 + i * 4, 3.95, 11), Color3.fromRGB(230, 170, 70))
		cyl("Pepperoni", 1.8, 0.22, Vector3.new(12 + i * 4, 3.97, 11), Color3.fromRGB(200, 60, 40))
	end
	P("KitchenWall", Vector3.new(30, H, 1), Vector3.new(22, H / 2, 26), Color3.fromRGB(170, 90, 60), Enum.Material.Brick)
	menuBoard("Pizzeria", Vector3.new(10, 12, 25.4), Color3.fromRGB(255, 240, 200), Enum.Font.Garamond, "~ PIZZA ~")
	register(Vector3.new(31, 4.4, 11), "Pizzeria")
	clerk("Tony", { Skin = Color3.fromRGB(230, 190, 160), Shirt = Color3.fromRGB(245, 245, 245), Pants = Color3.fromRGB(40, 40, 45), Outfit = { Hat = "Beanie", HatColor = Color3.fromRGB(245, 245, 245) } }, Vector3.new(24, 0, 14), 0)
	standsRow("Pizzeria", 12, 5, Color3.fromRGB(255, 210, 170))
	for x = -W / 2 + 10, W / 2 - 10, 18 do
		ceilingLight(Vector3.new(x, H - 0.2, 0), Color3.fromRGB(255, 220, 180))
	end
end

-- 1950s burger joint: teal and chrome, neon, a milkshake bar and a jukebox
BUILD.BurgerJoint = function()
	local W, D, H = ROOM.W, ROOM.D, ROOM.H
	shell(Color3.fromRGB(240, 240, 235), Enum.Material.SmoothPlastic, Color3.fromRGB(110, 210, 200), Enum.Material.SmoothPlastic, H)
	for x = -W / 2 + 2, W / 2 - 2, 4 do
		for z = -D / 2 + 2, D / 2 - 2, 4 do
			if (x + z) % 8 == 0 then
				P("FloorCheck", Vector3.new(4, 0.05, 4), Vector3.new(x, 0.03, z), Color3.fromRGB(25, 25, 28), Enum.Material.SmoothPlastic)
			end
		end
	end
	P("ChromeBand", Vector3.new(W, 0.8, 0.3), Vector3.new(0, 4, D / 2 - 0.1), Color3.fromRGB(200, 200, 205), Enum.Material.Metal, { Reflectance = 0.4 })
	for _, sx in { -1, 1 } do
		P("ChromeBand", Vector3.new(0.3, 0.8, D), Vector3.new(sx * (W / 2 - 0.1), 4, 0), Color3.fromRGB(200, 200, 205), Enum.Material.Metal, { Reflectance = 0.4 })
		P("NeonStrip", Vector3.new(0.2, 0.3, D - 4), Vector3.new(sx * (W / 2 - 0.2), H - 2, 0), Color3.fromRGB(255, 60, 160), Enum.Material.Neon)
	end
	storeTitle("BURGERS  *  SHAKES", Vector3.new(-12, H - 4, D / 2 - 0.25), Color3.fromRGB(200, 30, 50), Color3.fromRGB(255, 255, 255), Enum.Font.LuckiestGuy)
	-- Red booths down the left wall
	for i = 0, 4 do
		local z = -20 + i * 9
		P("BoothTable", Vector3.new(4, 0.4, 3.4), Vector3.new(-36, 3, z), Color3.fromRGB(240, 240, 240), Enum.Material.Marble)
		P("TableEdge", Vector3.new(4.2, 0.3, 3.6), Vector3.new(-36, 2.75, z), Color3.fromRGB(200, 200, 205), Enum.Material.Metal)
		for side = -1, 1, 2 do
			seat(Vector3.new(-36, 1.6, z + side * 3), Color3.fromRGB(200, 30, 40), if side < 0 then math.pi else 0)
			P("BoothBack", Vector3.new(4, 3.6, 0.8), Vector3.new(-36, 2.5, z + side * 4.2), Color3.fromRGB(200, 30, 40), Enum.Material.Leather)
		end
	end
	-- Counter with chrome stools, milkshake mixers, a pie case
	P("Counter", Vector3.new(30, 3.8, 3.5), Vector3.new(14, 1.9, 10), Color3.fromRGB(200, 30, 50), Enum.Material.SmoothPlastic)
	P("CounterTop", Vector3.new(30.4, 0.3, 3.9), Vector3.new(14, 3.95, 10), Color3.fromRGB(240, 240, 240), Enum.Material.Marble)
	for i = 0, 6 do
		cyl("StoolPost", 0.4, 2, Vector3.new(1 + i * 4, 1, 7), Color3.fromRGB(200, 200, 205), Enum.Material.Metal)
		seat(Vector3.new(1 + i * 4, 2.3, 7), Color3.fromRGB(200, 30, 40), math.pi)
	end
	for i = 0, 2 do
		cyl("ShakeMixer", 0.8, 2.4, Vector3.new(4 + i * 2, 5.3, 11), Color3.fromRGB(150, 220, 210), Enum.Material.Metal)
		cyl("ShakeCup", 1, 1.4, Vector3.new(4 + i * 2, 4.8, 11), Color3.fromRGB(255, 200, 220), Enum.Material.Glass)
	end
	P("PieCase", Vector3.new(4, 2, 3), Vector3.new(24, 5.1, 10), Color3.fromRGB(220, 240, 245), Enum.Material.Glass, { Transparency = 0.5 })
	P("KitchenWall", Vector3.new(36, H, 1), Vector3.new(14, H / 2, 18), Color3.fromRGB(240, 240, 235), Enum.Material.CeramicTiles)
	P("Griddle", Vector3.new(10, 3, 3), Vector3.new(14, 1.5, 22), Color3.fromRGB(40, 40, 42), Enum.Material.Metal)
	-- Jukebox with a glowing front
	P("Jukebox", Vector3.new(3.6, 6, 2.4), Vector3.new(36, 3, -D / 2 + 3), Color3.fromRGB(150, 60, 40), Enum.Material.Wood)
	P("JukeboxGlow", Vector3.new(3, 2.8, 0.2), Vector3.new(36, 3.8, -D / 2 + 1.75), Color3.fromRGB(255, 160, 60), Enum.Material.Neon)
	ball("JukeboxTop", 3.6, Vector3.new(36, 6, -D / 2 + 3), Color3.fromRGB(255, 80, 160), Enum.Material.Neon)
	menuBoard("BurgerJoint", Vector3.new(2, 12, 17.4), Color3.fromRGB(255, 255, 255), Enum.Font.LuckiestGuy, "~ MENU ~")
	register(Vector3.new(27, 4.4, 10), "BurgerJoint")
	clerk("Peggy", { Skin = Color3.fromRGB(234, 184, 146), Shirt = Color3.fromRGB(255, 160, 200), Pants = Color3.fromRGB(240, 240, 240), Outfit = { Hair = Color3.fromRGB(220, 180, 90) } }, Vector3.new(20, 0, 13), 0)
	standsRow("BurgerJoint", 8, 4, Color3.fromRGB(255, 200, 220))
	for x = -W / 2 + 10, W / 2 - 10, 18 do
		ceilingLight(Vector3.new(x, H - 0.2, 0), Color3.fromRGB(255, 245, 235))
	end
end

-- Chinese wok house: red lanterns, a gold dragon, round tables, flames at the wok station
BUILD.Wok = function()
	local W, D, H = ROOM.W, ROOM.D, ROOM.H
	shell(Color3.fromRGB(90, 30, 30), Enum.Material.WoodPlanks, Color3.fromRGB(170, 30, 35), Enum.Material.SmoothPlastic, H)
	for _, sx in { -1, 1 } do
		P("GoldTrim", Vector3.new(0.3, 0.6, D), Vector3.new(sx * (W / 2 - 0.1), 9, 0), Color3.fromRGB(230, 180, 60), Enum.Material.Metal)
	end
	storeTitle("DRAGON WOK", Vector3.new(-12, H - 4, D / 2 - 0.25), Color3.fromRGB(20, 20, 20), Color3.fromRGB(255, 200, 60), Enum.Font.Fantasy)
	-- A long golden dragon across the back wall
	for i = 0, 9 do
		local x = -34 + i * 3.5
		local y = 10 + math.sin(i * 0.8) * 1.5
		P("DragonBody", Vector3.new(3.2, 1.6, 0.4), CFrame.new(x, y, D / 2 - 0.3) * CFrame.Angles(0, 0, math.sin(i * 0.8 + 0.6) * 0.4), Color3.fromRGB(230, 180, 50), Enum.Material.Metal)
	end
	P("DragonHead", Vector3.new(3, 2.6, 0.5), Vector3.new(2, 11.5, D / 2 - 0.3), Color3.fromRGB(230, 180, 50), Enum.Material.Metal)
	ball("DragonEye", 0.6, Vector3.new(2.6, 12.2, D / 2 - 0.6), Color3.fromRGB(255, 40, 40), Enum.Material.Neon)
	-- Red paper lanterns everywhere
	for x = -32, 32, 10 do
		for z = -20, 16, 12 do
			P("LanternCord", Vector3.new(0.1, 2.5, 0.1), Vector3.new(x, H - 1.2, z), Color3.fromRGB(30, 30, 30))
			local lantern = ball("Lantern", 2.4, Vector3.new(x, H - 3.4, z), Color3.fromRGB(220, 40, 40), Enum.Material.Neon)
			lantern.Transparency = 0.1
			P("LanternCap", Vector3.new(1.4, 0.3, 1.4), Vector3.new(x, H - 2.1, z), Color3.fromRGB(230, 180, 60), Enum.Material.Metal)
		end
	end
	pointLight(Vector3.new(0, H - 4, 0), Color3.fromRGB(255, 150, 120), 40, 1.2)
	-- Round tables with lazy susans
	for _, spot in { Vector3.new(-26, 0, -14), Vector3.new(-10, 0, -14), Vector3.new(-26, 0, 4), Vector3.new(-10, 0, 4), Vector3.new(6, 0, -14) } do
		cafeTable(spot, Color3.fromRGB(240, 235, 225), Color3.fromRGB(90, 30, 30), true)
		cyl("LazySusan", 2.6, 0.2, spot + Vector3.new(0, 3.3, 0), Color3.fromRGB(110, 60, 40), Enum.Material.Wood)
		cyl("TeaPot", 0.9, 0.9, spot + Vector3.new(0.6, 3.8, 0), Color3.fromRGB(240, 240, 240), Enum.Material.SmoothPlastic)
	end
	-- Fish tank and a lucky cat on the counter
	P("FishTank", Vector3.new(10, 5, 3), Vector3.new(-30, 4, 22), Color3.fromRGB(80, 170, 230), Enum.Material.Glass, { Transparency = 0.4 })
	P("TankStand", Vector3.new(10, 1.5, 3), Vector3.new(-30, 0.75, 22), Color3.fromRGB(40, 30, 25), Enum.Material.Wood)
	for i = 0, 3 do
		P("Fish", Vector3.new(0.8, 0.4, 0.2), Vector3.new(-33 + i * 2, 3.5 + (i % 2), 22), Color3.fromRGB(255, 140, 40), Enum.Material.SmoothPlastic)
	end
	P("Counter", Vector3.new(24, 3.8, 3.5), Vector3.new(20, 1.9, 11), Color3.fromRGB(110, 30, 30), Enum.Material.Wood)
	P("CounterTop", Vector3.new(24.4, 0.3, 3.9), Vector3.new(20, 3.95, 11), Color3.fromRGB(30, 30, 30), Enum.Material.Granite)
	P("LuckyCat", Vector3.new(1.2, 1.6, 1), Vector3.new(10, 4.9, 11), Color3.fromRGB(245, 240, 230), Enum.Material.SmoothPlastic)
	P("LuckyPaw", Vector3.new(0.4, 0.8, 0.4), Vector3.new(10.6, 5.8, 11), Color3.fromRGB(245, 240, 230), Enum.Material.SmoothPlastic)
	-- Wok station with flames
	P("KitchenWall", Vector3.new(30, H, 1), Vector3.new(22, H / 2, 20), Color3.fromRGB(240, 235, 225), Enum.Material.CeramicTiles)
	P("WokRange", Vector3.new(10, 3.4, 3), Vector3.new(22, 1.7, 16), Color3.fromRGB(150, 150, 155), Enum.Material.Metal)
	for i = 0, 1 do
		local burner = P("WokFlame", Vector3.new(1.6, 0.6, 1.6), Vector3.new(19 + i * 6, 3.7, 16), Color3.fromRGB(255, 120, 30), Enum.Material.Neon)
		local fire = Instance.new("Fire")
		fire.Size = 2
		fire.Heat = 4
		fire.Parent = burner
		cyl("Wok", 2.6, 0.6, Vector3.new(19 + i * 6, 4.2, 16), Color3.fromRGB(40, 40, 42), Enum.Material.Metal)
	end
	menuBoard("Wok", Vector3.new(8, 12, 19.4), Color3.fromRGB(255, 210, 80), Enum.Font.Fantasy, "~ MENU ~")
	register(Vector3.new(30, 4.4, 11), "Wok")
	clerk("Mei", { Skin = Color3.fromRGB(240, 210, 170), Shirt = Color3.fromRGB(200, 30, 40), Pants = Color3.fromRGB(30, 30, 35), Outfit = { Hair = Color3.fromRGB(20, 15, 15) } }, Vector3.new(24, 0, 14), 0)
	standsRow("Wok", 12, 5, Color3.fromRGB(255, 200, 180))
end

-- Coffee cafe: espresso bar, pastry case, chalkboard menu, couches, lots of plants
BUILD.Cafe = function()
	local W, D, H = ROOM.W, ROOM.D, ROOM.H
	shell(Color3.fromRGB(150, 110, 75), Enum.Material.WoodPlanks, Color3.fromRGB(235, 228, 215), Enum.Material.Brick, H)
	storeTitle("COFFEE  &  PASTRIES", Vector3.new(-12, H - 4, D / 2 - 0.25), Color3.fromRGB(40, 30, 25), Color3.fromRGB(240, 220, 190), Enum.Font.Garamond)
	-- Espresso bar
	P("CoffeeBar", Vector3.new(26, 3.8, 3.5), Vector3.new(20, 1.9, 11), Color3.fromRGB(60, 45, 35), Enum.Material.Wood)
	P("BarTop", Vector3.new(26.4, 0.3, 3.9), Vector3.new(20, 3.95, 11), Color3.fromRGB(240, 240, 235), Enum.Material.Marble)
	P("Espresso", Vector3.new(4, 2.6, 2.4), Vector3.new(16, 5.4, 12), Color3.fromRGB(190, 190, 195), Enum.Material.Metal, { Reflectance = 0.3 })
	for i = 0, 2 do
		cyl("Grinder", 1, 2.2, Vector3.new(21 + i * 1.6, 5.2, 12), Color3.fromRGB(40, 40, 42), Enum.Material.Metal)
	end
	P("PastryCase", Vector3.new(6, 2.6, 3), Vector3.new(28, 5.4, 11), Color3.fromRGB(220, 240, 245), Enum.Material.Glass, { Transparency = 0.5 })
	for i = 0, 5 do
		ball("Pastry", 0.8, Vector3.new(25.8 + (i % 3) * 2, 4.7 + math.floor(i / 3) * 1.1, 11), if i % 2 == 0 then Color3.fromRGB(210, 150, 80) else Color3.fromRGB(240, 200, 140), Enum.Material.SmoothPlastic)
	end
	P("BackShelf", Vector3.new(26, 0.3, 1.5), Vector3.new(20, 8, 19.2), Color3.fromRGB(90, 65, 45), Enum.Material.Wood)
	for i = 0, 9 do
		P("CoffeeBag", Vector3.new(1.2, 1.8, 0.8), Vector3.new(9 + i * 2.4, 9.05, 19.2), ({ Color3.fromRGB(120, 70, 40), Color3.fromRGB(200, 180, 150), Color3.fromRGB(40, 90, 70) })[i % 3 + 1], Enum.Material.Fabric)
	end
	P("KitchenWall", Vector3.new(30, H, 1), Vector3.new(22, H / 2, 20), Color3.fromRGB(235, 228, 215), Enum.Material.Brick)
	-- Lounge corner: couches, rug, coffee table, bookshelf
	P("Rug", Vector3.new(16, 0.1, 12), Vector3.new(-26, 0.05, -14), Color3.fromRGB(160, 70, 60), Enum.Material.Fabric)
	for _, z in { -20, -8 } do
		P("Couch", Vector3.new(10, 2, 3.4), Vector3.new(-26, 1, z), Color3.fromRGB(70, 100, 90), Enum.Material.Fabric)
		P("CouchBack", Vector3.new(10, 2.4, 1), Vector3.new(-26, 2.6, z + (if z < -14 then -1.4 else 1.4)), Color3.fromRGB(70, 100, 90), Enum.Material.Fabric)
		for k = -1, 1 do
			seat(Vector3.new(-26 + k * 3, 2.1, z), Color3.fromRGB(70, 100, 90), if z < -14 then 0 else math.pi)
		end
	end
	P("CoffeeTable", Vector3.new(6, 1.4, 3), Vector3.new(-26, 0.7, -14), Color3.fromRGB(110, 75, 45), Enum.Material.Wood)
	P("Bookshelf", Vector3.new(1.4, 10, 12), Vector3.new(-W / 2 + 1, 5, -14), Color3.fromRGB(90, 65, 45), Enum.Material.Wood)
	for row = 0, 3 do
		for k = 0, 7 do
			P("Book", Vector3.new(0.8, 1.6, 0.4), Vector3.new(-W / 2 + 1.9, 1.4 + row * 2.4, -19 + k * 1.3), ({ Color3.fromRGB(180, 40, 40), Color3.fromRGB(40, 80, 160), Color3.fromRGB(60, 130, 70), Color3.fromRGB(200, 160, 60) })[(k + row) % 4 + 1], Enum.Material.SmoothPlastic)
		end
	end
	-- Little round tables and plants
	for x = -8, 8, 8 do
		for z = -16, 2, 9 do
			cafeTable(Vector3.new(x, 0, z), Color3.fromRGB(240, 240, 235), Color3.fromRGB(60, 45, 35), true)
			cyl("Mug", 0.6, 0.6, Vector3.new(x + 0.6, 3.45, z), Color3.fromRGB(245, 245, 245))
		end
	end
	for _, spot in { Vector3.new(38, 0, -26), Vector3.new(-38, 0, 24), Vector3.new(38, 0, 0), Vector3.new(-12, 0, 24) } do
		cyl("PlantPot", 2.6, 2.2, spot + Vector3.new(0, 1.1, 0), Color3.fromRGB(240, 240, 235), Enum.Material.SmoothPlastic)
		ball("Monstera", 4, spot + Vector3.new(0, 4, 0), Color3.fromRGB(50, 130, 70), Enum.Material.Grass)
	end
	for x = -30, 30, 12 do
		P("PendantCord", Vector3.new(0.1, 3, 0.1), Vector3.new(x, H - 1.5, 4), Color3.fromRGB(20, 20, 20))
		pointLight(Vector3.new(x, H - 3.2, 4), Color3.fromRGB(255, 200, 140), 18, 1.2)
	end
	-- Chalkboard menu
	menuBoard("Cafe", Vector3.new(6, 12, 19.4), Color3.fromRGB(240, 240, 230), Enum.Font.PermanentMarker, "~ TODAY ~")
	register(Vector3.new(32, 4.4, 11), "Cafe")
	clerk("Barista Jen", { Skin = Color3.fromRGB(234, 184, 146), Shirt = Color3.fromRGB(60, 45, 35), Pants = Color3.fromRGB(30, 30, 35), Outfit = { Hair = Color3.fromRGB(150, 60, 40) } }, Vector3.new(22, 0, 14), 0)
	standsRow("Cafe", 10, 5, Color3.fromRGB(230, 210, 180))
end

----------------------------------------------------------------------
function InteriorService:Init() end

function InteriorService:Start()
	folder = Instance.new("Folder")
	folder.Name = "Interiors"
	folder.Parent = workspace

	local rng = Random.new(Config.Map.Seed + 404)
	for index, typeName in InteriorData.Order do
		origin = Config.Interiors.Origin + Vector3.new((index - 1) * Config.Interiors.Spacing, 0, 0)
		parent = Instance.new("Model")
		parent.Name = typeName
		parent.Parent = folder
		local info = InteriorData.Types[typeName]
		-- Some interiors (the themed restaurants) are bigger than the standard room
		local size = info.Room or DEFAULT_ROOM
		ROOM.W, ROOM.D, ROOM.H = size.W, size.D, size.H
		BUILD[typeName](rng)
		-- Exit door prompt
		local exitDoor = parent:FindFirstChild("ExitDoor")
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Leave"
		prompt.ObjectText = "Exit"
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 9
		prompt.RequiresLineOfSight = false
		prompt.Parent = exitDoor
		prompt.Triggered:Connect(function(player)
			if player:GetAttribute("Indoors") then
				InteriorService:Leave(player)
			end
		end)
		rooms[typeName] = {
			Title = info.Title,
			Spawn = CFrame.new(origin + Vector3.new(0, 3.5, -ROOM.D / 2 + 6)) * CFrame.Angles(0, math.pi, 0),
		}
	end

	for prompt, entry in itemStands do
		prompt.Triggered:Connect(function(player)
			buy(player, entry.Type, entry.Item)
		end)
	end

	-- Dance floor lights cycle colors
	task.spawn(function()
		local palette = {
			Color3.fromRGB(255, 0, 150), Color3.fromRGB(0, 200, 255), Color3.fromRGB(255, 220, 0),
			Color3.fromRGB(120, 255, 80), Color3.fromRGB(180, 60, 255), Color3.fromRGB(255, 90, 40),
		}
		local step = 0
		while true do
			task.wait(0.6)
			step += 1
			for i, tile in danceTiles do
				tile.Color = palette[(i + step) % #palette + 1]
			end
		end
	end)

	local function onCharacter(player)
		-- Respawning always puts you back outside
		setInside(player, nil, nil)
		returnSpots[player] = nil
	end
	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(function()
			onCharacter(player)
		end)
	end)
	for _, player in Players:GetPlayers() do
		player.CharacterAdded:Connect(function()
			onCharacter(player)
		end)
	end
	Players.PlayerRemoving:Connect(function(player)
		returnSpots[player] = nil
		lastBuy[player] = nil
	end)

	local counts = hookDoors()
	local parts = {}
	for typeName, count in counts do
		table.insert(parts, typeName .. " " .. count)
	end
	print("[InteriorService] Ready: " .. #InteriorData.Order .. " interiors, doors -> " .. table.concat(parts, ", "))
end

return InteriorService
