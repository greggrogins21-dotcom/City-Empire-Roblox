-- TownService
-- Location: ServerScriptService > Services > TownService (ModuleScript)
-- Builds the towns around Dallas (TownData): countryside ground, a highway out of the city to
-- each town, and the towns themselves: a main street of shops you can walk into (the doors hook
-- into InteriorService like city shops), a bank, a gas station, a town square, neighborhoods of
-- homes, graffiti and murals, and one big landmark per town:
--   Plano: Willow Creek Mall (walk-in, with stores inside)     Mesquite: the rodeo arena
--   Irving: Las Colinas office towers and mustang statues      Arlington: a ballpark
-- Some shops can be robbed (WantedService). Runs right after MapService, before InteriorService.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local TownData = require(Shared:WaitForChild("TownData"))
local CarModels = require(Shared:WaitForChild("CarModels"))
local BusinessModels = require(Shared:WaitForChild("BusinessModels"))
local WantedService = require(script.Parent:WaitForChild("WantedService"))

local TownService = {}

local rng = Random.new(Config.Map.Seed + 7070)
local partCount = 0

local GRASS = Color3.fromRGB(85, 135, 65)
local ASPHALT = Color3.fromRGB(45, 45, 50)
local SIDEWALK = Color3.fromRGB(190, 188, 182)
local DARK = Color3.fromRGB(35, 35, 40)
local WHITE = Color3.fromRGB(240, 240, 235)
local YELLOW = Color3.fromRGB(230, 200, 60)
local GLASS = Color3.fromRGB(140, 185, 210)
local GOLD = Color3.fromRGB(240, 195, 70)
local GROUND = 0.6 -- top of sidewalks and building floors

----------------------------------------------------------------------
-- Part helpers
----------------------------------------------------------------------
local function part(name, size, cframe, color, material, parent, props)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = if typeof(cframe) == "Vector3" then CFrame.new(cframe) else cframe
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if props then
		for key, value in props do
			p[key] = value
		end
	end
	p.Parent = parent
	partCount += 1
	return p
end
local function wedge(name, size, cframe, color, material, parent)
	local p = Instance.new("WedgePart")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Parent = parent
	partCount += 1
	return p
end
local function cylinder(name, length, diameter, cframe, color, material, parent)
	-- Cylinders lie along X; this stands them up
	return part(name, Vector3.new(length, diameter, diameter), cframe * CFrame.Angles(0, 0, math.rad(90)), color, material, parent, { Shape = Enum.PartType.Cylinder })
end
local function ball(name, size, position, color, material, parent)
	return part(name, Vector3.new(size, size, size), position, color, material, parent, { Shape = Enum.PartType.Ball })
