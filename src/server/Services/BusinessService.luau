-- BusinessService
-- Location: ServerScriptService > Services > BusinessService (ModuleScript)
-- The TYCOON: players buy businesses on their plot (in order), upgrade them, and collect
-- the money they earn from the Cash Register. Everything is checked here on the server:
-- who owns the plot, how close the player is, the price, their level and their cash.
-- Saved in data.Businesses = { Owned = { [businessId] = level }, Register = money waiting,
--   Staff = { [businessId] = { Worker = true, Manager = true } }, Upgrades = { [upgradeId] = true },
--   Franchises = n, LastOnline = os.time() } (staff, upgrades and franchising: see TycoonData)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Format = require(Shared:WaitForChild("Format"))
local BusinessData = require(Shared:WaitForChild("BusinessData"))
local BusinessModels = require(Shared:WaitForChild("BusinessModels"))
local TycoonData = require(Shared:WaitForChild("TycoonData"))
local CarModels = require(Shared:WaitForChild("CarModels"))
local GameEvents = require(script.Parent:WaitForChild("GameEvents"))
local RemoteService = require(script.Parent:WaitForChild("RemoteService"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local EconomyService = require(script.Parent:WaitForChild("EconomyService"))
local ProgressionService = require(script.Parent:WaitForChild("ProgressionService"))
local PlotService = require(script.Parent:WaitForChild("PlotService"))

local BusinessService = {}

local TYCOON = Config.Tycoon
local DARK = Color3.fromRGB(35, 35, 40)
local GLASS = Color3.fromRGB(150, 200, 225)

local empires = {} -- [player] = { Plot, Folder, Buildings = { [id] = { Model, Label, Prompt, Counter, Queue, Waiting, Customers } }, Pad, Register, RegisterLabel, Rush }

-- Serving customers (the hands-on part of the tycoon)
local MAX_WAITING = 4 -- customers that can wait in line at one business
local CUSTOMER_EVERY = 18 -- seconds between new customers at each business
local RUSH_CUSTOMER_EVERY = 2.5 -- during a Rush Hour
local RUSH_LENGTH = 60
local SERVE_COOLDOWN = 1.1
local lastServe = {} -- [player] = os.clock()

----------------------------------------------------------------------
-- Helpers
----------------------------------------------------------------------
local function notify(player, message)
	RemoteService:FireClient(player, "Notify", message)
end

-- Makes sure the saved business table has the fields we need (older saves had an empty table)
local function getBusinessData(player)
	local data = DataService:GetData(player)
	if not data then
		return nil
	end
	local businesses = data.Businesses
	businesses.Owned = businesses.Owned or {}
	businesses.Register = tonumber(businesses.Register) or 0
	businesses.Staff = businesses.Staff or {}
	businesses.Upgrades = businesses.Upgrades or {}
	businesses.Franchises = math.clamp(math.floor(tonumber(businesses.Franchises) or 0), 0, TycoonData.MaxFranchises)
	return businesses, data
end

-- The plot's position + rotation. Buildings are placed in "plot space": +Z always faces the road.
local function plotFrame(plot)
	local frame = CFrame.new(plot.Position)
	if plot.RoadSide < 0 then
		frame *= CFrame.Angles(0, math.pi, 0)
	end
	return frame
end

local function makePart(name, size, localPosition, frame, color, material, parent)
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = frame * CFrame.new(localPosition)
	part.Color = color
	part.Material = material
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

local function makeBillboard(parent, height, offsetY, maxDistance)
	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(240, height)
	billboard.StudsOffset = Vector3.new(0, offsetY, 0)
	billboard.MaxDistance = maxDistance
	billboard.Parent = parent

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextColor3 = Color3.fromRGB(255, 255, 255)
	label.TextStrokeTransparency = 0.2
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.Parent = billboard
	return label
end

local function isNear(player, part, distance)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return root ~= nil and (root.Position - part.Position).Magnitude <= distance
end


----------------------------------------------------------------------
-- Empire upgrades: things built on the plot when you buy them (TycoonData.Upgrades)
-- Plot space: +Z faces the road. Businesses sit at z = 6 (front row) and z = -15 (back row).
----------------------------------------------------------------------
local GOLD = Color3.fromRGB(240, 195, 70)
local function ball(name, size, localPosition, frame, color, material, parent)
	local part = makePart(name, Vector3.new(size, size, size), localPosition, frame, color, material, parent)
	part.Shape = Enum.PartType.Ball
	return part
end
local function cylinderUp(name, height, diameter, localPosition, frame, color, material, parent)
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Shape = Enum.PartType.Cylinder
	part.Size = Vector3.new(height, diameter, diameter)
	part.CFrame = frame * CFrame.new(localPosition) * CFrame.Angles(0, 0, math.rad(90))
	part.Color = color
	part.Material = material
	part.Parent = parent
	return part
end
local function surfaceText(part, face, text, color, font)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 30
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

local UPGRADE_BUILDERS = {}

UPGRADE_BUILDERS.Paving = function(folder, frame)
	makePart("BrickPlaza", Vector3.new(54.6, 0.05, 54.6), Vector3.new(0, 0.03, 0), frame, Color3.fromRGB(165, 85, 70), Enum.Material.Brick, folder).CanCollide = false
	-- A lighter border around the edge
	for _, sx in { -1, 1 } do
		makePart("PlazaBorder", Vector3.new(1.2, 0.07, 54.6), Vector3.new(sx * 26.7, 0.04, 0), frame, Color3.fromRGB(215, 205, 190), Enum.Material.Concrete, folder).CanCollide = false
	end
end

UPGRADE_BUILDERS.Palms = function(folder, frame)
	for _, sx in { -1, 1 } do
		for _, z in { -24, -4, 16 } do
			local base = Vector3.new(sx * 25.3, 0, z)
			makePart("Planter", Vector3.new(2.6, 1.2, 2.6), base + Vector3.new(0, 0.6, 0), frame, Color3.fromRGB(215, 205, 190), Enum.Material.Concrete, folder)
			-- Curved trunk: stacked, slightly leaning segments
			for k = 0, 5 do
				makePart("PalmTrunk", Vector3.new(0.8, 1.6, 0.8), base + Vector3.new(-sx * k * 0.12, 1.9 + k * 1.5, 0), frame, Color3.fromRGB(140, 105, 70), Enum.Material.Wood, folder)
			end
			local top = base + Vector3.new(-sx * 0.7, 10.6, 0)
			for n = 0, 5 do
				local angle = n / 6 * math.pi * 2
				local leaf = makePart("PalmLeaf", Vector3.new(1.3, 0.25, 5.5), Vector3.zero, frame, Color3.fromRGB(60, 150, 60), Enum.Material.Grass, folder)
				leaf.CFrame = frame * CFrame.new(top) * CFrame.Angles(0, angle, 0) * CFrame.new(0, -0.6, -2.4) * CFrame.Angles(math.rad(-22), 0, 0)
			end
			ball("Coconuts", 1.1, top + Vector3.new(0, -0.5, 0), frame, Color3.fromRGB(110, 80, 50), Enum.Material.Wood, folder)
		end
	end
end

UPGRADE_BUILDERS.Arch = function(folder, frame, ownerName, stars)
	local white = Color3.fromRGB(240, 238, 230)
	for _, sx in { -1, 1 } do
		makePart("ArchPillar", Vector3.new(1.6, 12, 1.6), Vector3.new(sx * 5, 6, 26), frame, white, Enum.Material.Marble, folder)
		makePart("ArchPillarCap", Vector3.new(2.2, 0.6, 2.2), Vector3.new(sx * 5, 12.3, 26), frame, GOLD, Enum.Material.Metal, folder)
		makePart("ArchPillarNeon", Vector3.new(0.2, 10, 0.2), Vector3.new(sx * 5, 6, 26.85), frame, Color3.fromRGB(255, 60, 200), Enum.Material.Neon, folder)
	end
	local beam = makePart("ArchSign", Vector3.new(13, 2.6, 0.8), Vector3.new(0, 13.6, 26), frame, Color3.fromRGB(25, 20, 40), Enum.Material.SmoothPlastic, folder)
	makePart("ArchTrim", Vector3.new(13.4, 0.25, 1), Vector3.new(0, 15, 26), frame, Color3.fromRGB(255, 60, 200), Enum.Material.Neon, folder)
	makePart("ArchTrim", Vector3.new(13.4, 0.25, 1), Vector3.new(0, 12.2, 26), frame, Color3.fromRGB(255, 60, 200), Enum.Material.Neon, folder)
	local text = string.upper(ownerName) .. "'S EMPIRE" .. (if stars > 0 then "  " .. string.rep("*", stars) else "")
	-- The arch faces the road (+Z) and the plot (-Z)
	surfaceText(beam, Enum.NormalId.Back, text, Color3.fromRGB(255, 220, 120)).Name = "ArchText"
	surfaceText(beam, Enum.NormalId.Front, text, Color3.fromRGB(255, 220, 120)).Name = "ArchText"
end

UPGRADE_BUILDERS.Fountain = function(folder, frame)
	local marble = Color3.fromRGB(235, 232, 225)
	local center = Vector3.new(0, 0, -4)
	cylinderUp("FountainBasin", 1.2, 6, center + Vector3.new(0, 0.6, 0), frame, marble, Enum.Material.Marble, folder)
	cylinderUp("FountainWater", 0.2, 5.2, center + Vector3.new(0, 1.15, 0), frame, Color3.fromRGB(70, 150, 220), Enum.Material.Glass, folder).Transparency = 0.25
	cylinderUp("FountainColumn", 3, 0.9, center + Vector3.new(0, 2.2, 0), frame, marble, Enum.Material.Marble, folder)
	cylinderUp("FountainBowl", 0.5, 2.8, center + Vector3.new(0, 3.7, 0), frame, marble, Enum.Material.Marble, folder)
	ball("FountainTop", 0.8, center + Vector3.new(0, 4.4, 0), frame, GOLD, Enum.Material.Metal, folder)
	local spray = ball("FountainSpray", 1.4, center + Vector3.new(0, 5.1, 0), frame, Color3.fromRGB(190, 230, 255), Enum.Material.Glass, folder)
	spray.Transparency = 0.5
	spray.CanCollide = false
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Color = ColorSequence.new(Color3.fromRGB(200, 235, 255))
	emitter.Rate = 25
	emitter.Lifetime = NumberRange.new(0.8, 1.2)
	emitter.Speed = NumberRange.new(4, 6)
	emitter.SpreadAngle = Vector2.new(25, 25)
	emitter.Acceleration = Vector3.new(0, -12, 0)
	emitter.Size = NumberSequence.new(0.3)
	emitter.Parent = spray
end

UPGRADE_BUILDERS.Security = function(folder, frame)
	local base = Vector3.new(22.5, 0, 19.5)
	makePart("BoothBase", Vector3.new(4.6, 0.3, 4.6), base + Vector3.new(0, 0.15, 0), frame, Color3.fromRGB(150, 150, 155), Enum.Material.Concrete, folder)
	makePart("BoothWall", Vector3.new(4, 3, 4), base + Vector3.new(0, 1.8, 0), frame, Color3.fromRGB(235, 235, 240), Enum.Material.SmoothPlastic, folder)
	makePart("BoothWindow", Vector3.new(4.1, 2, 3.2), base + Vector3.new(0, 4.3, 0), frame, Color3.fromRGB(150, 200, 225), Enum.Material.Glass, folder).Transparency = 0.4
	makePart("BoothRoof", Vector3.new(5, 0.5, 5), base + Vector3.new(0, 5.55, 0), frame, Color3.fromRGB(30, 50, 90), Enum.Material.Metal, folder)
	local sign = makePart("BoothSign", Vector3.new(3.6, 0.8, 0.1), base + Vector3.new(0, 6.2, 2.45), frame, Color3.fromRGB(30, 50, 90), Enum.Material.SmoothPlastic, folder)
	surfaceText(sign, Enum.NormalId.Back, "SECURITY", Color3.fromRGB(255, 255, 255))
	local light = ball("BoothLight", 0.6, base + Vector3.new(0, 6.1, 0), frame, Color3.fromRGB(255, 60, 60), Enum.Material.Neon, folder)
	local _ = light
	BusinessModels.Person(folder, frame * CFrame.new(base + Vector3.new(0, 0.3, 3)) * CFrame.Angles(0, 0, 0), { Name = "Guard", Shirt = Color3.fromRGB(30, 50, 90), Pants = Color3.fromRGB(25, 25, 30), Hat = Color3.fromRGB(25, 30, 50) })
	-- Cameras on two lamp posts
	for _, pos in { Vector3.new(-26, 8.2, 25), Vector3.new(26, 8.2, -26) } do
		makePart("Camera", Vector3.new(0.6, 0.6, 1.2), pos + Vector3.new(0, 0, 0.6), frame, Color3.fromRGB(235, 235, 240), Enum.Material.SmoothPlastic, folder)
		ball("CameraLight", 0.2, pos + Vector3.new(0, 0.2, 1.25), frame, Color3.fromRGB(255, 40, 40), Enum.Material.Neon, folder)
	end
end

UPGRADE_BUILDERS.Van = function(folder, frame, ownerName)
	local spec = { Id = "Van", Name = "Delivery Van", Style = "SUV", Size = Vector3.new(6.2, 3, 12), Color = Color3.fromRGB(245, 245, 245) }
	local model = Instance.new("Model")
	model.Name = "DeliveryVan"
	model.Parent = folder
	local origin = frame * CFrame.new(-18, 0.05, 21) * CFrame.Angles(0, math.rad(90), 0)
	CarModels.Build(spec, model, nil, origin, true)
	-- Company logo on both sides
	for _, sx in { -1, 1 } do
		local panel = makePart("VanLogo", Vector3.new(6, 1.6, 0.1), Vector3.zero, frame, Color3.fromRGB(245, 245, 245), Enum.Material.SmoothPlastic, folder)
		panel.CFrame = origin * CFrame.new(sx * 3.75, 2.6, 0.5) * CFrame.Angles(0, math.rad(90), 0)
		panel.CanCollide = false
		surfaceText(panel, if sx < 0 then Enum.NormalId.Back else Enum.NormalId.Front, string.upper(ownerName) .. " DELIVERS", Color3.fromRGB(200, 40, 60), Enum.Font.Bangers)
	end
end

UPGRADE_BUILDERS.GoldRegister = function(folder, frame, _, _, empire)
	-- Re-color the cash booth in gold
	for _, part in empire.Folder:GetChildren() do
		if part:IsA("BasePart") and (part.Name == "BoothPost" or part.Name == "BoothRoofTrim" or part.Name == "RegisterTop") then
			part.Color = Color3.fromRGB(255, 205, 60)
			part.Material = Enum.Material.Neon
		elseif part:IsA("BasePart") and (part.Name == "Register" or part.Name == "BoothRoof") then
			part.Color = Color3.fromRGB(215, 170, 50)
			part.Material = Enum.Material.Metal
			part.Reflectance = 0.2
		end
	end
	local spot = BusinessData.RegisterSpot
	local sparkle = makePart("GoldSparkle", Vector3.new(1, 1, 1), spot + Vector3.new(0, 5, 0), frame, Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, folder)
	sparkle.Transparency = 1
	sparkle.CanCollide = false
	local emitter = Instance.new("Sparkles")
	emitter.SparkleColor = Color3.fromRGB(255, 220, 90)
	emitter.Parent = sparkle
end

UPGRADE_BUILDERS.Billboard = function(folder, frame, ownerName)
	for _, sx in { -1, 1 } do
		makePart("BillboardPost", Vector3.new(1, 26, 1), Vector3.new(sx * 12, 13, -27.2), frame, Color3.fromRGB(70, 70, 76), Enum.Material.Metal, folder)
	end
	local board = makePart("Billboard", Vector3.new(30, 10, 0.6), Vector3.new(0, 30, -27.2), frame, Color3.fromRGB(20, 20, 26), Enum.Material.SmoothPlastic, folder)
	makePart("BillboardFrame", Vector3.new(31, 0.5, 0.9), Vector3.new(0, 35.2, -27.2), frame, GOLD, Enum.Material.Metal, folder)
	makePart("BillboardFrame", Vector3.new(31, 0.5, 0.9), Vector3.new(0, 24.8, -27.2), frame, GOLD, Enum.Material.Metal, folder)
	makePart("BillboardWalk", Vector3.new(30, 0.25, 1.6), Vector3.new(0, 24.6, -26.2), frame, Color3.fromRGB(70, 70, 76), Enum.Material.DiamondPlate, folder)
	for _, face in { Enum.NormalId.Back, Enum.NormalId.Front } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 20
		gui.LightInfluence = 0.2
		gui.Parent = board
		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BorderSizePixel = 0
		bg.BackgroundColor3 = Color3.new(1, 1, 1)
		bg.Parent = gui
		local gradient = Instance.new("UIGradient")
		gradient.Color = ColorSequence.new(Color3.fromRGB(255, 70, 140), Color3.fromRGB(255, 190, 60))
		gradient.Rotation = 20
		gradient.Parent = bg
		local title = Instance.new("TextLabel")
		title.Size = UDim2.fromScale(0.94, 0.62)
		title.Position = UDim2.fromScale(0.03, 0.06)
		title.BackgroundTransparency = 1
		title.Text = string.upper(ownerName) .. " ENTERPRISES"
		title.TextColor3 = Color3.new(1, 1, 1)
		title.TextStrokeTransparency = 0
		title.Font = Enum.Font.LuckiestGuy
		title.TextScaled = true
		title.Parent = bg
		local line = Instance.new("TextLabel")
		line.Size = UDim2.fromScale(0.94, 0.25)
		line.Position = UDim2.fromScale(0.03, 0.7)
		line.BackgroundTransparency = 1
		line.Text = "Dallas runs on our business."
		line.TextColor3 = Color3.fromRGB(40, 20, 60)
		line.Font = Enum.Font.GothamBlack
		line.TextScaled = true
		line.Parent = bg
	end
	for _, sx in { -1, 0, 1 } do
		local lamp = makePart("BillboardLamp", Vector3.new(0.8, 0.5, 1.2), Vector3.new(sx * 10, 24.2, -25.6), frame, Color3.fromRGB(255, 250, 220), Enum.Material.Neon, folder)
		local light = Instance.new("SpotLight")
		light.Face = Enum.NormalId.Top
		light.Range = 14
		light.Brightness = 2
		light.Parent = lamp
	end
end

UPGRADE_BUILDERS.Blimp = function(folder, frame, ownerName)
	local center = Vector3.new(0, 62, 0)
	local body = makePart("BlimpBody", Vector3.new(9, 9, 9), center, frame, Color3.fromRGB(235, 235, 240), Enum.Material.SmoothPlastic, folder)
	local hull = Instance.new("SpecialMesh")
	hull.MeshType = Enum.MeshType.Sphere
	hull.Scale = Vector3.new(3.3, 1, 1) -- stretched sphere: about 30 long, 9 tall
	hull.Parent = body
	body.CanCollide = false
	makePart("Gondola", Vector3.new(7, 2, 3), center + Vector3.new(0, -5.2, 0), frame, Color3.fromRGB(30, 30, 36), Enum.Material.Metal, folder).CanCollide = false
	for _, sz in { -1, 1 } do
		makePart("BlimpFin", Vector3.new(4, 0.4, 4), center + Vector3.new(13.5, 0, sz * 2.5), frame, Color3.fromRGB(200, 40, 60), Enum.Material.SmoothPlastic, folder).CanCollide = false
	end
	makePart("BlimpFinUp", Vector3.new(4, 4, 0.4), center + Vector3.new(13.5, 2.8, 0), frame, Color3.fromRGB(200, 40, 60), Enum.Material.SmoothPlastic, folder).CanCollide = false
	for _, sz in { -1, 1 } do
		local banner = makePart("BlimpBanner", Vector3.new(18, 3.6, 0.1), center + Vector3.new(-1, 0, sz * 4.55), frame, Color3.fromRGB(200, 40, 60), Enum.Material.SmoothPlastic, folder)
		banner.CanCollide = false
		surfaceText(banner, if sz > 0 then Enum.NormalId.Back else Enum.NormalId.Front, string.upper(ownerName) .. " EMPIRE", Color3.fromRGB(255, 230, 120))
	end
	-- Gently bob up and down
	local parts = {}
	for _, part in folder:GetChildren() do
		if part:IsA("BasePart") and (string.sub(part.Name, 1, 5) == "Blimp" or part.Name == "Gondola") then
			parts[part] = part.CFrame
		end
	end
	task.spawn(function()
		local t = 0
		while body.Parent do
			t += 0.1
			local offset = CFrame.new(0, math.sin(t * 0.6) * 1.5, 0)
			for part, cf in parts do
				part.CFrame = offset * cf
			end
			task.wait(0.1)
		end
	end)
end

local function buildUpgrade(empire, upgradeId, ownerName, stars)
	local builder = UPGRADE_BUILDERS[upgradeId]
	if not builder then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "Upgrade_" .. upgradeId
	folder.Parent = empire.Folder
	local ok, err = pcall(builder, folder, plotFrame(empire.Plot), ownerName, stars, empire)
	if not ok then
		warn("[BusinessService] upgrade build failed:", upgradeId, err)
	end
end

----------------------------------------------------------------------
-- Staff: a worker behind the counter and a manager with a clipboard out front
----------------------------------------------------------------------
local function buildStaff(empire, businessId, staff)
	local building = empire.Buildings[businessId]
	if not building then
		return
	end
	local old = building.Model:FindFirstChild("Staff")
	if old then
		old:Destroy()
	end
	if not staff or not (staff.Worker or staff.Manager) then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "Staff"
	folder.Parent = building.Model
	local counter = building.Counter
	local ground = plotFrame(empire.Plot).Position.Y
	local first = building.Queue[1]
	local toward = Vector3.new(0, 0, 1)
	if first then
		local flat = Vector3.new(first.Position.X - counter.Position.X, 0, first.Position.Z - counter.Position.Z)
		if flat.Magnitude > 0.1 then
			toward = flat.Unit
		end
	end
	local side = Vector3.new(-toward.Z, 0, toward.X)
	if staff.Worker then
		-- Behind the counter, facing the customers
		local spot = Vector3.new(counter.Position.X, ground, counter.Position.Z) - toward * 1.8
		BusinessModels.Person(folder, CFrame.lookAt(spot, spot + toward), { Name = "Worker", Shirt = Color3.fromRGB(200, 40, 50), Apron = Color3.fromRGB(245, 245, 240), Hat = Color3.fromRGB(200, 40, 50) })
	end
	if staff.Manager then
		-- Out front beside the line, in a suit with a clipboard
		local spot = Vector3.new(counter.Position.X, ground, counter.Position.Z) + toward * 2.5 + side * 4
		local manager = BusinessModels.Person(folder, CFrame.lookAt(spot, spot - side), { Name = "Manager", Shirt = Color3.fromRGB(35, 35, 45), Pants = Color3.fromRGB(30, 30, 38), Item = Color3.fromRGB(245, 245, 240) })
		local torso = manager:FindFirstChild("Torso")
		if torso then
			makePart("Tie", Vector3.new(0.3, 1.4, 0.05), Vector3.zero, CFrame.new(), Color3.fromRGB(200, 40, 50), Enum.Material.SmoothPlastic, manager).CFrame = torso.CFrame * CFrame.new(0, 0.2, -0.53)
			for _, p in manager:GetChildren() do
				if p:IsA("BasePart") then
					p.Anchored = true
					p.CanCollide = false
				end
			end
		end
	end
end

-- Money per second, with staff, upgrades, franchise, home and 2x cash all counted (TycoonData.Income)
local function incomeOf(player, businesses)
	return TycoonData.Income(businesses, player:GetAttribute("IncomeBonus"), player:GetAttribute("DoubleCash") == true)
end

-- The next business the player can buy (the first one they don't own), or nil if they own all
local function nextBusiness(owned)
	for _, business in BusinessData.List do
		if not owned[business.Id] then
			return business
		end
	end
	return nil
end


----------------------------------------------------------------------
-- Plot decoration: walkways, a low fence with an entrance, lamps and flower beds
----------------------------------------------------------------------
local function decoratePlot(folder, frame)
	local path = Color3.fromRGB(205, 195, 180)
	-- Main walkway from the road to the back, and a cross path between the two rows
	makePart("Walkway", Vector3.new(4, 0.12, 50), Vector3.new(-8.5, 0.06, 0), frame, path, Enum.Material.Cobblestone, folder)
	makePart("Walkway", Vector3.new(4, 0.12, 50), Vector3.new(8.5, 0.06, 0), frame, path, Enum.Material.Cobblestone, folder)
	makePart("CrossPath", Vector3.new(52, 0.12, 4), Vector3.new(0, 0.06, -4), frame, path, Enum.Material.Cobblestone, folder)
	-- Low white fence around the sides and back
	local fence = Color3.fromRGB(240, 238, 230)
	for _, sx in { -1, 1 } do
		makePart("Fence", Vector3.new(0.3, 1.2, 54), Vector3.new(sx * 27.6, 1.4, 0), frame, fence, Enum.Material.WoodPlanks, folder)
		makePart("Fence", Vector3.new(0.3, 1.2, 54), Vector3.new(sx * 27.6, 0.6, 0), frame, fence, Enum.Material.WoodPlanks, folder).Transparency = 0.6
		for z = -26, 26, 6.5 do
			makePart("FencePost", Vector3.new(0.6, 2.4, 0.6), Vector3.new(sx * 27.6, 1.2, z), frame, fence, Enum.Material.Wood, folder)
		end
	end
	makePart("Fence", Vector3.new(55, 1.2, 0.3), Vector3.new(0, 1.4, -27.6), frame, fence, Enum.Material.WoodPlanks, folder)
	-- Lamp posts at the front corners and along the walkways
	for _, pos in { Vector3.new(-26, 0, 25), Vector3.new(26, 0, 25), Vector3.new(-26, 0, -26), Vector3.new(26, 0, -26), Vector3.new(-8.5, 0, -4), Vector3.new(8.5, 0, -4) } do
		makePart("LampPost", Vector3.new(0.4, 9, 0.4), pos + Vector3.new(0, 4.5, 0), frame, Color3.fromRGB(40, 40, 45), Enum.Material.Metal, folder)
		local head = makePart("LampHead", Vector3.new(1.2, 1.2, 1.2), pos + Vector3.new(0, 9.4, 0), frame, Color3.fromRGB(255, 230, 170), Enum.Material.Neon, folder)
		head.Shape = Enum.PartType.Ball
		local light = Instance.new("PointLight")
		light.Range = 16
		light.Brightness = 0.8
		light.Color = Color3.fromRGB(255, 220, 160)
		light.Parent = head
	end
	-- Flower beds at the front corners
	local flowers = { Color3.fromRGB(230, 70, 90), Color3.fromRGB(250, 210, 60), Color3.fromRGB(170, 90, 220), Color3.fromRGB(255, 140, 60) }
	for _, sx in { -1, 1 } do
		makePart("FlowerBed", Vector3.new(7, 0.6, 2.4), Vector3.new(sx * 22, 0.3, 26), frame, Color3.fromRGB(90, 60, 40), Enum.Material.Ground, folder)
		for k = 0, 5 do
			local flower = makePart("Flower", Vector3.new(0.8, 0.8, 0.8), Vector3.new(sx * 22 - 2.8 + k * 1.1, 0.9, 26 + (k % 2) * 0.6 - 0.3), frame, flowers[(k % #flowers) + 1], Enum.Material.SmoothPlastic, folder)
			flower.Shape = Enum.PartType.Ball
		end
	end
end

----------------------------------------------------------------------
-- Building the tycoon on the plot
----------------------------------------------------------------------
local refreshPad -- defined below (functions call each other)
local buildBusiness
local refreshCustomers
local serveCustomer

local function updateBuildingLabel(building, business, level)
	local income = BusinessData.IncomeAt(business, level)
	local stars = string.rep("*", BusinessModels.Stage(level))
	building.Label.Text = string.format("%s %s  Lv %d\n%s/sec", business.Name, stars, level, Format.Rate(income))
	if level >= BusinessData.MaxLevel then
		building.Prompt.ActionText = "Max Level"
		building.Prompt.Enabled = false
	else
		building.Prompt.ActionText = "Upgrade " .. Format.Money(BusinessData.UpgradeCost(business, level))
		building.Prompt.Enabled = true
	end
end

local function upgradeBusiness(player, business)
	local empire = empires[player]
	local businesses = getBusinessData(player)
	if not empire or not businesses or empire.Plot.Owner ~= player then
		return
	end
	local building = empire.Buildings[business.Id]
	local level = businesses.Owned[business.Id]
	if not building or not level then
		return
	end
	if not isNear(player, building.Model.PrimaryPart, TYCOON.UseDistance) then
		return
	end
	if level >= BusinessData.MaxLevel then
		notify(player, business.Name .. " is already max level!")
		return
	end

	local cost = BusinessData.UpgradeCost(business, level)
	if not EconomyService:RemoveCash(player, cost, "Upgrade " .. business.Name) then
		notify(player, "You need " .. Format.Money(cost) .. " cash to upgrade. Collect your register or use the ATM!")
		return
	end

	businesses.Owned[business.Id] = level + 1
	ProgressionService:AddXP(player, math.clamp(math.floor(cost / 40), 5, 400), "Upgrade " .. business.Name)
	GameEvents.Fire(player, "Upgrade")
	GameEvents.Fire(player, "Upgrade_" .. business.Id)
	if BusinessModels.Stage(level + 1) ~= BusinessModels.Stage(level) then
		-- The building grows into its next stage: rebuild it bigger and fancier
		local waiting = building.Waiting
		building.Model:Destroy()
		buildBusiness(player, empire, business, level + 1)
		empire.Buildings[business.Id].Waiting = waiting
		refreshCustomers(empire, business.Id)
		GameEvents.Fire(player, "BusinessStage")
		notify(player, string.format("%s grew into a bigger, better business! (level %d)", business.Name, level + 1))
	else
		updateBuildingLabel(building, business, level + 1)
		notify(player, string.format("%s upgraded to level %d!", business.Name, level + 1))
	end
end

-- Builds one business building on the player's plot (a detailed model from BusinessModels)
function buildBusiness(player, empire, business, level)
	local frame = plotFrame(empire.Plot) * CFrame.new(BusinessData.Spots[business.Spot])
	local model, counter, queue = BusinessModels.Build(business.Id, level, frame, empire.Folder)
	local body = model.PrimaryPart

	local label = makeBillboard(body, 50, math.max(business.Size.Y, 11), 70)

	-- Upgrade prompt (key F) on the building, Serve prompt (key E) on the counter
	local prompt = Instance.new("ProximityPrompt")
	prompt.ObjectText = business.Name
	prompt.HoldDuration = 0.4
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonY
	prompt.UIOffset = Vector2.new(0, 60)
	prompt.Parent = body
	prompt.Triggered:Connect(function(who)
		upgradeBusiness(who, business)
	end)

	local servePrompt = Instance.new("ProximityPrompt")
	servePrompt.ActionText = "Serve Customer"
	servePrompt.ObjectText = business.Name
	servePrompt.HoldDuration = 0.5
	servePrompt.MaxActivationDistance = 10
	servePrompt.RequiresLineOfSight = false
	servePrompt.Enabled = false
	servePrompt.Parent = counter
	servePrompt.Triggered:Connect(function(who)
		serveCustomer(who, business)
	end)

	local customers = Instance.new("Folder")
	customers.Name = "Customers"
	customers.Parent = model

	local building = {
		Model = model, Label = label, Prompt = prompt, Counter = counter, ServePrompt = servePrompt,
		Queue = queue, Waiting = 0, Customers = customers, NextCustomer = os.clock() + CUSTOMER_EVERY,
	}
	empire.Buildings[business.Id] = building
	updateBuildingLabel(building, business, level)
	local businesses = getBusinessData(player)
	if businesses then
		buildStaff(empire, business.Id, businesses.Staff[business.Id])
	end
end

-- Shows the waiting customers as little people standing in line
function refreshCustomers(empire, businessId)
	local building = empire.Buildings[businessId]
	if not building then
		return
	end
	building.Customers:ClearAllChildren()
	local shown = math.min(building.Waiting, #building.Queue)
	for k = 1, shown do
		BusinessModels.Person(building.Customers, building.Queue[k], { Name = "Customer" })
	end
	building.ServePrompt.Enabled = building.Waiting > 0
	local rush = empire.Rush and empire.Rush.Id == businessId
	building.ServePrompt.ActionText = if rush then "Serve (RUSH x2!)" else "Serve Customer"
end

-- Serving a waiting customer pays a tip right away (server checks distance, line and cooldown)
function serveCustomer(player, business)
	local empire = empires[player]
	local businesses = getBusinessData(player)
	if not empire or not businesses or empire.Plot.Owner ~= player then
		return
	end
	local building = empire.Buildings[business.Id]
	local level = businesses.Owned[business.Id]
	if not building or not level or building.Waiting <= 0 then
		return
	end
	if not isNear(player, building.Counter, TYCOON.UseDistance) then
		return
	end
	local now = os.clock()
	if lastServe[player] and now - lastServe[player] < SERVE_COOLDOWN then
		return
	end
	lastServe[player] = now

	local rush = empire.Rush and empire.Rush.Id == business.Id and now < empire.Rush.Ends
	local tip = math.max(3, math.floor(BusinessData.IncomeAt(business, level) * 5))
	if rush then
		tip *= 2
	end
	if player:GetAttribute("DoubleCash") then
		tip *= 2
	end
	building.Waiting -= 1
	refreshCustomers(empire, business.Id)
	if EconomyService:AddCash(player, tip, "Served a customer") then
		ProgressionService:AddXP(player, if rush then 4 else 2, "Served a customer")
		RemoteService:FireClient(player, "Notify", string.format("Served! +%s tip%s", Format.Money(tip), if rush then " (RUSH x2)" else ""))
	end
	GameEvents.Fire(player, "Serve")
	GameEvents.Fire(player, "Serve_" .. business.Id)
	if rush then
		GameEvents.Fire(player, "RushServe")
	end
end

local function buyBusiness(player)
	local empire = empires[player]
	local businesses, data = getBusinessData(player)
	if not empire or not businesses or empire.Plot.Owner ~= player or not empire.Pad then
		return
	end
	if not isNear(player, empire.Pad, TYCOON.UseDistance) then
		return
	end

	local business = nextBusiness(businesses.Owned)
	if not business then
		return
	end
	if data.Level < business.RequiredLevel then
		notify(player, string.format("%s unlocks at level %d. Do missions to level up!", business.Name, business.RequiredLevel))
		return
	end
	if not EconomyService:RemoveCash(player, business.Cost, "Buy " .. business.Name) then
		notify(player, "You need " .. Format.Money(business.Cost) .. " cash. Collect your register or use the ATM!")
		return
	end

	businesses.Owned[business.Id] = 1
	buildBusiness(player, empire, business, 1)
	refreshPad(player)
	GameEvents.Fire(player, "BuyBusiness")
	GameEvents.Fire(player, "Buy_" .. business.Id)
	ProgressionService:AddXP(player, math.clamp(math.floor(business.Cost / 20), 10, 800), "Buy " .. business.Name)
	notify(player, "You opened a " .. business.Name .. "! It earns money into your Cash Register.")
end

-- Shows a glowing "buy" pad where the next business will go (or removes it when all are bought)
function refreshPad(player)
	local empire = empires[player]
	local businesses, data = getBusinessData(player)
	if not empire or not businesses then
		return
	end
	if empire.Pad then
		empire.Pad:Destroy()
		empire.Pad = nil
	end

	local business = nextBusiness(businesses.Owned)
	if not business then
		return
	end

	local frame = plotFrame(empire.Plot) * CFrame.new(BusinessData.Spots[business.Spot])
	local pad = makePart("BuyPad", Vector3.new(8, 0.4, 8), Vector3.new(0, 0.2, 0), frame, Color3.fromRGB(70, 220, 110), Enum.Material.Neon, empire.Folder)
	-- A solid button box in the middle of the pad holds the sign and the "Buy" prompt
	local button = makePart("BuyButton", Vector3.new(3, 2.6, 3), Vector3.new(0, 1.7, 0), frame, Color3.fromRGB(40, 40, 48), Enum.Material.Metal, pad)
	makePart("ButtonTop", Vector3.new(3.2, 0.4, 3.2), Vector3.new(0, 3.2, 0), frame, Color3.fromRGB(70, 220, 110), Enum.Material.Neon, pad)

	local locked = data.Level < business.RequiredLevel
	local label = makeBillboard(button, 60, 4, 80)
	if locked then
		label.Text = string.format("%s\n%s  (Level %d needed)", business.Name, Format.Money(business.Cost), business.RequiredLevel)
		label.TextColor3 = Color3.fromRGB(255, 170, 170)
		pad.Color = Color3.fromRGB(200, 90, 90)
	else
		label.Text = string.format("%s\n%s  -  earns %s/sec", business.Name, Format.Money(business.Cost), Format.Rate(business.Income))
	end

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Buy " .. Format.Money(business.Cost)
	prompt.ObjectText = business.Name
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = button
	prompt.Triggered:Connect(function(who)
		buyBusiness(who)
	end)
	-- Classic tycoon: just step on the pad to buy (the server still checks everything)
	local lastTouch = {}
	local function onTouched(hit)
		local who = Players:GetPlayerFromCharacter(hit.Parent)
		if not who or who ~= empire.Plot.Owner then
			return
		end
		local now = os.clock()
		if lastTouch[who] and now - lastTouch[who] < 2 then
			return
		end
		lastTouch[who] = now
		buyBusiness(who)
	end
	pad.Touched:Connect(onTouched)
	button.Touched:Connect(onTouched)

	empire.Pad = pad
end

local function updateRegisterLabel(empire, businesses)
	local income = incomeOf(empire.Plot.Owner, businesses)
	empire.RegisterLabel.Text = string.format("CASH REGISTER\n%s  (+%s/sec)", Format.Money(math.floor(businesses.Register)), Format.Rate(income))
	-- Stacks of cash appear on the booth as the register fills up
	local cap = math.max(income * TYCOON.RegisterCapSeconds * TycoonData.RegisterHours(businesses), 1)
	local fill = math.clamp(businesses.Register / cap, 0, 1)
	for index, stack in empire.MoneyStacks or {} do
		stack.Transparency = if fill >= index / (#empire.MoneyStacks + 1) then 0 else 1
	end
	if empire.FullSign then
		empire.FullSign.Enabled = fill >= 0.999
	end
end

local function collect(player)
	local empire = empires[player]
	local businesses = getBusinessData(player)
	if not empire or not businesses or empire.Plot.Owner ~= player then
		return
	end
	if not isNear(player, empire.Register, TYCOON.UseDistance) then
		return
	end
	local amount = math.floor(businesses.Register)
	if amount <= 0 then
		notify(player, "The register is empty. Buy businesses to earn money!")
		return
	end
	if EconomyService:AddCash(player, amount, "Business income") then
		businesses.Register -= amount
		updateRegisterLabel(empire, businesses)
		notify(player, "Collected " .. Format.Money(amount) .. "!")
		GameEvents.Fire(player, "Collect", amount)
	end
end

-- Builds the whole empire (register, owned businesses, buy pad) when a player gets a plot
local function onPlotClaimed(player, plot)
	local businesses = getBusinessData(player)
	if not businesses then
		return
	end

	local folder = Instance.new("Folder")
	folder.Name = "Empire_" .. player.Name
	folder.Parent = plot.Model

	local empire = { Plot = plot, Folder = folder, Buildings = {}, Pad = nil }
	empires[player] = empire

	local frame = plotFrame(plot)
	decoratePlot(folder, frame)
	-- Cash booth: a little kiosk with a green roof, the register and stacks of money that grow
	local spot = BusinessData.RegisterSpot
	makePart("BoothFloor", Vector3.new(7, 0.3, 5), spot + Vector3.new(0, 0.15, -0.5), frame, Color3.fromRGB(230, 225, 215), Enum.Material.Marble, folder)
	for _, x in { -3.2, 3.2 } do
		for _, z in { -2.6, 1.6 } do
			makePart("BoothPost", Vector3.new(0.4, 6.5, 0.4), spot + Vector3.new(x, 3.4, z), frame, Color3.fromRGB(240, 195, 70), Enum.Material.Metal, folder)
		end
	end
	makePart("BoothRoof", Vector3.new(7.6, 0.5, 5.4), spot + Vector3.new(0, 6.9, -0.5), frame, Color3.fromRGB(40, 150, 80), Enum.Material.Metal, folder)
	makePart("BoothRoofTrim", Vector3.new(7.8, 0.3, 5.6), spot + Vector3.new(0, 6.6, -0.5), frame, Color3.fromRGB(240, 195, 70), Enum.Material.Metal, folder)
	local dollar = makePart("BoothSign", Vector3.new(2.4, 2.4, 0.3), spot + Vector3.new(0, 8.4, 1.6), frame, Color3.fromRGB(80, 230, 120), Enum.Material.Neon, folder)
	local dollarGui = Instance.new("SurfaceGui")
	dollarGui.Face = Enum.NormalId.Back
	dollarGui.Parent = dollar
	local dollarText = Instance.new("TextLabel")
	dollarText.Size = UDim2.fromScale(1, 1)
	dollarText.BackgroundTransparency = 1
	dollarText.Text = "$"
	dollarText.TextScaled = true
	dollarText.Font = Enum.Font.GothamBlack
	dollarText.TextColor3 = Color3.fromRGB(20, 70, 35)
	dollarText.Parent = dollarGui
	local register = makePart("Register", Vector3.new(4, 3.5, 2.5), spot + Vector3.new(0, 2.05, 0), frame, Color3.fromRGB(45, 45, 55), Enum.Material.Metal, folder)
	makePart("RegisterTop", Vector3.new(4.2, 0.4, 2.7), spot + Vector3.new(0, 4, 0), frame, Color3.fromRGB(80, 230, 120), Enum.Material.Neon, folder)
	makePart("RegisterScreen", Vector3.new(1.6, 1, 0.2), spot + Vector3.new(-1, 4.8, 0.6), frame, Color3.fromRGB(30, 30, 35), Enum.Material.SmoothPlastic, folder)
	empire.MoneyStacks = {}
	for k = 0, 5 do
		local stack = makePart("MoneyStack", Vector3.new(1.4, 0.5 + (k % 3) * 0.3, 0.8), spot + Vector3.new(-2.6 + (k % 3) * 0.9 + (if k >= 3 then 4.2 else 0) - (if k >= 3 then 2.7 else 0), 4.45 + (k % 3) * 0.15, -1.6), frame, Color3.fromRGB(90, 170, 80), Enum.Material.SmoothPlastic, folder)
		stack.CanCollide = false
		stack.Transparency = 1
		table.insert(empire.MoneyStacks, stack)
	end
	makePart("BackShelf", Vector3.new(6, 3.6, 0.8), spot + Vector3.new(0, 2.1, -1.6), frame, Color3.fromRGB(95, 62, 38), Enum.Material.Wood, folder)
	empire.Register = register
	empire.RegisterLabel = makeBillboard(register, 60, 7.5, 80)
	empire.RegisterLabel.TextColor3 = Color3.fromRGB(140, 255, 160)
	local full = Instance.new("BillboardGui")
	full.Size = UDim2.fromOffset(200, 34)
	full.StudsOffset = Vector3.new(0, 10, 0)
	full.MaxDistance = 120
	full.Enabled = false
	full.Parent = register
	local fullText = Instance.new("TextLabel")
	fullText.Size = UDim2.fromScale(1, 1)
	fullText.BackgroundColor3 = Color3.fromRGB(200, 40, 40)
	fullText.TextColor3 = Color3.new(1, 1, 1)
	fullText.Font = Enum.Font.GothamBlack
	fullText.TextScaled = true
	fullText.Text = "REGISTER FULL - COLLECT!"
	fullText.Parent = full
	empire.FullSign = full

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Collect"
	prompt.ObjectText = "Cash Register"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = register
	prompt.Triggered:Connect(collect)

	for _, business in BusinessData.List do
		local level = businesses.Owned[business.Id]
		if level then
			level = math.clamp(math.floor(tonumber(level) or 1), 1, BusinessData.MaxLevel)
			businesses.Owned[business.Id] = level
			buildBusiness(player, empire, business, level)
		end
	end
	refreshPad(player)
	for _, upgrade in TycoonData.Upgrades do
		if businesses.Upgrades[upgrade.Id] then
			buildUpgrade(empire, upgrade.Id, player.DisplayName, businesses.Franchises)
		end
	end

	-- Offline earnings: businesses kept working (at half speed) while you were away
	local last = tonumber(businesses.LastOnline)
	if last then
		local away = os.time() - last
		local income = incomeOf(player, businesses)
		local cap = income * TYCOON.RegisterCapSeconds * TycoonData.RegisterHours(businesses)
		if away >= TycoonData.OfflineMinSeconds and income > 0 and businesses.Register < cap then
			local earned = math.floor(math.min(income * away * TycoonData.OfflineRate, cap - businesses.Register))
			if earned > 0 then
				businesses.Register += earned
				task.delay(6, function()
					if player.Parent == Players then
						local hours = math.floor(away / 3600)
						local minutes = math.floor((away % 3600) / 60)
						notify(player, string.format("Welcome back! While you were away (%dh %dm) your businesses earned %s. Collect it at your register!", hours, minutes, Format.Money(earned)))
					end
				end)
			end
		end
	end
	businesses.LastOnline = os.time()
	updateRegisterLabel(empire, businesses)
end

local function onPlotReleased(player)
	local empire = empires[player]
	if empire then
		empire.Folder:Destroy()
		empires[player] = nil
	end
	lastServe[player] = nil
end

----------------------------------------------------------------------
-- EMPIRE panel requests (TycoonAction): hire staff, buy upgrades, franchise
-- The client only asks; every price, level and ownership rule is checked here.
----------------------------------------------------------------------
local lastAction = {}

local function tycoonInfo(player, businesses, data)
	local income, breakdown = incomeOf(player, businesses)
	local list = {}
	for _, business in BusinessData.List do
		local staff = businesses.Staff[business.Id] or {}
		table.insert(list, {
			Id = business.Id,
			Name = business.Name,
			Level = businesses.Owned[business.Id],
			Worker = staff.Worker == true,
			Manager = staff.Manager == true,
			WorkerCost = TycoonData.StaffCost(business, "Worker"),
			ManagerCost = TycoonData.StaffCost(business, "Manager"),
		})
	end
	local upgrades = {}
	for _, upgrade in TycoonData.Upgrades do
		table.insert(upgrades, { Id = upgrade.Id, Owned = businesses.Upgrades[upgrade.Id] == true })
	end
	return {
		Income = income,
		Breakdown = breakdown,
		Businesses = list,
		Upgrades = upgrades,
		Franchises = businesses.Franchises,
		FranchiseCost = TycoonData.FranchiseCost(businesses.Franchises),
		CanFranchise = TycoonData.CanFranchise(businesses.Owned),
		Level = data.Level,
		RegisterHours = TycoonData.RegisterHours(businesses),
	}
end

local function rebuildArch(player, empire, businesses)
	local old = empire.Folder:FindFirstChild("Upgrade_Arch")
	if old then
		old:Destroy()
		buildUpgrade(empire, "Arch", player.DisplayName, businesses.Franchises)
	end
end

local function hire(player, empire, businesses, data, businessId, role)
	local business = type(businessId) == "string" and BusinessData.Get(businessId)
	if not business then
		return false, "Unknown business."
	end
	local level = businesses.Owned[business.Id]
	if not level then
		return false, "Buy the " .. business.Name .. " first."
	end
	local info = TycoonData.Staff[role]
	if level < info.RequiredBusinessLevel then
		return false, string.format("Upgrade the %s to level %d first.", business.Name, info.RequiredBusinessLevel)
	end
	businesses.Staff[business.Id] = businesses.Staff[business.Id] or {}
	local staff = businesses.Staff[business.Id]
	if staff[role] then
		return false, "Already hired."
	end
	if role == "Manager" and not staff.Worker then
		return false, "Hire a worker first."
	end
	local cost = TycoonData.StaffCost(business, role)
	if not EconomyService:RemoveCash(player, cost, "Hire " .. role) then
		return false, "You need " .. Format.Money(cost) .. " cash."
	end
	staff[role] = true
	buildStaff(empire, business.Id, staff)
	updateRegisterLabel(empire, businesses)
	ProgressionService:AddXP(player, math.clamp(math.floor(cost / 40), 10, 1500), "Hire " .. role)
	GameEvents.Fire(player, "HireStaff")
	GameEvents.Fire(player, "Hire" .. role)
	local _ = data
	return true, string.format("Hired a %s at your %s!", string.lower(role), business.Name)
end

local function buyUpgrade(player, empire, businesses, data, upgradeId)
	local upgrade = type(upgradeId) == "string" and TycoonData.GetUpgrade(upgradeId)
	if not upgrade then
		return false, "Unknown upgrade."
	end
	if businesses.Upgrades[upgrade.Id] then
		return false, "Already built."
	end
	if data.Level < upgrade.RequiredLevel then
		return false, string.format("Unlocks at level %d.", upgrade.RequiredLevel)
	end
	if not EconomyService:RemoveCash(player, upgrade.Price, "Empire upgrade " .. upgrade.Name) then
		return false, "You need " .. Format.Money(upgrade.Price) .. " cash."
	end
	businesses.Upgrades[upgrade.Id] = true
	buildUpgrade(empire, upgrade.Id, player.DisplayName, businesses.Franchises)
	updateRegisterLabel(empire, businesses)
	ProgressionService:AddXP(player, math.clamp(math.floor(upgrade.Price / 30), 50, 5000), "Empire upgrade")
	GameEvents.Fire(player, "BuyUpgrade")
	return true, string.format("Built the %s! All businesses now earn +%d%% more.", upgrade.Name, math.floor(upgrade.Bonus * 100 + 0.5))
end

local function franchise(player, empire, businesses)
	if businesses.Franchises >= TycoonData.MaxFranchises then
		return false, "Your empire is fully franchised. Legend status!"
	end
	if not TycoonData.CanFranchise(businesses.Owned) then
		return false, "Get every business to level " .. BusinessData.MaxLevel .. " first."
	end
	local cost = TycoonData.FranchiseCost(businesses.Franchises)
	if not EconomyService:RemoveCash(player, cost, "Franchise") then
		return false, "Franchising costs " .. Format.Money(cost) .. " cash."
	end
	-- Sell the businesses as franchises: they (and their staff) reset, the bonus stays forever.
	-- Empire upgrades and the money in the register are kept.
	businesses.Franchises += 1
	businesses.Owned = {}
	businesses.Staff = {}
	for _, building in empire.Buildings do
		building.Model:Destroy()
	end
	empire.Buildings = {}
	empire.Rush = nil
	refreshPad(player)
	rebuildArch(player, empire, businesses)
	updateRegisterLabel(empire, businesses)
	ProgressionService:AddXP(player, 25000, "Franchise")
	GameEvents.Fire(player, "Franchise")
	return true, string.format("FRANCHISED! Your empire now earns +%d%% forever. Time to build it again, bigger.", math.floor(businesses.Franchises * TycoonData.FranchiseBonus * 100 + 0.5))
end

local function onTycoonAction(player, action, arg)
	if lastAction[player] and os.clock() - lastAction[player] < 0.4 then
		return false, "Slow down."
	end
	lastAction[player] = os.clock()
	local empire = empires[player]
	local businesses, data = getBusinessData(player)
	if not empire or not businesses or empire.Plot.Owner ~= player then
		return false, "Your plot isn't ready yet."
	end
	local ok, message
	if action == "Info" then
		return true, tycoonInfo(player, businesses, data)
	elseif action == "HireWorker" then
		ok, message = hire(player, empire, businesses, data, arg, "Worker")
	elseif action == "HireManager" then
		ok, message = hire(player, empire, businesses, data, arg, "Manager")
	elseif action == "BuyUpgrade" then
		ok, message = buyUpgrade(player, empire, businesses, data, arg)
	elseif action == "Franchise" then
		ok, message = franchise(player, empire, businesses)
	else
		return false, "Unknown action."
	end
	return ok, { Message = message, Info = tycoonInfo(player, businesses, data) }
end

----------------------------------------------------------------------
-- Lifecycle (called by ServerMain)
----------------------------------------------------------------------
function BusinessService:Init()
	PlotService:OnClaimed(onPlotClaimed)
	PlotService:OnReleased(onPlotReleased)
end

function BusinessService:Start()
	RemoteService:SetFunction("TycoonAction", onTycoonAction)
	Players.PlayerRemoving:Connect(function(player)
		lastAction[player] = nil
	end)
	-- Every second, each player's businesses put money into their register (up to a limit)
	task.spawn(function()
		while true do
			task.wait(1)
			for player, empire in empires do
				local businesses = getBusinessData(player)
				if businesses and player.Parent == Players then
					-- Staff, empire upgrades, franchises, a comfy home (IncomeBonus) and 2x cash all count
					local income = incomeOf(player, businesses)
					local cap = math.max(income * TYCOON.RegisterCapSeconds * TycoonData.RegisterHours(businesses), 0)
					businesses.LastOnline = os.time()
					if income > 0 and businesses.Register < cap then
						businesses.Register = math.min(businesses.Register + income, cap)
					end
					updateRegisterLabel(empire, businesses)
				end
			end
		end
	end)

	-- Customers arrive at every business; now and then a RUSH HOUR hits one of them
	task.spawn(function()
		while true do
			task.wait(0.5)
			local now = os.clock()
			for player, empire in empires do
				local businesses = getBusinessData(player)
				if businesses and player.Parent == Players then
					-- Rush hour bookkeeping
					if empire.Rush and now >= empire.Rush.Ends then
						local ended = empire.Rush.Id
						empire.Rush = nil
						refreshCustomers(empire, ended)
						notify(player, "Rush hour is over. Nice hustle!")
					end
					empire.NextRush = empire.NextRush or (now + math.random(150, 270))
					if not empire.Rush and now >= empire.NextRush then
						empire.NextRush = now + math.random(240, 420)
						local owned = {}
						for id in businesses.Owned do
							if empire.Buildings[id] then
								table.insert(owned, id)
							end
						end
						if #owned > 0 then
							local id = owned[math.random(1, #owned)]
							empire.Rush = { Id = id, Ends = now + RUSH_LENGTH }
							local business = BusinessData.Get(id)
							notify(player, string.format("RUSH HOUR at your %s! Serve customers for DOUBLE tips (60s)", business.Name))
						end
					end
					-- Workers serve waiting customers on their own (tips go into the register)
					for id, building in empire.Buildings do
						local staff = businesses.Staff[id]
						if staff and staff.Worker and building.Waiting > 0 then
							local every = TycoonData.Staff.Worker.ServeEvery / (if staff.Manager then 2 else 1)
							building.NextAutoServe = building.NextAutoServe or (now + every)
							if now >= building.NextAutoServe then
								building.NextAutoServe = now + every
								local business = BusinessData.Get(id)
								local level = businesses.Owned[id] or 1
								local tip = math.max(3, BusinessData.IncomeAt(business, level) * 5) * TycoonData.Staff.Worker.TipShare
								if empire.Rush and empire.Rush.Id == id then
									tip *= 2
								end
								local income = incomeOf(player, businesses)
								local cap = income * TYCOON.RegisterCapSeconds * TycoonData.RegisterHours(businesses)
								businesses.Register = math.min(businesses.Register + tip, math.max(cap, businesses.Register))
								building.Waiting -= 1
								refreshCustomers(empire, id)
							end
						end
					end
					for id, building in empire.Buildings do
						local rush = empire.Rush and empire.Rush.Id == id
						if now >= building.NextCustomer then
							building.NextCustomer = now + (if rush then RUSH_CUSTOMER_EVERY else CUSTOMER_EVERY)
							if building.Waiting < MAX_WAITING then
								building.Waiting += 1
								refreshCustomers(empire, id)
							end
						end
					end
				end
			end
		end
	end)

	-- A level-up can unlock the next business, so refresh the buy pad
	local lastLevels = {}
	task.spawn(function()
		while true do
			task.wait(2)
			for player in empires do
				local data = DataService:GetData(player)
				if data and lastLevels[player] ~= data.Level then
					if lastLevels[player] ~= nil then
						refreshPad(player)
					end
					lastLevels[player] = data.Level
				end
			end
			for player in lastLevels do
				if not empires[player] then
					lastLevels[player] = nil
				end
			end
		end
	end)

	print(string.format("[BusinessService] Ready: %d businesses", #BusinessData.List))
end

-- Studio only (DevService /tycoonpreview): builds every upgrade and staff member on the plot
-- so they can be looked at. Nothing is saved and nothing is bought.
function BusinessService:Preview(player)
	local empire = empires[player]
	if not empire or not game:GetService("RunService"):IsStudio() then
		return false
	end
	for _, upgrade in TycoonData.Upgrades do
		if not empire.Folder:FindFirstChild("Upgrade_" .. upgrade.Id) then
			buildUpgrade(empire, upgrade.Id, player.DisplayName, 1)
		end
	end
	for id in empire.Buildings do
		buildStaff(empire, id, { Worker = true, Manager = true })
	end
	return true
end

-- Total money per second a player's businesses make (for other systems)
function BusinessService:GetIncome(player)
	local businesses = getBusinessData(player)
	return if businesses then (incomeOf(player, businesses)) else 0
end

return BusinessService