end
local function folderOf(name, parent)
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end
local function pick(list)
	return list[rng:NextInteger(1, #list)]
end
local function chance(p)
	return rng:NextNumber() < p
end

local function signText(p, face, text, color, font, background)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 25
	gui.LightInfluence = 0.2
	gui.Parent = p
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = if background then 0 else 1
	label.BackgroundColor3 = background or Color3.new(0, 0, 0)
	label.Text = text
	label.TextColor3 = color
	label.Font = font or Enum.Font.GothamBlack
	label.TextScaled = true
	label.Parent = gui
	return label
end

-- A painted mural or graffiti piece on a flat panel's face
local ART_WORDS = { "BIG D", "TEXAS", "HUSTLE", "Y'ALL", "DREAM BIG", "LONE STAR", "STAY REAL", "NO LIMITS", "HOWDY", "GRIND" }
local ART_FONTS = { Enum.Font.Bangers, Enum.Font.PermanentMarker, Enum.Font.LuckiestGuy, Enum.Font.FredokaOne }
local ART_COLORS = {
	{ Color3.fromRGB(255, 90, 120), Color3.fromRGB(255, 200, 60) },
	{ Color3.fromRGB(40, 120, 220), Color3.fromRGB(80, 230, 200) },
	{ Color3.fromRGB(140, 60, 200), Color3.fromRGB(255, 120, 60) },
	{ Color3.fromRGB(30, 150, 90), Color3.fromRGB(250, 230, 90) },
}
local function mural(panel, face, word, tagged)
	local palette = pick(ART_COLORS)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 10
	gui.LightInfluence = 0.6
	gui.Parent = panel
	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BorderSizePixel = 0
	bg.BackgroundColor3 = Color3.new(1, 1, 1)
	bg.BackgroundTransparency = if tagged then 1 else 0
	bg.Parent = gui
	if not tagged then
		local gradient = Instance.new("UIGradient")
		gradient.Color = ColorSequence.new(palette[1], palette[2])
		gradient.Rotation = rng:NextInteger(0, 90)
		gradient.Parent = bg
		for _ = 1, rng:NextInteger(3, 5) do
			local blob = Instance.new("Frame")
			local size = rng:NextNumber(0.15, 0.4)
			blob.Size = UDim2.fromScale(size, size * 2)
			blob.Position = UDim2.fromScale(rng:NextNumber(-0.1, 0.9), rng:NextNumber(-0.2, 0.8))
			blob.BackgroundColor3 = pick({ Color3.new(1, 1, 1), Color3.fromRGB(20, 20, 30), palette[1]:Lerp(Color3.new(1, 1, 1), 0.4) })
			blob.BackgroundTransparency = 0.25
			blob.BorderSizePixel = 0
			blob.Parent = bg
			local round = Instance.new("UICorner")
			round.CornerRadius = UDim.new(1, 0)
			round.Parent = blob
		end
	end
	-- Graffiti tags: several spray-painted words at angles
	local count = if tagged then rng:NextInteger(3, 5) else 1
	for k = 1, count do
		local label = Instance.new("TextLabel")
		label.Size = if tagged then UDim2.fromScale(rng:NextNumber(0.25, 0.45), rng:NextNumber(0.25, 0.4)) else UDim2.fromScale(0.9, 0.6)
		label.Position = if tagged then UDim2.fromScale(rng:NextNumber(0, 0.7), rng:NextNumber(0, 0.6)) else UDim2.fromScale(0.05, 0.2)
		label.BackgroundTransparency = 1
		label.Text = if tagged then pick({ "KING", "REX", "ZOOM", "DEX", "FLY", "BIG D", "ACE", "NOVA", "TX", "MOJO", "SK8" }) else (word or pick(ART_WORDS))
		label.TextColor3 = if tagged then pick({ Color3.fromRGB(255, 80, 160), Color3.fromRGB(80, 220, 255), Color3.fromRGB(255, 230, 60), Color3.fromRGB(120, 255, 120), Color3.fromRGB(255, 120, 40) }) else Color3.new(1, 1, 1)
		label.TextStrokeColor3 = Color3.fromRGB(20, 20, 30)
		label.TextStrokeTransparency = 0
		label.Font = pick(ART_FONTS)
		label.TextScaled = true
		label.Rotation = rng:NextInteger(-12, 12)
		label.Parent = bg
		local _ = k
	end
end

----------------------------------------------------------------------
-- Small props
----------------------------------------------------------------------
local function tree(folder, position, scale, kind)
	scale = scale or 1
	if kind == "Palm" then
		for k = 0, 5 do
			part("PalmTrunk", Vector3.new(0.9, 1.8, 0.9) * scale, position + Vector3.new(k * 0.15, (1 + k * 1.7) * scale, 0), Color3.fromRGB(140, 105, 70), Enum.Material.Wood, folder)
		end
		local top = position + Vector3.new(0.9, 11 * scale, 0)
		for n = 0, 5 do
			part("PalmLeaf", Vector3.new(1.4, 0.25, 6) * scale, CFrame.new(top) * CFrame.Angles(0, n / 6 * math.pi * 2, 0) * CFrame.new(0, -0.6, -2.6 * scale) * CFrame.Angles(math.rad(-22), 0, 0), Color3.fromRGB(60, 150, 60), Enum.Material.Grass, folder)
		end
		return
	end
	part("Trunk", Vector3.new(1.2, 6, 1.2) * scale, position + Vector3.new(0, 3 * scale, 0), Color3.fromRGB(105, 75, 50), Enum.Material.Wood, folder)
	local leaf = pick({ Color3.fromRGB(70, 130, 60), Color3.fromRGB(60, 115, 50), Color3.fromRGB(85, 145, 70) })
	ball("Leaves", 7 * scale, position + Vector3.new(0, 7.5 * scale, 0), leaf, Enum.Material.Grass, folder)
	ball("Leaves", 5 * scale, position + Vector3.new(1.5 * scale, 9.5 * scale, 0.5 * scale), leaf:Lerp(Color3.new(1, 1, 1), 0.08), Enum.Material.Grass, folder)
end

local function streetLamp(folder, cf)
	part("LampPole", Vector3.new(0.5, 14, 0.5), cf * CFrame.new(0, 7, 0), Color3.fromRGB(50, 50, 56), Enum.Material.Metal, folder)
	part("LampArm", Vector3.new(0.3, 0.3, 4), cf * CFrame.new(0, 13.8, -2), Color3.fromRGB(50, 50, 56), Enum.Material.Metal, folder)
	local head = part("LampHead", Vector3.new(1.4, 0.5, 2), cf * CFrame.new(0, 13.6, -4), Color3.fromRGB(255, 235, 180), Enum.Material.Neon, folder)
	local light = Instance.new("SpotLight")
	light.Face = Enum.NormalId.Bottom
	light.Range = 30
	light.Brightness = 1.4
	light.Angle = 100
	light.Color = Color3.fromRGB(255, 220, 170)
	light.Parent = head
end

local function bench(folder, cf)
	part("BenchSeat", Vector3.new(5, 0.4, 1.6), cf * CFrame.new(0, 1.6, 0), Color3.fromRGB(120, 85, 55), Enum.Material.Wood, folder)
	part("BenchBack", Vector3.new(5, 1.4, 0.3), cf * CFrame.new(0, 2.5, 0.75), Color3.fromRGB(120, 85, 55), Enum.Material.Wood, folder)
	for _, sx in { -2, 2 } do
		part("BenchLeg", Vector3.new(0.3, 1.4, 1.4), cf * CFrame.new(sx, 0.9, 0), Color3.fromRGB(40, 40, 45), Enum.Material.Metal, folder)
	end
end

local function trashCan(folder, position)
	cylinder("TrashCan", 2.6, 1.8, CFrame.new(position + Vector3.new(0, 1.3, 0)), Color3.fromRGB(50, 85, 60), Enum.Material.Metal, folder)
	cylinder("TrashLid", 0.3, 2, CFrame.new(position + Vector3.new(0, 2.7, 0)), Color3.fromRGB(40, 70, 50), Enum.Material.Metal, folder)
end

local function hydrant(folder, position)
	cylinder("Hydrant", 2, 1, CFrame.new(position + Vector3.new(0, 1, 0)), Color3.fromRGB(200, 35, 35), Enum.Material.Metal, folder)
	ball("HydrantCap", 1.1, position + Vector3.new(0, 2.1, 0), Color3.fromRGB(230, 200, 40), Enum.Material.Metal, folder)
end

local PAINT = {
	Color3.fromRGB(180, 30, 40), Color3.fromRGB(30, 60, 140), Color3.fromRGB(240, 240, 240), Color3.fromRGB(25, 25, 28),
	Color3.fromRGB(150, 150, 155), Color3.fromRGB(60, 110, 70), Color3.fromRGB(200, 160, 60),
}
local PARKED = {
	{ Id = "Sedan", Style = "Sedan", Size = Vector3.new(6.5, 2.3, 13) },
	{ Id = "SUV", Style = "SUV", Size = Vector3.new(7.2, 3, 14.5) },
	{ Id = "Truck", Style = "Truck", Size = Vector3.new(7.2, 3.1, 14.5) },
	{ Id = "Hatch", Style = "Hatch", Size = Vector3.new(6, 2.2, 11) },
}
local function parkedCar(folder, cf, spec)
	spec = table.clone(spec or pick(PARKED))
	spec.Color = spec.Color or pick(PAINT)
	local model = Instance.new("Model")
	model.Name = "ParkedCar"
	CarModels.Build(spec, model, nil, cf, true)
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.CanCollide = p.Name == "Body"
			p.CanTouch = false
			partCount += 1
		end
	end
	model.Parent = folder
end

----------------------------------------------------------------------
-- Countryside ground: big grass tiles around the city's baseplate
----------------------------------------------------------------------
local function buildCountryside(root)
	local folder = folderOf("Countryside", root)
	local tile = 2048
	for gx = -1, 1 do
		for gz = -1, 1 do
			if gx ~= 0 or gz ~= 0 or not workspace:FindFirstChild("Baseplate") then
				part("Grassland", Vector3.new(tile, 2, tile), Vector3.new(gx * tile, -1, gz * tile), GRASS, Enum.Material.Grass, folder)
			end
		end
	end
	-- Scattered trees, rocks and a few windmills out in the country (not on towns or highways)
	for _ = 1, 260 do
		local position = Vector3.new(rng:NextNumber(-2900, 2900), 0, rng:NextNumber(-2900, 2900))
		local inCity = math.abs(position.X) < 1000 and math.abs(position.Z) < 1000
		if not inCity and not TownData.GetTownAt(position) and not TownData.IsReserved(position) then
			local nearRoad = false
			for _, town in TownData.Towns do
				local offset = position - town.Center
				if math.abs(offset:Dot(town.Side)) < 70 and offset:Dot(town.Axis) < 0 then
					nearRoad = true
				end
			end
			if not nearRoad then
				if chance(0.08) then
					-- Old Texas windmill
					local base = position
					for _, c in { Vector3.new(-1.5, 0, -1.5), Vector3.new(1.5, 0, -1.5), Vector3.new(-1.5, 0, 1.5), Vector3.new(1.5, 0, 1.5) } do
						part("WindmillLeg", Vector3.new(0.4, 26, 0.4), CFrame.new(base + c * 0.6 + Vector3.new(0, 13, 0)) * CFrame.Angles(c.Z * 0.04, 0, -c.X * 0.04), Color3.fromRGB(120, 120, 125), Enum.Material.Metal, folder)
					end
					for n = 0, 11 do
						part("WindmillBlade", Vector3.new(0.6, 4, 0.15), CFrame.new(base + Vector3.new(0, 27, -1)) * CFrame.Angles(0, 0, n / 12 * math.pi * 2) * CFrame.new(0, 2.6, 0), Color3.fromRGB(200, 200, 205), Enum.Material.Metal, folder)
					end
					part("WindmillTail", Vector3.new(0.2, 2, 4), base + Vector3.new(0, 27, 2.5), Color3.fromRGB(180, 40, 40), Enum.Material.Metal, folder)
				elseif chance(0.15) then
					ball("Rock", rng:NextNumber(2, 5), position + Vector3.new(0, 0.5, 0), Color3.fromRGB(130, 125, 115), Enum.Material.Slate, folder)
				else
					tree(folder, position, rng:NextNumber(1, 1.6))
				end
			end
		end
	end
end

----------------------------------------------------------------------
-- Highways from Dallas out to each town
----------------------------------------------------------------------
local function billboard(folder, cf, title, line, colors)
	for _, sx in { -6, 6 } do
		part("BillboardPost", Vector3.new(0.8, 20, 0.8), cf * CFrame.new(sx, 10, 0), Color3.fromRGB(70, 70, 76), Enum.Material.Metal, folder)
	end
	local board = part("Billboard", Vector3.new(24, 9, 0.6), cf * CFrame.new(0, 22, 0), DARK, Enum.Material.SmoothPlastic, folder)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 20
		gui.LightInfluence = 0.3
		gui.Parent = board
		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BorderSizePixel = 0
		bg.BackgroundColor3 = Color3.new(1, 1, 1)
		bg.Parent = gui
		local gradient = Instance.new("UIGradient")
		gradient.Color = ColorSequence.new(colors[1], colors[2])
		gradient.Rotation = 25
		gradient.Parent = bg
		local a = Instance.new("TextLabel")
		a.Size = UDim2.fromScale(0.94, 0.6)
		a.Position = UDim2.fromScale(0.03, 0.05)
		a.BackgroundTransparency = 1
		a.Text = title
		a.TextColor3 = Color3.new(1, 1, 1)
		a.TextStrokeTransparency = 0
		a.Font = Enum.Font.LuckiestGuy
		a.TextScaled = true
		a.Parent = bg
		local b = Instance.new("TextLabel")
		b.Size = UDim2.fromScale(0.94, 0.28)
		b.Position = UDim2.fromScale(0.03, 0.68)
		b.BackgroundTransparency = 1
		b.Text = line
		b.TextColor3 = Color3.fromRGB(20, 20, 30)
		b.Font = Enum.Font.GothamBlack
		b.TextScaled = true
		b.Parent = bg
	end
end

local HIGHWAY_ADS = {
	{ "LONE STAR FIZZ", "The taste that fuels Texas", { Color3.fromRGB(40, 200, 120), Color3.fromRGB(20, 90, 200) } },
	{ "PULSE 5", "The console everyone wants", { Color3.fromRGB(30, 30, 60), Color3.fromRGB(120, 60, 255) } },
	{ "EMPIRE MOTORS", "Drive like you own the city", { Color3.fromRGB(140, 60, 230), Color3.fromRGB(255, 60, 200) } },
	{ "AIR LONGHORN", "Limited drop. Don't miss it.", { Color3.fromRGB(230, 80, 30), Color3.fromRGB(255, 200, 60) } },
	{ "BIG D BANK", "Your money. Safe. Probably.", { Color3.fromRGB(30, 90, 50), Color3.fromRGB(200, 170, 60) } },
	{ "TEXAS STAR", "Ride the tallest wheel in Texas", { Color3.fromRGB(200, 40, 60), Color3.fromRGB(255, 150, 60) } },
}

local function buildHighway(root, town, index)
	local folder = folderOf("Highway_" .. town.Id, root)
	local start, finish = TownData.HighwayEnds(town)
	local length = (finish - start).Magnitude
	local mid = (start + finish) / 2
	local along = town.Axis
	local side = town.Side
	local roadCF = CFrame.lookAt(mid, mid + along)
	local W = TownData.HighwayWidth
	part("HighwayAsphalt", Vector3.new(W, 0.4, length + 2), roadCF, ASPHALT, Enum.Material.Asphalt, folder)
	-- Double yellow center line, dashed white lane lines, solid white edges
	for _, sx in { -0.35, 0.35 } do
		part("CenterLine", Vector3.new(0.3, 0.05, length), roadCF * CFrame.new(sx, 0.225, 0), YELLOW, Enum.Material.SmoothPlastic, folder, { CanCollide = false })
	end
	for _, sx in { -W / 2 + 1.2, W / 2 - 1.2 } do
		part("EdgeLine", Vector3.new(0.4, 0.05, length), roadCF * CFrame.new(sx, 0.225, 0), WHITE, Enum.Material.SmoothPlastic, folder, { CanCollide = false })
	end
	for d = -length / 2 + 10, length / 2 - 10, 24 do
		for _, sx in { -8.5, 8.5 } do
			part("LaneDash", Vector3.new(0.35, 0.05, 10), roadCF * CFrame.new(sx, 0.225, d), WHITE, Enum.Material.SmoothPlastic, folder, { CanCollide = false })
		end
	end
	-- Gravel shoulders, guard rails and light poles (with a gap where the I-635 loop crosses)
	local dCross = -(TownData.Loop.Half - mid:Dot(along)) -- local Z of the crossing (+Z points back toward Dallas)
	local gap = TownData.Loop.Width / 2 + 12
	for _, sx in { -1, 1 } do
		part("Shoulder", Vector3.new(6, 0.3, length), roadCF * CFrame.new(sx * (W / 2 + 3), 0.1, 0), Color3.fromRGB(150, 140, 120), Enum.Material.Pebble, folder)
		local a0, a1 = -length / 2 + 10, dCross - gap
		local b0, b1 = dCross + gap, length / 2 - 10
		if a1 > a0 then
			part("GuardRail", Vector3.new(0.4, 1, a1 - a0), roadCF * CFrame.new(sx * (W / 2 + 5.5), 2.2, (a0 + a1) / 2), Color3.fromRGB(190, 195, 200), Enum.Material.Metal, folder)
		end
		if b1 > b0 then
			part("GuardRail", Vector3.new(0.4, 1, b1 - b0), roadCF * CFrame.new(sx * (W / 2 + 5.5), 2.2, (b0 + b1) / 2), Color3.fromRGB(190, 195, 200), Enum.Material.Metal, folder)
		end
		for d = -length / 2 + 15, length / 2 - 15, 20 do
			if math.abs(d - dCross) > gap then
				part("RailPost", Vector3.new(0.5, 2.2, 0.5), roadCF * CFrame.new(sx * (W / 2 + 5.8), 1.1, d), Color3.fromRGB(120, 100, 80), Enum.Material.Wood, folder)
			end
		end
		for d = -length / 2 + 40, length / 2 - 40, 90 do
			if math.abs(d - dCross) > gap + 6 then
				streetLamp(folder, roadCF * CFrame.new(sx * (W / 2 + 7), 0, d) * CFrame.Angles(0, if sx > 0 then math.rad(-90) else math.rad(90), 0))
			end
		end
	end
	-- Billboards
	local ad1 = HIGHWAY_ADS[(index * 2 - 2) % #HIGHWAY_ADS + 1]
	local ad2 = HIGHWAY_ADS[(index * 2 - 1) % #HIGHWAY_ADS + 1]
	billboard(folder, CFrame.lookAt(mid - along * length * 0.25 + side * 40, mid - along * length * 0.25 + side * 40 - along), ad1[1], ad1[2], ad1[3])
	billboard(folder, CFrame.lookAt(mid + along * length * 0.2 - side * 40, mid + along * length * 0.2 - side * 40 - along), ad2[1], ad2[2], ad2[3])
	-- Green distance sign near Dallas, and a big welcome sign at the town line
	local signSpot = start + along * 60 + side * (W / 2 + 10)
	for _, sx in { -5, 5 } do
		part("SignPost", Vector3.new(0.6, 16, 0.6), CFrame.lookAt(signSpot, signSpot - along) * CFrame.new(sx, 8, 0), Color3.fromRGB(150, 150, 155), Enum.Material.Metal, folder)
	end
	local green = part("HighwaySign", Vector3.new(14, 6, 0.4), CFrame.lookAt(signSpot, signSpot - along) * CFrame.new(0, 15, 0), Color3.fromRGB(20, 100, 60), Enum.Material.SmoothPlastic, folder)
	signText(green, Enum.NormalId.Front, string.upper(town.Name) .. "\n" .. math.floor(length / 10) / 10 .. " MI", WHITE, Enum.Font.GothamBold)
	local back = finish - along * 40 + side * (W / 2 + 14)
	local welcomeCF = CFrame.lookAt(back, back - along)
	part("WelcomeBase", Vector3.new(26, 3, 3), welcomeCF * CFrame.new(0, 1.5, 0), Color3.fromRGB(180, 150, 110), Enum.Material.Cobblestone, folder)
	local welcome = part("WelcomeSign", Vector3.new(24, 8, 1), welcomeCF * CFrame.new(0, 7, 0), town.Trim, Enum.Material.Wood, folder)
	signText(welcome, Enum.NormalId.Front, "WELCOME TO\n" .. string.upper(town.Name), Color3.fromRGB(255, 240, 200), Enum.Font.Bangers)
	part("WelcomeStar", Vector3.new(3, 3, 0.4), welcomeCF * CFrame.new(-10, 12, 0) * CFrame.Angles(0, 0, math.rad(45)), GOLD, Enum.Material.Metal, folder)
	part("WelcomeStar", Vector3.new(3, 3, 0.4), welcomeCF * CFrame.new(10, 12, 0) * CFrame.Angles(0, 0, math.rad(45)), GOLD, Enum.Material.Metal, folder)
	for k = -2, 2 do
		ball("WelcomeFlower", 1.4, (welcomeCF * CFrame.new(k * 4, 0.6, -2.4)).Position, pick({ Color3.fromRGB(230, 70, 90), Color3.fromRGB(250, 210, 60), Color3.fromRGB(170, 90, 220) }), Enum.Material.SmoothPlastic, folder)
	end
	-- A truck stop halfway: a parked semi-style truck and a burger sign
	parkedCar(folder, roadCF * CFrame.new(W / 2 + 18, 0, dCross + 90), { Id = "Truck", Style = "Truck", Size = Vector3.new(7.5, 3.2, 15), Color = pick(PAINT) })
end

----------------------------------------------------------------------
-- Town buildings
----------------------------------------------------------------------
local function tagDoor(door, storeName, out, town)
	door:SetAttribute("StoreName", storeName)
	door:SetAttribute("OutX", out.X)
	door:SetAttribute("OutZ", out.Z)
	door:SetAttribute("District", town.Id)
end

-- A main-street shop. cf = ground center, facing the street (front is -Z in this CFrame).
local function buildShop(folder, town, info, cf, w, d)
	local h = rng:NextInteger(15, 22)
	local wall = info.Wall or (if chance(0.5) then town.Wall else pick({ Color3.fromRGB(170, 90, 70), Color3.fromRGB(200, 185, 160), Color3.fromRGB(150, 150, 155), town.Wall:Lerp(Color3.new(0, 0, 0), 0.15) }))
	local material = pick({ Enum.Material.Brick, Enum.Material.Concrete, Enum.Material.SmoothPlastic, Enum.Material.Brick })
	local shop = folderOf("Shop_" .. info.Name, folder)
	part("Foundation", Vector3.new(w + 2, GROUND, d + 2), cf * CFrame.new(0, GROUND / 2, 0), SIDEWALK, Enum.Material.Concrete, shop)
	local body = part("Storefront", Vector3.new(w, h, d), cf * CFrame.new(0, GROUND + h / 2, 0), wall, material, shop)
	body:SetAttribute("StoreName", info.Name)
	-- Parapet, cornice and rooftop stuff
	part("Cornice", Vector3.new(w + 1, 1, d + 1), cf * CFrame.new(0, GROUND + h + 0.5, 0), town.Trim, Enum.Material.Concrete, shop)
	part("RoofAC", Vector3.new(4, 2.5, 3), cf * CFrame.new(rng:NextNumber(-w / 4, w / 4), GROUND + h + 2.2, d / 4), Color3.fromRGB(170, 170, 175), Enum.Material.Metal, shop)
	-- Big front windows with frames
	for _, sx in { -1, 1 } do
		part("ShopWindow", Vector3.new(w / 2 - 6, 7, 0.3), cf * CFrame.new(sx * (w / 4 + 1.5), GROUND + 5, -d / 2 - 0.1), GLASS, Enum.Material.Glass, shop, { Transparency = 0.25, Reflectance = 0.15 })
		part("WindowFrame", Vector3.new(w / 2 - 5.4, 0.4, 0.5), cf * CFrame.new(sx * (w / 4 + 1.5), GROUND + 8.7, -d / 2 - 0.15), DARK, Enum.Material.Metal, shop)
		part("WindowSill", Vector3.new(w / 2 - 5.4, 0.5, 0.8), cf * CFrame.new(sx * (w / 4 + 1.5), GROUND + 1.3, -d / 2 - 0.3), town.Trim, Enum.Material.Concrete, shop)
		-- Upper floor windows
		for k = -1, 1 do
			part("UpperWindow", Vector3.new(3, 3.5, 0.3), cf * CFrame.new(sx * (w / 4 + 1.5) + k * 4.5, GROUND + h - 4.5, -d / 2 - 0.1), Color3.fromRGB(60, 80, 100), Enum.Material.Glass, shop, { Reflectance = 0.2 })
		end
	end
	-- Awning in the shop's color
	wedge("Awning", Vector3.new(w - 2, 1.4, 3.5), cf * CFrame.new(0, GROUND + 10, -d / 2 - 1.75) * CFrame.Angles(0, math.pi, 0), info.Color, Enum.Material.Fabric, shop)
	-- Sign board with the name
	local sign = part("ShopSign", Vector3.new(w - 6, 3, 0.5), cf * CFrame.new(0, GROUND + 12.6, -d / 2 - 0.3), info.Color, Enum.Material.SmoothPlastic, shop)
	signText(sign, Enum.NormalId.Front, info.Name, Color3.fromRGB(255, 245, 225), Enum.Font.GothamBlack)
	-- Door (InteriorService turns it into an entrance if the store has an interior)
	local door = part("Door", Vector3.new(5, 8, 0.4), cf * CFrame.new(0, GROUND + 4, -d / 2 - 0.15), Color3.fromRGB(45, 55, 65), Enum.Material.Glass, shop, { Transparency = 0.2 })
	part("DoorFrame", Vector3.new(6, 0.5, 0.6), cf * CFrame.new(0, GROUND + 8.25, -d / 2 - 0.2), DARK, Enum.Material.Metal, shop)
	tagDoor(door, info.Name, cf.LookVector, town)
	-- Planters and a bench out front
	for _, sx in { -1, 1 } do
		part("Planter", Vector3.new(2.4, 1.4, 2.4), cf * CFrame.new(sx * 4.5, GROUND + 0.7, -d / 2 - 2.5), Color3.fromRGB(150, 145, 138), Enum.Material.Concrete, shop)
		ball("Shrub", 2.4, (cf * CFrame.new(sx * 4.5, GROUND + 2.2, -d / 2 - 2.5)).Position, Color3.fromRGB(70, 130, 60), Enum.Material.Grass, shop)
	end
	-- Murals or graffiti on a side wall, and a dumpster out back
	if chance(0.6) then
		local sx = if chance(0.5) then 1 else -1
		local panel = part("StreetArt", Vector3.new(0.2, h - 5, d - 4), cf * CFrame.new(sx * (w / 2 + 0.12), GROUND + 2.5 + (h - 5) / 2, 0), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, shop)
		mural(panel, if sx > 0 then Enum.NormalId.Right else Enum.NormalId.Left, nil, chance(0.4))
	end
	part("Dumpster", Vector3.new(6, 4, 3.4), cf * CFrame.new(w / 2 - 4, GROUND + 2, d / 2 + 2.5), Color3.fromRGB(40, 90, 60), Enum.Material.Metal, shop)
	-- Robbable stores get a register you can hit (WantedService)
	if info.Rob then
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Rob Register"
		prompt.ObjectText = info.Name
		prompt.KeyboardKeyCode = Enum.KeyCode.F
		prompt.HoldDuration = 4
		prompt.MaxActivationDistance = 9
		prompt.RequiresLineOfSight = false
		prompt.UIOffset = Vector2.new(0, 60)
		prompt.Parent = door
		WantedService:AttachRobbery(prompt, door)
	end
	return shop
end

-- A home. style: "Rich", "Suburb" or "Country". cf faces the street.
local function buildHouse(folder, town, cf)
	local style = town.Style
	local house = folderOf("House", folder)
	local palette = { Color3.fromRGB(210, 190, 160), Color3.fromRGB(170, 190, 210), Color3.fromRGB(200, 210, 180), Color3.fromRGB(230, 220, 200) }
	if style == "Rich" then
		palette = { Color3.fromRGB(240, 235, 220), Color3.fromRGB(220, 210, 190), Color3.fromRGB(200, 200, 205) }
	elseif style == "Country" then
		palette = { Color3.fromRGB(170, 60, 50), Color3.fromRGB(220, 210, 180), Color3.fromRGB(150, 120, 90) }
	end
	local wallColor = pick(palette)
	local roofColor = pick({ Color3.fromRGB(70, 60, 55), Color3.fromRGB(110, 50, 40), Color3.fromRGB(60, 70, 85) })
	local w = if style == "Rich" then 30 else 24
	local d = if style == "Rich" then 22 else 18
	local h = if style == "Rich" then 16 else (if chance(0.4) then 14 else 9)
	-- Yard, driveway and walkway
	part("Yard", Vector3.new(w + 20, 0.3, d + 18), cf * CFrame.new(5, 0.25, 4), Color3.fromRGB(95, 150, 70), Enum.Material.Grass, house)
	part("Driveway", Vector3.new(9, 0.35, 14), cf * CFrame.new(w / 2 + 5.5, 0.28, -d / 2 - 6), Color3.fromRGB(170, 168, 160), Enum.Material.Concrete, house)
	part("Walkway", Vector3.new(3, 0.35, 10), cf * CFrame.new(-2, 0.28, -d / 2 - 5), Color3.fromRGB(190, 180, 165), Enum.Material.Cobblestone, house)
	part("HouseBody", Vector3.new(w, h, d), cf * CFrame.new(0, h / 2 + 0.4, 0), wallColor, if style == "Country" then Enum.Material.WoodPlanks else Enum.Material.SmoothPlastic, house)
	-- Gable roof (two wedges)
	local roofH = 5
	wedge("Roof", Vector3.new(w + 2, roofH, d / 2 + 1), cf * CFrame.new(0, h + 0.4 + roofH / 2, -d / 4 - 0.5), roofColor, Enum.Material.Slate, house)
	wedge("Roof", Vector3.new(w + 2, roofH, d / 2 + 1), cf * CFrame.new(0, h + 0.4 + roofH / 2, d / 4 + 0.5) * CFrame.Angles(0, math.pi, 0), roofColor, Enum.Material.Slate, house)
	part("Chimney", Vector3.new(2, 5, 2), cf * CFrame.new(-w / 3, h + 3.5, d / 4), Color3.fromRGB(140, 80, 60), Enum.Material.Brick, house)
	-- Door, windows, porch
	part("FrontDoor", Vector3.new(3.5, 7, 0.3), cf * CFrame.new(-2, 3.9, -d / 2 - 0.1), Color3.fromRGB(110, 60, 40), Enum.Material.Wood, house)
	for _, sx in { -1, 1 } do
		part("Window", Vector3.new(4, 3.5, 0.3), cf * CFrame.new(sx * (w / 2 - 5) + (if sx < 0 then 0 else -1), 5, -d / 2 - 0.1), Color3.fromRGB(150, 190, 215), Enum.Material.Glass, house, { Reflectance = 0.2 })
		part("Shutter", Vector3.new(1, 3.8, 0.2), cf * CFrame.new(sx * (w / 2 - 5) + (if sx < 0 then 0 else -1) - 2.6, 5, -d / 2 - 0.15), roofColor, Enum.Material.Wood, house)
		if h >= 14 then
			part("UpperWindow", Vector3.new(4, 3.5, 0.3), cf * CFrame.new(sx * (w / 2 - 6), 11, -d / 2 - 0.1), Color3.fromRGB(150, 190, 215), Enum.Material.Glass, house, { Reflectance = 0.2 })
		end
	end
	-- Nice touches every home gets: roof trim, a foundation band, a garage, porch light,
	-- flower boxes, a welcome mat, path lights and a back fence
	local trimColor = wallColor:Lerp(Color3.new(1, 1, 1), 0.55)
	part("Fascia", Vector3.new(w + 2.2, 0.5, d + 2.2), cf * CFrame.new(0, h + 0.55, 0), trimColor, Enum.Material.Wood, house)
	part("Foundation", Vector3.new(w + 0.4, 0.8, d + 0.4), cf * CFrame.new(0, 0.6, 0), Color3.fromRGB(150, 145, 138), Enum.Material.Concrete, house)
	for _, sx in { -1, 1 } do
		part("Corner", Vector3.new(0.6, h, 0.6), cf * CFrame.new(sx * w / 2, h / 2 + 0.4, -d / 2), trimColor, Enum.Material.Wood, house)
	end
	local garage = part("GarageWing", Vector3.new(11, 9, d - 2), cf * CFrame.new(w / 2 + 5.5, 4.9, 1), wallColor, Enum.Material.SmoothPlastic, house)
	local _ = garage
	part("GarageRoof", Vector3.new(12, 0.6, d - 1), cf * CFrame.new(w / 2 + 5.5, 9.6, 1), roofColor, Enum.Material.Slate, house)
	part("GarageDoor", Vector3.new(9, 7, 0.3), cf * CFrame.new(w / 2 + 5.5, 4, -d / 2 + 0.9), Color3.fromRGB(235, 232, 225), Enum.Material.SmoothPlastic, house)
	for k = 0, 3 do
		part("GaragePanel", Vector3.new(8.6, 0.15, 0.35), cf * CFrame.new(w / 2 + 5.5, 1.4 + k * 1.75, -d / 2 + 0.85), Color3.fromRGB(200, 198, 190), Enum.Material.SmoothPlastic, house)
	end
	local lamp = part("PorchLight", Vector3.new(0.6, 0.9, 0.5), cf * CFrame.new(0.4, 6.5, -d / 2 - 0.3), Color3.fromRGB(255, 220, 150), Enum.Material.Neon, house)
	local glow = Instance.new("PointLight")
	glow.Range = 12
	glow.Brightness = 0.8
	glow.Color = Color3.fromRGB(255, 210, 150)
	glow.Parent = lamp
	part("Welcome", Vector3.new(3, 0.1, 1.6), cf * CFrame.new(-2, 0.45, -d / 2 - 1), Color3.fromRGB(120, 80, 50), Enum.Material.Fabric, house, { CanCollide = false })
	for _, sx in { -1, 1 } do
		local wx = sx * (w / 2 - 5) + (if sx < 0 then 0 else -1)
		part("WindowTrim", Vector3.new(4.8, 4.3, 0.2), cf * CFrame.new(wx, 5, -d / 2 - 0.05), trimColor, Enum.Material.Wood, house)
		part("FlowerBox", Vector3.new(4.4, 0.8, 0.9), cf * CFrame.new(wx, 2.9, -d / 2 - 0.5), Color3.fromRGB(110, 75, 45), Enum.Material.Wood, house)
		for k = -1, 1 do
			ball("Flower", 0.8, (cf * CFrame.new(wx + k * 1.3, 3.5, -d / 2 - 0.5)).Position, pick({ Color3.fromRGB(230, 70, 100), Color3.fromRGB(250, 210, 60), Color3.fromRGB(170, 90, 220), Color3.fromRGB(255, 140, 60) }), Enum.Material.SmoothPlastic, house)
		end
	end
	for k = 0, 2 do
		part("PathLight", Vector3.new(0.4, 1.2, 0.4), cf * CFrame.new(-0.2, 1, -d / 2 - 3 - k * 3), Color3.fromRGB(255, 230, 170), Enum.Material.Neon, house)
	end
	part("BackFence", Vector3.new(w + 20, 4, 0.4), cf * CFrame.new(5, 2.4, d / 2 + 12.5), Color3.fromRGB(160, 120, 80), Enum.Material.WoodPlanks, house)
	part("AC", Vector3.new(2.6, 2.2, 2.6), cf * CFrame.new(-w / 2 - 2, 1.5, d / 4), Color3.fromRGB(190, 190, 195), Enum.Material.Metal, house)

	if style == "Rich" then
		-- Columns and a balcony, and a pool out back
		for _, sx in { -4.5, 0.5 } do
			cylinder("Column", h - 1, 1.2, cf * CFrame.new(sx, (h - 1) / 2 + 0.4, -d / 2 - 3), WHITE, Enum.Material.Marble, house)
		end
		part("Portico", Vector3.new(8, 0.8, 4), cf * CFrame.new(-2, h, -d / 2 - 2.5), WHITE, Enum.Material.Marble, house)
		part("Pool", Vector3.new(14, 0.5, 7), cf * CFrame.new(-3, 0.3, d / 2 + 6), Color3.fromRGB(70, 170, 230), Enum.Material.Glass, house, { Transparency = 0.2 })
		part("PoolEdge", Vector3.new(15.5, 0.4, 8.5), cf * CFrame.new(-3, 0.2, d / 2 + 6), Color3.fromRGB(235, 230, 220), Enum.Material.Marble, house)
		if chance(0.6) then
			parkedCar(house, cf * CFrame.new(w / 2 + 5.5, 0.4, -d / 2 - 8) * CFrame.Angles(0, math.pi, 0), pick({ { Id = "Coupe", Style = "Coupe", Size = Vector3.new(6.8, 1.8, 13) }, { Id = "SUV", Style = "SUV", Size = Vector3.new(7.4, 3, 15) } }))
		end
	elseif style == "Country" then
		-- Wraparound porch with rocking chair, hay bales
		part("Porch", Vector3.new(w, 0.5, 5), cf * CFrame.new(0, 0.7, -d / 2 - 2.5), Color3.fromRGB(140, 100, 65), Enum.Material.WoodPlanks, house)
		part("PorchRoof", Vector3.new(w, 0.4, 5.5), cf * CFrame.new(0, 8.4, -d / 2 - 2.6), roofColor, Enum.Material.WoodPlanks, house)
		for _, sx in { -w / 2 + 0.5, 0, w / 2 - 0.5 } do
			part("PorchPost", Vector3.new(0.5, 7.5, 0.5), cf * CFrame.new(sx, 4.6, -d / 2 - 5), Color3.fromRGB(230, 225, 210), Enum.Material.Wood, house)
		end
		part("RockingChair", Vector3.new(1.6, 2.5, 1.6), cf * CFrame.new(5, 2.2, -d / 2 - 2.5), Color3.fromRGB(110, 75, 45), Enum.Material.Wood, house)
		for k = 0, 1 do
			part("HayBale", Vector3.new(3.5, 2.4, 2.4), cf * CFrame.new(-w / 2 - 3, 1.6 + k * 2.4, d / 2 - 3), Color3.fromRGB(220, 190, 100), Enum.Material.Grass, house)
		end
		if chance(0.6) then
			parkedCar(house, cf * CFrame.new(w / 2 + 5.5, 0.4, -d / 2 - 8) * CFrame.Angles(0, math.pi, 0), { Id = "Truck", Style = "Truck", Size = Vector3.new(7.2, 3.1, 14.5) })
		end
	else
		-- Picket fence, mailbox, maybe a basketball hoop or a car
		for _, sx in { -1, 1 } do
			part("Picket", Vector3.new((w + 8) / 2 - 4, 2.2, 0.3), cf * CFrame.new(sx * ((w + 8) / 4 + 2), 1.4, -d / 2 - 10.5), WHITE, Enum.Material.WoodPlanks, house)
		end
		part("MailboxPost", Vector3.new(0.3, 3, 0.3), cf * CFrame.new(-6, 1.9, -d / 2 - 11), Color3.fromRGB(120, 85, 55), Enum.Material.Wood, house)
		part("Mailbox", Vector3.new(1, 1, 1.8), cf * CFrame.new(-6, 3.6, -d / 2 - 11), Color3.fromRGB(40, 60, 120), Enum.Material.Metal, house)
		if chance(0.35) then
			part("HoopPole", Vector3.new(0.4, 10, 0.4), cf * CFrame.new(w / 2 + 2, 5.4, -d / 2 - 8), Color3.fromRGB(60, 60, 66), Enum.Material.Metal, house)
			part("Backboard", Vector3.new(4, 3, 0.3), cf * CFrame.new(w / 2 + 2, 10.5, -d / 2 - 7.6), WHITE, Enum.Material.SmoothPlastic, house)
		elseif chance(0.5) then
			parkedCar(house, cf * CFrame.new(w / 2 + 5.5, 0.4, -d / 2 - 8) * CFrame.Angles(0, math.pi, 0))
		end
	end
	if chance(0.7) then
		tree(house, (cf * CFrame.new(-w / 2 - 1, 0.4, -d / 2 - 7)).Position, rng:NextNumber(0.8, 1.2), if town.Id == "Arlington" and chance(0.3) then "Palm" else nil)
	end
end

local function gasStation(folder, town, cf)
	local station = folderOf("GasStation", folder)
	local name = string.upper(town.Name) .. " FUEL"
	part("StationLot", Vector3.new(50, 0.3, 46), cf * CFrame.new(0, 0.3, 4), Color3.fromRGB(110, 110, 115), Enum.Material.Concrete, station)
	-- Canopy over the pumps
	part("Canopy", Vector3.new(34, 1.6, 18), cf * CFrame.new(0, 13, -6), WHITE, Enum.Material.SmoothPlastic, station)
	local stripe = part("CanopyStripe", Vector3.new(34.2, 0.8, 18.2), cf * CFrame.new(0, 12.4, -6), town.Trim, Enum.Material.SmoothPlastic, station)
	local _ = stripe
	for _, sx in { -12, 0, 12 } do
		part("CanopyPost", Vector3.new(1, 12, 1), cf * CFrame.new(sx, 6.3, -6), Color3.fromRGB(200, 200, 205), Enum.Material.Metal, station)
		part("PumpIsland", Vector3.new(3, 0.6, 8), cf * CFrame.new(sx, 0.6, -6), Color3.fromRGB(200, 200, 205), Enum.Material.Concrete, station)
		for _, sz in { -2.4, 2.4 } do
			part("Pump", Vector3.new(1.8, 4.5, 1.4), cf * CFrame.new(sx, 3.1, -6 + sz), town.Trim, Enum.Material.SmoothPlastic, station)
			part("PumpScreen", Vector3.new(1.85, 1, 0.6), cf * CFrame.new(sx, 4.3, -6 + sz), Color3.fromRGB(80, 220, 140), Enum.Material.Neon, station)
		end
		local light = Instance.new("SpotLight")
		light.Face = Enum.NormalId.Bottom
		light.Range = 20
		light.Brightness = 1.2
		light.Angle = 110
		light.Parent = part("CanopyLight", Vector3.new(4, 0.2, 4), cf * CFrame.new(sx, 12.1, -6), Color3.fromRGB(255, 250, 235), Enum.Material.Neon, station)
	end
	local canopySign = part("CanopySign", Vector3.new(20, 1.4, 0.2), cf * CFrame.new(0, 13, -15.2), town.Trim, Enum.Material.SmoothPlastic, station)
	signText(canopySign, Enum.NormalId.Front, name, WHITE)
	-- The fuel mart behind (its register can be robbed)
	local mart = part("Storefront", Vector3.new(30, 12, 14), cf * CFrame.new(0, 6.3, 18), Color3.fromRGB(215, 210, 200), Enum.Material.Brick, station)
	mart:SetAttribute("StoreName", name .. " MART")
	part("MartWindow", Vector3.new(22, 6, 0.3), cf * CFrame.new(0, 5, 10.9), GLASS, Enum.Material.Glass, station, { Transparency = 0.25 })
	local martSign = part("MartSign", Vector3.new(16, 2.4, 0.4), cf * CFrame.new(0, 10.5, 10.8), town.Trim, Enum.Material.SmoothPlastic, station)
	signText(martSign, Enum.NormalId.Front, "FUEL MART  24/7", WHITE)
	local counter = part("MartDoor", Vector3.new(4, 7, 0.4), cf * CFrame.new(8, 3.9, 10.8), Color3.fromRGB(45, 55, 65), Enum.Material.Glass, station, { Transparency = 0.2 })
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Rob Register"
	prompt.ObjectText = "Fuel Mart"
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.HoldDuration = 4
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.Parent = counter
	WantedService:AttachRobbery(prompt, counter)
	-- Tall price sign by the road
	part("PricePole", Vector3.new(1, 22, 1), cf * CFrame.new(-22, 11, -20), Color3.fromRGB(120, 120, 125), Enum.Material.Metal, station)
	local priceSign = part("PriceSign", Vector3.new(8, 9, 0.6), cf * CFrame.new(-22, 22, -20), town.Trim, Enum.Material.SmoothPlastic, station)
	signText(priceSign, Enum.NormalId.Front, name .. "\nREG  2.89\nPREM 3.49", Color3.fromRGB(255, 240, 120), Enum.Font.Arcade)
	-- Ice chest, propane cage, air pump; a big mural on the mart's side
	part("IceChest", Vector3.new(5, 3.5, 2.4), cf * CFrame.new(-10, 2.1, 10.2), Color3.fromRGB(220, 235, 245), Enum.Material.SmoothPlastic, station)
	part("Propane", Vector3.new(3, 4, 2.4), cf * CFrame.new(-14, 2.3, 10.2), Color3.fromRGB(160, 160, 165), Enum.Material.DiamondPlate, station)
	local panel = part("StreetArt", Vector3.new(0.2, 9, 12), cf * CFrame.new(15.12, 6.3, 18), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, station)
	mural(panel, Enum.NormalId.Right, "FILL UP", false)
end

-- Warehouse where the town's hustle trader works (HustleService puts the trader out front)
local function traderWarehouse(folder, town, cf)
	local wh = folderOf("TraderWarehouse", folder)
	local w, d, h = 40, 30, 16
	part("WarehouseBody", Vector3.new(w, h, d), cf * CFrame.new(0, GROUND + h / 2, 0), Color3.fromRGB(150, 150, 150), Enum.Material.CorrodedMetal, wh)
	part("WarehouseRoof", Vector3.new(w + 1, 1, d + 1), cf * CFrame.new(0, GROUND + h + 0.5, 0), Color3.fromRGB(90, 90, 95), Enum.Material.Metal, wh)
	part("RollDoor", Vector3.new(14, 11, 0.4), cf * CFrame.new(-8, GROUND + 5.5, -d / 2 - 0.2), Color3.fromRGB(110, 110, 115), Enum.Material.DiamondPlate, wh)
	for k = 0, 9 do
		part("DoorRib", Vector3.new(14, 0.2, 0.5), cf * CFrame.new(-8, GROUND + 1 + k, -d / 2 - 0.3), Color3.fromRGB(90, 90, 95), Enum.Material.Metal, wh)
	end
	local sign = part("TraderSign", Vector3.new(16, 3, 0.4), cf * CFrame.new(8, GROUND + 12, -d / 2 - 0.3), Color3.fromRGB(25, 25, 30), Enum.Material.SmoothPlastic, wh)
	signText(sign, Enum.NormalId.Front, "WHOLESALE  BUY / SELL", Color3.fromRGB(255, 200, 60), Enum.Font.Arcade)
	-- Graffiti all over the front and both sides
	local front = part("Graffiti", Vector3.new(14, 7, 0.2), cf * CFrame.new(9, GROUND + 4.5, -d / 2 - 0.12), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, wh, { Transparency = 1 })
	mural(front, Enum.NormalId.Front, nil, true)
	for _, sx in { -1, 1 } do
		local side = part("Graffiti", Vector3.new(0.2, h - 3, d - 2), cf * CFrame.new(sx * (w / 2 + 0.12), GROUND + (h - 3) / 2 + 0.5, 0), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, wh)
		mural(side, if sx > 0 then Enum.NormalId.Right else Enum.NormalId.Left, if sx > 0 then "HUSTLE" else nil, sx < 0)
	end
	-- Stacked crates and pallets out front
	for k = 0, 4 do
		part("Crate", Vector3.new(3, 3, 3), cf * CFrame.new(-17 + (k % 3) * 3.2, GROUND + 1.5 + math.floor(k / 3) * 3, -d / 2 - 3), Color3.fromRGB(170, 130, 85), Enum.Material.WoodPlanks, wh)
	end
	part("Pallet", Vector3.new(4, 0.5, 4), cf * CFrame.new(12, GROUND + 0.25, -d / 2 - 4), Color3.fromRGB(150, 115, 75), Enum.Material.WoodPlanks, wh)
	part("BoxStack", Vector3.new(3.5, 3, 3.5), cf * CFrame.new(12, GROUND + 2, -d / 2 - 4), Color3.fromRGB(200, 170, 120), Enum.Material.Cardboard, wh)
	parkedCar(wh, cf * CFrame.new(w / 2 + 6, GROUND, 0), { Id = "Truck", Style = "Truck", Size = Vector3.new(7.5, 3.2, 15) })
end

local function townSquare(folder, town, cf)
	local sq = folderOf("TownSquare", folder)
	part("SquareLawn", Vector3.new(80, 0.4, 90), cf * CFrame.new(0, 0.35, 0), Color3.fromRGB(100, 160, 75), Enum.Material.Grass, sq)
	-- Paths in an X
	part("SquarePath", Vector3.new(6, 0.45, 90), cf * CFrame.new(0, 0.4, 0), Color3.fromRGB(205, 195, 180), Enum.Material.Cobblestone, sq)
	part("SquarePath", Vector3.new(80, 0.45, 6), cf * CFrame.new(0, 0.4, 0), Color3.fromRGB(205, 195, 180), Enum.Material.Cobblestone, sq)
	-- Gazebo in the middle
	cylinder("GazeboFloor", 1, 18, cf * CFrame.new(0, 1, 0), WHITE, Enum.Material.WoodPlanks, sq)
	for n = 0, 7 do
		local a = n / 8 * math.pi * 2
		part("GazeboPost", Vector3.new(0.7, 9, 0.7), cf * CFrame.new(math.cos(a) * 8, 5.9, math.sin(a) * 8), WHITE, Enum.Material.Wood, sq)
	end
	cylinder("GazeboRoof", 1, 21, cf * CFrame.new(0, 10.8, 0), town.Trim, Enum.Material.Slate, sq)
	cylinder("GazeboRoofTop", 3, 10, cf * CFrame.new(0, 12.8, 0), town.Trim, Enum.Material.Slate, sq)
	ball("GazeboFinial", 1.4, (cf * CFrame.new(0, 14.8, 0)).Position, GOLD, Enum.Material.Metal, sq)
	-- Founder statue on a plinth
	local statue = cf * CFrame.new(0, 0, 32)
	part("Plinth", Vector3.new(5, 4, 5), statue * CFrame.new(0, 2.4, 0), Color3.fromRGB(200, 195, 185), Enum.Material.Granite, sq)
	local plaque = part("Plaque", Vector3.new(3.5, 1.2, 0.2), statue * CFrame.new(0, 2.4, -2.55), Color3.fromRGB(150, 110, 50), Enum.Material.Metal, sq)
	signText(plaque, Enum.NormalId.Front, "FOUNDED 1873", Color3.fromRGB(255, 230, 170), Enum.Font.Garamond)
	BusinessModels.Person(sq, statue * CFrame.new(0, 4.4, 0) * CFrame.Angles(0, math.pi, 0), { Name = "Statue", Skin = Color3.fromRGB(120, 140, 120), Shirt = Color3.fromRGB(110, 130, 110), Pants = Color3.fromRGB(100, 120, 100), Hat = Color3.fromRGB(100, 120, 100) })
	-- Flags, benches, lamps, trees
	for k, color in { Color3.fromRGB(30, 60, 140), Color3.fromRGB(190, 30, 45) } do
		local x = -30 + (k - 1) * 6
		part("FlagPole", Vector3.new(0.4, 24, 0.4), cf * CFrame.new(x, 12, -38), Color3.fromRGB(220, 220, 225), Enum.Material.Metal, sq)
		part("Flag", Vector3.new(0.1, 3.4, 5.6), cf * CFrame.new(x, 21.8, -35.2), color, Enum.Material.Fabric, sq)
		part("FlagStripe", Vector3.new(0.12, 1.1, 5.6), cf * CFrame.new(x, 21.8, -35.2), WHITE, Enum.Material.Fabric, sq)
	end
	for _, pos in { Vector3.new(-12, 0, -20), Vector3.new(12, 0, -20), Vector3.new(-12, 0, 20), Vector3.new(12, 0, 20) } do
		bench(sq, cf * CFrame.new(pos) * CFrame.Angles(0, if pos.Z > 0 then 0 else math.pi, 0))
	end
	for _, pos in { Vector3.new(-32, 0, -36), Vector3.new(32, 0, -36), Vector3.new(-32, 0, 36), Vector3.new(32, 0, 36), Vector3.new(-32, 0, 0), Vector3.new(32, 0, 0) } do
		tree(sq, (cf * CFrame.new(pos)).Position, 1.2)
	end
	-- Big town name letters people take photos with
	local letters = part("TownLetters", Vector3.new(26, 5, 1.5), cf * CFrame.new(0, 3, -42) * CFrame.Angles(0, math.pi, 0), Color3.fromRGB(250, 250, 250), Enum.Material.SmoothPlastic, sq, { Transparency = 1 })
	signText(letters, Enum.NormalId.Front, "I  <3  " .. string.upper(town.Name), town.Trim, Enum.Font.LuckiestGuy)
	signText(letters, Enum.NormalId.Back, "I  <3  " .. string.upper(town.Name), town.Trim, Enum.Font.LuckiestGuy)
end

local function waterTower(folder, town, position)
	local wt = folderOf("WaterTower", folder)
	for _, c in { Vector3.new(-4, 0, -4), Vector3.new(4, 0, -4), Vector3.new(-4, 0, 4), Vector3.new(4, 0, 4) } do
		part("TowerLeg", Vector3.new(1, 40, 1), position + c + Vector3.new(0, 20, 0), Color3.fromRGB(200, 200, 205), Enum.Material.Metal, wt)
	end
	cylinder("TowerTank", 12, 20, CFrame.new(position + Vector3.new(0, 46, 0)), Color3.fromRGB(225, 230, 235), Enum.Material.Metal, wt)
	ball("TowerTop", 14, position + Vector3.new(0, 52, 0), Color3.fromRGB(225, 230, 235), Enum.Material.Metal, wt)
	local band = part("TowerName", Vector3.new(14, 4.5, 0.2), CFrame.lookAt(position + Vector3.new(0, 46, 0), position + Vector3.new(0, 46, 0) - town.Axis) * CFrame.new(0, 0, -10.05), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, wt, { Transparency = 1 })
	signText(band, Enum.NormalId.Front, string.upper(town.Name), town.Trim, Enum.Font.GothamBlack)
end

----------------------------------------------------------------------
-- Landmarks (one per town)
----------------------------------------------------------------------
local LANDMARKS = {}

-- Willow Creek Mall: walk in through the glass entrance; stores inside have their own interiors
LANDMARKS.Mall = function(folder, town, cf)
	local mall = folderOf("WillowCreekMall", folder)
	local W, D, H = 150, 100, 26 -- W along the street, D away from it
	local stucco = Color3.fromRGB(235, 225, 205)
	-- Parking lot in front
	part("MallParking", Vector3.new(W, 0.3, 40), cf * CFrame.new(0, 0.3, -D / 2 - 22), Color3.fromRGB(60, 60, 65), Enum.Material.Asphalt, mall)
	for k = -6, 6 do
		part("ParkingLine", Vector3.new(0.4, 0.05, 14), cf * CFrame.new(k * 10, 0.47, -D / 2 - 30), WHITE, Enum.Material.SmoothPlastic, mall, { CanCollide = false })
		if k ~= 0 and chance(0.55) then
			parkedCar(mall, cf * CFrame.new(k * 10 + 5, 0.45, -D / 2 - 30) * CFrame.Angles(0, if chance(0.5) then 0 else math.pi, 0))
		end
	end
	for _, sx in { -60, -20, 20, 60 } do
		streetLamp(mall, cf * CFrame.new(sx, 0.4, -D / 2 - 14))
	end
	-- Floor and roof
	part("MallFloor", Vector3.new(W, 0.6, D), cf * CFrame.new(0, 0.3, 0), Color3.fromRGB(235, 232, 225), Enum.Material.Marble, mall)
	for x = -W / 2 + 10, W / 2 - 10, 20 do
		part("FloorInlay", Vector3.new(0.6, 0.05, D - 10), cf * CFrame.new(x, 0.62, 0), Color3.fromRGB(200, 180, 140), Enum.Material.Marble, mall, { CanCollide = false })
	end
	part("MallRoof", Vector3.new(W, 1, D), cf * CFrame.new(0, H + 0.5, 0), Color3.fromRGB(200, 195, 185), Enum.Material.Concrete, mall)
	-- Glass skylight in the middle of the roof (roof is split around it)
	part("Skylight", Vector3.new(50, 0.6, 30), cf * CFrame.new(0, H + 1.2, 0), GLASS, Enum.Material.Glass, mall, { Transparency = 0.4 })
	-- Walls: back, sides, and a front with a wide glass entrance
	part("MallWallBack", Vector3.new(W, H, 2), cf * CFrame.new(0, H / 2, D / 2), stucco, Enum.Material.SmoothPlastic, mall)
	for _, sx in { -1, 1 } do
		part("MallWallSide", Vector3.new(2, H, D), cf * CFrame.new(sx * W / 2, H / 2, 0), stucco, Enum.Material.SmoothPlastic, mall)
		part("MallWallFront", Vector3.new(W / 2 - 12, H, 2), cf * CFrame.new(sx * (W / 4 + 6), H / 2, -D / 2), stucco, Enum.Material.SmoothPlastic, mall)
		-- Dark glass storefront bands on the outside
		part("FacadeGlass", Vector3.new(W / 2 - 20, 6, 0.3), cf * CFrame.new(sx * (W / 4 + 8), 14, -D / 2 - 1.1), Color3.fromRGB(50, 70, 90), Enum.Material.Glass, mall, { Reflectance = 0.3 })
		part("EntranceGlass", Vector3.new(0.4, 14, 6), cf * CFrame.new(sx * 12, 7, -D / 2 - 2), GLASS, Enum.Material.Glass, mall, { Transparency = 0.5 })
	end
	part("EntranceTop", Vector3.new(24, H - 14, 2), cf * CFrame.new(0, 14 + (H - 14) / 2, -D / 2), GLASS, Enum.Material.Glass, mall, { Transparency = 0.35 })
	part("EntranceCanopy", Vector3.new(30, 1, 10), cf * CFrame.new(0, 15, -D / 2 - 5), Color3.fromRGB(60, 80, 100), Enum.Material.Metal, mall)
	local sign = part("MallSign", Vector3.new(50, 6, 1), cf * CFrame.new(0, H + 4, -D / 2 - 0.5), Color3.fromRGB(40, 60, 80), Enum.Material.SmoothPlastic, mall)
	signText(sign, Enum.NormalId.Front, "WILLOW CREEK MALL", Color3.fromRGB(255, 240, 200), Enum.Font.Garamond)
	-- Inside: stores along the side and back walls (doors open into their interiors)
	local stores = {
		{ "Kicks Kingdom", Color3.fromRGB(230, 80, 30), Vector3.new(-W / 2 + 1.2, 0, -20), 1 },
		{ "Pixel Palace Mall", Color3.fromRGB(90, 40, 160), Vector3.new(-W / 2 + 1.2, 0, 15), 1 },
		{ "Mall Mart Express", Color3.fromRGB(50, 120, 200), Vector3.new(W / 2 - 1.2, 0, -20), -1 },
		{ "Platinum Cuts", Color3.fromRGB(200, 40, 60), Vector3.new(W / 2 - 1.2, 0, 15), -1 },
		{ "Willow Cinema 12", Color3.fromRGB(150, 30, 50), Vector3.new(-30, 0, D / 2 - 1.2), 0 },
		{ "Sweet Spot Cafe", Color3.fromRGB(200, 120, 60), Vector3.new(30, 0, D / 2 - 1.2), 0 },
	}
	for _, store in stores do
		local name, color, spot, sx = store[1], store[2], store[3], store[4]
		-- Facing into the mall
		local facing = if sx == 0 then Vector3.new(0, 0, -1) else Vector3.new(sx, 0, 0)
		local scf = cf * CFrame.lookAt(spot, spot + facing)
		part("StoreFacade", Vector3.new(26, 16, 0.6), scf * CFrame.new(0, 8, -0.3), color:Lerp(Color3.new(1, 1, 1), 0.25), Enum.Material.SmoothPlastic, mall)
		part("StoreWindow", Vector3.new(8, 8, 0.3), scf * CFrame.new(-8.5, 5, -0.65), GLASS, Enum.Material.Glass, mall, { Transparency = 0.3 })
		part("StoreWindow", Vector3.new(8, 8, 0.3), scf * CFrame.new(8.5, 5, -0.65), GLASS, Enum.Material.Glass, mall, { Transparency = 0.3 })
		local storeSign = part("StoreSign", Vector3.new(20, 3, 0.4), scf * CFrame.new(0, 12.5, -0.8), color, Enum.Material.Neon, mall)
		signText(storeSign, Enum.NormalId.Front, name, Color3.fromRGB(255, 255, 255))
		local door = part("Door", Vector3.new(5, 8, 0.4), scf * CFrame.new(0, 4.6, -0.7), Color3.fromRGB(45, 55, 65), Enum.Material.Glass, mall, { Transparency = 0.2 })
		tagDoor(door, name, (cf.Rotation * facing).Unit, town)
	end
	-- Jewelry kiosk you can rob, food court tables, fountain, planters, benches, escalator look
	local kiosk = part("JewelryKiosk", Vector3.new(10, 4, 6), cf * CFrame.new(0, 2.6, 18), Color3.fromRGB(30, 30, 40), Enum.Material.Marble, mall)
	part("KioskGlass", Vector3.new(10.2, 2, 6.2), cf * CFrame.new(0, 5.6, 18), GLASS, Enum.Material.Glass, mall, { Transparency = 0.5 })
	for k = -2, 2 do
		ball("Diamond", 0.6, (cf * CFrame.new(k * 1.8, 4.9, 18)).Position, Color3.fromRGB(200, 240, 255), Enum.Material.Glass, mall)
	end
	local kioskSign = part("KioskSign", Vector3.new(8, 1.5, 0.3), cf * CFrame.new(0, 8, 18), Color3.fromRGB(30, 30, 40), Enum.Material.SmoothPlastic, mall)
	signText(kioskSign, Enum.NormalId.Front, "DIAMOND DISTRICT", GOLD, Enum.Font.Garamond)
	local robPrompt = Instance.new("ProximityPrompt")
	robPrompt.ActionText = "Smash & Grab"
	robPrompt.ObjectText = "Diamond District"
	robPrompt.KeyboardKeyCode = Enum.KeyCode.F
	robPrompt.HoldDuration = 5
	robPrompt.MaxActivationDistance = 9
	robPrompt.RequiresLineOfSight = false
	robPrompt.Parent = kiosk
	WantedService:AttachRobbery(robPrompt, kiosk)
	-- Fountain under the skylight
	cylinder("MallFountain", 1.4, 16, cf * CFrame.new(0, 1.3, -6), Color3.fromRGB(220, 215, 205), Enum.Material.Marble, mall)
	cylinder("MallFountainWater", 0.3, 14, cf * CFrame.new(0, 1.9, -6), Color3.fromRGB(70, 160, 230), Enum.Material.Glass, mall)
	cylinder("MallFountainSpout", 4, 1.2, cf * CFrame.new(0, 3.6, -6), Color3.fromRGB(220, 215, 205), Enum.Material.Marble, mall)
	-- Food court
	for _, x in { -40, -28, 28, 40 } do
		for _, z in { -32, -20 } do
			cylinder("CourtTable", 0.4, 4, cf * CFrame.new(x, 3, z), WHITE, Enum.Material.SmoothPlastic, mall)
			part("TableLeg", Vector3.new(0.4, 2.6, 0.4), cf * CFrame.new(x, 1.6, z), DARK, Enum.Material.Metal, mall)
			for _, dx in { -2.6, 2.6 } do
				part("CourtChair", Vector3.new(1.4, 1.8, 1.4), cf * CFrame.new(x + dx, 1.5, z), Color3.fromRGB(230, 90, 60), Enum.Material.SmoothPlastic, mall)
			end
		end
	end
	for _, x in { -50, 50 } do
		part("PalmPlanter", Vector3.new(4, 2, 4), cf * CFrame.new(x, 1.6, 0), Color3.fromRGB(150, 145, 138), Enum.Material.Concrete, mall)
		tree(mall, (cf * CFrame.new(x, 1.6, 0)).Position, 1, "Palm")
	end
	-- Escalator look-alike up to a closed upper level
	for k = 0, 13 do
		part("EscalatorStep", Vector3.new(4, 0.5, 1.4), cf * CFrame.new(-60, 1 + k * 1.2, 26 + k * 1.2), Color3.fromRGB(90, 90, 95), Enum.Material.DiamondPlate, mall)
	end
	part("UpperBalcony", Vector3.new(W - 4, 1, 12), cf * CFrame.new(0, 17, D / 2 - 7), Color3.fromRGB(225, 220, 210), Enum.Material.Marble, mall)
	part("BalconyRail", Vector3.new(W - 4, 3, 0.3), cf * CFrame.new(0, 19, D / 2 - 13), GLASS, Enum.Material.Glass, mall, { Transparency = 0.5 })
	BusinessModels.Person(mall, cf * CFrame.new(10, 0.6, -40) * CFrame.Angles(0, math.pi, 0), { Name = "Mall Cop", Shirt = Color3.fromRGB(230, 230, 235), Pants = Color3.fromRGB(30, 30, 40), Hat = Color3.fromRGB(30, 30, 40) })
	local light = Instance.new("PointLight")
	light.Range = 60
	light.Brightness = 1.2
	light.Parent = part("MallLight", Vector3.new(4, 0.5, 4), cf * CFrame.new(0, H - 0.4, -6), Color3.fromRGB(255, 250, 235), Enum.Material.Neon, mall)
end

-- Mesquite rodeo arena (walk in through the gate)
LANDMARKS.Rodeo = function(folder, town, cf)
	local rodeo = folderOf("RodeoArena", folder)
	local W, D = 110, 80
	part("ArenaDirt", Vector3.new(W - 30, 0.5, D - 30), cf * CFrame.new(0, 0.35, 0), Color3.fromRGB(160, 120, 80), Enum.Material.Sand, rodeo)
	-- Fence around the dirt
	for _, sx in { -1, 1 } do
		part("ArenaFence", Vector3.new(0.6, 5, D - 30), cf * CFrame.new(sx * (W - 30) / 2, 2.8, 0), Color3.fromRGB(230, 225, 210), Enum.Material.WoodPlanks, rodeo)
	end
	part("ArenaFence", Vector3.new(W - 30, 5, 0.6), cf * CFrame.new(0, 2.8, (D - 30) / 2), Color3.fromRGB(230, 225, 210), Enum.Material.WoodPlanks, rodeo)
	part("ArenaFence", Vector3.new((W - 30) / 2 - 6, 5, 0.6), cf * CFrame.new(-(W - 30) / 4 - 3, 2.8, -(D - 30) / 2), Color3.fromRGB(230, 225, 210), Enum.Material.WoodPlanks, rodeo)
	part("ArenaFence", Vector3.new((W - 30) / 2 - 6, 5, 0.6), cf * CFrame.new((W - 30) / 4 + 3, 2.8, -(D - 30) / 2), Color3.fromRGB(230, 225, 210), Enum.Material.WoodPlanks, rodeo)
	-- Bleachers on three sides (stepped)
	for row = 0, 5 do
		for _, sx in { -1, 1 } do
			part("Bleacher", Vector3.new(2.5, 1, D - 20), cf * CFrame.new(sx * ((W - 30) / 2 + 3 + row * 2.5), 1 + row * 1.4, 0), Color3.fromRGB(150, 150, 155), Enum.Material.Metal, rodeo)
		end
		part("Bleacher", Vector3.new(W - 20, 1, 2.5), cf * CFrame.new(0, 1 + row * 1.4, (D - 30) / 2 + 3 + row * 2.5), Color3.fromRGB(150, 150, 155), Enum.Material.Metal, rodeo)
	end
	-- Bucking chutes, barrels, a bull statue and a scoreboard
	for k = -2, 2 do
		part("Chute", Vector3.new(5, 6, 0.4), cf * CFrame.new(k * 6, 3.3, (D - 30) / 2 - 3), Color3.fromRGB(110, 75, 45), Enum.Material.WoodPlanks, rodeo)
	end
	for _, pos in { Vector3.new(-15, 0, -5), Vector3.new(15, 0, -5), Vector3.new(0, 0, 10) } do
		cylinder("Barrel", 3.5, 2.6, cf * CFrame.new(pos + Vector3.new(0, 2.3, 0)), pick({ Color3.fromRGB(200, 40, 40), Color3.fromRGB(40, 80, 200), WHITE }), Enum.Material.Metal, rodeo)
	end
	local bull = cf * CFrame.new(0, 0, -(D - 30) / 2 - 12)
	part("BullPlinth", Vector3.new(10, 2, 6), bull * CFrame.new(0, 1, 0), Color3.fromRGB(170, 140, 100), Enum.Material.Cobblestone, rodeo)
	part("BullBody", Vector3.new(7, 4, 3.4), bull * CFrame.new(0, 5, 0), Color3.fromRGB(60, 40, 30), Enum.Material.SmoothPlastic, rodeo)
	part("BullHead", Vector3.new(2.6, 2.6, 2.6), bull * CFrame.new(-4.4, 5.6, 0), Color3.fromRGB(60, 40, 30), Enum.Material.SmoothPlastic, rodeo)
	part("BullHorns", Vector3.new(0.6, 0.6, 6), bull * CFrame.new(-4.8, 7.1, 0), Color3.fromRGB(235, 225, 200), Enum.Material.SmoothPlastic, rodeo)
	for _, sx in { -2.5, 2.5 } do
		for _, sz in { -1.2, 1.2 } do
			part("BullLeg", Vector3.new(0.9, 3, 0.9), bull * CFrame.new(sx, 2.5, sz), Color3.fromRGB(60, 40, 30), Enum.Material.SmoothPlastic, rodeo)
		end
	end
	local board = part("Scoreboard", Vector3.new(26, 9, 1), cf * CFrame.new(0, 22, (D - 30) / 2 + 22), Color3.fromRGB(25, 25, 30), Enum.Material.SmoothPlastic, rodeo)
	signText(board, Enum.NormalId.Front, "MESQUITE RODEO\nTONIGHT 8PM", Color3.fromRGB(255, 200, 60), Enum.Font.Arcade)
	for _, sx in { -10, 10 } do
		part("BoardPost", Vector3.new(1, 18, 1), cf * CFrame.new(sx, 9, (D - 30) / 2 + 22), Color3.fromRGB(90, 90, 95), Enum.Material.Metal, rodeo)
	end
	-- Light towers and flags at the corners
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local corner = cf * CFrame.new(sx * W / 2, 0, sz * D / 2)
			part("LightTower", Vector3.new(1, 34, 1), corner * CFrame.new(0, 17, 0), Color3.fromRGB(150, 150, 155), Enum.Material.Metal, rodeo)
			local lamp = part("LightBank", Vector3.new(6, 3, 1), corner * CFrame.new(0, 34, 0), Color3.fromRGB(255, 250, 230), Enum.Material.Neon, rodeo)
			local light = Instance.new("SpotLight")
			light.Face = Enum.NormalId.Bottom
			light.Range = 60
			light.Brightness = 1.5
			light.Angle = 80
			light.Parent = lamp
		end
	end
	local gate = part("ArenaGate", Vector3.new(16, 3, 1), cf * CFrame.new(0, 14, -D / 2 + 2), Color3.fromRGB(110, 75, 45), Enum.Material.Wood, rodeo)
	signText(gate, Enum.NormalId.Front, "RODEO ARENA", Color3.fromRGB(255, 230, 180), Enum.Font.Bangers)
	for _, sx in { -8, 8 } do
		part("GatePost", Vector3.new(1.5, 15, 1.5), cf * CFrame.new(sx, 7.5, -D / 2 + 2), Color3.fromRGB(110, 75, 45), Enum.Material.Wood, rodeo)
	end
end

-- Arlington ballpark
LANDMARKS.Ballpark = function(folder, town, cf)
	local park = folderOf("Ballpark", folder)
	local home = cf * CFrame.new(0, 0, 40) -- home plate near the back, field opens toward the street
	part("Outfield", Vector3.new(120, 0.4, 110), cf * CFrame.new(0, 0.3, -5), Color3.fromRGB(70, 150, 60), Enum.Material.Grass, park)
	-- Mowed stripes
	for k = -5, 5 do
		if k % 2 == 0 then
			part("MowStripe", Vector3.new(10, 0.05, 108), cf * CFrame.new(k * 10, 0.52, -5), Color3.fromRGB(85, 165, 70), Enum.Material.Grass, park, { CanCollide = false })
		end
	end
	part("Infield", Vector3.new(36, 0.45, 36), home * CFrame.new(0, 0.35, -20) * CFrame.Angles(0, math.rad(45), 0), Color3.fromRGB(180, 130, 90), Enum.Material.Sand, park)
	part("InfieldGrass", Vector3.new(24, 0.5, 24), home * CFrame.new(0, 0.37, -20) * CFrame.Angles(0, math.rad(45), 0), Color3.fromRGB(80, 160, 65), Enum.Material.Grass, park)
	cylinder("Mound", 0.8, 6, home * CFrame.new(0, 0.6, -20), Color3.fromRGB(180, 130, 90), Enum.Material.Sand, park)
	for _, b in { Vector3.new(0, 0, 0), Vector3.new(-18, 0, -18), Vector3.new(0, 0, -36), Vector3.new(18, 0, -18) } do
		part("Base", Vector3.new(1.6, 0.4, 1.6), home * CFrame.new(b + Vector3.new(0, 0.7, -2)) * CFrame.Angles(0, math.rad(45), 0), WHITE, Enum.Material.SmoothPlastic, park)
	end
	-- Grandstand behind home plate
	for row = 0, 7 do
		part("Grandstand", Vector3.new(70, 1, 2.6), home * CFrame.new(0, 1 + row * 1.6, 6 + row * 2.6), Color3.fromRGB(30, 60, 150), Enum.Material.SmoothPlastic, park)
	end
	part("PressBox", Vector3.new(30, 6, 8), home * CFrame.new(0, 17, 30), Color3.fromRGB(230, 230, 235), Enum.Material.SmoothPlastic, park)
	part("PressGlass", Vector3.new(26, 3, 0.3), home * CFrame.new(0, 17.5, 25.9), Color3.fromRGB(60, 80, 100), Enum.Material.Glass, park)
	-- Outfield wall with ads, foul poles, scoreboard
	part("OutfieldWall", Vector3.new(120, 8, 1), cf * CFrame.new(0, 4, -60), Color3.fromRGB(30, 80, 50), Enum.Material.SmoothPlastic, park)
	local ad = part("WallAds", Vector3.new(100, 4, 0.2), cf * CFrame.new(0, 4, -59.4), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, park, { Transparency = 1 })
	signText(ad, Enum.NormalId.Back, "LONE STAR FIZZ  *  EMPIRE MOTORS  *  PULSE 5", Color3.fromRGB(255, 230, 120), Enum.Font.GothamBlack)
	for _, sx in { -1, 1 } do
		part("FoulPole", Vector3.new(0.6, 26, 0.6), cf * CFrame.new(sx * 58, 13, -60), Color3.fromRGB(255, 210, 40), Enum.Material.Metal, park)
	end
	local board = part("Scoreboard", Vector3.new(30, 12, 1), cf * CFrame.new(0, 24, -62), Color3.fromRGB(20, 20, 25), Enum.Material.SmoothPlastic, park)
	signText(board, Enum.NormalId.Back, "ARLINGTON\nHOME 3  AWAY 2", Color3.fromRGB(255, 220, 60), Enum.Font.Arcade)
	for _, sx in { -12, 12 } do
		part("BoardPost", Vector3.new(1, 18, 1), cf * CFrame.new(sx, 9, -62), Color3.fromRGB(80, 80, 85), Enum.Material.Metal, park)
	end
	for _, pos in { Vector3.new(-62, 0, 40), Vector3.new(62, 0, 40), Vector3.new(-62, 0, -40), Vector3.new(62, 0, -40) } do
		part("LightTower", Vector3.new(1.2, 40, 1.2), cf * CFrame.new(pos + Vector3.new(0, 20, 0)), Color3.fromRGB(150, 150, 155), Enum.Material.Metal, park)
		local lamp = part("LightBank", Vector3.new(8, 4, 1), cf * CFrame.new(pos + Vector3.new(0, 40, 0)), Color3.fromRGB(255, 250, 230), Enum.Material.Neon, park)
		local light = Instance.new("SpotLight")
		light.Face = Enum.NormalId.Bottom
		light.Range = 70
		light.Brightness = 1.5
		light.Angle = 80
		light.Parent = lamp
	end
	local entry = part("ParkSign", Vector3.new(30, 4, 1), cf * CFrame.new(0, 12, 58), town.Trim, Enum.Material.SmoothPlastic, park)
	signText(entry, Enum.NormalId.Back, "ARLINGTON BALLPARK", WHITE, Enum.Font.Bangers)
end

-- Las Colinas office towers with galloping mustang statues in a fountain
LANDMARKS.Towers = function(folder, town, cf)
	local plaza = folderOf("LasColinas", folder)
	part("TowerPlaza", Vector3.new(130, 0.5, 120), cf * CFrame.new(0, 0.35, 0), Color3.fromRGB(205, 200, 190), Enum.Material.Concrete, plaza)
	local heights = { 140, 110, 90 }
	for k, pos in { Vector3.new(-40, 0, 30), Vector3.new(30, 0, 38), Vector3.new(40, 0, -20) } do
		local h = heights[k]
		local tower = cf * CFrame.new(pos)
		part("TowerCore", Vector3.new(26, h, 26), tower * CFrame.new(0, h / 2, 0), Color3.fromRGB(60, 85, 110), Enum.Material.Glass, plaza, { Reflectance = 0.25 })
		for y = 6, h - 4, 8 do
			part("TowerBand", Vector3.new(26.4, 0.6, 26.4), tower * CFrame.new(0, y, 0), Color3.fromRGB(190, 195, 200), Enum.Material.Metal, plaza)
		end
		part("TowerCrown", Vector3.new(18, 6, 18), tower * CFrame.new(0, h + 3, 0), Color3.fromRGB(190, 195, 200), Enum.Material.Metal, plaza)
		part("CrownLight", Vector3.new(18.4, 0.6, 18.4), tower * CFrame.new(0, h + 5.5, 0), Color3.fromRGB(80, 220, 255), Enum.Material.Neon, plaza)
	end
	local lobby = part("TowerLobbySign", Vector3.new(20, 3, 0.5), cf * CFrame.new(-40, 8, 16.7), Color3.fromRGB(30, 40, 50), Enum.Material.SmoothPlastic, plaza)
	signText(lobby, Enum.NormalId.Front, "LAS COLINAS TOWER", Color3.fromRGB(220, 240, 255), Enum.Font.Michroma)
	-- Mustang fountain: a long shallow pool with bronze horses running through the water
	part("MustangPool", Vector3.new(60, 1, 16), cf * CFrame.new(-10, 0.6, -35), Color3.fromRGB(70, 150, 210), Enum.Material.Glass, plaza, { Transparency = 0.2 })
	part("MustangPoolEdge", Vector3.new(62, 0.8, 18), cf * CFrame.new(-10, 0.45, -35), Color3.fromRGB(150, 140, 125), Enum.Material.Granite, plaza)
	local bronze = Color3.fromRGB(140, 95, 50)
	for k = 0, 4 do
		local horse = cf * CFrame.new(-34 + k * 12, 1, -35 + (k % 2) * 3) * CFrame.Angles(0, math.rad(90), math.rad(-12))
		part("MustangBody", Vector3.new(2.4, 2.6, 6), horse * CFrame.new(0, 4.5, 0), bronze, Enum.Material.Metal, plaza)
		part("MustangNeck", Vector3.new(1.4, 3.6, 1.6), horse * CFrame.new(0, 6.6, -3) * CFrame.Angles(math.rad(-35), 0, 0), bronze, Enum.Material.Metal, plaza)
		part("MustangHead", Vector3.new(1.3, 1.4, 2.6), horse * CFrame.new(0, 8.4, -4.4), bronze, Enum.Material.Metal, plaza)
		for _, lx in { -0.7, 0.7 } do
			part("MustangLeg", Vector3.new(0.6, 4, 0.6), horse * CFrame.new(lx, 2.2, -2.4) * CFrame.Angles(math.rad(35), 0, 0), bronze, Enum.Material.Metal, plaza)
			part("MustangLeg", Vector3.new(0.6, 4, 0.6), horse * CFrame.new(lx, 2.2, 2.4) * CFrame.Angles(math.rad(-30), 0, 0), bronze, Enum.Material.Metal, plaza)
		end
		part("MustangTail", Vector3.new(0.5, 0.5, 2.4), horse * CFrame.new(0, 5.5, 3.8) * CFrame.Angles(math.rad(-30), 0, 0), bronze, Enum.Material.Metal, plaza)
	end
	for _, x in { -50, -30, 30, 50 } do
		tree(plaza, (cf * CFrame.new(x, 0.5, -55)).Position, 1)
		bench(plaza, cf * CFrame.new(x, 0.5, -50))
	end
end

----------------------------------------------------------------------
-- One whole town
----------------------------------------------------------------------
local function buildTown(root, town)
	local folder = folderOf("Town_" .. town.Id, root)
	local R = TownData.Radius
	local S = TownData.StreetWidth
	local function at(x, z, dx, dz, y)
		return TownData.CFrameAt(town, x, z, dx or 0, dz or 1, y)
	end
	-- Ground, streets and sidewalks
	part("TownGround", Vector3.new(R * 2, 0.2, R * 2), at(0, 0, 0, 1, 0.05), Color3.fromRGB(95, 145, 70), Enum.Material.Grass, folder)
	part("MainStreet", Vector3.new(S, 0.4, R * 2), at(0, 0), ASPHALT, Enum.Material.Asphalt, folder)
	local crossZ = { -150, 60 }
	for _, z in crossZ do
		part("CrossStreet", Vector3.new(R * 2, 0.4, S), at(0, z), ASPHALT, Enum.Material.Asphalt, folder)
	end
	for z = -R + 10, R - 10, 18 do
		local skip = false
		for _, cz in crossZ do
			if math.abs(z - cz) < S then
				skip = true
			end
		end
		if not skip then
			part("LaneDash", Vector3.new(0.5, 0.05, 9), at(0, z, 0, 1, 0.225), YELLOW, Enum.Material.SmoothPlastic, folder, { CanCollide = false })
		end
	end
	for _, sx in { -1, 1 } do
		part("Sidewalk", Vector3.new(8, GROUND, R * 2), at(sx * (S / 2 + 4), 0, 0, 1, GROUND / 2), SIDEWALK, Enum.Material.Concrete, folder)
		for _, z in crossZ do
			part("Sidewalk", Vector3.new(R * 2, GROUND, 8), at(0, z + sx * (S / 2 + 4), 0, 1, GROUND / 2), SIDEWALK, Enum.Material.Concrete, folder)
		end
	end
	-- Crosswalks and stop signs at the intersections
	for _, z in crossZ do
		for k = -5, 5 do
			for _, side in { -1, 1 } do
				part("Crosswalk", Vector3.new(1.4, 0.05, 5), at(k * 2.6, z + side * (S / 2 + 3), 0, 1, 0.225), WHITE, Enum.Material.SmoothPlastic, folder, { CanCollide = false })
			end
		end
		for _, corner in { { 1, 1 }, { -1, -1 } } do
			local base = at(corner[1] * (S / 2 + 2), z + corner[2] * (S / 2 + 2))
			part("StopPole", Vector3.new(0.3, 9, 0.3), base * CFrame.new(0, 4.5 + GROUND, 0), Color3.fromRGB(160, 160, 165), Enum.Material.Metal, folder)
			local stop = part("StopSign", Vector3.new(2.6, 2.6, 0.2), base * CFrame.new(0, 9 + GROUND, 0) * CFrame.Angles(0, if corner[2] > 0 then 0 else math.pi, 0), Color3.fromRGB(200, 30, 30), Enum.Material.SmoothPlastic, folder)
			signText(stop, Enum.NormalId.Front, "STOP", WHITE)
		end
	end
	-- Lamps, trees, hydrants and trash cans along the main street
	for z = -R + 20, R - 20, 40 do
		for _, sx in { -1, 1 } do
			local near = false
			for _, cz in crossZ do
				if math.abs(z - cz) < 22 then
					near = true
				end
			end
			if not near then
				streetLamp(folder, at(sx * (S / 2 + 1), z, -sx, 0, GROUND))
				if (z / 40) % 2 == 0 then
					tree(folder, TownData.ToWorld(town, sx * (S / 2 + 6), GROUND, z + 10), 0.9, if town.Id == "Arlington" or town.Id == "Plano" then "Palm" else nil)
				else
					trashCan(folder, TownData.ToWorld(town, sx * (S / 2 + 6), GROUND, z + 6))
					if chance(0.5) then
						hydrant(folder, TownData.ToWorld(town, sx * (S / 2 + 2.5), GROUND, z + 14))
					end
				end
			end
		end
	end

	-- Main street shops between the two cross streets, both sides
	local shopW, shopD = 36, 26
	local slots = {}
	for _, z in { -112, -70, -28, 14 } do
		table.insert(slots, { 1, z })
		table.insert(slots, { -1, z })
	end
	for index, info in town.Shops do
		local slot = slots[index]
		if slot then
			local sx = slot[1]
			local x = sx * (S / 2 + 8 + shopD / 2 + 1)
			buildShop(folder, town, info, at(x, slot[2], -sx, 0), shopW, shopD)
		end
	end
	-- Parked cars along the curb by the shops
	for _, z in { -125, -90, -48, -6, 30 } do
		for _, sx in { -1, 1 } do
			if chance(0.6) then
				parkedCar(folder, at(sx * (S / 2 - 3.5), z, 0, sx, 0.2))
			end
		end
	end
	-- Gas station and the trader warehouse at the edge of town (first thing you see)
	gasStation(folder, town, at(S / 2 + 8 + 27, -225, -1, 0))
	traderWarehouse(folder, town, at(-(S / 2 + 8 + 16), -225, 1, 0))
	-- Town square and the big landmark past the second cross street
	townSquare(folder, town, at(S / 2 + 8 + 42, 140, -1, 0))
	local landmark = LANDMARKS[town.Landmark]
	if landmark then
		local ok, err = pcall(landmark, folder, town, at(-118, 190, 1, 0))
		if not ok then
			warn("[TownService] landmark failed:", town.Id, err)
		end
	end
	waterTower(folder, town, TownData.ToWorld(town, 150, 0, 240))

	-- Neighborhoods: homes facing the cross streets (not where the big stuff is)
	local reserved = {
		{ -55, 55, -300, 300 }, -- main street lots
		{ -250, -20, 95, 300 }, -- landmark
		{ 20, 95, -265, -185 }, -- gas station
		{ -95, -20, -290, -185 }, -- trader warehouse and graffiti wall
		{ 20, 140, 85, 200 }, -- town square
		{ 120, 185, 210, 270 }, -- water tower
		{ 155, 200, -140, 50 }, -- Civic Way (CountryService builds the civic buildings)
		{ -200, -155, -140, 50 },
	}
	local function free(x, z, half)
		for _, r in reserved do
			if x + half > r[1] and x - half < r[2] and z + half > r[3] and z - half < r[4] then
				return false
			end
		end
		return math.abs(x) + half < R - 4 and math.abs(z) + half < R - 4
	end
	local houseStep = if town.Style == "Rich" then 54 else 48
	for _, cz in crossZ do
		for _, side in { -1, 1 } do
			for _, sx in { -1, 1 } do
				for x = 70, R - 30, houseStep do
					local hx = sx * x
					local hz = cz + side * (S / 2 + 8 + 16)
					if free(hx, hz, 20) then
						buildHouse(folder, town, at(hx, hz, 0, -side))
					end
				end
			end
		end
	end
	-- Extra graffiti: a long tagged wall by the warehouse lot
	local wall = part("GraffitiWall", Vector3.new(0.6, 8, 40), at(-(S / 2 + 8 + 40), -270, 1, 0, 4), Color3.fromRGB(170, 165, 155), Enum.Material.Concrete, folder)
	mural(wall, Enum.NormalId.Right, nil, true)
	mural(wall, Enum.NormalId.Left, nil, false)
end


----------------------------------------------------------------------
-- Highway shields and big green overhead signs
----------------------------------------------------------------------
-- kind: "Interstate" (blue + red top), "US" (white), "State" (white square)
local function shield(folder, cf, kind, number)
	if kind == "Interstate" then
		local body = part("Shield", Vector3.new(3.6, 3.4, 0.3), cf, Color3.fromRGB(20, 60, 160), Enum.Material.SmoothPlastic, folder)
		part("ShieldTop", Vector3.new(3.6, 0.9, 0.32), cf * CFrame.new(0, 1.25, 0), Color3.fromRGB(190, 30, 40), Enum.Material.SmoothPlastic, folder)
		signText(body, Enum.NormalId.Front, string.gsub(number, "I%-", ""), WHITE, Enum.Font.GothamBlack)
		signText(body, Enum.NormalId.Back, string.gsub(number, "I%-", ""), WHITE, Enum.Font.GothamBlack)
		return body
	end
	local body = part("Shield", Vector3.new(3.4, 3.4, 0.3), cf, WHITE, Enum.Material.SmoothPlastic, folder)
	part("ShieldBorder", Vector3.new(3.6, 3.6, 0.25), cf, DARK, Enum.Material.SmoothPlastic, folder)
	local label = string.gsub(number, "US%-", "")
	signText(body, Enum.NormalId.Front, label, DARK, Enum.Font.GothamBlack)
	signText(body, Enum.NormalId.Back, label, DARK, Enum.Font.GothamBlack)
	return body
end

-- A steel gantry across a road with a green sign facing traffic coming toward it (front = -Z of cf)
local function gantry(folder, cf, width, text, shieldKind, shieldNumber)
	for _, sx in { -1, 1 } do
		part("GantryPost", Vector3.new(1, 20, 1), cf * CFrame.new(sx * (width / 2 + 2), 10, 0), Color3.fromRGB(150, 150, 155), Enum.Material.Metal, folder)
	end
	part("GantryBeam", Vector3.new(width + 5, 1.2, 1.2), cf * CFrame.new(0, 19.5, 0), Color3.fromRGB(150, 150, 155), Enum.Material.Metal, folder)
	local sign = part("GantrySign", Vector3.new(20, 6, 0.4), cf * CFrame.new(3, 15.4, -0.8), Color3.fromRGB(20, 100, 60), Enum.Material.SmoothPlastic, folder)
	signText(sign, Enum.NormalId.Front, text, WHITE, Enum.Font.GothamBold)
	part("SignBorder", Vector3.new(20.4, 6.4, 0.3), cf * CFrame.new(3, 15.4, -0.7), WHITE, Enum.Material.SmoothPlastic, folder)
	if shieldKind then
		shield(folder, cf * CFrame.new(-9.5, 15.4, -1.1), shieldKind, shieldNumber)
	end
end

----------------------------------------------------------------------
-- A straight stretch of freeway from a to b (pieces of up to 400 studs).
-- gaps = list of distances along the road where something crosses (no rails or lamps there)
----------------------------------------------------------------------
local function freeway(folder, a, b, W, gaps, endGap)
	local dir = (b - a).Unit
	local total = (b - a).Magnitude
	local function blocked(d, pad)
		if d < endGap or d > total - endGap then
			return true
		end
		for _, g in gaps do
			if math.abs(d - g) < pad then
				return true
			end
		end
		return false
	end
	local pieces = math.ceil(total / 400)
	local pieceLen = total / pieces
	for k = 0, pieces - 1 do
		local p0 = a + dir * (k * pieceLen)
		local mid = p0 + dir * (pieceLen / 2)
		local cf = CFrame.lookAt(mid, mid + dir)
		part("FreewayAsphalt", Vector3.new(W, 0.4, pieceLen + 0.5), cf, ASPHALT, Enum.Material.Asphalt, folder)
		for _, sx in { -0.35, 0.35 } do
			part("CenterLine", Vector3.new(0.3, 0.05, pieceLen), cf * CFrame.new(sx, 0.225, 0), YELLOW, Enum.Material.SmoothPlastic, folder, { CanCollide = false })
		end
		for _, sx in { -1, 1 } do
			part("Shoulder", Vector3.new(6, 0.3, pieceLen), cf * CFrame.new(sx * (W / 2 + 3), 0.1, 0), Color3.fromRGB(150, 140, 120), Enum.Material.Pebble, folder)
		end
	end
	-- Markings, rails and lamps along the whole length
	for d = 10, total - 10, 24 do
		if not blocked(d, W / 2 + 4) or d < endGap or d > total - endGap then
			local cf = CFrame.lookAt(a + dir * d, a + dir * (d + 1))
			for _, sx in { -8.5, 8.5 } do
				part("LaneDash", Vector3.new(0.35, 0.05, 10), cf * CFrame.new(sx, 0.225, 0), WHITE, Enum.Material.SmoothPlastic, folder, { CanCollide = false })
			end
		end
	end
	local railStart = nil
	local function closeRail(d)
		if railStart and d - railStart > 4 then
			for _, sx in { -1, 1 } do
				local m = a + dir * ((railStart + d) / 2)
				part("GuardRail", Vector3.new(0.4, 1, d - railStart), CFrame.lookAt(m, m + dir) * CFrame.new(sx * (W / 2 + 5.5), 2.2, 0), Color3.fromRGB(190, 195, 200), Enum.Material.Metal, folder)
			end
		end
		railStart = nil
	end
	for d = 0, total, 4 do
		local free = not blocked(d, W / 2 + 14)
		if free and not railStart then
			railStart = d
		elseif not free and railStart then
			closeRail(d)
		end
	end
	closeRail(total)
	for d = 40, total - 40, 100 do
		if not blocked(d, W / 2 + 18) then
			local cf = CFrame.lookAt(a + dir * d, a + dir * (d + 1))
			for _, sx in { -1, 1 } do
				streetLamp(folder, cf * CFrame.new(sx * (W / 2 + 7), 0, 0) * CFrame.Angles(0, if sx > 0 then math.rad(-90) else math.rad(90), 0))
			end
		end
	end
	return dir, total
end

-- I-635 LBJ Freeway: a square loop around Dallas that ties all the town highways together
local function buildLoop(root)
	local folder = folderOf("I635_Loop", root)
	local loop = TownData.Loop
	local h = loop.Half
	local W = loop.Width
	local sides = {
		{ Vector3.new(-h - W / 2, 0, -h), Vector3.new(h + W / 2, 0, -h), "Plano" }, -- north
		{ Vector3.new(h, 0, -h - W / 2), Vector3.new(h, 0, h + W / 2), "Mesquite" }, -- east
		{ Vector3.new(h + W / 2, 0, h), Vector3.new(-h - W / 2, 0, h), "Arlington" }, -- south
		{ Vector3.new(-h, 0, h + W / 2), Vector3.new(-h, 0, -h - W / 2), "Irving" }, -- west
	}
	for _, s in sides do
		local a, b = s[1], s[2]
		local town = TownData.Get(s[3])
		-- Where the town's highway crosses this side
		local cross = town.Center - town.Axis * (town.Center:Dot(town.Axis) - h)
		local dir = (b - a).Unit
		local gapAt = (cross - a):Dot(dir)
		freeway(folder, a, b, W, { gapAt }, 45)
		-- Crosswalk-style stop bars and a shield + gantry each way before the crossing
		for _, way in { -1, 1 } do
			local spot = a + dir * (gapAt + way * 80)
			local cf = CFrame.lookAt(spot, spot - dir * way)
			gantry(folder, cf, W, town.Highway .. "  " .. string.upper(town.Name) .. "\n" .. town.HighwayName, town.Shield == "Interstate" and "Interstate" or "US", town.Highway)
			part("StopBar", Vector3.new(W - 2, 0.06, 1), CFrame.lookAt(a + dir * (gapAt + way * (TownData.HighwayWidth / 2 + 4)), a + dir * gapAt) * CFrame.new(0, 0.225, 0), WHITE, Enum.Material.SmoothPlastic, folder, { CanCollide = false })
		end
		-- I-635 shields along the side
		for d = 200, (b - a).Magnitude - 200, 500 do
			if math.abs(d - gapAt) > 120 then
				local spot = a + dir * d + Vector3.new(-dir.Z, 0, dir.X) * (W / 2 + 10)
				part("ShieldPost", Vector3.new(0.4, 8, 0.4), spot + Vector3.new(0, 4, 0), Color3.fromRGB(150, 150, 155), Enum.Material.Metal, folder)
				shield(folder, CFrame.lookAt(spot + Vector3.new(0, 9.5, 0), spot + Vector3.new(0, 9.5, 0) - dir), "Interstate", loop.Highway)
				local name = part("ShieldName", Vector3.new(5, 1.2, 0.2), CFrame.lookAt(spot + Vector3.new(0, 7.2, 0), spot + Vector3.new(0, 7.2, 0) - dir), WHITE, Enum.Material.SmoothPlastic, folder)
				signText(name, Enum.NormalId.Front, "LBJ FWY", DARK, Enum.Font.GothamBold)
			end
		end
	end
	-- Gantries on each town highway, warning about the loop ahead
	for _, town in TownData.Towns do
		local cross = town.Center - town.Axis * (town.Center:Dot(town.Axis) - h)
		for _, way in { -1, 1 } do
			local spot = cross + town.Axis * (way * 70)
			gantry(folder, CFrame.lookAt(spot, spot + town.Axis * way), TownData.HighwayWidth, "I-635 LBJ FREEWAY\nNEXT RIGHT", "Interstate", loop.Highway)
		end
		-- Shield next to the green distance sign at the city edge
		local start = TownData.HighwayEnds(town)
		local spot = start + town.Axis * 30 + town.Side * (TownData.HighwayWidth / 2 + 10)
		part("ShieldPost", Vector3.new(0.4, 8, 0.4), spot + Vector3.new(0, 4, 0), Color3.fromRGB(150, 150, 155), Enum.Material.Metal, folder)
		shield(folder, CFrame.lookAt(spot + Vector3.new(0, 9.5, 0), spot + Vector3.new(0, 9.5, 0) - town.Axis), town.Shield, town.Highway)
	end
end

-- A plain two-lane road from a to b (access roads)
local function accessRoad(folder, a, b)
	local dir = (b - a).Unit
	local total = (b - a).Magnitude
	local mid = (a + b) / 2
	local cf = CFrame.lookAt(mid, mid + dir)
	part("AccessRoad", Vector3.new(24, 0.4, total), cf, ASPHALT, Enum.Material.Asphalt, folder)
	part("CenterLine", Vector3.new(0.4, 0.05, total), cf * CFrame.new(0, 0.225, 0), YELLOW, Enum.Material.SmoothPlastic, folder, { CanCollide = false })
	for d = -total / 2 + 30, total / 2 - 30, 80 do
		streetLamp(folder, cf * CFrame.new(15, 0, d) * CFrame.Angles(0, math.rad(-90), 0))
	end
end

----------------------------------------------------------------------
-- BIG D DOME: a full-size football stadium by Arlington
-- 1 yard = 1.6 studs. The field runs along X. Ready for real football games later:
-- Football folder has FieldBounds, EndZoneHome and EndZoneAway parts.
----------------------------------------------------------------------
local fieldBounds = nil
local function buildDome(root)
	local folder = folderOf("BigDDome", root)
	local C = TownData.Dome.Center
	local Y = 1.6
	local halfLen, halfWide = 50 * Y, 26.65 * Y -- goal line at +-80, sideline at +-42.6
	local endDepth = 10 * Y
	local navy = Color3.fromRGB(0, 40, 100)
	local silver = Color3.fromRGB(190, 195, 205)
	local turf = Color3.fromRGB(50, 140, 55)
	part("DomeGround", Vector3.new(400, 0.3, 300), C + Vector3.new(0, 0.1, 0), Color3.fromRGB(120, 120, 125), Enum.Material.Concrete, folder)
	part("Turf", Vector3.new((halfLen + endDepth) * 2 + 24, 0.4, halfWide * 2 + 24), C + Vector3.new(0, 0.3, 0), turf, Enum.Material.Grass, folder)
	-- Mowed stripes every 5 yards, yard lines, numbers, hash marks
	for k = -10, 9 do
		if k % 2 == 0 then
			part("MowStripe", Vector3.new(5 * Y, 0.05, halfWide * 2), C + Vector3.new((k + 0.5) * 5 * Y, 0.52, 0), Color3.fromRGB(60, 155, 65), Enum.Material.Grass, folder, { CanCollide = false })
		end
	end
	for k = -10, 10 do
		local x = k * 5 * Y
		part("YardLine", Vector3.new(0.35, 0.06, halfWide * 2), C + Vector3.new(x, 0.54, 0), WHITE, Enum.Material.SmoothPlastic, folder, { CanCollide = false })
		if k ~= -10 and k ~= 10 and k % 2 == 0 then
			local yards = 50 - math.abs(k) * 5
			for _, sz in { -1, 1 } do
				local num = part("YardNumber", Vector3.new(6, 0.05, 4), C + Vector3.new(x, 0.55, sz * (halfWide - 9)), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, folder, { Transparency = 1, CanCollide = false })
				local label = signText(num, Enum.NormalId.Top, tostring(yards), WHITE, Enum.Font.GothamBlack)
				label.Rotation = if sz > 0 then 180 else 0
			end
		end
	end
	for yard = -49, 49 do
		if yard % 5 ~= 0 then
			for _, sz in { -1, 1 } do
				part("Hash", Vector3.new(0.25, 0.05, 1.2), C + Vector3.new(yard * Y, 0.54, sz * 9), WHITE, Enum.Material.SmoothPlastic, folder, { CanCollide = false })
				part("Hash", Vector3.new(0.25, 0.05, 1.2), C + Vector3.new(yard * Y, 0.54, sz * (halfWide - 1)), WHITE, Enum.Material.SmoothPlastic, folder, { CanCollide = false })
			end
		end
	end
	-- Sidelines and the border
	for _, sz in { -1, 1 } do
		part("Sideline", Vector3.new((halfLen + endDepth) * 2, 0.06, 1.2), C + Vector3.new(0, 0.54, sz * (halfWide + 0.6)), WHITE, Enum.Material.SmoothPlastic, folder, { CanCollide = false })
	end
	-- End zones with lettering, pylons and goal posts
	local footballFolder = folderOf("Football", folder)
	for _, sx in { -1, 1 } do
		local zoneCenter = C + Vector3.new(sx * (halfLen + endDepth / 2), 0.55, 0)
		local zone = part(if sx < 0 then "EndZoneHome" else "EndZoneAway", Vector3.new(endDepth, 0.06, halfWide * 2), zoneCenter, if sx < 0 then navy else Color3.fromRGB(170, 30, 40), Enum.Material.Grass, footballFolder, { CanCollide = false })
		local label = signText(zone, Enum.NormalId.Top, if sx < 0 then "DALLAS" else "BIG  D", WHITE, Enum.Font.GothamBlack)
		label.Rotation = if sx < 0 then 90 else -90
		for _, sz in { -1, 1 } do
			for _, ex in { halfLen, halfLen + endDepth } do
				part("Pylon", Vector3.new(0.6, 1.8, 0.6), C + Vector3.new(sx * ex, 1.4, sz * halfWide), Color3.fromRGB(255, 120, 30), Enum.Material.SmoothPlastic, folder)
			end
		end
		local post = C + Vector3.new(sx * (halfLen + endDepth), 0, 0)
		part("GoalPost", Vector3.new(1, 6.5, 1), post + Vector3.new(sx * 1.5, 3.5, 0), Color3.fromRGB(250, 220, 40), Enum.Material.Metal, folder)
		part("GoalNeck", Vector3.new(3, 0.8, 0.8), post + Vector3.new(sx * 0.4, 6.6, 0), Color3.fromRGB(250, 220, 40), Enum.Material.Metal, folder)
		part("Crossbar", Vector3.new(0.7, 0.7, 10), post + Vector3.new(-sx * 0.8, 6.8, 0), Color3.fromRGB(250, 220, 40), Enum.Material.Metal, folder)
		for _, sz in { -5, 5 } do
			part("Upright", Vector3.new(0.5, 18, 0.5), post + Vector3.new(-sx * 0.8, 15.8, sz), Color3.fromRGB(250, 220, 40), Enum.Material.Metal, folder)
			part("UprightFlag", Vector3.new(0.1, 1.6, 0.6), post + Vector3.new(-sx * 0.8, 25.2, sz + 0.4), Color3.fromRGB(255, 120, 30), Enum.Material.Fabric, folder)
		end
	end
	-- Midfield star logo
	cylinder("MidCircle", 0.06, 20, CFrame.new(C + Vector3.new(0, 0.56, 0)), WHITE, Enum.Material.SmoothPlastic, folder).CanCollide = false
	cylinder("MidCircleIn", 0.07, 18, CFrame.new(C + Vector3.new(0, 0.57, 0)), navy, Enum.Material.SmoothPlastic, folder).CanCollide = false
	for n = 0, 4 do
		part("MidStar", Vector3.new(2.4, 0.08, 7.5), CFrame.new(C + Vector3.new(0, 0.6, 0)) * CFrame.Angles(0, n / 5 * math.pi * 2, 0) * CFrame.new(0, 0, -3.4), WHITE, Enum.Material.SmoothPlastic, folder, { CanCollide = false })
	end
	-- Invisible field bounds for future football gameplay
	fieldBounds = part("FieldBounds", Vector3.new((halfLen + endDepth) * 2, 10, halfWide * 2), C + Vector3.new(0, 5.5, 0), WHITE, Enum.Material.SmoothPlastic, footballFolder, { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
	fieldBounds:SetAttribute("YardStuds", Y)
	-- Team benches, coolers and a tunnel each side
	for _, sz in { -1, 1 } do
		for k = -6, 6 do
			part("Bench", Vector3.new(4, 0.5, 1.4), C + Vector3.new(k * 5, 1.6, sz * (halfWide + 6)), if sz < 0 then navy else Color3.fromRGB(170, 30, 40), Enum.Material.SmoothPlastic, folder)
			part("BenchBack", Vector3.new(4, 1.4, 0.3), C + Vector3.new(k * 5, 2.5, sz * (halfWide + 6.7)), if sz < 0 then navy else Color3.fromRGB(170, 30, 40), Enum.Material.SmoothPlastic, folder)
		end
		for _, x in { -36, 36 } do
			cylinder("Cooler", 2.4, 2, CFrame.new(C + Vector3.new(x, 1.7, sz * (halfWide + 5))), Color3.fromRGB(255, 140, 30), Enum.Material.SmoothPlastic, folder)
		end
	end
	-- Stands: lower bowl (14 rows), a ring of glass suites, upper deck (10 rows); tunnels at both ends
	local segments = 64
	local function ring(rx0, rz0, rows, step, rise, y0, colorA, colorB)
		for n = 0, segments - 1 do
			local angle = n / segments * math.pi * 2
			local tunnel = math.abs(math.sin(angle + math.pi / segments)) < 0.1 -- two segments wide, centered on the field line
			if not tunnel then
				local nextAngle = angle + math.pi * 2 / segments
				for row = 0, rows - 1 do
					local rx, rz = rx0 + row * step, rz0 + row * step
					local p1 = Vector3.new(C.X + math.cos(angle) * rx, 0, C.Z + math.sin(angle) * rz)
					local p2 = Vector3.new(C.X + math.cos(nextAngle) * rx, 0, C.Z + math.sin(nextAngle) * rz)
					local h = y0 + 1.2 + row * rise
					local midPoint = (p1 + p2) / 2
					part("Seats", Vector3.new((p2 - p1).Magnitude + 0.4, h, step + 0.2), CFrame.lookAt(midPoint + Vector3.new(0, h / 2, 0), Vector3.new(C.X, h / 2, C.Z)), if row % 2 == 0 then colorA else colorB, Enum.Material.SmoothPlastic, folder)
				end
			end
		end
	end
	ring(halfLen + endDepth + 16, halfWide + 14, 14, 2.6, 1.5, 0, navy, silver)
	-- Suites ring: glass boxes above the lower bowl
	local suiteRx, suiteRz = halfLen + endDepth + 16 + 14 * 2.6 + 2, halfWide + 14 + 14 * 2.6 + 2
	for n = 0, segments - 1 do
		local angle = n / segments * math.pi * 2
		local nextAngle = angle + math.pi * 2 / segments
		local p1 = Vector3.new(C.X + math.cos(angle) * suiteRx, 0, C.Z + math.sin(angle) * suiteRz)
		local p2 = Vector3.new(C.X + math.cos(nextAngle) * suiteRx, 0, C.Z + math.sin(nextAngle) * suiteRz)
		local midPoint = (p1 + p2) / 2
		local face = CFrame.lookAt(midPoint, Vector3.new(C.X, 0, C.Z))
		local len = (p2 - p1).Magnitude + 0.4
		part("SuiteFloor", Vector3.new(len, 1, 8), face * CFrame.new(0, 24, 2), Color3.fromRGB(200, 200, 205), Enum.Material.Concrete, folder)
		part("SuiteGlass", Vector3.new(len, 6, 0.4), face * CFrame.new(0, 27.5, -1.8), Color3.fromRGB(120, 170, 210), Enum.Material.Glass, folder, { Transparency = 0.35, Reflectance = 0.2 })
		part("SuiteRoof", Vector3.new(len, 1, 8), face * CFrame.new(0, 31, 2), Color3.fromRGB(200, 200, 205), Enum.Material.Concrete, folder)
		if n % 2 == 0 then
			local glow = part("SuiteLight", Vector3.new(len - 1, 0.3, 0.3), face * CFrame.new(0, 30.3, -1.4), Color3.fromRGB(255, 240, 210), Enum.Material.Neon, folder)
			local _ = glow
		end
	end
	ring(suiteRx + 4, suiteRz + 4, 10, 2.8, 1.9, 31, silver, navy)
	-- Outer shell: tall walls with a glass band and a ring roof, open in the middle
	local outerRx, outerRz = suiteRx + 4 + 10 * 2.8 + 3, suiteRz + 4 + 10 * 2.8 + 3
	for n = 0, segments - 1 do
		local angle = n / segments * math.pi * 2
		local nextAngle = angle + math.pi * 2 / segments
		local tunnel = math.abs(math.sin(angle + math.pi / segments)) < 0.1
		local p1 = Vector3.new(C.X + math.cos(angle) * outerRx, 0, C.Z + math.sin(angle) * outerRz)
		local p2 = Vector3.new(C.X + math.cos(nextAngle) * outerRx, 0, C.Z + math.sin(nextAngle) * outerRz)
		local midPoint = (p1 + p2) / 2
		local face = CFrame.lookAt(midPoint, Vector3.new(C.X, 0, C.Z))
		local len = (p2 - p1).Magnitude + 0.6
		if tunnel then
			part("GateTop", Vector3.new(len, 40, 2), face * CFrame.new(0, 40, 0), Color3.fromRGB(220, 220, 225), Enum.Material.Concrete, folder)
		else
			part("OuterWall", Vector3.new(len, 30, 2), face * CFrame.new(0, 15, 0), Color3.fromRGB(220, 220, 225), Enum.Material.Concrete, folder)
			part("GlassBand", Vector3.new(len, 28, 1.6), face * CFrame.new(0, 44, 0), Color3.fromRGB(110, 150, 185), Enum.Material.Glass, folder, { Transparency = 0.2, Reflectance = 0.25 })
		end
		part("RoofRing", Vector3.new(len + 4, 1.5, 50), face * CFrame.new(0, 60, -24) * CFrame.Angles(math.rad(-8), 0, 0), Color3.fromRGB(235, 235, 240), Enum.Material.Metal, folder)
		if n % 4 == 0 then
			local flood = part("Floodlight", Vector3.new(6, 2, 0.8), face * CFrame.new(0, 56, -40) * CFrame.Angles(math.rad(-40), 0, 0), Color3.fromRGB(255, 250, 230), Enum.Material.Neon, folder)
			local light = Instance.new("SpotLight")
			light.Face = Enum.NormalId.Front
			light.Range = 60
			light.Brightness = 1.4
			light.Angle = 70
			light.Parent = flood
		end
	end
	-- Two giant arches over the roof (the signature look)
	for _, z in { -30, 30 } do
		local points = {}
		for k = 0, 24 do
			local x = -outerRx + (k / 24) * outerRx * 2
			table.insert(points, C + Vector3.new(x, 62 + 60 * (1 - (x / outerRx) ^ 2), z))
		end
		for k = 1, #points - 1 do
			local a, b = points[k], points[k + 1]
			part("Arch", Vector3.new(4, 4, (b - a).Magnitude + 1), CFrame.lookAt((a + b) / 2, b), Color3.fromRGB(180, 185, 192), Enum.Material.DiamondPlate, folder)
		end
	end
	-- Center-hung video board
	local boardY = 78
	part("BoardFrame", Vector3.new(74, 26, 30), C + Vector3.new(0, boardY, 0), Color3.fromRGB(25, 25, 30), Enum.Material.Metal, folder)
	for _, info in { { Vector3.new(0, 0, -15.1), Vector3.new(72, 24, 0.2) }, { Vector3.new(0, 0, 15.1), Vector3.new(72, 24, 0.2) } } do
		local screen = part("VideoBoard", info[2], C + Vector3.new(0, boardY, 0) + info[1], Color3.fromRGB(5, 20, 60), Enum.Material.SmoothPlastic, folder)
		local gui = Instance.new("SurfaceGui")
		gui.Face = if info[1].Z < 0 then Enum.NormalId.Front else Enum.NormalId.Back
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 12
		gui.LightInfluence = 0
		gui.Parent = screen
		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = Color3.fromRGB(5, 20, 60)
		bg.BorderSizePixel = 0
		bg.Parent = gui
		local gradient = Instance.new("UIGradient")
		gradient.Color = ColorSequence.new(Color3.fromRGB(0, 40, 110), Color3.fromRGB(10, 10, 30))
		gradient.Rotation = 90
		gradient.Parent = bg
		local title = Instance.new("TextLabel")
		title.Size = UDim2.fromScale(1, 0.45)
		title.BackgroundTransparency = 1
		title.Text = "BIG D DOME"
		title.TextColor3 = WHITE
		title.Font = Enum.Font.GothamBlack
		title.TextScaled = true
		title.Parent = bg
		local score = Instance.new("TextLabel")
		score.Size = UDim2.fromScale(1, 0.5)
		score.Position = UDim2.fromScale(0, 0.48)
		score.BackgroundTransparency = 1
		score.Text = "HOME 24   -   17 AWAY\n4TH QTR  2:00"
		score.TextColor3 = Color3.fromRGB(255, 220, 60)
		score.Font = Enum.Font.Arcade
		score.TextScaled = true
		score.Parent = bg
	end
	for _, x in { -30, 30 } do
		for _, z in { -12, 12 } do
			part("BoardCable", Vector3.new(0.3, 40, 0.3), C + Vector3.new(x, boardY + 33, z), Color3.fromRGB(60, 60, 65), Enum.Material.Metal, folder)
		end
	end
	-- Entrance plaza (west side, toward Arlington): giant letters, flags, ticket booths, a star statue
	local plaza = C + Vector3.new(-outerRx - 30, 0, 0)
	part("Plaza", Vector3.new(60, 0.4, 120), plaza + Vector3.new(0, 0.3, 0), Color3.fromRGB(200, 195, 185), Enum.Material.Cobblestone, folder)
	local letters = part("DomeLetters", Vector3.new(2, 10, 60), plaza + Vector3.new(-22, 5.5, 0), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, folder, { Transparency = 1 })
	signText(letters, Enum.NormalId.Left, "BIG D DOME", navy, Enum.Font.GothamBlack)
	signText(letters, Enum.NormalId.Right, "BIG D DOME", navy, Enum.Font.GothamBlack)
	for k = -2, 2 do
		part("TicketBooth", Vector3.new(4, 6, 4), plaza + Vector3.new(12, 3.5, k * 10 + 5), navy, Enum.Material.SmoothPlastic, folder)
		local window = part("BoothWindow", Vector3.new(0.2, 2, 2.6), plaza + Vector3.new(9.9, 4, k * 10 + 5), GLASS, Enum.Material.Glass, folder)
		local _ = window
		part("FlagPole", Vector3.new(0.4, 30, 0.4), plaza + Vector3.new(-10, 15, k * 22), Color3.fromRGB(220, 220, 225), Enum.Material.Metal, folder)
		part("Flag", Vector3.new(0.1, 4, 7), plaza + Vector3.new(-10, 27.5, k * 22 + 3.6), if k % 2 == 0 then navy else Color3.fromRGB(170, 30, 40), Enum.Material.Fabric, folder)
	end
	part("StatuePlinth", Vector3.new(8, 6, 8), plaza + Vector3.new(-4, 3.2, -40), Color3.fromRGB(200, 195, 185), Enum.Material.Granite, folder)
	for n = 0, 4 do
		part("StatueStar", Vector3.new(3, 3, 11), CFrame.new(plaza + Vector3.new(-4, 14, -40)) * CFrame.Angles(0, math.rad(90), 0) * CFrame.Angles(0, 0, n / 5 * math.pi * 2) * CFrame.new(0, 4.8, 0) * CFrame.Angles(math.rad(90), 0, 0), GOLD, Enum.Material.Metal, folder)
	end
	-- Parking lots north and south with lamps and cars
	for _, sz in { -1, 1 } do
		local lot = C + Vector3.new(-40, 0, sz * (outerRz + 40))
		part("ParkingLot", Vector3.new(220, 0.35, 60), lot + Vector3.new(0, 0.3, 0), Color3.fromRGB(60, 60, 65), Enum.Material.Asphalt, folder)
		for x = -100, 100, 10 do
			part("ParkingLine", Vector3.new(0.4, 0.05, 14), lot + Vector3.new(x, 0.5, -15), WHITE, Enum.Material.SmoothPlastic, folder, { CanCollide = false })
			part("ParkingLine", Vector3.new(0.4, 0.05, 14), lot + Vector3.new(x, 0.5, 15), WHITE, Enum.Material.SmoothPlastic, folder, { CanCollide = false })
			if chance(0.45) then
				parkedCar(folder, CFrame.new(lot + Vector3.new(x + 5, 0.5, -15)) * CFrame.Angles(0, if chance(0.5) then 0 else math.pi, 0))
			end
		end
		for x = -90, 90, 45 do
			streetLamp(folder, CFrame.new(lot + Vector3.new(x, 0.5, 0)))
		end
	end
end

----------------------------------------------------------------------
-- WHITE ROCK LAKE: real (terrain) water you can swim in, a marina, docks and a beach
----------------------------------------------------------------------
local function buildLake(root)
	local folder = folderOf("WhiteRockLake", root)
	local lake = TownData.Lake
	local C, R, depth = lake.Center, lake.Radius, lake.Depth
	local terrain = workspace.Terrain
	-- Raised grass banks, a sandy beach on the south side, then the water carved inside
	local top = depth + 2 -- top of the banks (the water surface is at "depth")
	terrain:FillCylinder(CFrame.new(C.X, top / 2, C.Z), top, R + 26, Enum.Material.Grass)
	terrain:FillCylinder(CFrame.new(C.X, top / 4, C.Z), top / 2, R + 50, Enum.Material.Grass)
	terrain:FillBlock(CFrame.new(C.X, top / 2, C.Z + R + 4), Vector3.new(150, top, 50), Enum.Material.Sand)
	-- Water fills the bowl, and the air above it is cleared so nothing covers the surface
	-- (water only fills empty space, so the bowl is cleared to air first)
	terrain:FillCylinder(CFrame.new(C.X, (top + 24) / 2, C.Z), top + 24, R, Enum.Material.Air)
	terrain:FillCylinder(CFrame.new(C.X, depth / 2, C.Z), depth, R, Enum.Material.Water)
	cylinder("LakeBed", 0.3, R * 2, CFrame.new(C + Vector3.new(0, 0.2, 0)), Color3.fromRGB(150, 130, 100), Enum.Material.Sand, folder)
	-- Check that the water really is there (shows in the Output window)
	local okRead, materials = pcall(function()
		local region = Region3.new(C + Vector3.new(-4, 0, -4), C + Vector3.new(4, 16, 4)):ExpandToGrid(4)
		local mats = terrain:ReadVoxels(region, 4)
		local column = {}
		for y = 1, mats.Size.Y do
			table.insert(column, mats[1][y][1].Name)
		end
		return table.concat(column, ",")
	end)
	print("[TownService] White Rock Lake terrain at center (bottom to top):", okRead and materials or "?")
	-- Boardwalk ramp up from the parking lot (south-west side, toward Dallas)
	local toCity = Vector3.new(-1, 0, 1).Unit
	local lotSpot = C + toCity * (R + 118)
	part("LakeParking", Vector3.new(60, 0.35, 40), CFrame.lookAt(lotSpot, lotSpot - toCity) * CFrame.new(0, 0.3, 0), Color3.fromRGB(60, 60, 65), Enum.Material.Asphalt, folder)
	local rampStart = C + toCity * (R + 92)
	local rampEnd = C + toCity * (R + 18)
	local rampMid = (rampStart + rampEnd) / 2 + Vector3.new(0, top / 2, 0)
	local rampLen = math.sqrt(((rampStart - rampEnd).Magnitude) ^ 2 + top ^ 2)
	part("Boardwalk", Vector3.new(8, 0.6, rampLen), CFrame.lookAt(rampMid, rampEnd + Vector3.new(0, top, 0)), Color3.fromRGB(150, 110, 70), Enum.Material.WoodPlanks, folder)
	local sign = part("LakeSign", Vector3.new(20, 5, 0.6), CFrame.lookAt(lotSpot + Vector3.new(0, 4.5, 0) + Vector3.new(toCity.Z, 0, -toCity.X) * 30, lotSpot + Vector3.new(0, 4.5, 0) + Vector3.new(toCity.Z, 0, -toCity.X) * 30 + toCity), Color3.fromRGB(40, 90, 60), Enum.Material.Wood, folder)
	signText(sign, Enum.NormalId.Front, "WHITE ROCK LAKE\nPARK & MARINA", Color3.fromRGB(255, 240, 200), Enum.Font.Bangers)
	-- Marina on the north side: a long main dock with finger slips and boats
	local north = Vector3.new(0, 0, -1)
	local dockRoot = C + north * (R + 8)
	for k = 0, 9 do
		part("DockPlank", Vector3.new(8, 0.6, 6), dockRoot - north * (k * 6) + Vector3.new(0, top + 0.2, 0), Color3.fromRGB(150, 110, 70), Enum.Material.WoodPlanks, folder)
		for _, sx in { -3.6, 3.6 } do
			part("Piling", Vector3.new(0.9, top + 2, 0.9), dockRoot - north * (k * 6) + Vector3.new(sx, (top + 2) / 2, 0), Color3.fromRGB(110, 80, 55), Enum.Material.Wood, folder)
		end
		if k >= 3 and k % 2 == 1 then
			for _, sx in { -1, 1 } do
				part("FingerDock", Vector3.new(14, 0.5, 3), dockRoot - north * (k * 6) + Vector3.new(sx * 11, top + 0.15, 0), Color3.fromRGB(150, 110, 70), Enum.Material.WoodPlanks, folder)
				-- A boat in the slip, floating on the water
				local hullColor = pick({ Color3.fromRGB(245, 245, 245), Color3.fromRGB(30, 70, 140), Color3.fromRGB(180, 40, 40), Color3.fromRGB(240, 200, 60) })
				local boat = CFrame.new(dockRoot - north * (k * 6 + 4.5) + Vector3.new(sx * 12, depth - 0.3, 0)) * CFrame.Angles(0, math.rad(90), 0)
				part("BoatHull", Vector3.new(5, 2, 12), boat, hullColor, Enum.Material.SmoothPlastic, folder)
				wedge("BoatBow", Vector3.new(5, 2, 4), boat * CFrame.new(0, 0, -8), hullColor, Enum.Material.SmoothPlastic, folder)
				part("BoatDeck", Vector3.new(4.4, 0.3, 11), boat * CFrame.new(0, 1.1, 0), Color3.fromRGB(200, 170, 120), Enum.Material.WoodPlanks, folder)
				part("BoatCabin", Vector3.new(3.6, 2.2, 4), boat * CFrame.new(0, 2.3, -1), Color3.fromRGB(240, 240, 240), Enum.Material.SmoothPlastic, folder)
				part("BoatWindshield", Vector3.new(3.4, 1.2, 0.2), boat * CFrame.new(0, 2.6, -3.1), GLASS, Enum.Material.Glass, folder, { Transparency = 0.4 })
				part("Outboard", Vector3.new(1.4, 2.6, 1.4), boat * CFrame.new(0, 1, 6.6), DARK, Enum.Material.Metal, folder)
			end
		end
	end
	-- Boathouse and rental shack on the bank
	local house = C + north * (R + 18) + Vector3.new(-22, top, 0)
	part("Boathouse", Vector3.new(20, 10, 14), house + Vector3.new(0, 5, 0), Color3.fromRGB(150, 60, 50), Enum.Material.WoodPlanks, folder)
	wedge("BoathouseRoof", Vector3.new(21, 4, 8), CFrame.new(house + Vector3.new(0, 12, -3.5)), Color3.fromRGB(60, 60, 65), Enum.Material.Slate, folder)
	wedge("BoathouseRoof", Vector3.new(21, 4, 8), CFrame.new(house + Vector3.new(0, 12, 3.5)) * CFrame.Angles(0, math.pi, 0), Color3.fromRGB(60, 60, 65), Enum.Material.Slate, folder)
	local marinaSign = part("MarinaSign", Vector3.new(16, 2.4, 0.4), house + Vector3.new(0, 8, 7.2), Color3.fromRGB(240, 240, 230), Enum.Material.SmoothPlastic, folder)
	signText(marinaSign, Enum.NormalId.Back, "WHITE ROCK MARINA", Color3.fromRGB(30, 60, 120), Enum.Font.Bangers)
	part("LifeRing", Vector3.new(0.4, 2.4, 2.4), house + Vector3.new(10.3, 5, 3), Color3.fromRGB(240, 80, 40), Enum.Material.SmoothPlastic, folder, { Shape = Enum.PartType.Cylinder })
	-- Beach on the south side: umbrellas, towels, a lifeguard tower and a swim area of buoys
	local beach = C + Vector3.new(0, top, R + 6)
	for k = -4, 4 do
		local spot = beach + Vector3.new(k * 12, 0, rng:NextNumber(-3, 5))
		part("UmbrellaPole", Vector3.new(0.3, 7, 0.3), spot + Vector3.new(0, 3.5, 0), WHITE, Enum.Material.Metal, folder)
		cylinder("UmbrellaTop", 0.6, 7, CFrame.new(spot + Vector3.new(0, 7, 0)), pick({ Color3.fromRGB(240, 80, 80), Color3.fromRGB(60, 170, 230), Color3.fromRGB(250, 210, 60) }), Enum.Material.Fabric, folder)
		part("Towel", Vector3.new(3, 0.1, 6), spot + Vector3.new(2.5, 0.1, 2), pick({ Color3.fromRGB(240, 120, 160), Color3.fromRGB(80, 200, 160), Color3.fromRGB(255, 200, 80) }), Enum.Material.Fabric, folder, { CanCollide = false })
	end
	local tower = beach + Vector3.new(60, 0, 6)
	for _, c in { Vector3.new(-2, 0, -2), Vector3.new(2, 0, -2), Vector3.new(-2, 0, 2), Vector3.new(2, 0, 2) } do
		part("TowerLeg", Vector3.new(0.5, 8, 0.5), tower + c + Vector3.new(0, 4, 0), WHITE, Enum.Material.Wood, folder)
	end
	part("TowerSeat", Vector3.new(5, 0.5, 5), tower + Vector3.new(0, 8, 0), WHITE, Enum.Material.WoodPlanks, folder)
	part("TowerRoof", Vector3.new(6, 0.4, 6), tower + Vector3.new(0, 12, 0), Color3.fromRGB(220, 40, 40), Enum.Material.Fabric, folder)
	local guardSign = part("GuardSign", Vector3.new(4, 1.2, 0.2), tower + Vector3.new(0, 9.4, -2.6), Color3.fromRGB(220, 40, 40), Enum.Material.SmoothPlastic, folder)
	signText(guardSign, Enum.NormalId.Front, "LIFEGUARD", WHITE)
	for k = 0, 10 do
		local a = math.rad(200 + k * 14)
		ball("Buoy", 1.6, C + Vector3.new(math.cos(a) * (R * 0.55), depth - 0.3, math.sin(a) * (R * 0.55) + R * 0.4), if k % 2 == 0 then Color3.fromRGB(240, 60, 40) else WHITE, Enum.Material.SmoothPlastic, folder)
	end
	-- Fishing pier on the east side with a fisherman
	local east = Vector3.new(1, 0, 0)
	for k = 0, 6 do
		part("PierPlank", Vector3.new(6, 0.6, 6), C + east * (R + 6 - k * 6) + Vector3.new(0, top + 0.2, 0), Color3.fromRGB(150, 110, 70), Enum.Material.WoodPlanks, folder)
	end
	BusinessModels.Person(folder, CFrame.lookAt(C + east * (R - 30) + Vector3.new(0, top + 0.5, 0), C + Vector3.new(0, top + 0.5, 0)), { Name = "Fisherman", Shirt = Color3.fromRGB(60, 110, 70), Hat = Color3.fromRGB(150, 120, 80) })
	part("FishingRod", Vector3.new(0.15, 0.15, 8), CFrame.lookAt(C + east * (R - 33) + Vector3.new(0, top + 4.5, 0), C + Vector3.new(0, top + 2, 0)), Color3.fromRGB(80, 60, 40), Enum.Material.Wood, folder)
	-- Trees around the lake
	for k = 0, 23 do
		local a = k / 24 * math.pi * 2
		if math.abs(math.sin(a) - 1) > 0.3 and math.abs(math.sin(a) + 1) > 0.25 then
			tree(folder, C + Vector3.new(math.cos(a) * (R + 16), top, math.sin(a) * (R + 16)), rng:NextNumber(1, 1.5))
		end
	end
	return lotSpot
end

----------------------------------------------------------------------
-- CEDAR RIDGE: a real (terrain) hill with a hiking trail up to a lookout at the summit
----------------------------------------------------------------------
TownService.TrailPoints = {} -- filled in after the hill is built (RaceService uses these)
local function buildHill(root)
	local folder = folderOf("CedarRidge", root)
	local hill = TownData.Hill
	local C, Rb, H = hill.Center, hill.Radius, hill.Height
	local terrain = workspace.Terrain
	local Rs = (Rb * Rb + H * H) / (2 * H)
	terrain:FillBall(Vector3.new(C.X, H - Rs, C.Z), Rs, Enum.Material.Grass)
	terrain:FillBall(Vector3.new(C.X + 30, H - 22, C.Z - 20), 30, Enum.Material.Rock)
	terrain:FillBall(Vector3.new(C.X - 60, H - 52, C.Z + 50), 26, Enum.Material.Rock)
	terrain:FillBall(Vector3.new(C.X + 90, H - 70, C.Z + 60), 22, Enum.Material.Rock)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { terrain }
	local function ground(x, z)
		local hit = workspace:Raycast(Vector3.new(x, H + 60, z), Vector3.new(0, -(H + 80), 0), params)
		return if hit then hit.Position else Vector3.new(x, 0, z)
	end
	-- The trail spirals up from the trailhead (facing Dallas) to the summit
	local a0 = math.atan2(1, 1)
	local points = {}
	local steps = 70
	for k = 0, steps do
		local t = k / steps
		local angle = a0 + t * math.pi * 2.6
		local radius = (Rb + 8) * (1 - t) + 6 * t
		local p = ground(C.X + math.cos(angle) * radius, C.Z + math.sin(angle) * radius)
		table.insert(points, p)
	end
	TownService.TrailPoints = points
	for k = 1, #points - 1 do
		local a, b = points[k], points[k + 1]
		part("TrailDirt", Vector3.new(5, 0.3, (b - a).Magnitude + 1), CFrame.lookAt((a + b) / 2 + Vector3.new(0, 0.2, 0), b + Vector3.new(0, 0.2, 0)), Color3.fromRGB(150, 115, 80), Enum.Material.Ground, folder, { CanCollide = false })
		if k % 8 == 0 then
			local side = (b - a):Cross(Vector3.new(0, 1, 0)).Unit
			local post = a + side * 4
			part("TrailPost", Vector3.new(0.6, 4, 0.6), post + Vector3.new(0, 2, 0), Color3.fromRGB(110, 80, 55), Enum.Material.Wood, folder)
			local marker = part("TrailMarker", Vector3.new(2.4, 0.9, 0.2), CFrame.lookAt(post + Vector3.new(0, 3.6, 0), post + Vector3.new(0, 3.6, 0) + (b - a)), Color3.fromRGB(30, 100, 60), Enum.Material.SmoothPlastic, folder)
			signText(marker, Enum.NormalId.Back, "SUMMIT ->", WHITE, Enum.Font.GothamBold)
		end
		if k == 25 or k == 50 then
			local side = (b - a):Cross(Vector3.new(0, 1, 0)).Unit
			bench(folder, CFrame.lookAt(a + side * 6, a + side * 12))
		end
	end
	-- Cedar and pine trees on the slopes (not on the trail)
	for _ = 1, 110 do
		local angle = rng:NextNumber(0, math.pi * 2)
		local radius = rng:NextNumber(15, Rb * 0.95)
		local p = ground(C.X + math.cos(angle) * radius, C.Z + math.sin(angle) * radius)
		local clear = true
		for _, tp in points do
			if (tp - p).Magnitude < 12 then
				clear = false
				break
			end
		end
		if clear and p.Y > 1 then
			local s = rng:NextNumber(0.9, 1.5)
			part("PineTrunk", Vector3.new(1, 5, 1) * s, p + Vector3.new(0, 2.5 * s, 0), Color3.fromRGB(95, 70, 45), Enum.Material.Wood, folder)
			for layer = 0, 2 do
				local w = (6 - layer * 1.6) * s
				part("PineLeaves", Vector3.new(w, 3 * s, w), CFrame.new(p + Vector3.new(0, (4.5 + layer * 2.6) * s, 0)) * CFrame.Angles(0, math.rad(layer * 30), 0), Color3.fromRGB(45, 95, 55), Enum.Material.Grass, folder)
			end
		end
	end
	-- Summit lookout: a wooden deck, rails, a flag, a telescope and a sign
	local summit = points[#points]
	part("LookoutDeck", Vector3.new(22, 1, 22), summit + Vector3.new(0, 1.5, 0), Color3.fromRGB(150, 110, 70), Enum.Material.WoodPlanks, folder)
	for _, info in { { Vector3.new(0, 0, -11), Vector3.new(22, 3, 0.4) }, { Vector3.new(0, 0, 11), Vector3.new(22, 3, 0.4) }, { Vector3.new(-11, 0, 0), Vector3.new(0.4, 3, 22) }, { Vector3.new(11, 0, 3), Vector3.new(0.4, 3, 16) } } do
		part("LookoutRail", info[2], summit + info[1] + Vector3.new(0, 3.5, 0), Color3.fromRGB(120, 85, 55), Enum.Material.Wood, folder)
	end
	part("SummitFlagPole", Vector3.new(0.4, 16, 0.4), summit + Vector3.new(-8, 10, -8), Color3.fromRGB(220, 220, 225), Enum.Material.Metal, folder)
	part("SummitFlag", Vector3.new(0.1, 3, 5), summit + Vector3.new(-8, 16.5, -5.4), Color3.fromRGB(190, 30, 45), Enum.Material.Fabric, folder)
	part("Telescope", Vector3.new(0.8, 0.8, 3), CFrame.lookAt(summit + Vector3.new(6, 5, -6), Vector3.new(0, 20, 0)), Color3.fromRGB(60, 60, 66), Enum.Material.Metal, folder)
	part("TelescopeStand", Vector3.new(0.5, 3, 0.5), summit + Vector3.new(6, 3.5, -6), Color3.fromRGB(60, 60, 66), Enum.Material.Metal, folder)
	local summitSign = part("SummitSign", Vector3.new(8, 3, 0.4), summit + Vector3.new(0, 4.5, 10.6), Color3.fromRGB(110, 80, 55), Enum.Material.Wood, folder)
	signText(summitSign, Enum.NormalId.Front, "CEDAR RIDGE SUMMIT\nELEV. 1,190 FT", Color3.fromRGB(255, 240, 200), Enum.Font.Bangers)
	-- Trailhead: parking, a map board and a sign
	local start = points[1]
	local out = Vector3.new(math.cos(a0), 0, math.sin(a0))
	local lot = Vector3.new(start.X, 0, start.Z) + out * 30
	part("TrailheadLot", Vector3.new(40, 0.35, 30), CFrame.lookAt(lot, lot - out) * CFrame.new(0, 0.3, 0), Color3.fromRGB(110, 100, 85), Enum.Material.Pebble, folder)
	local board = part("TrailMap", Vector3.new(10, 6, 0.4), CFrame.lookAt(lot + Vector3.new(0, 5, 0) - out * 12, lot + Vector3.new(0, 5, 0)), Color3.fromRGB(110, 80, 55), Enum.Material.Wood, folder)
	signText(board, Enum.NormalId.Front, "CEDAR RIDGE TRAIL\n1.2 MI TO SUMMIT\nStay on the trail!", Color3.fromRGB(255, 240, 200), Enum.Font.GothamBold)
	return lot
end

-- Players stepping onto the Big D Dome field get a cheer (and the StadiumField mission event)
local function watchDomeField()
	local Players = game:GetService("Players")
	local GameEvents = require(script.Parent:WaitForChild("GameEvents"))
	local RemoteService = require(script.Parent:WaitForChild("RemoteService"))
	local onField = {}
	while true do
		task.wait(1)
		if fieldBounds then
			for _, player in Players:GetPlayers() do
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				local inside = false
				if root then
					local offset = fieldBounds.CFrame:PointToObjectSpace(root.Position)
					local half = fieldBounds.Size / 2
					inside = math.abs(offset.X) < half.X and math.abs(offset.Z) < half.Z and offset.Y < half.Y
				end
				if inside and not onField[player] then
					onField[player] = true
					GameEvents.Fire(player, "StadiumField")
					GameEvents.Fire(player, "DomeField")
					RemoteService:FireClient(player, "Notify", "You're on the field at the Big D Dome! 80,000 fans are on their feet!")
				elseif not inside then
					onField[player] = nil
				end
			end
		end
	end
end

local function buildCountryPlaces(root)
	local okLoop, errLoop = pcall(buildLoop, root)
	if not okLoop then
		warn("[TownService] I-635 failed:", errLoop)
	end
	local okDome, errDome = pcall(buildDome, root)
	if not okDome then
		warn("[TownService] Dome failed:", errDome)
	end
	local okLake, lakeLot = pcall(buildLake, root)
	if not okLake then
		warn("[TownService] Lake failed:", lakeLot)
	end
	local okHill, hillLot = pcall(buildHill, root)
	if not okHill then
		warn("[TownService] Hill failed:", hillLot)
	end
	-- Access roads off the loop corners and from Arlington to the dome
	local roads = folderOf("AccessRoads", root)
	local h = TownData.Loop.Half
	if okLake and lakeLot then
		accessRoad(roads, Vector3.new(h, 0, -h), Vector3.new(lakeLot.X, 0, lakeLot.Z))
	end
	if okHill and hillLot then
		accessRoad(roads, Vector3.new(-h, 0, -h), Vector3.new(hillLot.X, 0, hillLot.Z))
	end
	local arlington = TownData.Get("Arlington")
	local fromTown = TownData.ToWorld(arlington, -TownData.Radius, 0, 60)
	accessRoad(roads, fromTown, Vector3.new(TownData.Dome.Center.X - 220, 0, fromTown.Z))
	task.spawn(watchDomeField)
end

----------------------------------------------------------------------
-- Lifecycle
----------------------------------------------------------------------
function TownService:Init() end

function TownService:Start()
	local map = workspace:FindFirstChild("Map") or workspace
	local root = folderOf("Towns", map)
	buildCountryside(root)
	for index, town in TownData.Towns do
		local ok, err = pcall(buildHighway, root, town, index)
		if not ok then
			warn("[TownService] highway failed:", town.Id, err)
		end
		ok, err = pcall(buildTown, root, town)
		if not ok then
			warn("[TownService] town failed:", town.Id, err)
		end
	end
	buildCountryPlaces(root)
	print(string.format("[TownService] Built %d towns, highways, I-635, Big D Dome, White Rock Lake, Cedar Ridge (%d parts)", #TownData.Towns, partCount))
end

return TownService
