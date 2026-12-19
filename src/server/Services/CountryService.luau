-- CountryService
-- Location: ServerScriptService > Services > CountryService (ModuleScript)
-- Fills in the land around Dallas and the towns (runs right after TownService):
--   * Civic Way in every town: church, high school, fire station, police station, apartments,
--     a basketball court with a playground, and a pond park
--   * The countryside: cattle ranches, crop farms, oil fields, bluebonnet patches, power lines,
--     a travel stop on every town highway and the Lone Star Drive-In
--   * Trinity Steel Works: a huge abandoned steel mill to explore (catwalks, a foreman's office
--     with a safe, and a smokestack you can climb). Stashes pay out once a day.
--   * Real terrain grass (with blades) over the countryside instead of flat green plates

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local TownData = require(Shared:WaitForChild("TownData"))
local CarModels = require(Shared:WaitForChild("CarModels"))
local Format = require(Shared:WaitForChild("Format"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local EconomyService = require(script.Parent:WaitForChild("EconomyService"))
local ProgressionService = require(script.Parent:WaitForChild("ProgressionService"))
local RemoteService = require(script.Parent:WaitForChild("RemoteService"))
local GameEvents = require(script.Parent:WaitForChild("GameEvents"))

local CountryService = {}

local rng = Random.new(Config.Map.Seed + 9191)
local partCount = 0

local ASPHALT = Color3.fromRGB(45, 45, 50)
local SIDEWALK = Color3.fromRGB(190, 188, 182)
local DARK = Color3.fromRGB(35, 35, 40)
local WHITE = Color3.fromRGB(240, 240, 235)
local YELLOW = Color3.fromRGB(230, 200, 60)
local GLASS = Color3.fromRGB(140, 185, 210)
local GOLD = Color3.fromRGB(235, 190, 70)
local WOOD = Color3.fromRGB(120, 85, 55)
local RUST = Color3.fromRGB(120, 70, 45)
local STEEL = Color3.fromRGB(95, 95, 100)
local GROUND = 0.6

----------------------------------------------------------------------
-- Part helpers
----------------------------------------------------------------------
local function part(name, size, where, color, material, parent, props)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = if typeof(where) == "Vector3" then CFrame.new(where) else where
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

-- An upright cylinder standing on a point
local function pole(name, height, diameter, base, color, material, parent, props)
	local p = part(name, Vector3.new(height, diameter, diameter), CFrame.new(base + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)), color, material, parent, props)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function ball(name, size, position, color, material, parent)
	local p = part(name, Vector3.new(size, size, size), position, color, material, parent)
	p.Shape = Enum.PartType.Ball
	return p
end

-- A thin beam between two points
local function beam(name, a, b, thickness, color, material, parent, props)
	return part(name, Vector3.new(thickness, thickness, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), color, material, parent, props)
end

local function folderOf(name, parent)
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

local function signText(p, face, text, color, font, background)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face or Enum.NormalId.Front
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

local function tree(folder, position, scale, kind)
	scale = scale or 1
	if kind == "Pine" then
		part("Trunk", Vector3.new(1, 5, 1) * scale, position + Vector3.new(0, 2.5 * scale, 0), Color3.fromRGB(95, 70, 45), Enum.Material.Wood, folder)
		for k = 0, 3 do
			local w = (6 - k * 1.3) * scale
			part("Needles", Vector3.new(w, 2.6 * scale, w), CFrame.new(position + Vector3.new(0, (5 + k * 2.2) * scale, 0)) * CFrame.Angles(0, k * 0.6, 0), Color3.fromRGB(45, 95, 55), Enum.Material.Grass, folder)
		end
		return
	end
	part("Trunk", Vector3.new(1.3, 7, 1.3) * scale, position + Vector3.new(0, 3.5 * scale, 0), Color3.fromRGB(100, 72, 48), Enum.Material.Wood, folder)
	local leaf = Color3.fromRGB(70, 128, 58):Lerp(Color3.fromRGB(115, 150, 60), rng:NextNumber())
	ball("Leaves", 8 * scale, position + Vector3.new(0, 8.5 * scale, 0), leaf, Enum.Material.Grass, folder)
	ball("Leaves", 5.5 * scale, position + Vector3.new(2 * scale, 10.5 * scale, 0.8 * scale), leaf:Lerp(Color3.new(1, 1, 1), 0.07), Enum.Material.Grass, folder)
	ball("Leaves", 5 * scale, position + Vector3.new(-1.8 * scale, 9.5 * scale, -1.2 * scale), leaf:Lerp(Color3.new(0, 0, 0), 0.08), Enum.Material.Grass, folder)
end

local function bench(folder, cf)
	part("BenchSeat", Vector3.new(5, 0.4, 1.6), cf * CFrame.new(0, 1.6, 0), WOOD, Enum.Material.Wood, folder)
	part("BenchBack", Vector3.new(5, 1.4, 0.3), cf * CFrame.new(0, 2.5, 0.75), WOOD, Enum.Material.Wood, folder)
	for _, sx in { -2, 2 } do
		part("BenchLeg", Vector3.new(0.3, 1.4, 1.4), cf * CFrame.new(sx, 0.9, 0), DARK, Enum.Material.Metal, folder)
	end
end

local function flag(folder, base, kind, height)
	height = height or 22
	pole("FlagPole", height, 0.4, base, Color3.fromRGB(210, 210, 215), Enum.Material.Metal, folder)
	ball("PoleTop", 0.7, base + Vector3.new(0, height + 0.3, 0), GOLD, Enum.Material.Metal, folder)
	local top = base + Vector3.new(0, height - 2.4, 2.6)
	if kind == "Texas" then
		part("FlagBlue", Vector3.new(0.1, 3.6, 1.8), top + Vector3.new(0, 0, -1.8), Color3.fromRGB(0, 40, 110), Enum.Material.Fabric, folder)
		part("FlagStar", Vector3.new(0.12, 0.8, 0.8), CFrame.new(top + Vector3.new(0, 0, -1.8)) * CFrame.Angles(math.rad(45), 0, 0), WHITE, Enum.Material.SmoothPlastic, folder)
		part("FlagWhite", Vector3.new(0.1, 1.8, 3.6), top + Vector3.new(0, 0.9, 0.9), WHITE, Enum.Material.Fabric, folder)
		part("FlagRed", Vector3.new(0.1, 1.8, 3.6), top + Vector3.new(0, -0.9, 0.9), Color3.fromRGB(190, 20, 40), Enum.Material.Fabric, folder)
	else
		for k = 0, 6 do
			part("FlagStripe", Vector3.new(0.1, 0.52, 5.4), top + Vector3.new(0, 1.55 - k * 0.52, 0), if k % 2 == 0 then Color3.fromRGB(190, 20, 40) else WHITE, Enum.Material.Fabric, folder)
		end
		part("FlagCanton", Vector3.new(0.12, 1.85, 2.2), top + Vector3.new(0, 0.9, -1.6), Color3.fromRGB(20, 40, 100), Enum.Material.Fabric, folder)
	end
end

-- Builds inside a local frame: P(name, size, x, y, z, ...) places relative to cf
local function framer(cf, folder)
	return function(name, size, x, y, z, color, material, props)
		return part(name, size, cf * CFrame.new(x, y, z), color, material, folder, props)
	end
end

local function carSpec(style, size, color)
	return { Id = style, Style = style, Size = size, Color = color }
end

local function parkedCar(folder, cf, spec)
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

local CAR_COLORS = { Color3.fromRGB(180, 30, 40), Color3.fromRGB(30, 60, 140), WHITE, Color3.fromRGB(25, 25, 28), Color3.fromRGB(150, 150, 155), Color3.fromRGB(60, 110, 70), Color3.fromRGB(200, 160, 60) }
local CAR_KINDS = {
	{ "Sedan", Vector3.new(6.5, 2.3, 13) },
	{ "SUV", Vector3.new(7.2, 3, 14.5) },
	{ "Truck", Vector3.new(7.2, 3.1, 14.5) },
	{ "Hatch", Vector3.new(6, 2.2, 11) },
}
local function randomCar(folder, cf)
	local kind = CAR_KINDS[rng:NextInteger(1, #CAR_KINDS)]
	parkedCar(folder, cf, carSpec(kind[1], kind[2], CAR_COLORS[rng:NextInteger(1, #CAR_COLORS)]))
end

-- A flat parking lot with painted stalls
local function parkingLot(folder, cf, w, d, cars)
	local P = framer(cf, folder)
	P("ParkingLot", Vector3.new(w, 0.3, d), 0, 0.15, 0, Color3.fromRGB(55, 55, 60), Enum.Material.Asphalt)
	local stalls = math.floor(w / 10)
	for k = 0, stalls do
		local x = -w / 2 + 2 + k * 10
		if x < w / 2 - 1 then
			P("StallLine", Vector3.new(0.4, 0.05, 9), x, 0.32, -d / 2 + 5, WHITE, Enum.Material.SmoothPlastic, { CanCollide = false })
			if d >= 34 then
				P("StallLine", Vector3.new(0.4, 0.05, 9), x, 0.32, d / 2 - 5, WHITE, Enum.Material.SmoothPlastic, { CanCollide = false })
			end
		end
	end
	for k = 1, cars or 0 do
		local slot = rng:NextInteger(0, math.max(0, stalls - 1))
		local row = if d >= 34 and rng:NextNumber() < 0.5 then 1 else -1
		randomCar(folder, cf * CFrame.new(-w / 2 + 7 + slot * 10, 0.3, row * (d / 2 - 5)) * CFrame.Angles(0, if row > 0 then math.pi else 0, 0))
	end
end

----------------------------------------------------------------------
-- Civic Way buildings (front of every building faces its local -Z)
----------------------------------------------------------------------
----------------------------------------------------------------------
-- Walk-in building helpers (real walls with door and window openings)
----------------------------------------------------------------------
local PLASTER = Color3.fromRGB(235, 228, 212)
local TRIM = Color3.fromRGB(235, 230, 220)

-- A wall along the local X axis of cf (cf = the wall's center at floor level).
-- openings = { { x = center, w = width, y0 = bottom, y1 = top, glass = true, color = c, neon = true } }
local function wallRun(folder, cf, L, H, color, material, openings, thick)
	thick = thick or 1
	local list = table.clone(openings or {})
	table.sort(list, function(a, b)
		return a.x < b.x
	end)
	local x = -L / 2
	local function piece(x1, x2, y0, y1)
		if x2 - x1 > 0.05 and y1 - y0 > 0.05 then
			part("Wall", Vector3.new(x2 - x1, y1 - y0, thick), cf * CFrame.new((x1 + x2) / 2, (y0 + y1) / 2, 0), color, material, folder)
		end
	end
	for _, o in list do
		local a, b = o.x - o.w / 2, o.x + o.w / 2
		piece(x, a, 0, H)
		piece(a, b, 0, o.y0)
		piece(a, b, o.y1, H)
		if o.glass then
			part("WindowGlass", Vector3.new(o.w, o.y1 - o.y0, 0.2), cf * CFrame.new(o.x, (o.y0 + o.y1) / 2, 0), o.color or GLASS, if o.neon then Enum.Material.Neon else Enum.Material.Glass, folder, { Transparency = o.transparency or 0.45, Reflectance = if o.neon then 0 else 0.1 })
			part("WindowSill", Vector3.new(o.w + 0.6, 0.3, thick + 0.5), cf * CFrame.new(o.x, o.y0 - 0.15, 0), TRIM, Enum.Material.Concrete, folder)
			part("WindowHead", Vector3.new(o.w + 0.4, 0.4, thick + 0.3), cf * CFrame.new(o.x, o.y1 + 0.2, 0), TRIM, Enum.Material.Concrete, folder)
		end
		x = b
	end
	piece(x, L / 2, 0, H)
end

-- A walk-in building box. cf = ground center; the front (door) faces local -Z.
-- Openings are given in building coordinates: Front/Back use x, Left/Right use z.
-- Returns the floor height (top of the floor).
local function shell(folder, cf, W, D, H, opts)
	local y0 = GROUND
	part("Foundation", Vector3.new(W + 2, GROUND, D + 2), cf * CFrame.new(0, GROUND / 2, 0), Color3.fromRGB(150, 145, 138), Enum.Material.Concrete, folder)
	part("Floor", Vector3.new(W, 0.2, D), cf * CFrame.new(0, y0 + 0.1, 0), opts.Floor or Color3.fromRGB(200, 195, 185), opts.FloorMat or Enum.Material.SmoothPlastic, folder)
	local base = cf * CFrame.new(0, y0, 0)
	local function flip(list, sign)
		local out = {}
		for _, o in list or {} do
			local c = table.clone(o)
			c.x = sign * (o.x or o.z)
			table.insert(out, c)
		end
		return out
	end
	local sides = {
		{ base * CFrame.new(0, 0, -D / 2), W, flip(opts.Front, 1) },
		{ base * CFrame.new(0, 0, D / 2) * CFrame.Angles(0, math.pi, 0), W, flip(opts.Back, -1) },
		{ base * CFrame.new(-W / 2, 0, 0) * CFrame.Angles(0, math.pi / 2, 0), D, flip(opts.Left, -1) },
		{ base * CFrame.new(W / 2, 0, 0) * CFrame.Angles(0, -math.pi / 2, 0), D, flip(opts.Right, 1) },
	}
	for _, s in sides do
		wallRun(folder, s[1], s[2], H, opts.Wall, opts.WallMat, s[3], 1)
		if opts.Inner then
			-- A thin painted lining on the inside face, with the same openings
			local inner = {}
			for _, o in s[3] do
				local c = table.clone(o)
				c.glass = false
				table.insert(inner, c)
			end
			wallRun(folder, s[1] * CFrame.new(0, 0, 0.58), s[2] - 1.2, H, opts.Inner, opts.InnerMat or Enum.Material.Plaster, inner, 0.15)
		end
	end
	part("Ceiling", Vector3.new(W, 0.4, D), cf * CFrame.new(0, y0 + H + 0.2, 0), opts.Ceiling or Color3.fromRGB(240, 238, 232), Enum.Material.SmoothPlastic, folder)
	if opts.Roof ~= false then
		part("Roof", Vector3.new(W + 1.6, 0.8, D + 1.6), cf * CFrame.new(0, y0 + H + 0.8, 0), opts.Roof or Color3.fromRGB(90, 90, 95), Enum.Material.Concrete, folder)
	end
	return y0
end

-- An interior wall from (x1, z1) to (x2, z2) in a building's frame, with openings measured
-- along the wall from its middle.
local function innerWall(folder, cf, x1, z1, x2, z2, H, color, material, openings)
	local a, b = Vector3.new(x1, 0, z1), Vector3.new(x2, 0, z2)
	local mid = (a + b) / 2
	local dir = (b - a).Unit
	local wcf = cf * CFrame.new(mid.X, GROUND, mid.Z) * CFrame.fromMatrix(Vector3.zero, dir, Vector3.yAxis)
	wallRun(folder, wcf, (b - a).Magnitude, H, color, material or Enum.Material.Plaster, openings, 0.6)
end

-- Rows of glowing ceiling panels
local function ceilingLights(folder, cf, W, D, y, spacing, color)
	for x = -W / 2 + spacing / 2, W / 2 - spacing / 2 + 0.01, spacing do
		for z = -D / 2 + spacing / 2, D / 2 - spacing / 2 + 0.01, spacing do
			local panel = part("CeilingLight", Vector3.new(4, 0.2, 2), cf * CFrame.new(x, y - 0.1, z), Color3.fromRGB(255, 250, 235), Enum.Material.Neon, folder, { CanCollide = false })
			local light = Instance.new("SurfaceLight")
			light.Face = Enum.NormalId.Bottom
			light.Range = spacing + 6
			light.Brightness = 0.9
			light.Angle = 120
			light.Color = color or Color3.fromRGB(255, 245, 225)
			light.Parent = panel
		end
	end
end

-- Zones: walking into one fires a GameEvent (missions use these), with a welcome message
local zones = {}
local function addZone(cf, size, eventName, label)
	table.insert(zones, { CFrame = cf, Half = size / 2, Event = eventName, Label = label })
end

-- Chores and purchases: ProximityPrompts that pay (or charge) a little, with a cooldown
local choreTimes = {}
local function chore(target, actionText, objectText, opts)
	local tags = game:GetService("CollectionService")
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = actionText
	prompt.ObjectText = objectText
	prompt.HoldDuration = opts.Hold or 1.2
	prompt.MaxActivationDistance = opts.Distance or 9
	prompt.RequiresLineOfSight = false
	prompt.Parent = target
	if target:IsA("BasePart") then
		for _, eventName in opts.Events or {} do
			if eventName == "RanchChore" or eventName == "CivicChore" then
				tags:AddTag(target, "Career_" .. eventName)
			end
		end
	end
	prompt.Triggered:Connect(function(player)
		if not DataService:GetData(player) then
			return
		end
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not humanoid or humanoid.Health <= 0 or not root or (root.Position - target:GetPivot().Position).Magnitude
			> prompt.MaxActivationDistance + 4
		then
			return
		end
		local times = choreTimes[player] or {}
		choreTimes[player] = times
		local key = opts.Key .. "_" .. tostring(target:GetFullName())
		local now = os.clock()
		local cooldown = opts.Cooldown or 600
		if times[key] and now - times[key] < cooldown then
			local left = math.ceil((cooldown - (now - times[key])) / 60)
			RemoteService:FireClient(player, "Notify", string.format("Already done here. Try again in %d min.", left))
			return
		end
		local cost, pay = opts.Cost or 0, opts.Pay or 0
		if cost > 0 or pay > 0 then
			local exchanged, reason = EconomyService:ExchangeCash(player, cost, pay, objectText, "country_activity")
			if not exchanged then
				RemoteService:FireClient(player, "Notify", if reason == "insufficient_funds"
					then "You need " .. Format.Money(cost) .. " cash." else "There isn't room in your wallet for this activity.")
				return
			end
		end
		times[key] = now
		if opts.XP then
			ProgressionService:AddXP(player, opts.XP, objectText)
		end
		for _, eventName in opts.Events or {} do
			GameEvents.Fire(player, eventName, 1, target)
		end
		local message = opts.Done or "Done!"
		if opts.Pay and opts.Pay > 0 then
			message ..= "  +" .. Format.Money(opts.Pay)
		end
		RemoteService:FireClient(player, "Notify", message)
	end)
	return prompt
end

local function chair(folder, cf, color)
	local P = framer(cf, folder)
	P("ChairSeat", Vector3.new(1.8, 0.3, 1.8), 0, 1.6, 0, color, Enum.Material.Wood)
	P("ChairBack", Vector3.new(1.8, 2, 0.3), 0, 2.7, 0.8, color, Enum.Material.Wood)
	for _, sx in { -0.75, 0.75 } do
		for _, sz in { -0.75, 0.75 } do
			P("ChairLeg", Vector3.new(0.2, 1.5, 0.2), sx, 0.75, sz, color:Lerp(Color3.new(0, 0, 0), 0.3), Enum.Material.Wood)
		end
	end
end

local function desk(folder, cf, color, top)
	local P = framer(cf, folder)
	P("DeskTop", Vector3.new(4, 0.3, 2.4), 0, 2.6, 0, top or color, Enum.Material.Wood)
	for _, sx in { -1.8, 1.8 } do
		P("DeskLeg", Vector3.new(0.3, 2.5, 2.2), sx, 1.25, 0, color, Enum.Material.Metal)
	end
end

local function computer(folder, cf)
	local P = framer(cf, folder)
	P("Monitor", Vector3.new(2, 1.4, 0.2), 0, 3.6, 0.5, DARK, Enum.Material.SmoothPlastic)
	P("Screen", Vector3.new(1.8, 1.2, 0.05), 0, 3.6, 0.38, Color3.fromRGB(70, 130, 200), Enum.Material.Neon)
	P("MonitorStand", Vector3.new(0.3, 0.6, 0.3), 0, 3, 0.6, DARK, Enum.Material.SmoothPlastic)
	P("Keyboard", Vector3.new(1.6, 0.1, 0.6), 0, 2.8, -0.3, Color3.fromRGB(40, 40, 44), Enum.Material.SmoothPlastic)
end

local function plant(folder, position, scale)
	scale = scale or 1
	pole("Planter", 1.8 * scale, 1.8 * scale, position, Color3.fromRGB(180, 120, 80), Enum.Material.Slate, folder)
	ball("PlantLeaves", 2.6 * scale, position + Vector3.new(0, 2.8 * scale, 0), Color3.fromRGB(60, 130, 60), Enum.Material.Grass, folder)
end

local function couch(folder, cf, color)
	local P = framer(cf, folder)
	P("CouchBase", Vector3.new(7, 1.6, 3), 0, 1.2, 0, color, Enum.Material.Fabric)
	P("CouchBack", Vector3.new(7, 2.4, 0.8), 0, 2.6, 1.1, color, Enum.Material.Fabric)
	for _, sx in { -3.3, 3.3 } do
		P("CouchArm", Vector3.new(0.8, 2.2, 3), sx, 1.9, 0, color:Lerp(Color3.new(0, 0, 0), 0.1), Enum.Material.Fabric)
	end
	for _, sx in { -1.7, 1.7 } do
		P("Cushion", Vector3.new(3.2, 0.5, 2.4), sx, 2.2, -0.2, color:Lerp(Color3.new(1, 1, 1), 0.1), Enum.Material.Fabric)
	end
end

local function lockerRow(folder, cf, count, color)
	local P = framer(cf, folder)
	for k = 0, count - 1 do
		local x = (k - (count - 1) / 2) * 1.6
		P("Locker", Vector3.new(1.5, 6.5, 1.4), x, 3.25, 0, color, Enum.Material.Metal)
		P("LockerVent", Vector3.new(1, 0.6, 0.05), x, 5.8, -0.72, color:Lerp(Color3.new(0, 0, 0), 0.4), Enum.Material.Metal)
		P("LockerHandle", Vector3.new(0.15, 0.6, 0.1), x + 0.5, 3.4, -0.74, Color3.fromRGB(200, 200, 205), Enum.Material.Metal)
	end
end

local function counter(folder, cf, length, color, top)
	local P = framer(cf, folder)
	P("CounterBody", Vector3.new(length, 3.6, 2.4), 0, 1.8, 0, color, Enum.Material.Wood)
	P("CounterTop", Vector3.new(length + 0.3, 0.3, 2.7), 0, 3.75, 0, top or Color3.fromRGB(235, 232, 225), Enum.Material.Marble)
end

local function bulletin(folder, cf, title, color)
	local board = part("Board", Vector3.new(6, 4, 0.2), cf, color or Color3.fromRGB(160, 120, 80), Enum.Material.Wood, folder)
	signText(board, Enum.NormalId.Front, title, Color3.fromRGB(255, 255, 255))
	return board
end

----------------------------------------------------------------------
-- Civic Way buildings: all walk-in, with real interiors.
-- Front faces local -Z; W runs along local X.
----------------------------------------------------------------------
local function church(folder, town, cf)
	local f = folderOf("Church", folder)
	local P = framer(cf, f)
	local W, D, H = 40, 62, 22
	local white = Color3.fromRGB(246, 244, 236)
	local glassColors = { Color3.fromRGB(200, 40, 60), Color3.fromRGB(40, 90, 200), Color3.fromRGB(240, 190, 40), Color3.fromRGB(60, 160, 90), Color3.fromRGB(140, 60, 180) }
	local sideWindows = {}
	for k = 0, 5 do
		table.insert(sideWindows, { z = -D / 2 + 11 + k * 8.4, w = 3.4, y0 = 5, y1 = 17, glass = true, neon = true, transparency = 0.3, color = glassColors[(k % #glassColors) + 1] })
	end
	local y = shell(f, cf, W, D, H, {
		Wall = white, WallMat = Enum.Material.WoodPlanks, Inner = Color3.fromRGB(245, 238, 222),
		Floor = Color3.fromRGB(120, 80, 50), FloorMat = Enum.Material.WoodPlanks, Ceiling = Color3.fromRGB(200, 160, 110), Roof = false,
		Front = { { x = 0, w = 9, y0 = 0, y1 = 13 } },
		Left = sideWindows, Right = sideWindows,
		Back = { { x = 0, w = 6, y0 = 10, y1 = 19, glass = true, neon = true, transparency = 0.25, color = Color3.fromRGB(220, 80, 140) } },
	})
	-- Gable roof with stepped gable ends
	local angle = math.rad(35)
	local rise = (W / 2) * math.tan(angle)
	local slab = (W / 2 + 1.5) / math.cos(angle)
	for _, s in { -1, 1 } do
		part("Roof", Vector3.new(slab, 0.9, D + 2), cf * CFrame.new(s * W / 4, y + H + rise / 2, 0) * CFrame.Angles(0, 0, -s * angle), Color3.fromRGB(70, 72, 80), Enum.Material.Slate, f)
	end
	for _, ez in { -D / 2 + 0.3, D / 2 - 0.3 } do
		for k = 0, 5 do
			P("Gable", Vector3.new(W * (1 - (k + 0.5) / 6), rise / 6, 0.6), 0, y + H + rise / 12 + k * rise / 6, ez, white, Enum.Material.WoodPlanks)
		end
	end
	-- Exposed ceiling beams inside
	for z = -D / 2 + 6, D / 2 - 6, 8 do
		P("Beam", Vector3.new(W - 1.4, 1, 1), 0, y + H - 0.6, z, Color3.fromRGB(110, 70, 40), Enum.Material.Wood)
	end
	-- Steeple: four posts over the entrance, a tower, belfry, spire and gold cross
	local tz = -D / 2 - 4.5
	for _, cx in { -4.5, 4.5 } do
		for _, cz in { -3.5, 3.5 } do
			P("TowerPost", Vector3.new(1.4, 14, 1.4), cx, y + 7, tz + cz, white, Enum.Material.Wood)
		end
	end
	P("Porch", Vector3.new(11, 0.4, 9), 0, y + 0.2, tz, Color3.fromRGB(200, 196, 188), Enum.Material.Concrete)
	local towerH = H + 4
	P("Tower", Vector3.new(11, towerH - 14, 9), 0, y + 14 + (towerH - 14) / 2, tz, white, Enum.Material.WoodPlanks)
	P("RoseWindow", Vector3.new(0.4, 4.4, 4.4), 0, y + H - 1, tz - 4.6, Color3.fromRGB(220, 80, 140), Enum.Material.Neon, { Shape = Enum.PartType.Cylinder, CFrame = cf * CFrame.new(0, y + H - 1, tz - 4.6) * CFrame.Angles(0, math.rad(90), 0), Transparency = 0.25 })
	local belfryY = y + towerH
	for _, cx in { -4.5, 4.5 } do
		for _, cz in { -3.5, 3.5 } do
			P("BelfryPost", Vector3.new(1, 7, 1), cx, belfryY + 3.5, tz + cz, white, Enum.Material.Wood)
		end
	end
	P("BelfryFloor", Vector3.new(11, 0.6, 9), 0, belfryY + 0.3, tz, white, Enum.Material.Wood)
	P("Bell", Vector3.new(2.6, 3, 2.6), 0, belfryY + 3.6, tz, GOLD, Enum.Material.Metal, { Shape = Enum.PartType.Ball })
	P("BelfryCap", Vector3.new(12, 0.8, 10), 0, belfryY + 7.4, tz, Color3.fromRGB(70, 72, 80), Enum.Material.Slate)
	for k = 0, 6 do
		local w = 8.6 - k * 1.2
		P("Spire", Vector3.new(w, 2.6, w), 0, belfryY + 8.7 + k * 2.5, tz, if k % 2 == 0 then white else Color3.fromRGB(230, 228, 220), Enum.Material.WoodPlanks)
	end
	local crossY = belfryY + 8.7 + 7 * 2.5 + 1.6
	P("Cross", Vector3.new(0.5, 4.8, 0.5), 0, crossY, tz, GOLD, Enum.Material.Metal)
	P("CrossBar", Vector3.new(2.8, 0.5, 0.5), 0, crossY + 0.9, tz, GOLD, Enum.Material.Metal)
	for k = 0, 2 do
		P("Step", Vector3.new(11, 0.4, 1.4), 0, 0.2 + k * 0.2, tz - 5.6 - (2 - k) * 1.4, Color3.fromRGB(200, 196, 188), Enum.Material.Concrete)
	end
	-- Inside: red carpet aisle, pews, altar, pulpit, organ, a big cross, chandeliers
	P("Aisle", Vector3.new(6, 0.06, D - 14), 0, y + 0.23, -4, Color3.fromRGB(150, 25, 35), Enum.Material.Fabric)
	local pewWood = Color3.fromRGB(110, 70, 40)
	for row = 0, 8 do
		local z = -D / 2 + 9 + row * 4.4
		for _, sx in { -1, 1 } do
			local x = sx * 10.5
			P("PewSeat", Vector3.new(13, 0.4, 2), x, y + 1.7, z, pewWood, Enum.Material.Wood)
			P("PewBack", Vector3.new(13, 2.4, 0.3), x, y + 3, z + 1, pewWood, Enum.Material.Wood)
			P("Kneeler", Vector3.new(12, 0.3, 0.8), x, y + 0.5, z - 1.4, Color3.fromRGB(150, 25, 35), Enum.Material.Fabric)
			for _, ex in { -6.4, 6.4 } do
				P("PewEnd", Vector3.new(0.4, 3.2, 2.6), x + ex, y + 1.6, z + 0.2, pewWood:Lerp(Color3.new(0, 0, 0), 0.15), Enum.Material.Wood)
			end
			P("Hymnal", Vector3.new(0.8, 0.3, 0.6), x + rng:NextNumber(-5, 5), y + 2.05, z, Color3.fromRGB(30, 50, 110), Enum.Material.SmoothPlastic)
		end
	end
	local az = D / 2 - 7
	P("Chancel", Vector3.new(W - 2, 1.4, 12), 0, y + 0.7, az + 0.5, Color3.fromRGB(130, 90, 55), Enum.Material.WoodPlanks)
	P("ChancelCarpet", Vector3.new(W - 6, 0.06, 10), 0, y + 1.43, az + 0.5, Color3.fromRGB(150, 25, 35), Enum.Material.Fabric)
	for k = 0, 1 do
		P("ChancelStep", Vector3.new(14, 0.7, 1.2), 0, y + 0.35 + k * 0.35, az - 5.6 - (1 - k) * 1.2, Color3.fromRGB(130, 90, 55), Enum.Material.WoodPlanks)
	end
	P("Altar", Vector3.new(9, 3.4, 3), 0, y + 3.1, az + 1, Color3.fromRGB(240, 236, 228), Enum.Material.Marble)
	P("AltarCloth", Vector3.new(9.4, 0.2, 3.4), 0, y + 4.9, az + 1, WHITE, Enum.Material.Fabric)
	P("AltarRunner", Vector3.new(1.6, 0.22, 3.5), 0, y + 4.92, az + 1, Color3.fromRGB(120, 30, 120), Enum.Material.Fabric)
	for _, sx in { -3.5, 3.5 } do
		P("Candlestick", Vector3.new(0.4, 2, 0.4), sx, y + 6, az + 1, GOLD, Enum.Material.Metal)
		local flame = P("CandleFlame", Vector3.new(0.3, 0.5, 0.3), sx, y + 7.2, az + 1, Color3.fromRGB(255, 200, 80), Enum.Material.Neon, { CanCollide = false })
		local light = Instance.new("PointLight")
		light.Range = 8
		light.Brightness = 0.6
		light.Color = Color3.fromRGB(255, 200, 120)
		light.Parent = flame
	end
	P("Pulpit", Vector3.new(4, 4.4, 3), -12, y + 3.6, az - 3, pewWood, Enum.Material.Wood)
	P("PulpitTop", Vector3.new(4.4, 0.3, 3.4), -12, y + 5.9, az - 3, pewWood:Lerp(Color3.new(0, 0, 0), 0.2), Enum.Material.Wood)
	P("BigCross", Vector3.new(1.2, 10, 0.6), 0, y + 12, D / 2 - 1.3, GOLD, Enum.Material.Metal)
	P("BigCrossBar", Vector3.new(6, 1.2, 0.6), 0, y + 14, D / 2 - 1.3, GOLD, Enum.Material.Metal)
	-- Organ pipes in the corner
	for k = 0, 9 do
		pole("OrganPipe", 7 + math.abs(k - 4.5) * -0.8 + 4, 0.8, cf * CFrame.new(11 + k * 0.9, y + 1.4, D / 2 - 2).Position, Color3.fromRGB(210, 190, 140), Enum.Material.Metal, f)
	end
	P("OrganConsole", Vector3.new(5, 3.4, 2.4), 15, y + 3.1, az - 3, Color3.fromRGB(90, 55, 30), Enum.Material.Wood)
	for k = 0, 2 do
		local z = -D / 2 + 14 + k * 16
		P("ChandelierChain", Vector3.new(0.2, 4, 0.2), 0, y + H - 2, z, GOLD, Enum.Material.Metal)
		P("ChandelierRing", Vector3.new(5, 0.3, 5), 0, y + H - 4.2, z, GOLD, Enum.Material.Metal)
		for n = 0, 5 do
			local a = n / 6 * math.pi * 2
			local bulb = P("ChandelierBulb", Vector3.new(0.5, 0.7, 0.5), math.cos(a) * 2.3, y + H - 3.7, z + math.sin(a) * 2.3, Color3.fromRGB(255, 235, 190), Enum.Material.Neon, { CanCollide = false })
			if n == 0 then
				local light = Instance.new("PointLight")
				light.Range = 22
				light.Brightness = 0.9
				light.Color = Color3.fromRGB(255, 225, 170)
				light.Parent = bulb
			end
		end
	end
	-- Welcome table with bulletins (a chore), hymn board, flowers
	P("WelcomeTable", Vector3.new(5, 0.3, 2.4), 13, y + 2.6, -D / 2 + 4, pewWood, Enum.Material.Wood)
	P("TableCloth", Vector3.new(5.2, 2.4, 2.6), 13, y + 1.3, -D / 2 + 4, Color3.fromRGB(240, 236, 228), Enum.Material.Fabric)
	local stack = P("Bulletins", Vector3.new(1.6, 0.6, 1.2), 13, y + 3.05, -D / 2 + 4, WHITE, Enum.Material.SmoothPlastic)
	chore(stack, "Fold bulletins", town.Name .. " Community Church", { Key = "Church", Pay = 50, XP = 25, Events = { "CivicChore" }, Done = "Thanks for helping out at the church!" })
	local hymns = P("HymnBoard", Vector3.new(3, 4, 0.3), 16, y + 8, D / 2 - 6.5, pewWood, Enum.Material.Wood)
	signText(hymns, Enum.NormalId.Front, "HYMNS\n112\n347\n89", WHITE, Enum.Font.Merriweather)
	for _, sx in { -7, 7 } do
		pole("FlowerVase", 1.6, 1, cf * CFrame.new(sx, y + 1.4, az + 4).Position, WHITE, Enum.Material.Marble, f)
		ball("Flowers", 1.8, cf * CFrame.new(sx, y + 3.6, az + 4).Position, Color3.fromRGB(240, 220, 240), Enum.Material.Fabric, f)
	end
	-- Outside: sign, shrubs, a small graveyard-free garden with benches and a lamp
	local sign = P("ChurchSign", Vector3.new(10, 4, 0.6), 13, 3.4, -D / 2 - 15, Color3.fromRGB(245, 240, 225), Enum.Material.SmoothPlastic)
	signText(sign, Enum.NormalId.Front, town.Name .. " Community Church\nSUNDAY 10 AM · ALL WELCOME", Color3.fromRGB(40, 50, 80), Enum.Font.Merriweather)
	P("SignBase", Vector3.new(11, 1.4, 1.2), 13, 0.7, -D / 2 - 15, Color3.fromRGB(150, 145, 138), Enum.Material.Brick)
	for _, sx in { -1, 1 } do
		for k = 0, 4 do
			ball("Shrub", 2.6, (cf * CFrame.new(sx * (W / 2 + 1.6), 1.4, -D / 2 + 6 + k * 12)).Position, Color3.fromRGB(60, 120, 55), Enum.Material.Grass, f)
		end
	end
	bench(f, cf * CFrame.new(-13, 0, -D / 2 - 12))
	ceilingLights(f, cf, W - 10, D - 12, y + H - 1.2, 18)
	addZone(cf * CFrame.new(0, y + 6, 0), Vector3.new(W - 2, 12, D - 2), "Visit_Church", town.Name .. " Community Church")
end

local function schoolBus(folder, cf)
	local P = framer(cf, folder)
	local bus = Color3.fromRGB(250, 190, 20)
	P("BusBody", Vector3.new(8, 6.5, 28), 0, 4.2, 0, bus, Enum.Material.SmoothPlastic)
	P("BusHood", Vector3.new(7, 3, 4), 0, 2.6, -16, bus, Enum.Material.SmoothPlastic)
	P("BusRoof", Vector3.new(7.6, 0.6, 27.6), 0, 7.7, 0, Color3.fromRGB(245, 245, 240), Enum.Material.SmoothPlastic)
	for _, sx in { -1, 1 } do
		P("BusStripe", Vector3.new(0.1, 0.3, 27.8), sx * 4.02, 3.4, 0, DARK, Enum.Material.SmoothPlastic)
		P("BusStripe", Vector3.new(0.1, 0.3, 27.8), sx * 4.02, 2.4, 0, DARK, Enum.Material.SmoothPlastic)
		for k = 0, 7 do
			P("BusWindow", Vector3.new(0.12, 2, 2.6), sx * 4.03, 5.6, -11 + k * 3.1, Color3.fromRGB(50, 60, 70), Enum.Material.Glass)
		end
		for _, wz in { -9, 9 } do
			P("BusWheel", Vector3.new(1, 3.2, 3.2), sx * 3.6, 1.6, wz, DARK, Enum.Material.Rubber, { Shape = Enum.PartType.Cylinder })
			P("BusHub", Vector3.new(1.05, 1.4, 1.4), sx * 3.62, 1.6, wz, Color3.fromRGB(200, 200, 205), Enum.Material.Metal, { Shape = Enum.PartType.Cylinder })
		end
		local text = P("BusText", Vector3.new(0.1, 1, 14), sx * 4.04, 6.95, 1, bus, Enum.Material.SmoothPlastic)
		signText(text, if sx > 0 then Enum.NormalId.Right else Enum.NormalId.Left, "SCHOOL BUS", DARK)
		P("Mirror", Vector3.new(0.3, 1.2, 0.8), sx * 4.6, 5.4, -14.5, DARK, Enum.Material.SmoothPlastic)
	end
	P("BusWindshield", Vector3.new(7, 2.6, 0.2), 0, 5.6, -14.05, Color3.fromRGB(80, 100, 120), Enum.Material.Glass)
	P("BusGrille", Vector3.new(4, 1.6, 0.2), 0, 2.6, -18.05, Color3.fromRGB(40, 40, 44), Enum.Material.Metal)
	P("BusBumper", Vector3.new(7.6, 0.6, 0.5), 0, 1.4, -18.2, DARK, Enum.Material.SmoothPlastic)
	P("StopArm", Vector3.new(0.2, 1.6, 1.6), -4.2, 4.6, -11, Color3.fromRGB(200, 30, 30), Enum.Material.SmoothPlastic)
	for _, sx in { -2.6, 2.6 } do
		P("BusLamp", Vector3.new(1, 0.8, 0.2), sx, 7.5, -14.1, Color3.fromRGB(255, 160, 40), Enum.Material.Neon)
		P("Headlight", Vector3.new(0.9, 0.9, 0.2), sx, 3, -18.1, Color3.fromRGB(255, 250, 220), Enum.Material.Neon)
	end
end

local function classroom(f, cf, y, x1, x2, z1, z2, boardAtZ, label)
	-- Desks in rows facing the chalkboard wall (boardAtZ is the wall the board hangs on)
	local P = framer(cf, f)
	local cx, cz = (x1 + x2) / 2, (z1 + z2) / 2
	local facing = if boardAtZ > cz then 0 else math.pi
	local dir = if boardAtZ > cz then 1 else -1
	local board = P("Chalkboard", Vector3.new(math.min(16, x2 - x1 - 6), 5, 0.3), cx, y + 6, boardAtZ - dir * 0.55, Color3.fromRGB(40, 80, 55), Enum.Material.SmoothPlastic)
	signText(board, if dir > 0 then Enum.NormalId.Front else Enum.NormalId.Back, label, Color3.fromRGB(240, 240, 235), Enum.Font.PermanentMarker)
	P("ChalkTray", Vector3.new(math.min(16, x2 - x1 - 6), 0.2, 0.6), cx, y + 3.4, boardAtZ - dir * 0.8, Color3.fromRGB(150, 120, 80), Enum.Material.Wood)
	desk(f, cf * CFrame.new(cx + 6, y, boardAtZ - dir * 5) * CFrame.Angles(0, facing, 0), Color3.fromRGB(110, 75, 45))
	chair(f, cf * CFrame.new(cx + 6, y, boardAtZ - dir * 3) * CFrame.Angles(0, facing + math.pi, 0), Color3.fromRGB(70, 70, 75))
	P("Apple", Vector3.new(0.6, 0.6, 0.6), cx + 7, y + 3.05, boardAtZ - dir * 5, Color3.fromRGB(200, 30, 30), Enum.Material.SmoothPlastic, { Shape = Enum.PartType.Ball })
	for row = 0, 3 do
		for col = -2, 2 do
			local x = cx + col * 5
			local z = boardAtZ - dir * (10 + row * 4.2)
			if (dir > 0 and z > z1 + 2) or (dir < 0 and z < z2 - 2) then
				local d = framer(cf * CFrame.new(x, y, z) * CFrame.Angles(0, facing, 0), f)
				d("StudentDesk", Vector3.new(2.6, 0.2, 1.8), 0, 2.4, 0, Color3.fromRGB(200, 170, 120), Enum.Material.Wood)
				d("DeskFrame", Vector3.new(0.2, 2.3, 1.6), -1.1, 1.15, 0, Color3.fromRGB(80, 80, 85), Enum.Material.Metal)
				d("DeskFrame", Vector3.new(0.2, 2.3, 1.6), 1.1, 1.15, 0, Color3.fromRGB(80, 80, 85), Enum.Material.Metal)
				d("StudentSeat", Vector3.new(1.8, 0.2, 1.6), 0, 1.6, -1.9, Color3.fromRGB(40, 90, 170), Enum.Material.SmoothPlastic)
				d("StudentBack", Vector3.new(1.8, 1.4, 0.2), 0, 2.4, -2.7, Color3.fromRGB(40, 90, 170), Enum.Material.SmoothPlastic)
				if rng:NextNumber() < 0.4 then
					d("Notebook", Vector3.new(1, 0.1, 1.3), 0.3, 2.55, 0, ({ Color3.fromRGB(200, 60, 60), Color3.fromRGB(60, 120, 200), Color3.fromRGB(240, 200, 60) })[rng:NextInteger(1, 3)], Enum.Material.SmoothPlastic)
				end
			end
		end
	end
	-- Bookshelf, globe, flag and a clock
	P("Bookshelf", Vector3.new(6, 6, 1.4), x1 + 4, y + 3, (z1 + z2) / 2, Color3.fromRGB(120, 85, 50), Enum.Material.Wood)
	for k = 0, 2 do
		for n = 0, 5 do
			P("Book", Vector3.new(0.6, 1.3, 1), x1 + 1.8 + n * 0.8, y + 1.3 + k * 1.9, (z1 + z2) / 2 - 0.1, ({ Color3.fromRGB(180, 40, 40), Color3.fromRGB(40, 90, 160), Color3.fromRGB(60, 140, 70), Color3.fromRGB(220, 180, 60) })[(n + k) % 4 + 1], Enum.Material.SmoothPlastic)
		end
	end
	ball("Globe", 1.6, cf * CFrame.new(x1 + 4, y + 7, (z1 + z2) / 2).Position, Color3.fromRGB(60, 120, 200), Enum.Material.SmoothPlastic, f)
	local clock = P("Clock", Vector3.new(0.2, 1.6, 1.6), cx - 7, y + 9.5, boardAtZ - dir * 0.6, WHITE, Enum.Material.SmoothPlastic, { Shape = Enum.PartType.Cylinder })
	clock.CFrame = cf * CFrame.new(cx - 7, y + 9.5, boardAtZ - dir * 0.6) * CFrame.Angles(0, math.rad(90), 0)
	return board
end

local function school(folder, town, cf)
	local f = folderOf("HighSchool", folder)
	local P = framer(cf, f)
	local W, D, H = 96, 70, 14
	local brick = Color3.fromRGB(165, 80, 58)
	local front, sideWin, back = {}, {}, {}
	table.insert(front, { x = 0, w = 10, y0 = 0, y1 = 9 })
	for _, x in { -40, -32, -24, -16, 16, 24, 32, 40 } do
		table.insert(front, { x = x, w = 5, y0 = 3.5, y1 = 10, glass = true })
	end
	for _, z in { -26, -18, -10, 10, 18, 26 } do
		table.insert(sideWin, { z = z, w = 5, y0 = 3.5, y1 = 10, glass = true })
	end
	for _, x in { -40, -30, -20, 20, 30, 40 } do
		table.insert(back, { x = x, w = 5, y0 = 3.5, y1 = 10, glass = true })
	end
	table.insert(back, { x = 0, w = 6, y0 = 0, y1 = 8 })
	local y = shell(f, cf, W, D, H, {
		Wall = brick, WallMat = Enum.Material.Brick, Inner = Color3.fromRGB(235, 232, 220),
		Floor = Color3.fromRGB(215, 210, 195), FloorMat = Enum.Material.Marble, Ceiling = Color3.fromRGB(240, 240, 236), Roof = Color3.fromRGB(120, 115, 110),
		Front = front, Left = sideWin, Right = sideWin, Back = back,
	})
	P("Cornice", Vector3.new(W + 1, 1, D + 1), 0, y + H + 1.6, 0, TRIM, Enum.Material.Concrete)
	P("Parapet", Vector3.new(W + 1, 2, 1), 0, y + H + 2.6, -D / 2 - 0.2, brick, Enum.Material.Brick)
	-- Entrance block: taller, with columns, pediment, the name and a clock
	local fz = -D / 2
	P("EntranceTower", Vector3.new(24, 8, 4), 0, y + H + 4, fz - 1, brick, Enum.Material.Brick)
	P("Portico", Vector3.new(20, 1, 9), 0, y + 12, fz - 5, Color3.fromRGB(240, 236, 228), Enum.Material.Concrete)
	P("Pediment", Vector3.new(22, 1.6, 10), 0, y + 13.3, fz - 5, TRIM, Enum.Material.Concrete)
	for _, x in { -8.5, -3, 3, 8.5 } do
		local c = P("Column", Vector3.new(12, 1.6, 1.6), x, y + 6, fz - 8.5, Color3.fromRGB(245, 242, 235), Enum.Material.Marble, { Shape = Enum.PartType.Cylinder })
		c.CFrame = cf * CFrame.new(x, y + 6, fz - 8.5) * CFrame.Angles(0, 0, math.rad(90))
	end
	local nameBoard = P("SchoolName", Vector3.new(30, 3, 0.4), 0, y + H + 5, fz - 3.2, Color3.fromRGB(240, 236, 228), Enum.Material.Concrete)
	signText(nameBoard, Enum.NormalId.Front, string.upper(town.Name) .. " HIGH SCHOOL", Color3.fromRGB(120, 25, 30), Enum.Font.Merriweather)
	local clock = P("Clock", Vector3.new(0.4, 3.6, 3.6), 0, y + H + 1.2, fz - 3.3, WHITE, Enum.Material.SmoothPlastic, { Shape = Enum.PartType.Cylinder })
	clock.CFrame = cf * CFrame.new(0, y + H + 1.2, fz - 3.3) * CFrame.Angles(0, math.rad(90), 0)
	for k = 0, 2 do
		P("Step", Vector3.new(22, 0.3, 1.4), 0, 0.15 + k * 0.2, fz - 13 + k * 1.2, Color3.fromRGB(200, 196, 188), Enum.Material.Concrete)
	end
	-- Inside: a corridor from the front doors to the back, lockers, four rooms
	local cw = 5 -- half-width of the corridor
	for _, sx in { -1, 1 } do
		innerWall(f, cf, sx * cw, -D / 2 + 0.5, sx * cw, D / 2 - 0.5, H, Color3.fromRGB(235, 232, 220), nil, { { x = -17, w = 5, y0 = 0, y1 = 8 }, { x = 17, w = 5, y0 = 0, y1 = 8 } })
		innerWall(f, cf, sx * cw, 0, sx * (W / 2 - 0.5), 0, H, Color3.fromRGB(235, 232, 220))
		for _, z in { -27, -6, 6, 27 } do
			lockerRow(f, cf * CFrame.new(sx * (cw - 0.8), y, z) * CFrame.Angles(0, sx * math.pi / 2, 0), 5, if town.Id == "Plano" then Color3.fromRGB(40, 80, 160) else Color3.fromRGB(150, 30, 40))
		end
	end
	P("CorridorStripe", Vector3.new(2, 0.05, D - 2), 0, y + 0.22, 0, Color3.fromRGB(150, 30, 40), Enum.Material.SmoothPlastic)
	local trophy = P("TrophyCase", Vector3.new(0.3, 5, 6), -cw + 0.4, y + 4, -D / 2 + 6, Color3.fromRGB(160, 200, 220), Enum.Material.Glass, { Transparency = 0.4 })
	trophy.Name = "TrophyCase"
	for k = 0, 2 do
		P("Trophy", Vector3.new(0.6, 1.4, 0.6), -cw + 0.9, y + 3.2 + (k % 2) * 1.8, -D / 2 + 4.5 + k * 1.5, GOLD, Enum.Material.Metal)
	end
	local mascot = P("MascotBanner", Vector3.new(8, 3, 0.2), 0, y + H - 2.4, D / 2 - 0.8, Color3.fromRGB(150, 30, 40), Enum.Material.Fabric)
	signText(mascot, Enum.NormalId.Front, "GO WILDCATS!", Color3.fromRGB(255, 210, 80), Enum.Font.Bangers)
	-- Classrooms (front left/back left), cafeteria (front right), library (back right)
	local boardA = classroom(f, cf, y, -W / 2 + 1, -cw, -D / 2 + 1, -0.5, -D / 2 + 0.6, "HISTORY OF TEXAS\nQuiz Friday!")
	chore(boardA, "Erase the chalkboard", town.Name .. " High School", { Key = "School", Pay = 60, XP = 25, Events = { "CivicChore" }, Done = "Board's clean. The teacher says thanks!" })
	classroom(f, cf, y, -W / 2 + 1, -cw, 0.5, D / 2 - 1, D / 2 - 0.6, "ALGEBRA II\nx + 7 = 12")
	-- Cafeteria
	local caf = framer(cf * CFrame.new((W / 2 + cw) / 2, y, -D / 4), f)
	for row = -1, 1 do
		for col = -1, 0 do
			local x, z = col * 18 + 9, row * 8
			caf("LunchTable", Vector3.new(14, 0.4, 3.4), x, 2.6, z, Color3.fromRGB(225, 225, 220), Enum.Material.SmoothPlastic)
			caf("TableLeg", Vector3.new(0.4, 2.4, 0.4), x, 1.2, z, DARK, Enum.Material.Metal)
			for _, s in { -1, 1 } do
				caf("LunchBench", Vector3.new(14, 0.3, 1.2), x, 1.5, z + s * 2.6, Color3.fromRGB(40, 90, 170), Enum.Material.SmoothPlastic)
			end
			caf("Tray", Vector3.new(1.6, 0.15, 1.2), x + rng:NextNumber(-5, 5), 2.9, z, Color3.fromRGB(230, 120, 40), Enum.Material.SmoothPlastic)
		end
	end
	counter(f, cf * CFrame.new(W / 2 - 4, y, -D / 4) * CFrame.Angles(0, math.pi / 2, 0), 24, Color3.fromRGB(190, 190, 195), Color3.fromRGB(200, 200, 205))
	local menu = P("LunchMenu", Vector3.new(0.2, 3, 10), W / 2 - 0.8, y + 8, -D / 4, Color3.fromRGB(30, 30, 35), Enum.Material.SmoothPlastic)
	signText(menu, Enum.NormalId.Left, "TODAY: Tex-Mex Tuesday\nTacos · Rice · Beans · Milk", Color3.fromRGB(255, 230, 120))
	for k = -2, 2 do
		P("FoodTray", Vector3.new(1.6, 0.4, 3), W / 2 - 4, y + 4.1, -D / 4 + k * 4, Color3.fromRGB(200, 150, 60), Enum.Material.SmoothPlastic)
	end
	-- Library
	for k = 0, 3 do
		local x = cw + 6 + k * 9
		P("LibraryShelf", Vector3.new(1.4, 7, 14), x, y + 3.5, D / 4 + 4, Color3.fromRGB(120, 85, 50), Enum.Material.Wood)
		for level = 0, 3 do
			P("ShelfBooks", Vector3.new(1.6, 1.3, 13), x, y + 1 + level * 1.7, D / 4 + 4, ({ Color3.fromRGB(160, 50, 40), Color3.fromRGB(40, 80, 140), Color3.fromRGB(60, 120, 60), Color3.fromRGB(190, 150, 60) })[(k + level) % 4 + 1], Enum.Material.SmoothPlastic)
		end
	end
	for _, x in { cw + 12, cw + 30 } do
		P("ReadingTable", Vector3.new(8, 0.4, 4), x, y + 2.6, 6.5, Color3.fromRGB(140, 100, 60), Enum.Material.Wood)
		for _, sx in { -2.5, 2.5 } do
			chair(f, cf * CFrame.new(x + sx, y, 9) * CFrame.Angles(0, 0, 0), Color3.fromRGB(110, 75, 45))
		end
	end
	ceilingLights(f, cf, W - 8, D - 8, y + H, 14)
	addZone(cf * CFrame.new(0, y + 5, 0), Vector3.new(W - 2, 10, D - 2), "Visit_School", town.Name .. " High School")
	-- Outside: flags, buses, bike rack, a mascot banner, a marquee sign
	local banner = P("Banner", Vector3.new(0.3, 9, 6), -W / 2 - 0.4, y + 7, -D / 2 + 8, Color3.fromRGB(120, 25, 30), Enum.Material.Fabric)
	signText(banner, Enum.NormalId.Left, "HOME OF THE WILDCATS", Color3.fromRGB(255, 210, 80))
	flag(f, (cf * CFrame.new(-16, 0, fz - 18)).Position, "US")
	flag(f, (cf * CFrame.new(-10, 0, fz - 18)).Position, "Texas")
	schoolBus(f, cf * CFrame.new(22, 0, fz - 15) * CFrame.Angles(0, math.rad(90), 0))
	schoolBus(f, cf * CFrame.new(40, 0, fz - 15) * CFrame.Angles(0, math.rad(90), 0))
	P("BikeRack", Vector3.new(8, 2, 0.3), -22, 1, fz - 7, Color3.fromRGB(150, 150, 155), Enum.Material.Metal)
	local marquee = P("Marquee", Vector3.new(10, 4, 1), -30, 4, fz - 16, Color3.fromRGB(120, 25, 30), Enum.Material.SmoothPlastic)
	signText(marquee, Enum.NormalId.Front, "FRIDAY NIGHT LIGHTS\nWILDCATS vs MUSTANGS 7PM", WHITE)
	P("MarqueeBase", Vector3.new(11, 2, 1.6), -30, 1, fz - 16, brick, Enum.Material.Brick)
end

local function fireTruck(folder, cf)
	local P = framer(cf, folder)
	local red = Color3.fromRGB(200, 25, 30)
	P("TruckBody", Vector3.new(8, 6, 20), 0, 4, 4, red, Enum.Material.SmoothPlastic, { Reflectance = 0.1 })
	P("TruckCab", Vector3.new(8, 7, 7), 0, 4.5, -9.5, red, Enum.Material.SmoothPlastic, { Reflectance = 0.1 })
	P("CabGlass", Vector3.new(7.4, 2.6, 0.2), 0, 6.2, -13.05, Color3.fromRGB(70, 90, 110), Enum.Material.Glass)
	P("CabRoof", Vector3.new(8.2, 0.4, 7.2), 0, 8.2, -9.5, WHITE, Enum.Material.SmoothPlastic)
	P("LightBar", Vector3.new(6, 0.6, 1), 0, 8.7, -10.5, Color3.fromRGB(255, 40, 40), Enum.Material.Neon)
	P("Grille", Vector3.new(5, 2.4, 0.2), 0, 3, -13.1, Color3.fromRGB(200, 200, 205), Enum.Material.Metal)
	P("Bumper", Vector3.new(8.4, 0.8, 0.8), 0, 1.4, -13.4, Color3.fromRGB(220, 220, 225), Enum.Material.Metal)
	for _, sx in { -2.8, 2.8 } do
		P("Headlight", Vector3.new(1, 0.8, 0.2), sx, 3, -13.15, Color3.fromRGB(255, 250, 220), Enum.Material.Neon)
	end
	local door = P("CabDoorText", Vector3.new(0.1, 2, 4), 4.03, 4.4, -9.5, red, Enum.Material.SmoothPlastic)
	signText(door, Enum.NormalId.Right, "FIRE\nDEPT", GOLD)
	for _, sx in { -1, 1 } do
		P("ChromeStripe", Vector3.new(0.1, 0.4, 27), sx * 4.02, 2.4, -1.5, Color3.fromRGB(220, 220, 225), Enum.Material.Metal)
		P("Compartment", Vector3.new(0.12, 3.4, 16), sx * 4.04, 4.4, 4.5, Color3.fromRGB(180, 20, 25), Enum.Material.DiamondPlate)
		for _, wz in { -9.5, 6, 10.5 } do
			P("Wheel", Vector3.new(1.1, 3.4, 3.4), sx * 3.6, 1.7, wz, DARK, Enum.Material.Rubber, { Shape = Enum.PartType.Cylinder })
			P("Hub", Vector3.new(1.15, 1.6, 1.6), sx * 3.65, 1.7, wz, Color3.fromRGB(220, 220, 225), Enum.Material.Metal, { Shape = Enum.PartType.Cylinder })
		end
	end
	for _, sx in { -1.6, 1.6 } do
		P("LadderRail", Vector3.new(0.3, 0.3, 22), sx, 7.6, 2, Color3.fromRGB(210, 210, 215), Enum.Material.Metal)
	end
	for z = -8, 12, 1.6 do
		P("LadderRung", Vector3.new(3.2, 0.2, 0.2), 0, 7.6, z, Color3.fromRGB(210, 210, 215), Enum.Material.Metal)
	end
	P("HoseReel", Vector3.new(1.6, 3, 3), 3.3, 7.6, 11, Color3.fromRGB(230, 200, 60), Enum.Material.Fabric, { Shape = Enum.PartType.Cylinder })
end

local function fireStation(folder, town, cf)
	local f = folderOf("FireStation", folder)
	local P = framer(cf, f)
	local W, D, H = 46, 52, 18
	local brick = Color3.fromRGB(150, 50, 40)
	local sideWin = { { z = 0, w = 4, y0 = 6, y1 = 11, glass = true }, { z = 8, w = 4, y0 = 6, y1 = 11, glass = true } }
	local y = shell(f, cf, W, D, H, {
		Wall = brick, WallMat = Enum.Material.Brick, Inner = Color3.fromRGB(225, 222, 212),
		Floor = Color3.fromRGB(170, 168, 162), FloorMat = Enum.Material.Concrete, Roof = Color3.fromRGB(80, 80, 85),
		Front = { { x = -11, w = 15, y0 = 0, y1 = 14 }, { x = 11, w = 15, y0 = 0, y1 = 14 } },
		Left = { { z = -14, w = 4, y0 = 6, y1 = 11, glass = true }, { z = -4, w = 4, y0 = 6, y1 = 11, glass = true }, { z = 18, w = 4, y0 = 0, y1 = 8 } },
		Right = sideWin, Back = { { x = 12, w = 6, y0 = 4, y1 = 10, glass = true } },
	})
	P("Cornice", Vector3.new(W + 1, 1, D + 1), 0, y + H + 1.4, 0, TRIM, Enum.Material.Concrete)
	-- Rolled-up bay doors with white frames, red rims, and a name band
	for _, x in { -11, 11 } do
		P("BayFrame", Vector3.new(16, 0.8, 1.4), x, y + 14.4, -D / 2 - 0.2, WHITE, Enum.Material.SmoothPlastic)
		P("RolledDoor", Vector3.new(15, 1.4, 1.4), x, y + 13.2, -D / 2 + 0.8, Color3.fromRGB(210, 40, 40), Enum.Material.Metal)
		for _, sx in { -8, 8 } do
			P("BayPost", Vector3.new(0.8, 14, 1.4), x + sx, y + 7, -D / 2 - 0.2, WHITE, Enum.Material.SmoothPlastic)
		end
	end
	local name = P("StationSign", Vector3.new(30, 2.4, 0.4), 0, y + 16.2, -D / 2 - 0.7, TRIM, Enum.Material.SmoothPlastic)
	signText(name, Enum.NormalId.Front, string.upper(town.Name) .. " FIRE STATION No. 1", Color3.fromRGB(150, 20, 20), Enum.Font.Merriweather)
	local badge = P("Maltese", Vector3.new(0.3, 3.6, 3.6), 0, y + 20.5, -D / 2 - 0.5, GOLD, Enum.Material.Metal)
	badge.CFrame = cf * CFrame.new(0, y + H + 3, -D / 2 - 0.5) * CFrame.Angles(0, 0, math.rad(45))
	-- Hose tower, siren, flag
	P("HoseTower", Vector3.new(6, 34, 6), W / 2 - 3.5, 17, D / 2 - 3.5, brick, Enum.Material.Brick)
	P("TowerCap", Vector3.new(7, 1, 7), W / 2 - 3.5, 34.5, D / 2 - 3.5, TRIM, Enum.Material.Concrete)
	P("Siren", Vector3.new(1.6, 1.6, 2.4), -10, y + H + 2.2, 10, Color3.fromRGB(200, 200, 205), Enum.Material.Metal)
	flag(f, (cf * CFrame.new(-W / 2 - 4, 0, -D / 2 - 4)).Position, "Texas", 20)
	flag(f, (cf * CFrame.new(-W / 2 - 4, 0, -D / 2 + 2)).Position, "US", 22)
	-- Apparatus bay: the engine and a rescue truck, gear racks, hose rack, the pole
	fireTruck(f, cf * CFrame.new(-11, y, -6))
	local rescue = framer(cf * CFrame.new(11, y, -8), f)
	rescue("RescueBox", Vector3.new(8, 7, 13), 0, 4.5, 3, WHITE, Enum.Material.SmoothPlastic)
	rescue("RescueCab", Vector3.new(8, 5.6, 6), 0, 3.8, -6.5, Color3.fromRGB(200, 25, 30), Enum.Material.SmoothPlastic)
	rescue("RescueGlass", Vector3.new(7.4, 2.2, 0.2), 0, 5, -9.55, Color3.fromRGB(70, 90, 110), Enum.Material.Glass)
	rescue("RescueStripe", Vector3.new(8.1, 0.8, 13), 0, 4, 3, Color3.fromRGB(200, 25, 30), Enum.Material.SmoothPlastic)
	rescue("RescueLights", Vector3.new(7, 0.5, 0.8), 0, 8.3, -3, Color3.fromRGB(255, 40, 40), Enum.Material.Neon)
	for _, sx in { -1, 1 } do
		for _, wz in { -6, 6 } do
			rescue("Wheel", Vector3.new(1, 3, 3), sx * 3.6, 1.5, wz, DARK, Enum.Material.Rubber, { Shape = Enum.PartType.Cylinder })
		end
	end
	for k = 0, 5 do
		local z = -D / 2 + 6 + k * 3.4
		local rack = framer(cf * CFrame.new(-W / 2 + 1.6, y, z), f)
		rack("GearHook", Vector3.new(0.8, 0.2, 0.2), 0, 7, 0, Color3.fromRGB(160, 160, 165), Enum.Material.Metal)
		rack("TurnoutCoat", Vector3.new(1, 3.4, 2.4), 0.2, 5, 0, Color3.fromRGB(195, 170, 110), Enum.Material.Fabric)
		rack("ReflectiveStripe", Vector3.new(1.05, 0.3, 2.45), 0.2, 4.2, 0, Color3.fromRGB(230, 255, 120), Enum.Material.Neon)
		rack("Helmet", Vector3.new(1.4, 1, 1.6), 0.3, 7.6, 0, if k == 0 then WHITE else Color3.fromRGB(30, 30, 30), Enum.Material.SmoothPlastic)
		rack("Boots", Vector3.new(1.4, 1.6, 2), 0.6, 0.8, 0, Color3.fromRGB(30, 30, 30), Enum.Material.Rubber)
		rack("BootPants", Vector3.new(1.2, 1.4, 1.8), 0.6, 2.2, 0, Color3.fromRGB(195, 170, 110), Enum.Material.Fabric)
	end
	P("HoseRack", Vector3.new(1.4, 6, 8), W / 2 - 1.4, y + 4, -12, Color3.fromRGB(120, 120, 125), Enum.Material.Metal)
	for k = 0, 2 do
		P("RolledHose", Vector3.new(1.2, 2, 2), W / 2 - 1.4, y + 2.4 + k * 2, -12, Color3.fromRGB(220, 200, 150), Enum.Material.Fabric, { Shape = Enum.PartType.Cylinder })
	end
	P("PoleHole", Vector3.new(3, 0.45, 3), 0, y + H + 0.2, 4, Color3.fromRGB(30, 30, 30), Enum.Material.SmoothPlastic)
	pole("FirePole", H, 0.6, cf * CFrame.new(0, y, 4).Position, Color3.fromRGB(225, 225, 230), Enum.Material.Metal, f, { Reflectance = 0.3 })
	P("PoleMat", Vector3.new(4, 0.3, 4), 0, y + 0.35, 4, Color3.fromRGB(40, 40, 44), Enum.Material.Rubber)
	-- Back third: kitchen, lounge and the captain's office
	innerWall(f, cf, -W / 2 + 0.5, 10, W / 2 - 0.5, 10, H, Color3.fromRGB(225, 222, 212), nil, { { x = -12, w = 6, y0 = 0, y1 = 8 }, { x = 10, w = 5, y0 = 0, y1 = 8 } })
	innerWall(f, cf, 4, 10, 4, D / 2 - 0.5, H, Color3.fromRGB(225, 222, 212), nil, { { x = 0, w = 4, y0 = 0, y1 = 8 } })
	counter(f, cf * CFrame.new(-11, y, D / 2 - 2) * CFrame.Angles(0, math.pi, 0), 16, Color3.fromRGB(150, 40, 40))
	P("Stove", Vector3.new(3, 3.8, 2.4), -1.2, y + 1.9, D / 2 - 2, Color3.fromRGB(200, 200, 205), Enum.Material.Metal)
	P("Fridge", Vector3.new(3, 7, 2.6), -W / 2 + 2.2, y + 3.5, D / 2 - 2, Color3.fromRGB(220, 220, 225), Enum.Material.Metal)
	P("ChiliPot", Vector3.new(1.4, 1.2, 1.4), -1.2, y + 4.4, D / 2 - 2, DARK, Enum.Material.Metal)
	P("MessTable", Vector3.new(12, 0.4, 4), -10, y + 2.6, 19, Color3.fromRGB(140, 100, 60), Enum.Material.Wood)
	for k = -2, 2 do
		for _, s in { -1, 1 } do
			chair(f, cf * CFrame.new(-10 + k * 2.4, y, 19 + s * 2.8) * CFrame.Angles(0, if s > 0 then 0 else math.pi, 0), Color3.fromRGB(110, 75, 45))
		end
	end
	couch(f, cf * CFrame.new(-10, y, 12.4) * CFrame.Angles(0, math.pi, 0), Color3.fromRGB(60, 60, 70))
	-- Station dog on her bed
	local dog = framer(cf * CFrame.new(-2, y, 13), f)
	dog("DogBed", Vector3.new(3, 0.5, 2.4), 0, 0.25, 0, Color3.fromRGB(150, 30, 30), Enum.Material.Fabric)
	dog("DogBody", Vector3.new(1.2, 1.1, 2.2), 0, 1, 0, WHITE, Enum.Material.SmoothPlastic)
	dog("DogHead", Vector3.new(0.9, 0.9, 1), 0, 1.6, -1.2, WHITE, Enum.Material.SmoothPlastic)
	dog("DogSpot", Vector3.new(1.25, 0.5, 0.6), 0, 1.3, 0.3, DARK, Enum.Material.SmoothPlastic)
	dog("DogEar", Vector3.new(0.3, 0.6, 0.4), 0.45, 1.8, -1.1, DARK, Enum.Material.SmoothPlastic)
	desk(f, cf * CFrame.new(14, y, 20), Color3.fromRGB(110, 75, 45))
	computer(f, cf * CFrame.new(14, y, 20))
	chair(f, cf * CFrame.new(14, y, 22.5) * CFrame.Angles(0, math.pi, 0), Color3.fromRGB(40, 40, 44))
	local map = P("TownMap", Vector3.new(8, 5, 0.2), 10, y + 7, D / 2 - 0.8, Color3.fromRGB(230, 220, 190), Enum.Material.SmoothPlastic)
	signText(map, Enum.NormalId.Front, "RESPONSE MAP\n" .. string.upper(town.Name), Color3.fromRGB(150, 30, 30))
	-- Chore: wash the engine
	local bucket = P("WashBucket", Vector3.new(1.4, 1.6, 1.4), -16, y + 0.8, -18, Color3.fromRGB(230, 200, 40), Enum.Material.SmoothPlastic)
	P("Sponge", Vector3.new(0.8, 0.4, 0.6), -16, y + 1.8, -18, Color3.fromRGB(240, 220, 80), Enum.Material.Fabric)
	chore(bucket, "Wash the fire engine", town.Name .. " Fire Station", { Key = "Fire", Pay = 120, XP = 40, Events = { "CivicChore" }, Done = "The engine is shining! The captain gives you a nod." })
	ceilingLights(f, cf, W - 6, D - 6, y + H, 14)
	addZone(cf * CFrame.new(0, y + 5, 0), Vector3.new(W - 2, 10, D - 2), "Visit_FireStation", town.Name .. " Fire Station No. 1")
	-- Apron, hydrant, the chief's SUV
	P("Apron", Vector3.new(W, 0.3, 16), 0, 0.15, -D / 2 - 8, Color3.fromRGB(170, 168, 162), Enum.Material.Concrete)
	P("Hydrant", Vector3.new(1, 2, 1), W / 2 + 2, 1, -D / 2 - 2, Color3.fromRGB(200, 35, 35), Enum.Material.Metal)
	parkedCar(f, cf * CFrame.new(W / 2 + 6, 0.3, -D / 2 - 9) * CFrame.Angles(0, math.pi, 0), carSpec("SUV", Vector3.new(7.2, 3, 14.5), Color3.fromRGB(200, 25, 30)))
end

local function policeStation(folder, town, cf)
	local f = folderOf("PoliceStation", folder)
	local P = framer(cf, f)
	local W, D, H = 46, 46, 14
	local stone = Color3.fromRGB(205, 195, 175)
	local blue = Color3.fromRGB(25, 50, 110)
	local win = function(list, axis)
		local out = {}
		for _, v in list do
			local o = { w = 5, y0 = 4, y1 = 10, glass = true }
			o[axis] = v
			table.insert(out, o)
		end
		return out
	end
	local front = win({ -16, -9, 9, 16 }, "x")
	table.insert(front, { x = 0, w = 8, y0 = 0, y1 = 9 })
	local y = shell(f, cf, W, D, H, {
		Wall = stone, WallMat = Enum.Material.Limestone, Inner = Color3.fromRGB(225, 228, 230),
		Floor = Color3.fromRGB(140, 145, 150), FloorMat = Enum.Material.Slate, Roof = Color3.fromRGB(80, 80, 85),
		Front = front, Left = win({ -14, -4, 8 }, "z"), Right = win({ -14, -4, 8 }, "z"), Back = win({ -12, 12 }, "x"),
	})
	P("BlueBand", Vector3.new(W + 0.4, 1.6, D + 0.4), 0, y + H - 1.6, 0, blue, Enum.Material.SmoothPlastic)
	P("Cornice", Vector3.new(W + 1, 1, D + 1), 0, y + H + 1.4, 0, Color3.fromRGB(170, 165, 150), Enum.Material.Concrete)
	P("Awning", Vector3.new(14, 0.6, 5), 0, y + 9.8, -D / 2 - 2.5, blue, Enum.Material.Metal)
	for _, sx in { -6.5, 6.5 } do
		P("AwningPost", Vector3.new(0.5, 9.6, 0.5), sx, y + 4.8, -D / 2 - 4.6, Color3.fromRGB(190, 190, 195), Enum.Material.Metal)
	end
	local name = P("PDSign", Vector3.new(30, 2.4, 0.4), 0, y + 11.8, -D / 2 - 0.7, stone, Enum.Material.SmoothPlastic)
	signText(name, Enum.NormalId.Front, string.upper(town.Name) .. " POLICE DEPARTMENT", blue, Enum.Font.GothamBlack)
	local badge = P("Badge", Vector3.new(0.4, 3, 3), -W / 2 + 4, y + 11.8, -D / 2 - 0.7, GOLD, Enum.Material.Metal, { Shape = Enum.PartType.Cylinder })
	badge.CFrame = cf * CFrame.new(-W / 2 + 3, y + 11.8, -D / 2 - 0.7) * CFrame.Angles(0, math.rad(90), 0)
	P("Antenna", Vector3.new(0.4, 18, 0.4), W / 2 - 4, y + H + 9, D / 2 - 4, Color3.fromRGB(170, 170, 175), Enum.Material.Metal)
	P("AntennaLight", Vector3.new(0.8, 0.8, 0.8), W / 2 - 4, y + H + 18.4, D / 2 - 4, Color3.fromRGB(255, 40, 40), Enum.Material.Neon)
	flag(f, (cf * CFrame.new(-21, 0, -D / 2 - 3)).Position, "US")
	flag(f, (cf * CFrame.new(21, 0, -D / 2 - 3)).Position, "Texas")
	-- Lobby: front desk behind glass, waiting chairs, a wanted board
	innerWall(f, cf, -W / 2 + 0.5, -10, W / 2 - 0.5, -10, H, Color3.fromRGB(225, 228, 230), nil, { { x = 14, w = 5, y0 = 0, y1 = 8 } })
	counter(f, cf * CFrame.new(4, y, -12.5), 18, Color3.fromRGB(70, 80, 95), Color3.fromRGB(60, 60, 66))
	P("SecurityGlass", Vector3.new(18, 5, 0.2), 4, y + 6.4, -13.7, Color3.fromRGB(170, 200, 220), Enum.Material.Glass, { Transparency = 0.6 })
	computer(f, cf * CFrame.new(0, y + 1.2, -11.5) * CFrame.Angles(0, math.pi, 0))
	local bell = P("DeskBell", Vector3.new(0.6, 0.4, 0.6), 8, y + 4.1, -13.2, GOLD, Enum.Material.Metal)
	bell.Name = "DeskBell"
	for k = 0, 4 do
		chair(f, cf * CFrame.new(-18 + k * 2.4, y, -20) * CFrame.Angles(0, math.pi, 0), Color3.fromRGB(40, 60, 110))
	end
	local wanted = bulletin(f, cf * CFrame.new(-W / 2 + 0.8, y + 6, -16) * CFrame.Angles(0, math.rad(90), 0), "MOST WANTED\nHave you seen them?", Color3.fromRGB(150, 110, 70))
	wanted.Name = "WantedBoard"
	plant(f, cf * CFrame.new(-W / 2 + 2.5, y, -D / 2 + 2.5).Position)
	P("SealFloor", Vector3.new(0.2, 4, 4), 0, y + 0.25, -17, blue, Enum.Material.SmoothPlastic, { Shape = Enum.PartType.Cylinder, CFrame = cf * CFrame.new(0, y + 0.24, -17) * CFrame.Angles(0, 0, math.rad(90)) })
	-- Bullpen: six desks with computers, a whiteboard, coffee
	for row = 0, 1 do
		for col = -1, 1 do
			local x, z = col * 9 - 4, -3 + row * 7
			desk(f, cf * CFrame.new(x, y, z), Color3.fromRGB(90, 90, 95), Color3.fromRGB(170, 140, 100))
			computer(f, cf * CFrame.new(x, y, z))
			chair(f, cf * CFrame.new(x, y, z - 2.3) * CFrame.Angles(0, math.pi, 0), Color3.fromRGB(30, 30, 34))
			if rng:NextNumber() < 0.6 then
				P("CaseFile", Vector3.new(1.2, 0.3, 1.6), x + 1.2, y + 2.95, z, Color3.fromRGB(220, 190, 120), Enum.Material.SmoothPlastic)
			end
		end
	end
	local board = P("Whiteboard", Vector3.new(10, 5, 0.2), 4, y + 7, D / 2 - 0.8, WHITE, Enum.Material.SmoothPlastic)
	signText(board, Enum.NormalId.Front, "OPEN CASES\nStolen tractor · Rodeo ticket fraud\nGPU smuggling ring?", Color3.fromRGB(30, 60, 150), Enum.Font.PermanentMarker)
	P("CoffeeTable", Vector3.new(4, 3, 2), -3, y + 1.5, D / 2 - 2, Color3.fromRGB(110, 75, 45), Enum.Material.Wood)
	P("CoffeeMaker", Vector3.new(1.2, 1.6, 1.2), -3, y + 3.8, D / 2 - 2, DARK, Enum.Material.SmoothPlastic)
	P("DonutBox", Vector3.new(1.6, 0.4, 1.6), -1.8, y + 3.2, D / 2 - 2, Color3.fromRGB(240, 130, 180), Enum.Material.SmoothPlastic)
	-- Holding cells along the right wall with bars, benches and a cell door gap
	local cellX = W / 2 - 6
	for k = 0, 1 do
		local cz = 0 + k * 10
		for bz = -4.5, 4.5, 0.9 do
			if not (k == 0 and math.abs(bz) < 1.6) and not (k == 1 and math.abs(bz) < 1.6) then
				P("CellBar", Vector3.new(0.2, H - 0.4, 0.2), cellX - 4.5, y + (H - 0.4) / 2, cz + bz, Color3.fromRGB(90, 90, 95), Enum.Material.Metal)
			end
		end
		P("CellWall", Vector3.new(9, H, 0.6), cellX, y + H / 2, cz + 5, Color3.fromRGB(200, 205, 208), Enum.Material.Concrete)
		P("CellBench", Vector3.new(2, 1.6, 7), W / 2 - 1.8, y + 0.8, cz, Color3.fromRGB(150, 150, 155), Enum.Material.Concrete)
		P("CellToilet", Vector3.new(1.4, 1.6, 1.6), cellX - 2, y + 0.8, cz + 3.6, Color3.fromRGB(200, 200, 205), Enum.Material.Metal)
	end
	P("CellWallFront", Vector3.new(9, H, 0.6), cellX, y + H / 2, -5, Color3.fromRGB(200, 205, 208), Enum.Material.Concrete)
	-- Chief's office in the back-left corner
	innerWall(f, cf, -W / 2 + 0.5, 12, -8, 12, H, Color3.fromRGB(225, 228, 230), nil, { { x = 3, w = 4, y0 = 0, y1 = 8 } })
	innerWall(f, cf, -8, 12, -8, D / 2 - 0.5, H, Color3.fromRGB(225, 228, 230))
	desk(f, cf * CFrame.new(-15, y, 19), Color3.fromRGB(90, 55, 30), Color3.fromRGB(110, 70, 40))
	computer(f, cf * CFrame.new(-15, y, 19))
	chair(f, cf * CFrame.new(-15, y, 21.4) * CFrame.Angles(0, math.pi, 0), Color3.fromRGB(80, 40, 30))
	local plate = P("NamePlate", Vector3.new(2, 0.5, 0.3), -15, y + 3, 17.9, GOLD, Enum.Material.Metal)
	signText(plate, Enum.NormalId.Front, "CHIEF", DARK)
	P("FilingCabinet", Vector3.new(2.4, 5, 2.4), -W / 2 + 2, y + 2.5, 15, Color3.fromRGB(110, 115, 120), Enum.Material.Metal)
	local paperwork = P("Paperwork", Vector3.new(1.6, 1.2, 2), -13.2, y + 3.4, 19, Color3.fromRGB(240, 235, 220), Enum.Material.SmoothPlastic)
	chore(paperwork, "File the paperwork", town.Name .. " Police Dept.", { Key = "Police", Pay = 100, XP = 35, Events = { "CivicChore" }, Done = "Reports filed. The chief owes you one." })
	ceilingLights(f, cf, W - 6, D - 6, y + H, 12, Color3.fromRGB(235, 245, 255))
	addZone(cf * CFrame.new(0, y + 5, 0), Vector3.new(W - 2, 10, D - 2), "Visit_PoliceStation", town.Name .. " Police Department")
	-- Patrol cars out front
	local policeSpec = carSpec("Police", Vector3.new(6.5, 2.3, 13), Color3.fromRGB(245, 245, 245))
	P("Lot", Vector3.new(W + 10, 0.3, 12), 0, 0.15, -D / 2 - 9, Color3.fromRGB(55, 55, 60), Enum.Material.Asphalt)
	parkedCar(f, cf * CFrame.new(-16, 0.3, -D / 2 - 9) * CFrame.Angles(0, math.rad(90), 0), policeSpec)
	parkedCar(f, cf * CFrame.new(16, 0.3, -D / 2 - 9) * CFrame.Angles(0, math.rad(-90), 0), policeSpec)
end

local function apartments(folder, town, cf)
	local f = folderOf("Apartments", folder)
	local P = framer(cf, f)
	local W, D = 76, 34
	local floors = 4
	local fh = 9
	local H = floors * fh
	local wall = town.Wall or Color3.fromRGB(200, 185, 160)
	local trim = town.Trim or WHITE
	-- Ground floor: walk-in lobby in the middle; upper floors solid with balconies
	local front = { { x = 0, w = 8, y0 = 0, y1 = 8 } }
	for _, x in { -32, -22, 22, 32 } do
		table.insert(front, { x = x, w = 5, y0 = 3, y1 = 7.5, glass = true })
	end
	local y = shell(f, cf, W, D, fh, {
		Wall = wall, WallMat = Enum.Material.Brick, Inner = Color3.fromRGB(240, 235, 222),
		Floor = Color3.fromRGB(160, 120, 80), FloorMat = Enum.Material.WoodPlanks, Roof = false,
		Front = front,
	})
	P("Upper", Vector3.new(W, H - fh, D), 0, y + fh + (H - fh) / 2, 0, wall, Enum.Material.Brick)
	P("Parapet", Vector3.new(W + 1, 1.4, D + 1), 0, y + H + 0.7, 0, trim, Enum.Material.Concrete)
	for floor = 1, floors - 1 do
		local fy = y + floor * fh
		P("FloorLine", Vector3.new(W + 0.3, 0.5, D + 0.3), 0, fy, 0, trim, Enum.Material.Concrete)
		for x = -W / 2 + 6, W / 2 - 6, 12 do
			local lit = rng:NextNumber() < 0.4
			P("Window", Vector3.new(4, 4.6, 0.3), x - 2.5, fy + 4.6, -D / 2 - 0.1, if lit then Color3.fromRGB(255, 220, 150) else GLASS, if lit then Enum.Material.Neon else Enum.Material.Glass, { Transparency = if lit then 0.4 else 0.15 })
			P("SlidingDoor", Vector3.new(3.4, 6.6, 0.3), x + 2.6, fy + 3.5, -D / 2 - 0.1, Color3.fromRGB(70, 90, 110), Enum.Material.Glass, { Transparency = 0.1 })
			P("Balcony", Vector3.new(7, 0.5, 4), x + 2.6, fy + 0.25, -D / 2 - 2, trim, Enum.Material.Concrete)
			P("BalconyRail", Vector3.new(7, 0.25, 0.25), x + 2.6, fy + 3.2, -D / 2 - 3.9, DARK, Enum.Material.Metal)
			for bx = -3, 3, 1.5 do
				P("Baluster", Vector3.new(0.15, 2.8, 0.15), x + 2.6 + bx, fy + 1.9, -D / 2 - 3.9, DARK, Enum.Material.Metal)
			end
			local roll = rng:NextNumber()
			if roll < 0.3 then
				ball("BalconyPlant", 1.6, (cf * CFrame.new(x + 4.6, fy + 1.4, -D / 2 - 1.6)).Position, Color3.fromRGB(60, 130, 60), Enum.Material.Grass, f)
			elseif roll < 0.5 then
				P("Grill", Vector3.new(1.4, 1.6, 1.2), x + 0.8, fy + 1.3, -D / 2 - 1.6, DARK, Enum.Material.Metal)
			elseif roll < 0.7 then
				P("Chair", Vector3.new(1.4, 1.4, 1.4), x + 3.5, fy + 1.2, -D / 2 - 1.8, Color3.fromRGB(200, 90, 60), Enum.Material.Fabric)
			elseif roll < 0.8 then
				P("TexasFlag", Vector3.new(3, 2, 0.1), x + 2.6, fy + 2.6, -D / 2 - 4.05, Color3.fromRGB(190, 20, 40), Enum.Material.Fabric)
			end
		end
	end
	-- Lobby inside (between two solid walls): mailboxes, elevators, lounge, front desk, packages
	for _, sx in { -1, 1 } do
		innerWall(f, cf, sx * 16, -D / 2 + 0.5, sx * 16, D / 2 - 0.5, fh, Color3.fromRGB(240, 235, 222))
	end
	P("LobbyRug", Vector3.new(14, 0.06, 10), 0, y + 0.23, -4, Color3.fromRGB(150, 60, 50), Enum.Material.Fabric)
	couch(f, cf * CFrame.new(-8, y, -6) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(70, 90, 110))
	P("CoffeeTable", Vector3.new(4, 1.4, 2.4), -3.5, y + 0.9, -6, Color3.fromRGB(110, 75, 45), Enum.Material.Wood)
	P("Magazines", Vector3.new(1.4, 0.2, 1.8), -3.5, y + 1.7, -6, Color3.fromRGB(230, 80, 80), Enum.Material.SmoothPlastic)
	plant(f, cf * CFrame.new(-14, y, -D / 2 + 2.5).Position, 1.1)
	plant(f, cf * CFrame.new(14, y, -D / 2 + 2.5).Position, 1.1)
	for k = 0, 2 do
		local ex = -7 + k * 7
		P("ElevatorFrame", Vector3.new(5, 8, 0.4), ex, y + 4, D / 2 - 0.8, Color3.fromRGB(180, 180, 185), Enum.Material.Metal)
		P("ElevatorDoor", Vector3.new(4, 7, 0.45), ex, y + 3.5, D / 2 - 0.85, Color3.fromRGB(205, 205, 210), Enum.Material.Metal, { Reflectance = 0.25 })
		P("DoorSeam", Vector3.new(0.1, 7, 0.5), ex, y + 3.5, D / 2 - 0.9, DARK, Enum.Material.Metal)
		local floorLabel = P("FloorIndicator", Vector3.new(1.6, 0.6, 0.2), ex, y + 7.6, D / 2 - 1.05, DARK, Enum.Material.SmoothPlastic)
		signText(floorLabel, Enum.NormalId.Front, tostring(rng:NextInteger(1, 4)), Color3.fromRGB(255, 120, 60), Enum.Font.Arcade)
		P("CallButton", Vector3.new(0.4, 0.6, 0.2), ex + 3, y + 4, D / 2 - 1, Color3.fromRGB(255, 220, 120), Enum.Material.Neon)
	end
	for row = 0, 3 do
		for col = 0, 5 do
			P("Mailbox", Vector3.new(0.2, 1, 1.4), 15.3, y + 2.5 + row * 1.2, -12 + col * 1.6, Color3.fromRGB(190, 170, 110), Enum.Material.Metal)
		end
	end
	local mailCart = P("MailCart", Vector3.new(2.6, 2.4, 1.6), 12, y + 1.2, -8, Color3.fromRGB(70, 90, 140), Enum.Material.Fabric)
	chore(mailCart, "Sort the mail", "The " .. town.Name .. " Flats", { Key = "Apartments", Pay = 40, XP = 20, Events = { "CivicChore" }, Done = "Mail sorted. The tenants love you." })
	counter(f, cf * CFrame.new(8, y, 6), 8, Color3.fromRGB(90, 60, 40))
	for k = 0, 3 do
		P("Package", Vector3.new(1.4, 1 + (k % 2) * 0.6, 1.2), 10 + k * 1.5, y + 0.6, 9.5, Color3.fromRGB(190, 150, 100), Enum.Material.Cardboard)
	end
	local welcome = P("LobbySign", Vector3.new(8, 1.4, 0.2), 0, y + 7.2, D / 2 - 0.75, Color3.fromRGB(30, 30, 35), Enum.Material.SmoothPlastic)
	signText(welcome, Enum.NormalId.Front, "WELCOME HOME", GOLD, Enum.Font.Michroma)
	ceilingLights(f, cf * CFrame.new(0, 0, 0), 28, D - 4, y + fh, 10)
	addZone(cf * CFrame.new(0, y + 4, 0), Vector3.new(30, 8, D - 2), "Visit_Apartments", "The " .. town.Name .. " Flats")
	-- Entry awning, name, rooftop, parking, dumpster
	P("EntryAwning", Vector3.new(12, 0.6, 6), 0, y + 8.6, -D / 2 - 3, Color3.fromRGB(40, 70, 60), Enum.Material.Fabric)
	local name = P("AptSign", Vector3.new(18, 2.2, 0.4), 0, y + H - 3, -D / 2 - 0.3, Color3.fromRGB(30, 30, 35), Enum.Material.SmoothPlastic)
	signText(name, Enum.NormalId.Front, "THE " .. string.upper(town.Name) .. " FLATS", Color3.fromRGB(255, 220, 140), Enum.Font.Michroma)
	for k = 0, 3 do
		P("RoofAC", Vector3.new(4, 2.4, 3), -W / 2 + 10 + k * 18, y + H + 1.2, 6, Color3.fromRGB(170, 170, 175), Enum.Material.Metal)
	end
	P("Dumpster", Vector3.new(6, 4, 3.6), W / 2 + 4, 2, 10, Color3.fromRGB(40, 90, 60), Enum.Material.Metal)
	parkingLot(f, cf * CFrame.new(0, 0, -D / 2 - 15), 60, 18, 4)
end

local function courtAndPlayground(folder, town, cf)
	local f = folderOf("CourtAndPlayground", folder)
	local P = framer(cf, f)
	-- Basketball court
	P("Court", Vector3.new(30, 0.3, 30), -12, 0.15, 0, Color3.fromRGB(60, 100, 160), Enum.Material.Concrete)
	P("CourtInner", Vector3.new(26, 0.32, 26), -12, 0.16, 0, Color3.fromRGB(190, 90, 50), Enum.Material.Concrete)
	P("CenterLine", Vector3.new(26, 0.34, 0.3), -12, 0.17, 0, WHITE, Enum.Material.SmoothPlastic)
	for _, s in { -1, 1 } do
		P("Key", Vector3.new(6, 0.34, 7), -12, 0.17, s * 9.5, Color3.fromRGB(220, 220, 215), Enum.Material.SmoothPlastic)
		P("HoopPole", Vector3.new(0.5, 10, 0.5), -12, 5, s * 14.2, DARK, Enum.Material.Metal)
		P("Backboard", Vector3.new(5, 3.4, 0.3), -12, 10.5, s * 13.6, WHITE, Enum.Material.SmoothPlastic)
		P("Rim", Vector3.new(1.8, 0.15, 1.8), -12, 9.4, s * 12.6, Color3.fromRGB(230, 100, 30), Enum.Material.Metal)
	end
	ball("Basketball", 1.2, cf * CFrame.new(-10, 0.9, 3).Position, Color3.fromRGB(220, 110, 40), Enum.Material.Rubber, f)
	for _, s in { -1, 1 } do
		P("CourtFence", Vector3.new(30, 8, 0.2), -12, 4, s * 15.2, Color3.fromRGB(140, 140, 145), Enum.Material.DiamondPlate, { Transparency = 0.6 })
	end
	-- Playground: slide, swings, climbing frame on wood chips
	P("WoodChips", Vector3.new(22, 0.3, 30), 15, 0.15, 0, Color3.fromRGB(150, 110, 70), Enum.Material.Ground)
	P("SlideTower", Vector3.new(4, 6, 4), 12, 3, -8, Color3.fromRGB(240, 200, 40), Enum.Material.SmoothPlastic)
	P("SlideRoof", Vector3.new(5, 0.6, 5), 12, 8, -8, Color3.fromRGB(220, 40, 40), Enum.Material.SmoothPlastic)
	for _, x in { 10.3, 13.7 } do
		P("RoofPost", Vector3.new(0.3, 2, 0.3), x, 7, -9.7, Color3.fromRGB(220, 40, 40), Enum.Material.SmoothPlastic)
	end
	P("Slide", Vector3.new(2.4, 0.3, 9), 12, 3, -1.5, Color3.fromRGB(40, 140, 220), Enum.Material.SmoothPlastic, { CFrame = cf * CFrame.new(12, 3.2, -1.8) * CFrame.Angles(math.rad(-35), 0, 0) })
	P("SwingBeam", Vector3.new(12, 0.5, 0.5), 18, 8, 6, Color3.fromRGB(40, 140, 220), Enum.Material.Metal)
	for _, x in { 12.2, 23.8 } do
		for _, dz in { -1.5, 1.5 } do
			P("SwingLeg", Vector3.new(0.4, 8.2, 0.4), x, 4, 6 + dz, Color3.fromRGB(40, 140, 220), Enum.Material.Metal, { CFrame = cf * CFrame.new(x, 4, 6 + dz) * CFrame.Angles(-dz * 0.12, 0, 0) })
		end
	end
	for k = 0, 2 do
		local x = 15 + k * 3
		P("Chain", Vector3.new(0.1, 5.4, 0.1), x - 0.6, 5.2, 6, Color3.fromRGB(160, 160, 165), Enum.Material.Metal)
		P("Chain", Vector3.new(0.1, 5.4, 0.1), x + 0.6, 5.2, 6, Color3.fromRGB(160, 160, 165), Enum.Material.Metal)
		P("SwingSeat", Vector3.new(1.6, 0.2, 0.8), x, 2.5, 6, DARK, Enum.Material.Rubber)
	end
	for _, s in { -1, 1 } do
		bench(f, cf * CFrame.new(15 + s * 6, 0, 13.5) * CFrame.Angles(0, math.pi, 0))
	end
end

local function buildCivic(root, town)
	local folder = folderOf("CivicWay_" .. town.Id, root)
	local function at(x, z, dx, dz, y)
		return TownData.CFrameAt(town, x, z, dx or 0, dz or 1, y)
	end
	-- The two Civic Way lanes linking the cross streets
	for _, lx in { 178, -178 } do
		part("CivicLane", Vector3.new(20, 0.4, 180), at(lx, -45), ASPHALT, Enum.Material.Asphalt, folder)
		for z = -125, 35, 16 do
			part("LaneDash", Vector3.new(0.4, 0.05, 7), at(lx, z, 0, 1, 0.225), YELLOW, Enum.Material.SmoothPlastic, folder, { CanCollide = false })
		end
		for _, side in { -1, 1 } do
			part("Sidewalk", Vector3.new(6, GROUND, 170), at(lx + side * 13, -45, 0, 1, GROUND / 2), SIDEWALK, Enum.Material.Concrete, folder)
			for z = -115, 25, 35 do
				-- Lamps along the lane
				local base = at(lx + side * 11, z, -side, 0, GROUND)
				part("LampPole", Vector3.new(0.5, 13, 0.5), base * CFrame.new(0, 6.5, 0), Color3.fromRGB(50, 50, 56), Enum.Material.Metal, folder)
				local head = part("LampHead", Vector3.new(1.4, 0.5, 2), base * CFrame.new(0, 12.8, -1.5), Color3.fromRGB(255, 235, 180), Enum.Material.Neon, folder)
				local light = Instance.new("SpotLight")
				light.Face = Enum.NormalId.Bottom
				light.Range = 28
				light.Brightness = 1.2
				light.Angle = 100
				light.Parent = head
			end
		end
		local signPost = at(lx + 11, -128, 0, 1, GROUND)
		part("SignPole", Vector3.new(0.3, 9, 0.3), signPost * CFrame.new(0, 4.5, 0), Color3.fromRGB(150, 150, 155), Enum.Material.Metal, folder)
		local street = part("StreetSign", Vector3.new(6, 1.2, 0.2), signPost * CFrame.new(0, 8.8, 0), Color3.fromRGB(30, 110, 60), Enum.Material.SmoothPlastic, folder)
		signText(street, Enum.NormalId.Front, "CIVIC WAY", WHITE)
		signText(street, Enum.NormalId.Back, "CIVIC WAY", WHITE)
	end
	local builders = {
		{ school, at(250, -45, -1, 0) },
		{ fireStation, at(125, -71, 1, 0) },
		{ church, at(122, -20, 1, 0) },
		{ apartments, at(-240, -48, 1, 0) },
		{ policeStation, at(-127, -71, -1, 0) },
		{ courtAndPlayground, at(-112, -20, -1, 0) },
	}
	for _, entry in builders do
		local ok, err = pcall(entry[1], folder, town, entry[2])
		if not ok then
			warn("[CountryService] civic building failed:", town.Id, err)
		end
	end
end

----------------------------------------------------------------------
-- Countryside places
----------------------------------------------------------------------
local placed = {}
local function isFree(center, radius)
	for _, p in placed do
		if (p.Center - center).Magnitude < p.Radius + radius + 25 then
			return false
		end
	end
	for k = 0, 8 do
		local probe = center
		if k > 0 then
			local angle = k / 8 * math.pi * 2
			probe = center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * radius
		end
		if math.abs(probe.X) < 1080 and math.abs(probe.Z) < 1080 then
			return false
		end
		if math.abs(probe.X) > 2980 or math.abs(probe.Z) > 2980 then
			return false
		end
		if TownData.GetTownAt(probe) or TownData.IsReserved(probe) then
			return false
		end
		for _, town in TownData.Towns do
			local offset = probe - town.Center
			if math.abs(offset:Dot(town.Side)) < 80 and offset:Dot(town.Axis) < 0 and probe.Magnitude > 900 then
				return false -- near a town highway
			end
		end
	end
	return true
end

local function findSpot(radius)
	for _ = 1, 400 do
		local center = Vector3.new(rng:NextNumber(-2900, 2900), 0, rng:NextNumber(-2900, 2900))
		if isFree(center, radius) then
			table.insert(placed, { Center = center, Radius = radius })
			return center
		end
	end
	return nil
end

local function fenceLine(folder, a, b, color)
	local length = (b - a).Magnitude
	local dir = (b - a).Unit
	local posts = math.max(1, math.floor(length / 9))
	for k = 0, posts do
		local p = a + dir * (length * k / posts)
		part("FencePost", Vector3.new(0.6, 4.4, 0.6), p + Vector3.new(0, 2.2, 0), color, Enum.Material.Wood, folder)
	end
	for _, y in { 1.6, 3.4 } do
		beam("FenceRail", a + Vector3.new(0, y, 0), b + Vector3.new(0, y, 0), 0.3, color, Enum.Material.Wood, folder)
	end
end

local function cow(folder, cf)
	local P = framer(cf, folder)
	local kind = rng:NextInteger(1, 3)
	local base = ({ WHITE, Color3.fromRGB(110, 70, 40), Color3.fromRGB(170, 110, 60) })[kind]
	P("CowBody", Vector3.new(2.8, 2.6, 5), 0, 3.2, 0, base, Enum.Material.SmoothPlastic)
	P("CowNeck", Vector3.new(1.6, 1.6, 1.4), 0, 3.7, -2.8, base, Enum.Material.SmoothPlastic)
	P("CowHead", Vector3.new(1.5, 1.6, 1.9), 0, 3.6, -3.9, base, Enum.Material.SmoothPlastic)
	P("CowSnout", Vector3.new(1.3, 0.8, 0.5), 0, 3.1, -4.9, Color3.fromRGB(230, 170, 160), Enum.Material.SmoothPlastic)
	for _, sx in { -1, 1 } do
		-- Texas longhorns: long, curving out and up
		P("Horn", Vector3.new(2.2, 0.28, 0.28), sx * 1.7, 4.5, -3.6, Color3.fromRGB(235, 225, 200), Enum.Material.SmoothPlastic, { CFrame = cf * CFrame.new(sx * 1.7, 4.5, -3.6) * CFrame.Angles(0, 0, sx * math.rad(-15)) })
		P("HornTip", Vector3.new(0.8, 0.22, 0.22), sx * 3, 5, -3.6, Color3.fromRGB(80, 70, 60), Enum.Material.SmoothPlastic, { CFrame = cf * CFrame.new(sx * 2.95, 5, -3.6) * CFrame.Angles(0, 0, sx * math.rad(-50)) })
		P("Ear", Vector3.new(0.6, 0.3, 0.4), sx * 0.9, 4.1, -3.4, base, Enum.Material.SmoothPlastic)
		P("Eye", Vector3.new(0.2, 0.25, 0.25), sx * 0.76, 3.9, -4.4, DARK, Enum.Material.SmoothPlastic)
		for _, sz in { -1.8, 1.8 } do
			P("CowLeg", Vector3.new(0.65, 2, 0.65), sx * 0.9, 1, sz, base, Enum.Material.SmoothPlastic)
			P("Hoof", Vector3.new(0.7, 0.3, 0.7), sx * 0.9, 0.15, sz, DARK, Enum.Material.SmoothPlastic)
		end
	end
	if kind == 1 then
		P("CowSpot", Vector3.new(2.85, 1.3, 1.6), 0, 3.5, 0.8, DARK, Enum.Material.SmoothPlastic)
		P("CowSpot", Vector3.new(2.85, 1, 1.1), 0, 2.8, -1.4, DARK, Enum.Material.SmoothPlastic)
	end
	P("Udder", Vector3.new(1, 0.6, 1), 0, 1.7, 1.2, Color3.fromRGB(235, 175, 170), Enum.Material.SmoothPlastic)
	P("CowTail", Vector3.new(0.2, 2, 0.2), 0, 2.9, 2.6, base, Enum.Material.SmoothPlastic)
	P("TailTuft", Vector3.new(0.5, 0.6, 0.5), 0, 1.8, 2.6, DARK, Enum.Material.Fabric)
end

local HORSE_COLORS = { Color3.fromRGB(120, 70, 35), Color3.fromRGB(40, 30, 25), Color3.fromRGB(220, 215, 205), Color3.fromRGB(210, 165, 90), Color3.fromRGB(150, 90, 55) }
local function horse(folder, cf, saddled)
	local P = framer(cf, folder)
	local coat = HORSE_COLORS[rng:NextInteger(1, #HORSE_COLORS)]
	local dark = coat:Lerp(Color3.new(0, 0, 0), 0.55)
	P("HorseBody", Vector3.new(2.4, 2.6, 5.6), 0, 4.6, 0, coat, Enum.Material.SmoothPlastic)
	P("Chest", Vector3.new(2.3, 2.3, 1.2), 0, 4.5, -2.9, coat, Enum.Material.SmoothPlastic)
	P("Neck", Vector3.new(1.3, 3.4, 1.6), 0, 6.4, -3.4, coat, Enum.Material.SmoothPlastic, { CFrame = cf * CFrame.new(0, 6.4, -3.4) * CFrame.Angles(math.rad(-30), 0, 0) })
	P("Head", Vector3.new(1.2, 1.3, 2.8), 0, 7.6, -4.9, coat, Enum.Material.SmoothPlastic, { CFrame = cf * CFrame.new(0, 7.5, -4.9) * CFrame.Angles(math.rad(25), 0, 0) })
	P("Muzzle", Vector3.new(1.1, 1, 0.8), 0, 6.8, -6.1, dark, Enum.Material.SmoothPlastic)
	P("Mane", Vector3.new(0.4, 3.4, 1), 0, 7, -3, dark, Enum.Material.Fabric, { CFrame = cf * CFrame.new(0, 6.9, -2.9) * CFrame.Angles(math.rad(-30), 0, 0) })
	for _, sx in { -0.4, 0.4 } do
		P("HorseEar", Vector3.new(0.25, 0.7, 0.3), sx, 8.6, -4.2, coat, Enum.Material.SmoothPlastic)
		P("HorseEye", Vector3.new(0.2, 0.25, 0.25), sx * 1.5, 7.8, -5.2, DARK, Enum.Material.SmoothPlastic)
	end
	for _, sx in { -0.75, 0.75 } do
		for _, sz in { -2.2, 2.2 } do
			P("HorseLeg", Vector3.new(0.55, 3.4, 0.6), sx, 1.9, sz, coat, Enum.Material.SmoothPlastic)
			P("HorseHoof", Vector3.new(0.6, 0.4, 0.7), sx, 0.2, sz, dark, Enum.Material.SmoothPlastic)
		end
	end
	P("HorseTail", Vector3.new(0.5, 3, 0.7), 0, 4.4, 3.1, dark, Enum.Material.Fabric, { CFrame = cf * CFrame.new(0, 4.4, 3.2) * CFrame.Angles(math.rad(15), 0, 0) })
	if saddled then
		P("SaddleBlanket", Vector3.new(2.6, 0.2, 2.4), 0, 5.95, -0.4, Color3.fromRGB(170, 40, 40), Enum.Material.Fabric)
		P("Saddle", Vector3.new(1.8, 0.6, 1.8), 0, 6.3, -0.4, Color3.fromRGB(110, 65, 35), Enum.Material.Fabric)
		P("SaddleHorn", Vector3.new(0.3, 0.6, 0.3), 0, 6.8, -1.2, Color3.fromRGB(110, 65, 35), Enum.Material.Fabric)
		for _, sx in { -1.25, 1.25 } do
			P("Stirrup", Vector3.new(0.15, 2, 0.5), sx, 5.2, -0.4, Color3.fromRGB(90, 55, 30), Enum.Material.Fabric)
		end
	end
end

local function chicken(folder, cf)
	local P = framer(cf, folder)
	local feathers = if rng:NextNumber() < 0.5 then WHITE else Color3.fromRGB(170, 100, 50)
	P("ChickenBody", Vector3.new(1, 1, 1.3), 0, 0.9, 0, feathers, Enum.Material.SmoothPlastic, { Shape = Enum.PartType.Ball })
	P("ChickenHead", Vector3.new(0.6, 0.6, 0.6), 0, 1.6, -0.5, feathers, Enum.Material.SmoothPlastic, { Shape = Enum.PartType.Ball })
	P("Comb", Vector3.new(0.12, 0.3, 0.4), 0, 2, -0.5, Color3.fromRGB(220, 30, 30), Enum.Material.SmoothPlastic)
	P("Beak", Vector3.new(0.2, 0.15, 0.3), 0, 1.6, -0.9, Color3.fromRGB(240, 180, 40), Enum.Material.SmoothPlastic)
	P("ChickenTail", Vector3.new(0.2, 0.6, 0.4), 0, 1.3, 0.6, feathers, Enum.Material.SmoothPlastic)
	for _, sx in { -0.2, 0.2 } do
		P("ChickenLeg", Vector3.new(0.1, 0.5, 0.1), sx, 0.25, 0, Color3.fromRGB(240, 180, 40), Enum.Material.SmoothPlastic)
	end
end

local function lantern(folder, position)
	part("LanternHook", Vector3.new(0.15, 2, 0.15), position + Vector3.new(0, 1.4, 0), DARK, Enum.Material.Metal, folder)
	local glow = part("Lantern", Vector3.new(0.8, 1.1, 0.8), position, Color3.fromRGB(255, 200, 110), Enum.Material.Neon, folder, { CanCollide = false })
	local light = Instance.new("PointLight")
	light.Range = 16
	light.Brightness = 0.9
	light.Color = Color3.fromRGB(255, 200, 130)
	light.Parent = glow
end

-- A walk-in horse barn: aisle, eight stalls with horses, a hay loft with a ladder, tack and feed
local function barn(folder, cf, ranchName)
	local f = folderOf("Barn", folder)
	local P = framer(cf, f)
	local red = Color3.fromRGB(160, 40, 35)
	local W, D, H = 36, 50, 16
	local side = { { z = -15, w = 3, y0 = 10, y1 = 13, glass = true }, { z = 0, w = 3, y0 = 10, y1 = 13, glass = true }, { z = 15, w = 3, y0 = 10, y1 = 13, glass = true } }
	local y = shell(f, cf, W, D, H, {
		Wall = red, WallMat = Enum.Material.WoodPlanks, Inner = Color3.fromRGB(150, 110, 75), InnerMat = Enum.Material.WoodPlanks,
		Floor = Color3.fromRGB(140, 110, 75), FloorMat = Enum.Material.Ground, Roof = false, Ceiling = Color3.fromRGB(120, 85, 55),
		Front = { { x = 0, w = 12, y0 = 0, y1 = 12 } }, Back = { { x = 0, w = 12, y0 = 0, y1 = 12 } },
		Left = side, Right = side,
	})
	-- Gambrel roof
	for _, s in { -1, 1 } do
		part("RoofLow", Vector3.new(9, 0.8, D + 2), cf * CFrame.new(s * (W / 2 - 2.2), y + H + 3.3, 0) * CFrame.Angles(0, 0, -s * math.rad(60)), Color3.fromRGB(85, 85, 90), Enum.Material.CorrodedMetal, f)
		part("RoofHigh", Vector3.new(11.5, 0.8, D + 2), cf * CFrame.new(s * 5.2, y + H + 8, 0) * CFrame.Angles(0, 0, -s * math.rad(22)), Color3.fromRGB(85, 85, 90), Enum.Material.CorrodedMetal, f)
	end
	for _, ez in { -D / 2 - 0.05, D / 2 + 0.05 } do
		P("GableEnd", Vector3.new(W - 4, 4.5, 0.4), 0, y + H + 2.25, ez, red, Enum.Material.WoodPlanks)
		P("GableTop", Vector3.new(W - 14, 4, 0.4), 0, y + H + 6.2, ez, red, Enum.Material.WoodPlanks)
		P("HayDoor", Vector3.new(4, 4, 0.5), 0, y + H + 2.4, ez, Color3.fromRGB(60, 40, 30), Enum.Material.Wood)
		P("PulleyBeam", Vector3.new(0.6, 0.6, 4), 0, y + H + 6.6, ez + (if ez < 0 then -2 else 2), Color3.fromRGB(90, 60, 40), Enum.Material.Wood)
	end
	-- White X trim on the big doors (slid open to the sides)
	for _, ez in { -D / 2 - 0.6, D / 2 + 0.6 } do
		for _, sx in { -1, 1 } do
			local dx = sx * 12
			P("SlidingDoor", Vector3.new(11, 12, 0.4), dx, y + 6, ez, red:Lerp(Color3.new(0, 0, 0), 0.12), Enum.Material.WoodPlanks)
			P("DoorX", Vector3.new(0.6, 15, 0.2), dx, y + 6, ez + (if ez < 0 then -0.25 else 0.25), WHITE, Enum.Material.Wood, { CFrame = cf * CFrame.new(dx, y + 6, ez + (if ez < 0 then -0.25 else 0.25)) * CFrame.Angles(0, 0, math.rad(42)) })
			P("DoorX", Vector3.new(0.6, 15, 0.2), dx, y + 6, ez + (if ez < 0 then -0.25 else 0.25), WHITE, Enum.Material.Wood, { CFrame = cf * CFrame.new(dx, y + 6, ez + (if ez < 0 then -0.25 else 0.25)) * CFrame.Angles(0, 0, math.rad(-42)) })
		end
		P("DoorTrack", Vector3.new(36, 0.4, 0.4), 0, y + 12.4, ez, DARK, Enum.Material.Metal)
	end
	local sign = P("BarnSign", Vector3.new(14, 2.2, 0.3), 0, y + 14, -D / 2 - 0.7, Color3.fromRGB(240, 235, 220), Enum.Material.Wood)
	signText(sign, Enum.NormalId.Front, string.upper(ranchName), Color3.fromRGB(140, 30, 30), Enum.Font.Bangers)
	-- Aisle and eight stalls
	P("Aisle", Vector3.new(10, 0.1, D - 2), 0, y + 0.25, 0, Color3.fromRGB(170, 150, 110), Enum.Material.Concrete)
	local stallWood = Color3.fromRGB(130, 90, 55)
	local horses = 0
	for _, sx in { -1, 1 } do
		for k = 0, 3 do
			local z0 = -20 + k * 10
			local zc = z0 + 5
			P("StallStraw", Vector3.new(11, 0.15, 9.6), sx * 11.5, y + 0.28, zc, Color3.fromRGB(220, 195, 120), Enum.Material.Fabric)
			if k == 0 then
				P("StallDivider", Vector3.new(11, 5, 0.4), sx * 11.5, y + 2.5, z0, stallWood, Enum.Material.WoodPlanks)
			end
			P("StallDivider", Vector3.new(11, 5, 0.4), sx * 11.5, y + 2.5, z0 + 10, stallWood, Enum.Material.WoodPlanks)
			P("DividerBars", Vector3.new(11, 2, 0.15), sx * 11.5, y + 6, z0 + 10, DARK, Enum.Material.Metal, { Transparency = 0.5 })
			for _, gz in { z0 + 1.6, z0 + 8.4 } do
				P("StallFront", Vector3.new(0.4, 4.5, 3.2), sx * 6, y + 2.25, gz, stallWood, Enum.Material.WoodPlanks)
			end
			P("StallGate", Vector3.new(0.3, 4, 3.6), sx * 6.2, y + 2.2, zc, Color3.fromRGB(90, 60, 35), Enum.Material.Wood, { CFrame = cf * CFrame.new(sx * 7.6, y + 2.2, zc - 1.4) * CFrame.Angles(0, sx * math.rad(55), 0) })
			local plate = P("NamePlate", Vector3.new(0.2, 0.8, 2.6), sx * 5.75, y + 5.2, zc, Color3.fromRGB(240, 235, 220), Enum.Material.Wood)
			local names = { "Blaze", "Pecos", "Dusty", "Bandit", "Rosie", "Comet", "Biscuit", "Tex" }
			signText(plate, if sx < 0 then Enum.NormalId.Right else Enum.NormalId.Left, names[(k + (sx + 1) * 2) % #names + 1], Color3.fromRGB(60, 40, 30), Enum.Font.Bangers)
			P("WaterBucket", Vector3.new(1.2, 1.2, 1.2), sx * 16.4, y + 3.6, zc + 3.5, Color3.fromRGB(180, 180, 185), Enum.Material.Metal)
			P("HayRack", Vector3.new(0.8, 1.6, 2.6), sx * 16.6, y + 4.4, zc - 2.5, Color3.fromRGB(200, 175, 100), Enum.Material.Fabric)
			if rng:NextNumber() < 0.7 then
				horse(f, cf * CFrame.new(sx * 12, y + 0.2, zc) * CFrame.Angles(0, sx * math.rad(-90), 0), false)
				horses += 1
			end
		end
	end
	-- Hay loft over the left stalls, with a ladder and bales
	P("Loft", Vector3.new(12, 0.6, 42), -12, y + 9.6, 0, Color3.fromRGB(140, 100, 65), Enum.Material.WoodPlanks)
	P("LoftRail", Vector3.new(0.3, 0.3, 42), -6.2, y + 12.6, 0, stallWood, Enum.Material.Wood)
	for z = -20, 20, 5 do
		P("LoftPost", Vector3.new(0.5, 9.6, 0.5), -6.2, y + 4.8, z, stallWood, Enum.Material.Wood)
	end
	local ladder = Instance.new("TrussPart")
	ladder.Name = "LoftLadder"
	ladder.Anchored = true
	ladder.Size = Vector3.new(2, 12, 2)
	ladder.CFrame = cf * CFrame.new(-7, y + 6, -22.6)
	ladder.Color = stallWood
	ladder.Material = Enum.Material.Wood
	ladder.Parent = f
	partCount += 1
	P("LoftFloorFront", Vector3.new(6, 0.6, 3.5), -12, y + 9.6, -22.5, Color3.fromRGB(140, 100, 65), Enum.Material.WoodPlanks)
	for k = 0, 9 do
		P("LoftBale", Vector3.new(3, 2, 4), -14 + (k % 2) * 4, y + 10.9 + math.floor(k / 6) * 2, -16 + (k % 5) * 7, Color3.fromRGB(220, 190, 110), Enum.Material.Fabric)
	end
	-- Tack corner (saddles, bridles, ropes) and feed corner
	for k = 0, 2 do
		local x = -16 + k * 3.4
		P("SaddleRack", Vector3.new(0.4, 0.4, 2.4), x, y + 3.6, -23.2, Color3.fromRGB(90, 60, 40), Enum.Material.Wood)
		P("Saddle", Vector3.new(2, 1.4, 2.2), x, y + 4.4, -23.6, Color3.fromRGB(120 - k * 15, 70, 35), Enum.Material.Fabric)
		P("SaddleHorn", Vector3.new(0.4, 0.7, 0.4), x, y + 5.3, -23, Color3.fromRGB(100, 60, 30), Enum.Material.Fabric)
		P("Rope", Vector3.new(0.3, 1.6, 1.6), x, y + 8, -24.2, Color3.fromRGB(200, 180, 130), Enum.Material.Fabric, { Shape = Enum.PartType.Cylinder, CFrame = cf * CFrame.new(x, y + 8, -24.2) * CFrame.Angles(0, math.rad(90), 0) })
	end
	P("Horseshoe", Vector3.new(0.2, 1.4, 1.2), 0, y + 13.4, -24.4, Color3.fromRGB(150, 150, 155), Enum.Material.Metal)
	local feedBin = P("FeedBin", Vector3.new(4, 3, 2.4), 14, y + 1.5, -22.8, Color3.fromRGB(110, 75, 45), Enum.Material.WoodPlanks)
	P("FeedSacks", Vector3.new(2.4, 1.2, 1.6), 10, y + 0.6, -23, Color3.fromRGB(200, 180, 140), Enum.Material.Fabric)
	P("FeedSacks", Vector3.new(2.4, 1.2, 1.6), 10, y + 1.8, -23, Color3.fromRGB(190, 170, 130), Enum.Material.Fabric)
	chore(feedBin, "Feed the horses", ranchName, { Key = "RanchFeed", Pay = 80, XP = 30, Events = { "RanchChore" }, Done = "The horses are happy and fed!" })
	local fork = P("Pitchfork", Vector3.new(0.2, 6, 0.2), 16.8, y + 3, -18, Color3.fromRGB(130, 95, 60), Enum.Material.Wood, { CFrame = cf * CFrame.new(16.8, y + 3, -21) * CFrame.Angles(math.rad(10), 0, 0) })
	P("Wheelbarrow", Vector3.new(2.4, 1.4, 3.4), 3, y + 1.4, -20, Color3.fromRGB(60, 110, 60), Enum.Material.Metal)
	chore(fork, "Muck the stalls", ranchName, { Key = "RanchMuck", Pay = 60, XP = 25, Events = { "RanchChore" }, Done = "Stalls cleaned. Dirty work, honest pay." })
	for z = -18, 18, 12 do
		lantern(f, (cf * CFrame.new(0, y + H - 2.6, z)).Position)
	end
	addZone(cf * CFrame.new(0, y + 5, 0), Vector3.new(W - 2, 10, D - 2), "VisitBarn", ranchName .. " Barn")
end

-- A walk-in farmhouse: porch, living room with a stone fireplace, kitchen, bedroom
local function farmhouse(folder, cf, ranchName)
	local f = folderOf("Farmhouse", folder)
	local P = framer(cf, f)
	local W, D, H = 36, 28, 11
	local siding = Color3.fromRGB(240, 235, 220)
	local y = shell(f, cf, W, D, H, {
		Wall = siding, WallMat = Enum.Material.WoodPlanks, Inner = Color3.fromRGB(230, 215, 185),
		Floor = Color3.fromRGB(140, 95, 60), FloorMat = Enum.Material.WoodPlanks, Roof = false, Ceiling = Color3.fromRGB(245, 240, 230),
		Front = { { x = -6, w = 5, y0 = 0, y1 = 8 }, { x = -14, w = 4, y0 = 3, y1 = 8, glass = true }, { x = 7, w = 4, y0 = 3, y1 = 8, glass = true }, { x = 13, w = 4, y0 = 3, y1 = 8, glass = true } },
		Back = { { x = 11, w = 5, y0 = 4, y1 = 8, glass = true }, { x = -8, w = 4, y0 = 3, y1 = 8, glass = true } },
		Left = { { z = 9, w = 4, y0 = 3, y1 = 8, glass = true } },
		Right = { { z = -7, w = 4, y0 = 3, y1 = 8, glass = true }, { z = 7, w = 4, y0 = 3, y1 = 8, glass = true } },
	})
	-- Pitched roof and a stone chimney
	local angle = math.rad(28)
	local rise = (D / 2) * math.tan(angle)
	local slab = (D / 2 + 1.5) / math.cos(angle)
	for _, s in { -1, 1 } do
		part("Roof", Vector3.new(W + 2, 0.8, slab), cf * CFrame.new(0, y + H + rise / 2, s * D / 4) * CFrame.Angles(s * angle, 0, 0), Color3.fromRGB(90, 60, 50), Enum.Material.Slate, f)
	end
	for _, ex in { -W / 2 + 0.3, W / 2 - 0.3 } do
		for k = 0, 4 do
			P("Gable", Vector3.new(0.6, rise / 5, D * (1 - (k + 0.5) / 5)), ex, y + H + rise / 10 + k * rise / 5, 0, siding, Enum.Material.WoodPlanks)
		end
	end
	P("Chimney", Vector3.new(4, H + rise + 4, 4), -W / 2 - 1.4, y + (H + rise + 4) / 2, 0, Color3.fromRGB(140, 125, 110), Enum.Material.Cobblestone)
	-- Front porch with posts, rockers and a swing
	P("Porch", Vector3.new(W + 2, 0.6, 7), 0, y - 0.1, -D / 2 - 3.5, Color3.fromRGB(150, 110, 70), Enum.Material.WoodPlanks)
	P("PorchRoof", Vector3.new(W + 2, 0.5, 8), 0, y + 9, -D / 2 - 3.6, Color3.fromRGB(90, 60, 50), Enum.Material.Slate)
	for x = -W / 2, W / 2, 9 do
		P("PorchPost", Vector3.new(0.6, 9, 0.6), x, y + 4.5, -D / 2 - 6.8, WHITE, Enum.Material.Wood)
	end
	P("PorchRail", Vector3.new(W, 0.3, 0.3), 0, y + 3, -D / 2 - 6.8, WHITE, Enum.Material.Wood)
	for _, x in { -14, 10 } do
		chair(f, cf * CFrame.new(x, y, -D / 2 - 3.5) * CFrame.Angles(0, math.pi, 0), Color3.fromRGB(120, 85, 55))
	end
	P("PorchSwing", Vector3.new(6, 0.4, 2), 14, y + 2.4, -D / 2 - 4, WOOD, Enum.Material.Wood)
	P("SwingBack", Vector3.new(6, 1.6, 0.3), 14, y + 3.3, -D / 2 - 3.1, WOOD, Enum.Material.Wood)
	for _, sx in { -2.8, 2.8 } do
		P("SwingChain", Vector3.new(0.1, 6.4, 0.1), 14 + sx, y + 5.8, -D / 2 - 4, Color3.fromRGB(150, 150, 155), Enum.Material.Metal)
	end
	P("WelcomeMat", Vector3.new(4, 0.06, 2.4), -6, y + 0.23, -D / 2 - 1.6, Color3.fromRGB(120, 80, 50), Enum.Material.Fabric)
	P("DoorFrame", Vector3.new(6, 0.5, 1.4), -6, y + 8.2, -D / 2, WHITE, Enum.Material.Wood)
	-- Interior walls: living room on the left, bedroom front-right, kitchen back-right
	innerWall(f, cf, 4, -D / 2 + 0.5, 4, D / 2 - 0.5, H, Color3.fromRGB(230, 215, 185), nil, { { x = -7, w = 4, y0 = 0, y1 = 8 }, { x = 7, w = 4, y0 = 0, y1 = 8 } })
	innerWall(f, cf, 4, 0, W / 2 - 0.5, 0, H, Color3.fromRGB(230, 215, 185))
	-- Living room: stone fireplace with a real fire, longhorn skull, couch, armchair, rug
	P("Fireplace", Vector3.new(2.4, 8, 8), -W / 2 + 1.6, y + 4, 0, Color3.fromRGB(140, 125, 110), Enum.Material.Cobblestone)
	P("Firebox", Vector3.new(0.6, 3, 4), -W / 2 + 2.6, y + 1.7, 0, Color3.fromRGB(25, 20, 18), Enum.Material.SmoothPlastic)
	local logs = P("FireLogs", Vector3.new(1.4, 0.8, 2.6), -W / 2 + 2.8, y + 0.6, 0, Color3.fromRGB(90, 60, 40), Enum.Material.Wood)
	local fire = Instance.new("Fire")
	fire.Size = 3
	fire.Heat = 4
	fire.Parent = logs
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(255, 150, 70)
	glow.Range = 16
	glow.Brightness = 1.2
	glow.Parent = logs
	P("Mantel", Vector3.new(3.2, 0.5, 9), -W / 2 + 2, y + 5.4, 0, Color3.fromRGB(100, 65, 40), Enum.Material.Wood)
	P("SkullPlate", Vector3.new(0.4, 1.4, 1.4), -W / 2 + 2.9, y + 7.4, 0, Color3.fromRGB(235, 228, 210), Enum.Material.SmoothPlastic)
	for _, sz in { -1, 1 } do
		P("MountedHorn", Vector3.new(0.3, 0.3, 3), -W / 2 + 2.9, y + 7.8, sz * 2, Color3.fromRGB(230, 220, 195), Enum.Material.SmoothPlastic, { CFrame = cf * CFrame.new(-W / 2 + 2.9, y + 7.8, sz * 2) * CFrame.Angles(sz * math.rad(-18), 0, 0) })
	end
	P("Rug", Vector3.new(9, 0.06, 11), -9, y + 0.23, 0, Color3.fromRGB(150, 60, 40), Enum.Material.Fabric)
	couch(f, cf * CFrame.new(-6, y, 0) * CFrame.Angles(0, math.rad(-90), 0), Color3.fromRGB(110, 70, 45))
	P("Armchair", Vector3.new(3, 2.4, 3), -11, y + 1.2, -9, Color3.fromRGB(120, 40, 40), Enum.Material.Fabric)
	P("ArmchairBack", Vector3.new(3, 2.6, 0.8), -11, y + 2.6, -10.3, Color3.fromRGB(120, 40, 40), Enum.Material.Fabric)
	P("CoffeeTable", Vector3.new(3, 1.4, 5), -10, y + 0.9, 0, Color3.fromRGB(110, 75, 45), Enum.Material.Wood)
	P("Bible", Vector3.new(1, 0.3, 1.4), -10, y + 1.75, 1, Color3.fromRGB(40, 30, 25), Enum.Material.SmoothPlastic)
	P("Bookshelf", Vector3.new(5, 7, 1.4), -9, y + 3.5, D / 2 - 1.4, Color3.fromRGB(110, 75, 45), Enum.Material.Wood)
	for k = 0, 2 do
		P("Books", Vector3.new(4.4, 1.4, 1), -9, y + 1.5 + k * 2, D / 2 - 1.5, ({ Color3.fromRGB(140, 40, 40), Color3.fromRGB(40, 70, 110), Color3.fromRGB(70, 110, 60) })[k + 1], Enum.Material.SmoothPlastic)
	end
	P("HatHook", Vector3.new(0.3, 0.3, 0.6), -1, y + 6.5, -D / 2 + 0.9, DARK, Enum.Material.Metal)
	P("CowboyHatBrim", Vector3.new(2.4, 0.15, 2.4), -1, y + 6.1, -D / 2 + 1.5, Color3.fromRGB(150, 110, 70), Enum.Material.Fabric)
	P("CowboyHatTop", Vector3.new(1.4, 0.9, 1.6), -1, y + 6.6, -D / 2 + 1.5, Color3.fromRGB(150, 110, 70), Enum.Material.Fabric)
	-- Bedroom
	P("BedFrame", Vector3.new(6, 1.6, 8), 13, y + 0.8, -8, Color3.fromRGB(110, 75, 45), Enum.Material.Wood)
	P("Mattress", Vector3.new(5.6, 0.8, 7.4), 13, y + 2, -8, WHITE, Enum.Material.Fabric)
	P("Quilt", Vector3.new(5.8, 0.3, 5), 13, y + 2.5, -9, Color3.fromRGB(170, 60, 60), Enum.Material.Fabric)
	P("QuiltSquares", Vector3.new(5.85, 0.32, 1), 13, y + 2.52, -9.5, Color3.fromRGB(240, 200, 90), Enum.Material.Fabric)
	P("Pillow", Vector3.new(4, 0.7, 1.6), 13, y + 2.8, -2.8, WHITE, Enum.Material.Fabric)
	P("Headboard", Vector3.new(6.4, 4, 0.5), 13, y + 2.5, -1.2, Color3.fromRGB(100, 65, 40), Enum.Material.Wood)
	P("Nightstand", Vector3.new(2, 2.4, 2), 8.5, y + 1.2, -2.5, Color3.fromRGB(110, 75, 45), Enum.Material.Wood)
	local lampGlow = P("BedLamp", Vector3.new(1, 1.2, 1), 8.5, y + 3, -2.5, Color3.fromRGB(255, 225, 170), Enum.Material.Neon)
	local lampLight = Instance.new("PointLight")
	lampLight.Range = 10
	lampLight.Brightness = 0.7
	lampLight.Parent = lampGlow
	P("Dresser", Vector3.new(5, 3.6, 2), 13, y + 1.8, -D / 2 + 1.6, Color3.fromRGB(120, 80, 50), Enum.Material.Wood)
	P("Mirror", Vector3.new(3, 3, 0.2), 13, y + 5.4, -D / 2 + 0.9, Color3.fromRGB(200, 220, 230), Enum.Material.Glass, { Reflectance = 0.5 })
	-- Kitchen: counters, stove, fridge, sink under the window, a table set for supper
	counter(f, cf * CFrame.new(11, y, D / 2 - 1.8) * CFrame.Angles(0, math.pi, 0), 12, Color3.fromRGB(240, 235, 225), Color3.fromRGB(110, 80, 55))
	P("Sink", Vector3.new(3, 0.3, 1.8), 11, y + 3.9, D / 2 - 1.8, Color3.fromRGB(190, 190, 195), Enum.Material.Metal)
	P("Stove", Vector3.new(3, 3.8, 2.4), 6.5, y + 1.9, D / 2 - 1.8, Color3.fromRGB(30, 30, 34), Enum.Material.Metal)
	P("CastIron", Vector3.new(1.6, 0.4, 1.6), 6.5, y + 4, D / 2 - 1.8, DARK, Enum.Material.Metal)
	P("Fridge", Vector3.new(3, 7, 2.6), W / 2 - 2, y + 3.5, 3, Color3.fromRGB(150, 200, 190), Enum.Material.Metal)
	P("KitchenTable", Vector3.new(5, 0.4, 3.6), 11, y + 2.6, 6.5, Color3.fromRGB(140, 100, 60), Enum.Material.Wood)
	P("TableLeg", Vector3.new(4.4, 2.4, 3), 11, y + 1.2, 6.5, Color3.fromRGB(120, 85, 50), Enum.Material.Wood, { Transparency = 0.6 })
	for _, sx in { -1.6, 1.6 } do
		for _, s in { -1, 1 } do
			chair(f, cf * CFrame.new(11 + sx, y, 6.5 + s * 2.6) * CFrame.Angles(0, if s > 0 then 0 else math.pi, 0), Color3.fromRGB(150, 110, 70))
		end
	end
	local supper = P("PecanPie", Vector3.new(1.6, 0.4, 1.6), 11, y + 3, 6.5, Color3.fromRGB(160, 100, 50), Enum.Material.SmoothPlastic, { Shape = Enum.PartType.Cylinder, CFrame = cf * CFrame.new(11, y + 3, 6.5) * CFrame.Angles(0, 0, math.rad(90)) })
	P("TeaPitcher", Vector3.new(0.8, 1.4, 0.8), 12.6, y + 3.5, 6, Color3.fromRGB(160, 100, 40), Enum.Material.Glass, { Transparency = 0.3 })
	chore(supper, "Have supper", ranchName .. " farmhouse", { Key = "RanchSupper", Cooldown = 900, XP = 15, Events = { "Eat", "RanchSupper" }, Done = "Brisket, beans and pecan pie. You're stuffed!" })
	ceilingLights(f, cf, W - 6, D - 6, y + H, 12, Color3.fromRGB(255, 230, 190))
	addZone(cf * CFrame.new(0, y + 4, 0), Vector3.new(W - 2, 8, D - 2), "VisitFarmhouse", ranchName .. " Farmhouse")
	-- Flower beds and a mailbox-free yard sign
	for _, x in { -14, -2, 6, 14 } do
		P("FlowerBed", Vector3.new(5, 0.6, 1.6), x, 0.3, -D / 2 - 8.2, Color3.fromRGB(90, 65, 45), Enum.Material.Ground)
		for k = -1, 1 do
			ball("Flower", 0.8, (cf * CFrame.new(x + k * 1.5, 0.9, -D / 2 - 8.2)).Position, ({ Color3.fromRGB(240, 80, 90), Color3.fromRGB(250, 210, 60), Color3.fromRGB(150, 90, 210) })[k + 2], Enum.Material.SmoothPlastic, f)
		end
	end
end

local RANCH_NAMES = { "Double R", "Lazy K", "Circle T", "Rocking B", "Bluebonnet", "Lone Oak", "Red River", "Big Sky" }
local ranchCount = 0
local function ranch(root, center)
	ranchCount += 1
	local name = RANCH_NAMES[(ranchCount - 1) % #RANCH_NAMES + 1] .. " Ranch"
	local f = folderOf("Ranch_" .. name, root)
	local cf = CFrame.new(center) * CFrame.Angles(0, rng:NextInteger(0, 3) * math.pi / 2, 0)
	local P = framer(cf, f)
	if ranchCount == 1 then
		workspace:SetAttribute("RanchSpot", (cf * CFrame.new(0, 5, -80)).Position)
	end
	-- Dirt yard and drive from the gate
	P("Yard", Vector3.new(130, 0.15, 70), 0, 0.08, -5, Color3.fromRGB(150, 125, 90), Enum.Material.Ground)
	P("DirtDrive", Vector3.new(10, 0.2, 60), 0, 0.1, -70, Color3.fromRGB(150, 120, 85), Enum.Material.Ground)
	barn(f, cf * CFrame.new(-40, 0, 0), name)
	farmhouse(f, cf * CFrame.new(38, 0, 6), name)
	-- Gate arch with the brand
	local gate = cf * CFrame.new(0, 0, -100)
	for _, sx in { -8, 8 } do
		part("GatePost", Vector3.new(1.4, 15, 1.4), gate * CFrame.new(sx, 7.5, 0), WOOD, Enum.Material.Wood, f)
	end
	part("GateBeam", Vector3.new(18, 1, 1), gate * CFrame.new(0, 14.5, 0), WOOD, Enum.Material.Wood, f)
	local arch = part("GateSign", Vector3.new(14, 2.6, 0.6), gate * CFrame.new(0, 12.6, 0), Color3.fromRGB(90, 60, 40), Enum.Material.Wood, f)
	signText(arch, Enum.NormalId.Front, name, Color3.fromRGB(255, 230, 170), Enum.Font.Bangers)
	signText(arch, Enum.NormalId.Back, name, Color3.fromRGB(255, 230, 170), Enum.Font.Bangers)
	part("BrandStar", Vector3.new(2, 2, 0.4), gate * CFrame.new(0, 16.5, 0) * CFrame.Angles(0, 0, math.rad(45)), Color3.fromRGB(60, 50, 45), Enum.Material.Metal, f)
	local mail = gate * CFrame.new(10, 0, -2)
	part("MailPost", Vector3.new(0.5, 4, 0.5), mail * CFrame.new(0, 2, 0), WOOD, Enum.Material.Wood, f)
	part("Mailbox", Vector3.new(1.4, 1.2, 2.2), mail * CFrame.new(0, 4.4, 0), Color3.fromRGB(40, 80, 140), Enum.Material.Metal, f)
	part("MailFlag", Vector3.new(0.1, 0.8, 0.4), mail * CFrame.new(0.75, 4.8, 0.4), Color3.fromRGB(220, 30, 30), Enum.Material.Metal, f)
	-- Front fence along the road with the gate opening
	fenceLine(f, (gate * CFrame.new(-100, 0, 0)).Position, (gate * CFrame.new(-9, 0, 0)).Position, Color3.fromRGB(150, 130, 100))
	fenceLine(f, (gate * CFrame.new(9, 0, 0)).Position, (gate * CFrame.new(100, 0, 0)).Position, Color3.fromRGB(150, 130, 100))
	-- Pasture out back with longhorn cattle, a windmill and a stock tank
	local fenceColor = Color3.fromRGB(150, 130, 100)
	local corners = { Vector3.new(-100, 0, 40), Vector3.new(100, 0, 40), Vector3.new(100, 0, 105), Vector3.new(-100, 0, 105) }
	for k = 1, 4 do
		if k ~= 1 then
			fenceLine(f, (cf * CFrame.new(corners[k])).Position, (cf * CFrame.new(corners[(k % 4) + 1])).Position, fenceColor)
		end
	end
	-- The near pasture fence has a broken section (a chore)
	fenceLine(f, (cf * CFrame.new(-100, 0, 40)).Position, (cf * CFrame.new(-6, 0, 40)).Position, fenceColor)
	fenceLine(f, (cf * CFrame.new(6, 0, 40)).Position, (cf * CFrame.new(100, 0, 40)).Position, fenceColor)
	local broken = P("BrokenRail", Vector3.new(12, 0.3, 0.3), 0, 1.2, 40, fenceColor, Enum.Material.Wood, { CFrame = cf * CFrame.new(0, 1.2, 40) * CFrame.Angles(0, 0, math.rad(12)) })
	P("FencePostDown", Vector3.new(0.6, 4.4, 0.6), 2, 0.4, 41.5, fenceColor, Enum.Material.Wood, { CFrame = cf * CFrame.new(2, 0.4, 41.5) * CFrame.Angles(math.rad(80), 0, 0) })
	P("Toolbox", Vector3.new(2, 1, 1.2), -3, 0.5, 37, Color3.fromRGB(200, 40, 40), Enum.Material.Metal)
	chore(broken, "Fix the fence", name, { Key = "RanchFence", Pay = 70, XP = 30, Events = { "RanchChore" }, Done = "Fence fixed. No more runaway cattle!" })
	for _ = 1, rng:NextInteger(7, 11) do
		cow(f, cf * CFrame.new(rng:NextNumber(-90, 90), 0, rng:NextNumber(50, 98)) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0))
	end
	local wm = cf * CFrame.new(-80, 0, 70)
	for _, c in { Vector3.new(-1.5, 0, -1.5), Vector3.new(1.5, 0, -1.5), Vector3.new(-1.5, 0, 1.5), Vector3.new(1.5, 0, 1.5) } do
		part("WindmillLeg", Vector3.new(0.4, 28, 0.4), wm * CFrame.new(c * 0.7 + Vector3.new(0, 14, 0)) * CFrame.Angles(c.Z * 0.04, 0, -c.X * 0.04), Color3.fromRGB(120, 120, 125), Enum.Material.Metal, f)
	end
	for n = 0, 15 do
		part("WindmillBlade", Vector3.new(0.6, 4.4, 0.12), wm * CFrame.new(0, 29, -1) * CFrame.Angles(0, 0, n / 16 * math.pi * 2) * CFrame.new(0, 2.8, 0), Color3.fromRGB(210, 210, 215), Enum.Material.Metal, f)
	end
	part("WindmillTail", Vector3.new(0.2, 2.4, 5), wm * CFrame.new(0, 29, 3), Color3.fromRGB(180, 40, 40), Enum.Material.Metal, f)
	local tank = pole("StockTank", 2.6, 14, (wm * CFrame.new(10, 0, 0)).Position, Color3.fromRGB(150, 155, 160), Enum.Material.CorrodedMetal, f)
	tank.Name = "StockTank"
	local water = pole("TankWater", 0.2, 13.2, (wm * CFrame.new(10, 2.3, 0)).Position, Color3.fromRGB(70, 120, 150), Enum.Material.Glass, f)
	water.Transparency = 0.2
	-- Round pen with two horses (one saddled)
	local pen = cf * CFrame.new(-60, 0, -55)
	for n = 0, 15 do
		local a1, a2 = n / 16 * math.pi * 2, (n + 1) / 16 * math.pi * 2
		local p1 = (pen * CFrame.new(math.cos(a1) * 18, 0, math.sin(a1) * 18)).Position
		local p2 = (pen * CFrame.new(math.cos(a2) * 18, 0, math.sin(a2) * 18)).Position
		part("PenPost", Vector3.new(0.6, 5, 0.6), p1 + Vector3.new(0, 2.5, 0), Color3.fromRGB(130, 100, 70), Enum.Material.Wood, f)
		if n ~= 3 then
			for _, hy in { 1.8, 3.6 } do
				beam("PenRail", p1 + Vector3.new(0, hy, 0), p2 + Vector3.new(0, hy, 0), 0.35, Color3.fromRGB(130, 100, 70), Enum.Material.Wood, f)
			end
		end
	end
	P("PenDirt", Vector3.new(34, 0.2, 34), -60, 0.12, -55, Color3.fromRGB(170, 140, 100), Enum.Material.Sand)
	horse(f, pen * CFrame.new(-5, 0, 3) * CFrame.Angles(0, math.rad(40), 0), true)
	horse(f, pen * CFrame.new(6, 0, -4) * CFrame.Angles(0, math.rad(200), 0), false)
	P("Barrel", Vector3.new(3, 3, 3), -52, 1.5, -50, Color3.fromRGB(40, 90, 160), Enum.Material.Metal, { Shape = Enum.PartType.Cylinder })
	-- Chicken coop and run (collect eggs)
	local coop = framer(cf * CFrame.new(70, 0, -55), f)
	coop("Coop", Vector3.new(10, 7, 8), 0, 3.5, 6, Color3.fromRGB(200, 170, 120), Enum.Material.WoodPlanks)
	coop("CoopRoof", Vector3.new(11, 0.6, 9), 0, 7.3, 6, Color3.fromRGB(150, 50, 40), Enum.Material.CorrodedMetal)
	coop("CoopRamp", Vector3.new(1.6, 0.2, 4), 0, 1.5, 0.4, WOOD, Enum.Material.Wood, { CFrame = cf * CFrame.new(70, 1.4, -55 + 0.6) * CFrame.Angles(math.rad(-25), 0, 0) })
	local nest = coop("NestBoxes", Vector3.new(6, 2, 2), 0, 2.4, 1.2, Color3.fromRGB(160, 120, 80), Enum.Material.WoodPlanks)
	for k = -1, 1 do
		coop("Egg", Vector3.new(0.5, 0.7, 0.5), k * 2, 3.5, 1.2, Color3.fromRGB(245, 240, 225), Enum.Material.SmoothPlastic, { Shape = Enum.PartType.Ball })
	end
	chore(nest, "Collect eggs", name, { Key = "RanchEggs", Pay = 40, XP = 20, Events = { "RanchChore" }, Done = "A dozen fresh eggs!" })
	for _, s in { { Vector3.new(-8, 0, 2), Vector3.new(-8, 0, -12) }, { Vector3.new(8, 0, 2), Vector3.new(8, 0, -12) }, { Vector3.new(-8, 0, -12), Vector3.new(8, 0, -12) } } do
		local a, b = (cf * CFrame.new(70, 0, -55) * CFrame.new(s[1])).Position, (cf * CFrame.new(70, 0, -55) * CFrame.new(s[2])).Position
		part("ChickenWire", Vector3.new(0.15, 4, (b - a).Magnitude), CFrame.lookAt((a + b) / 2 + Vector3.new(0, 2, 0), b + Vector3.new(0, 2, 0)), Color3.fromRGB(170, 170, 175), Enum.Material.DiamondPlate, f, { Transparency = 0.6 })
	end
	for _ = 1, 7 do
		chicken(f, cf * CFrame.new(70 + rng:NextNumber(-6, 6), 0, -55 + rng:NextNumber(-10, 0)) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0))
	end
	-- Vegetable garden with a scarecrow
	local garden = framer(cf * CFrame.new(32, 0, -60), f)
	garden("GardenBed", Vector3.new(24, 0.4, 16), 0, 0.2, 0, Color3.fromRGB(90, 65, 45), Enum.Material.Ground)
	for row = 0, 4 do
		local z = -6 + row * 3
		garden("CropRow", Vector3.new(22, 1.2, 1), 0, 1, z, Color3.fromRGB(70, 140, 60), Enum.Material.Grass)
		for x = -10, 10, 2.5 do
			if row % 2 == 0 then
				ball("Tomato", 0.6, (cf * CFrame.new(32 + x, 1.6, -60 + z)).Position, Color3.fromRGB(220, 40, 30), Enum.Material.SmoothPlastic, f)
			else
				ball("Squash", 0.8, (cf * CFrame.new(32 + x, 1.2, -60 + z - 0.6)).Position, Color3.fromRGB(240, 180, 40), Enum.Material.SmoothPlastic, f)
			end
		end
	end
	garden("ScarecrowPost", Vector3.new(0.4, 7, 0.4), 0, 3.5, 8, WOOD, Enum.Material.Wood)
	garden("ScarecrowArms", Vector3.new(5, 0.3, 0.3), 0, 5, 8, WOOD, Enum.Material.Wood)
	garden("ScarecrowShirt", Vector3.new(2, 2.4, 1), 0, 4.6, 8, Color3.fromRGB(180, 60, 50), Enum.Material.Fabric)
	ball("ScarecrowHead", 1.4, (cf * CFrame.new(32, 6.6, -52)).Position, Color3.fromRGB(220, 190, 120), Enum.Material.Fabric, f)
	garden("ScarecrowHat", Vector3.new(2.2, 0.6, 2.2), 0, 7.5, 8, Color3.fromRGB(160, 120, 70), Enum.Material.Fabric)
	-- Fire pit with log benches and string lights; a pickup; hay; a tractor
	local pit = cf * CFrame.new(70, 0, -15)
	for n = 0, 9 do
		local a = n / 10 * math.pi * 2
		ball("PitStone", 1.2, (pit * CFrame.new(math.cos(a) * 2.2, 0.4, math.sin(a) * 2.2)).Position, Color3.fromRGB(120, 115, 105), Enum.Material.Slate, f)
	end
	local campLogs = part("CampLogs", Vector3.new(2, 0.8, 0.8), pit * CFrame.new(0, 0.4, 0), Color3.fromRGB(90, 60, 40), Enum.Material.Wood, f)
	local campFire = Instance.new("Fire")
	campFire.Size = 4
	campFire.Parent = campLogs
	local campLight = Instance.new("PointLight")
	campLight.Color = Color3.fromRGB(255, 150, 60)
	campLight.Range = 20
	campLight.Parent = campLogs
	for _, a in { 0, math.pi * 0.66, math.pi * 1.33 } do
		local seat = part("LogBench", Vector3.new(5, 1.4, 1.4), pit * CFrame.Angles(0, a, 0) * CFrame.new(0, 0.7, 6), Color3.fromRGB(110, 80, 55), Enum.Material.Wood, f)
		seat.Shape = Enum.PartType.Cylinder
	end
	parkedCar(f, cf * CFrame.new(8, 0.2, -25) * CFrame.Angles(0, math.rad(20), 0), carSpec("Ranch", Vector3.new(7.6, 3.2, 16), Color3.fromRGB(240, 240, 240)))
	for k = 0, 5 do
		P("HayBale", Vector3.new(3.2, 3.4, 3.4), -66 + (k % 3) * 3.4, 1.7 + math.floor(k / 3) * 3.2, -30, Color3.fromRGB(220, 190, 110), Enum.Material.Fabric, { Shape = Enum.PartType.Cylinder })
	end
	local t = framer(cf * CFrame.new(-10, 0, 28) * CFrame.Angles(0, math.rad(70), 0), f)
	t("TractorBody", Vector3.new(3.6, 3, 7), 0, 3, 0, Color3.fromRGB(40, 130, 50), Enum.Material.SmoothPlastic)
	t("TractorHood", Vector3.new(3, 2, 3), 0, 4.4, -2.6, Color3.fromRGB(40, 130, 50), Enum.Material.SmoothPlastic)
	t("TractorCab", Vector3.new(3.6, 3.4, 3), 0, 6.2, 1.5, Color3.fromRGB(40, 130, 50), Enum.Material.SmoothPlastic)
	t("TractorGlass", Vector3.new(3.4, 2.4, 2.8), 0, 6.4, 1.5, GLASS, Enum.Material.Glass, { Transparency = 0.4 })
	t("Exhaust", Vector3.new(0.4, 3, 0.4), 1, 5.8, -2, DARK, Enum.Material.Metal)
	for _, sx in { -1, 1 } do
		t("BigWheel", Vector3.new(1.4, 6, 6), sx * 2.6, 3, 2, DARK, Enum.Material.Rubber, { Shape = Enum.PartType.Cylinder })
		t("SmallWheel", Vector3.new(1, 3, 3), sx * 2.2, 1.5, -2.6, DARK, Enum.Material.Rubber, { Shape = Enum.PartType.Cylinder })
		t("WheelHub", Vector3.new(1.45, 2.6, 2.6), sx * 2.6, 3, 2, Color3.fromRGB(240, 200, 40), Enum.Material.Metal, { Shape = Enum.PartType.Cylinder })
	end
	-- Shade trees around the house
	for _, spot in { Vector3.new(62, 0, 30), Vector3.new(15, 0, 32), Vector3.new(-80, 0, -10), Vector3.new(90, 0, -40) } do
		tree(f, (cf * CFrame.new(spot)).Position, 1.4)
	end
end

local function cropFarm(root, center)
	local f = folderOf("CropFarm", root)
	local cf = CFrame.new(center) * CFrame.Angles(0, rng:NextInteger(0, 1) * math.pi / 2, 0)
	local kind = rng:NextInteger(1, 3) -- 1 corn, 2 cotton, 3 sunflowers
	local P = framer(cf, f)
	P("Field", Vector3.new(110, 0.2, 90), 0, 0.1, 0, Color3.fromRGB(110, 80, 55), Enum.Material.Ground)
	for row = 0, 10 do
		local x = -50 + row * 10
		P("Furrow", Vector3.new(3, 0.3, 84), x, 0.25, 0, Color3.fromRGB(90, 65, 45), Enum.Material.Mud)
		if kind == 1 then
			P("CornRow", Vector3.new(2.4, 6, 80), x, 3.3, 0, Color3.fromRGB(95, 150, 60), Enum.Material.Grass)
			P("CornTassels", Vector3.new(2, 0.6, 78), x, 6.5, 0, Color3.fromRGB(220, 200, 110), Enum.Material.Fabric)
		elseif kind == 2 then
			P("CottonRow", Vector3.new(2.6, 2.6, 80), x, 1.6, 0, Color3.fromRGB(85, 120, 60), Enum.Material.Grass)
			for z = -36, 36, 6 do
				ball("Cotton", 1, cf * CFrame.new(x + rng:NextNumber(-0.8, 0.8), 3, z + rng:NextNumber(-2, 2)).Position, Color3.fromRGB(250, 250, 248), Enum.Material.Fabric, f)
			end
		else
			P("SunflowerStems", Vector3.new(1.2, 5, 80), x, 2.8, 0, Color3.fromRGB(80, 130, 50), Enum.Material.Grass)
			for z = -36, 36, 4 do
				part("Sunflower", Vector3.new(0.3, 1.8, 1.8), cf * CFrame.new(x, 5.6, z) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(250, 200, 30), Enum.Material.SmoothPlastic, f, { Shape = Enum.PartType.Cylinder })
			end
		end
	end
	-- Center-pivot irrigation arm across the field
	for k = 0, 4 do
		local x = -40 + k * 20
		P("PivotTower", Vector3.new(1, 8, 1), x, 4, -46, Color3.fromRGB(170, 170, 175), Enum.Material.Metal)
		for _, sx in { -1, 1 } do
			P("PivotWheel", Vector3.new(0.8, 2.6, 2.6), x + sx * 1.2, 1.3, -46, DARK, Enum.Material.Rubber, { Shape = Enum.PartType.Cylinder })
		end
	end
	P("PivotPipe", Vector3.new(84, 0.8, 0.8), 0, 8.2, -46, Color3.fromRGB(190, 190, 195), Enum.Material.Metal)
	-- Farm stand with a sign
	local stand = framer(cf * CFrame.new(60, 0, 40), f)
	stand("Stand", Vector3.new(10, 0.6, 5), 0, 3, 0, WOOD, Enum.Material.WoodPlanks)
	stand("StandRoof", Vector3.new(11, 0.4, 6), 0, 7, 0, Color3.fromRGB(200, 60, 50), Enum.Material.Fabric)
	for _, sx in { -4.8, 4.8 } do
		stand("StandPost", Vector3.new(0.4, 7, 0.4), sx, 3.5, 2.2, WOOD, Enum.Material.Wood)
	end
	for k = 0, 3 do
		stand("Crate", Vector3.new(2, 1, 1.6), -3.5 + k * 2.3, 3.8, -0.8, Color3.fromRGB(180, 140, 90), Enum.Material.Wood)
		ball("Produce", 1.1, (cf * CFrame.new(60 - 3.5 + k * 2.3, 4.5, 39.2)).Position, ({ Color3.fromRGB(220, 40, 40), Color3.fromRGB(250, 160, 40), Color3.fromRGB(110, 170, 60), Color3.fromRGB(240, 210, 60) })[k + 1], Enum.Material.SmoothPlastic, f)
	end
	local sign = stand("StandSign", Vector3.new(9, 1.6, 0.3), 0, 6, -2.9, WHITE, Enum.Material.Wood)
	signText(sign, Enum.NormalId.Front, "FRESH PRODUCE", Color3.fromRGB(180, 40, 40), Enum.Font.Bangers)
end

local function pumpjack(folder, cf)
	local P = framer(cf, folder)
	P("JackBase", Vector3.new(4, 1, 14), 0, 0.5, 0, Color3.fromRGB(90, 90, 95), Enum.Material.Concrete)
	for _, sx in { -1, 1 } do
		P("SamsonPost", Vector3.new(0.6, 9, 0.6), sx * 1.3, 5, 0, Color3.fromRGB(60, 60, 65), Enum.Material.Metal, { CFrame = cf * CFrame.new(sx * 1.3, 5, 0) * CFrame.Angles(0, 0, -sx * 0.12) })
	end
	P("WalkingBeam", Vector3.new(1, 1.2, 16), 0, 9.8, 0, Color3.fromRGB(230, 180, 40), Enum.Material.Metal, { CFrame = cf * CFrame.new(0, 9.8, 0) * CFrame.Angles(math.rad(8), 0, 0) })
	P("HorseHead", Vector3.new(1.2, 4, 2), 0, 9.2, -8.4, Color3.fromRGB(230, 180, 40), Enum.Material.Metal)
	P("Counterweight", Vector3.new(3, 3, 2), 0, 3, 5, Color3.fromRGB(60, 60, 65), Enum.Material.Metal)
	P("Motor", Vector3.new(2, 2, 2.4), 0, 2, 6.5, Color3.fromRGB(70, 90, 70), Enum.Material.Metal)
	P("WellHead", Vector3.new(0.8, 3, 0.8), 0, 1.5, -8.4, Color3.fromRGB(80, 80, 85), Enum.Material.Metal)
end

local function oilField(root, center)
	local f = folderOf("OilField", root)
	local cf = CFrame.new(center)
	for k = 1, rng:NextInteger(3, 5) do
		local angle = k / 5 * math.pi * 2 + rng:NextNumber(-0.4, 0.4)
		pumpjack(f, cf * CFrame.new(math.cos(angle) * 28, 0, math.sin(angle) * 28) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0))
	end
	for k = 0, 2 do
		local tank = cf * CFrame.new(-8 + k * 9, 0, 0)
		pole("OilTank", 12, 8, tank.Position, Color3.fromRGB(215, 210, 200), Enum.Material.Metal, f)
		part("TankLadder", Vector3.new(0.4, 12, 0.6), tank * CFrame.new(4.1, 6, 0), Color3.fromRGB(80, 80, 85), Enum.Material.Metal, f)
	end
	part("CalicheRoad", Vector3.new(60, 0.2, 60), cf * CFrame.new(0, 0.1, 0), Color3.fromRGB(205, 190, 160), Enum.Material.Sand, f)
	local sign = part("OilSign", Vector3.new(9, 3, 0.3), cf * CFrame.new(0, 3.5, -36), WHITE, Enum.Material.SmoothPlastic, f)
	signText(sign, Enum.NormalId.Front, "LONE STAR PETROLEUM\nDANGER - H2S", Color3.fromRGB(180, 30, 30))
end

local function bluebonnets(root, center)
	local f = folderOf("Bluebonnets", root)
	for _ = 1, 16 do
		local p = center + Vector3.new(rng:NextNumber(-12, 12), 0, rng:NextNumber(-12, 12))
		part("Bluebonnet", Vector3.new(0.7, 1.4, 0.7), p + Vector3.new(0, 0.7, 0), Color3.fromRGB(50, 70, 190):Lerp(Color3.fromRGB(120, 80, 200), rng:NextNumber()), Enum.Material.SmoothPlastic, f, { CanCollide = false })
		if rng:NextNumber() < 0.3 then
			part("Paintbrush", Vector3.new(0.6, 1.2, 0.6), p + Vector3.new(1, 0.6, 0.5), Color3.fromRGB(230, 70, 40), Enum.Material.SmoothPlastic, f, { CanCollide = false })
		end
	end
end

-- Wooden power poles with three wires along each town highway
local function powerLines(root)
	local f = folderOf("PowerLines", root)
	for _, town in TownData.Towns do
		local start, finish = TownData.HighwayEnds(town)
		local dir = (finish - start).Unit
		local length = (finish - start).Magnitude
		local previous
		for d = 30, length - 10, 85 do
			local base = start + dir * d + town.Side * 48
			pole("PowerPole", 30, 1, base, Color3.fromRGB(110, 85, 60), Enum.Material.Wood, f)
			local cross = part("CrossArm", Vector3.new(9, 0.5, 0.5), CFrame.lookAt(base + Vector3.new(0, 27.5, 0), base + Vector3.new(0, 27.5, 0) + dir) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(110, 85, 60), Enum.Material.Wood, f)
			cross.CFrame = CFrame.lookAt(base + Vector3.new(0, 27.5, 0), base + Vector3.new(0, 27.5, 0) + town.Side)
			cross.Size = Vector3.new(0.5, 0.5, 9)
			local tips = {}
			for _, k in { -4, 0, 4 } do
				local tip = base + Vector3.new(0, 28, 0) + town.Side * k
				part("Insulator", Vector3.new(0.4, 0.7, 0.4), tip, Color3.fromRGB(150, 200, 160), Enum.Material.Glass, f)
				table.insert(tips, tip)
			end
			if math.floor(d / 85) % 3 == 0 then
				part("Transformer", Vector3.new(1.6, 2.4, 1.6), base + Vector3.new(0, 22, 0) - town.Side * 0.9, Color3.fromRGB(140, 145, 150), Enum.Material.Metal, f)
			end
			if previous then
				for k = 1, 3 do
					beam("Wire", previous[k] + Vector3.new(0, 0.3, 0), tips[k] + Vector3.new(0, 0.3, 0), 0.12, Color3.fromRGB(30, 30, 30), Enum.Material.SmoothPlastic, f, { CanCollide = false })
				end
			end
			previous = tips
		end
	end
end

-- A big travel stop beside a town highway: fuel canopy, store, semis, a giant mascot sign
local function travelStop(root, town)
	local f = folderOf("TravelStop_" .. town.Id, root)
	local center = TownData.TravelStop(town)
	-- Front faces the highway
	local cf = CFrame.lookAt(center, center - town.Side)
	local P = framer(cf, f)
	P("Lot", Vector3.new(170, 0.3, 100), 0, 0.15, 2, Color3.fromRGB(70, 70, 75), Enum.Material.Asphalt)
	-- Driveway out to the highway shoulder
	P("Driveway", Vector3.new(24, 0.3, 40), 0, 0.15, -64, Color3.fromRGB(70, 70, 75), Enum.Material.Asphalt)
	-- Fuel canopy with pumps
	local canopy = P("Canopy", Vector3.new(70, 2, 26), 0, 16, -22, Color3.fromRGB(240, 240, 235), Enum.Material.SmoothPlastic)
	local canopyLight = Instance.new("SurfaceLight")
	canopyLight.Face = Enum.NormalId.Bottom
	canopyLight.Range = 20
	canopyLight.Brightness = 1.2
	canopyLight.Angle = 120
	canopyLight.Parent = canopy
	P("CanopyBand", Vector3.new(70.4, 1, 26.4), 0, 15.2, -22, Color3.fromRGB(200, 40, 40), Enum.Material.Neon)
	for x = -30, 30, 12 do
		P("CanopyPost", Vector3.new(1, 15, 1), x, 7.5, -22, Color3.fromRGB(200, 200, 205), Enum.Material.Metal)
		P("PumpIsland", Vector3.new(4, 0.6, 12), x, 0.6, -22, Color3.fromRGB(190, 188, 182), Enum.Material.Concrete)
		for _, dz in { -4, 4 } do
			P("Pump", Vector3.new(2, 5, 1.4), x, 3.2, -22 + dz, Color3.fromRGB(200, 40, 40), Enum.Material.SmoothPlastic)
			P("PumpScreen", Vector3.new(1.4, 1, 1.45), x, 4.4, -22 + dz, Color3.fromRGB(30, 30, 35), Enum.Material.Glass)
		end
	end
	-- The store: walk-in, with aisles, a brisket counter, the jerky wall, coolers and souvenirs
	local scf = cf * CFrame.new(0, 0, 30)
	local S = framer(scf, f)
	local SW, SD, SH = 64, 32, 16
	local sy = shell(f, scf, SW, SD, SH, {
		Wall = Color3.fromRGB(205, 175, 130), WallMat = Enum.Material.Brick, Inner = Color3.fromRGB(240, 230, 210),
		Floor = Color3.fromRGB(200, 190, 175), FloorMat = Enum.Material.Marble, Roof = Color3.fromRGB(140, 40, 40),
		Front = { { x = 0, w = 10, y0 = 0, y1 = 9 }, { x = -13, w = 8, y0 = 2, y1 = 9, glass = true }, { x = -23, w = 8, y0 = 2, y1 = 9, glass = true }, { x = 13, w = 8, y0 = 2, y1 = 9, glass = true }, { x = 23, w = 8, y0 = 2, y1 = 9, glass = true } },
		Left = { { z = 0, w = 4, y0 = 0, y1 = 8 } },
	})
	P("Porch", Vector3.new(66, 0.5, 6), 0, 0.5, 10.8, WOOD, Enum.Material.WoodPlanks)
	P("PorchRoof", Vector3.new(66, 0.6, 7), 0, 11, 10.4, Color3.fromRGB(140, 40, 40), Enum.Material.CorrodedMetal)
	for x = -32, 32, 8 do
		if math.abs(x) > 4 then
			P("PorchPost", Vector3.new(0.6, 10.5, 0.6), x, 5.5, 7.4, WOOD, Enum.Material.Wood)
		end
	end
	for k = 0, 3 do
		chair(f, cf * CFrame.new(-28 + k * 3, 0.6, 10.5) * CFrame.Angles(0, math.pi, 0), WOOD)
	end
	local name = P("StoreSign", Vector3.new(40, 4, 0.5), 0, 13.6, 13.2, Color3.fromRGB(140, 40, 40), Enum.Material.SmoothPlastic)
	signText(name, Enum.NormalId.Front, "LONE STAR TRAVEL CENTER", Color3.fromRGB(255, 230, 150), Enum.Font.Bangers)
	-- Checkout counters by the doors
	for _, x in { -22, -12 } do
		counter(f, scf * CFrame.new(x, sy, -9), 7, Color3.fromRGB(140, 40, 40), Color3.fromRGB(60, 50, 45))
		S("Register", Vector3.new(1.6, 1.2, 1.4), x, sy + 4.5, -9, DARK, Enum.Material.SmoothPlastic)
		S("RegisterScreen", Vector3.new(1.2, 0.8, 0.1), x, sy + 5, -9.7, Color3.fromRGB(80, 200, 120), Enum.Material.Neon)
		S("CandyRack", Vector3.new(5, 3, 1), x, sy + 1.5, -11, Color3.fromRGB(220, 60, 60), Enum.Material.SmoothPlastic)
	end
	-- Aisles of snacks
	local goods = { Color3.fromRGB(230, 60, 60), Color3.fromRGB(250, 200, 40), Color3.fromRGB(60, 140, 220), Color3.fromRGB(80, 180, 80), Color3.fromRGB(240, 130, 40), Color3.fromRGB(160, 80, 200) }
	for k = 0, 3 do
		local x = -2 + k * 8
		S("Shelf", Vector3.new(2.4, 6, 16), x, sy + 3, 0, Color3.fromRGB(235, 235, 235), Enum.Material.Metal)
		for level = 0, 3 do
			for _, sx in { -1.25, 1.25 } do
				S("Products", Vector3.new(0.3, 1.1, 15), x + sx, sy + 0.9 + level * 1.4, 0, goods[(k + level) % #goods + 1], Enum.Material.SmoothPlastic)
			end
		end
		local tag = S("AisleSign", Vector3.new(0.2, 1.2, 4), x, sy + 9, 0, Color3.fromRGB(140, 40, 40), Enum.Material.SmoothPlastic)
		signText(tag, Enum.NormalId.Left, ({ "CHIPS", "CANDY", "SNACKS", "TEXAS TREATS" })[k + 1], WHITE)
	end
	-- Brisket counter on the back wall
	counter(f, scf * CFrame.new(-18, sy, SD / 2 - 4) * CFrame.Angles(0, math.pi, 0), 20, Color3.fromRGB(110, 75, 45), Color3.fromRGB(80, 60, 45))
	S("BrisketCase", Vector3.new(18, 2.6, 1.6), -18, sy + 5.2, SD / 2 - 4.4, Color3.fromRGB(190, 220, 230), Enum.Material.Glass, { Transparency = 0.5 })
	for k = 0, 3 do
		S("Brisket", Vector3.new(2.6, 1, 1.4), -25 + k * 4.5, sy + 4.3, SD / 2 - 4, Color3.fromRGB(90, 45, 25), Enum.Material.SmoothPlastic)
	end
	S("CuttingBoard", Vector3.new(4, 0.3, 2), -10, sy + 4, SD / 2 - 4, Color3.fromRGB(170, 120, 70), Enum.Material.Wood)
	local menu = S("BrisketMenu", Vector3.new(18, 4, 0.2), -18, sy + 11, SD / 2 - 0.8, Color3.fromRGB(30, 25, 22), Enum.Material.SmoothPlastic)
	signText(menu, Enum.NormalId.Front, "CHOPPED BRISKET SANDWICH  $12\nKETTLE CORN  $6 · FUDGE · KOLACHES", Color3.fromRGB(255, 220, 130), Enum.Font.Bangers)
	local brisket = S("OrderBell", Vector3.new(0.8, 0.6, 0.8), -10, sy + 4.4, SD / 2 - 5, GOLD, Enum.Material.Metal)
	chore(brisket, "Buy a brisket sandwich ($12)", "Lone Star Travel Center", { Key = "TravelBrisket", Cost = 12, Cooldown = 120, XP = 10, Events = { "Eat", "TravelStopFood" }, Done = "Best brisket you ever had at a gas station." })
	-- The jerky wall
	S("JerkyWall", Vector3.new(28, 8, 1.4), 16, sy + 4, SD / 2 - 1.4, Color3.fromRGB(110, 75, 45), Enum.Material.WoodPlanks)
	for row = 0, 4 do
		for col = 0, 9 do
			S("JerkyBag", Vector3.new(2, 1, 0.3), 4 + col * 2.6, sy + 1.2 + row * 1.5, SD / 2 - 2.2, Color3.fromRGB(150 + (col % 3) * 20, 70, 30), Enum.Material.SmoothPlastic)
		end
	end
	local jerky = S("JerkySign", Vector3.new(12, 2, 0.2), 16, sy + 10, SD / 2 - 0.8, Color3.fromRGB(240, 200, 60), Enum.Material.SmoothPlastic)
	signText(jerky, Enum.NormalId.Front, "THE JERKY WALL", Color3.fromRGB(120, 30, 20), Enum.Font.Bangers)
	-- Drink coolers on the right wall
	for k = 0, 5 do
		local z = -12 + k * 4.4
		S("CoolerFrame", Vector3.new(1.6, 8, 4.2), SW / 2 - 1.3, sy + 4, z, Color3.fromRGB(60, 60, 66), Enum.Material.Metal)
		S("CoolerGlass", Vector3.new(0.2, 7, 3.6), SW / 2 - 2.15, sy + 4, z, Color3.fromRGB(180, 230, 255), Enum.Material.Neon, { Transparency = 0.55 })
		for level = 0, 3 do
			S("Bottles", Vector3.new(0.8, 1.1, 3.4), SW / 2 - 1.3, sy + 1.4 + level * 1.7, z, goods[(k + level) % #goods + 1], Enum.Material.Glass)
		end
	end
	-- Kettle corn and fudge on the left, souvenirs, a big armadillo, the restroom sign
	counter(f, scf * CFrame.new(-SW / 2 + 3, sy, 6) * CFrame.Angles(0, math.rad(90), 0), 10, Color3.fromRGB(200, 150, 90))
	local kettle = S("KettleCorn", Vector3.new(3, 3, 3), -SW / 2 + 3, sy + 5.4, 8, Color3.fromRGB(250, 230, 160), Enum.Material.Glass, { Transparency = 0.3 })
	chore(kettle, "Buy kettle corn ($6)", "Lone Star Travel Center", { Key = "TravelCorn", Cost = 6, Cooldown = 120, XP = 5, Events = { "Eat", "TravelStopFood" }, Done = "Sweet, salty, crunchy. Perfect road snack." })
	S("FudgeTray", Vector3.new(2, 0.4, 4), -SW / 2 + 3, sy + 4.1, 3, Color3.fromRGB(100, 60, 35), Enum.Material.SmoothPlastic)
	for k = 0, 4 do
		S("HatRack", Vector3.new(0.3, 0.3, 0.3), -26 + k * 3, sy + 7, -4, DARK, Enum.Material.Metal)
		S("CowboyHat", Vector3.new(2.2, 1, 2.2), -26 + k * 3, sy + 6.4, -4, ({ Color3.fromRGB(150, 110, 70), Color3.fromRGB(40, 35, 30), Color3.fromRGB(240, 235, 220) })[k % 3 + 1], Enum.Material.Fabric)
	end
	S("HatStand", Vector3.new(14, 6, 0.4), -20, sy + 3, -3.4, Color3.fromRGB(110, 75, 45), Enum.Material.WoodPlanks)
	local dillo = framer(scf * CFrame.new(6, sy, -12), f)
	dillo("GiantArmadillo", Vector3.new(4, 3, 6), 0, 1.6, 0, Color3.fromRGB(150, 130, 110), Enum.Material.Fabric)
	for k = -2, 2 do
		dillo("Band", Vector3.new(4.1, 3.1, 0.3), 0, 1.6, k * 1, Color3.fromRGB(120, 100, 85), Enum.Material.Fabric)
	end
	dillo("Snout", Vector3.new(1.4, 1.4, 2), 0, 1.3, -3.6, Color3.fromRGB(160, 140, 120), Enum.Material.Fabric)
	local rest = S("RestroomSign", Vector3.new(0.2, 2, 8), -SW / 2 + 0.8, sy + 9, 0, Color3.fromRGB(30, 90, 160), Enum.Material.SmoothPlastic)
	signText(rest, Enum.NormalId.Right, "SPOTLESS RESTROOMS  >>", WHITE)
	ceilingLights(f, scf, SW - 6, SD - 4, sy + SH, 12)
	addZone(scf * CFrame.new(0, sy + 5, 0), Vector3.new(SW - 2, 10, SD - 2), "Visit_TravelStop", "Lone Star Travel Center")
	-- Giant roadside sign: a cowboy-hat armadillo
	local sb = cf * CFrame.new(-52, 0, -40)
	part("SignPole", Vector3.new(2, 40, 2), sb * CFrame.new(0, 20, 0), Color3.fromRGB(120, 120, 125), Enum.Material.Metal, f)
	local board = part("BigSign", Vector3.new(24, 14, 1.2), sb * CFrame.new(0, 46, 0), Color3.fromRGB(250, 205, 60), Enum.Material.SmoothPlastic, f)
	signText(board, Enum.NormalId.Front, "LONE STAR\nTRAVEL CENTER\nFUEL · FOOD · FUN", Color3.fromRGB(140, 30, 30), Enum.Font.Bangers)
	signText(board, Enum.NormalId.Back, "LONE STAR\nTRAVEL CENTER\nFUEL · FOOD · FUN", Color3.fromRGB(140, 30, 30), Enum.Font.Bangers)
	local A = framer(sb * CFrame.new(0, 53, 0), f)
	A("Armadillo", Vector3.new(6, 3.6, 9), 0, 2, 0, Color3.fromRGB(150, 130, 110), Enum.Material.SmoothPlastic)
	for k = -3, 3 do
		A("Band", Vector3.new(6.1, 3.7, 0.4), 0, 2, k * 1.2, Color3.fromRGB(120, 100, 85), Enum.Material.SmoothPlastic)
	end
	A("Snout", Vector3.new(2, 2, 3), 0, 1.4, -5.6, Color3.fromRGB(160, 140, 120), Enum.Material.SmoothPlastic)
	A("HatBrim", Vector3.new(5, 0.3, 5), 0, 4.1, -2.6, Color3.fromRGB(90, 60, 35), Enum.Material.Fabric)
	A("HatTop", Vector3.new(3, 2, 3), 0, 5.2, -2.6, Color3.fromRGB(90, 60, 35), Enum.Material.Fabric)
	-- Semi trucks parked out back
	for k = 0, 2 do
		local T = framer(cf * CFrame.new(52 + k * 11, 0.3, 10), f)
		local cabColor = ({ Color3.fromRGB(30, 60, 140), Color3.fromRGB(180, 30, 30), WHITE })[k + 1]
		T("Trailer", Vector3.new(8, 10, 34), 0, 6.5, 8, Color3.fromRGB(225, 225, 228), Enum.Material.Metal)
		T("SemiCab", Vector3.new(8, 9, 9), 0, 5.5, -14, cabColor, Enum.Material.SmoothPlastic, { Reflectance = 0.1 })
		T("SemiHood", Vector3.new(7, 4, 5), 0, 3.5, -20.5, cabColor, Enum.Material.SmoothPlastic)
		T("SemiGlass", Vector3.new(7.4, 2.6, 0.2), 0, 7.2, -18.55, Color3.fromRGB(60, 80, 100), Enum.Material.Glass)
		T("Stack", Vector3.new(0.6, 6, 0.6), 3.6, 11, -11, Color3.fromRGB(210, 210, 215), Enum.Material.Metal)
		for _, sx in { -1, 1 } do
			for _, wz in { -20, -12, 14, 21 } do
				T("Wheel", Vector3.new(1.2, 3.6, 3.6), sx * 3.6, 1.8, wz, DARK, Enum.Material.Rubber, { Shape = Enum.PartType.Cylinder })
			end
		end
	end
	for k = 0, 5 do
		randomCar(f, cf * CFrame.new(-25 + k * 10, 0.3, -1) * CFrame.Angles(0, math.pi, 0))
	end
end

-- The Lone Star Drive-In: a giant screen, rows of cars with speaker posts, a snack bar
local function driveIn(root)
	local f = folderOf("DriveIn", root)
	local center = TownData.DriveIn.Center
	local cf = CFrame.lookAt(center, center + Vector3.new(0, 0, -1))
	local P = framer(cf, f)
	P("Lot", Vector3.new(140, 0.3, 120), 0, 0.15, 0, Color3.fromRGB(95, 90, 80), Enum.Material.Ground)
	-- Screen (front faces the cars)
	local screenCF = cf * CFrame.new(0, 0, -58)
	part("ScreenWall", Vector3.new(80, 40, 2), screenCF * CFrame.new(0, 26, 0), Color3.fromRGB(230, 230, 225), Enum.Material.SmoothPlastic, f)
	local screen = part("Screen", Vector3.new(74, 34, 0.3), screenCF * CFrame.new(0, 26, 1.1), Color3.fromRGB(50, 70, 110), Enum.Material.Neon, f, { Transparency = 0.1 })
	signText(screen, Enum.NormalId.Back, "NOW SHOWING\nBIG D NIGHTS", Color3.fromRGB(255, 230, 170), Enum.Font.Bangers)
	for _, sx in { -30, -10, 10, 30 } do
		part("ScreenLeg", Vector3.new(2, 12, 2), screenCF * CFrame.new(sx, 6, -3), Color3.fromRGB(120, 120, 125), Enum.Material.Metal, f)
		part("ScreenBrace", Vector3.new(1, 1, 16), screenCF * CFrame.new(sx, 20, -8) * CFrame.Angles(math.rad(-50), 0, 0), Color3.fromRGB(120, 120, 125), Enum.Material.Metal, f)
	end
	-- Rows of cars facing the screen, with speaker posts
	for row = 0, 3 do
		local z = -25 + row * 18
		for k = -4, 4 do
			local x = k * 13
			P("SpeakerPost", Vector3.new(0.4, 4, 0.4), x + 6.5, 2, z, Color3.fromRGB(90, 90, 95), Enum.Material.Metal)
			P("Speaker", Vector3.new(1, 1.2, 0.6), x + 6.5, 4.2, z, Color3.fromRGB(150, 150, 155), Enum.Material.Metal)
			if rng:NextNumber() < 0.55 then
				randomCar(f, cf * CFrame.new(x, 0.3, z + 3))
			end
		end
	end
	-- Snack bar: walk-in, with a popcorn machine, hot dog roller and soda fountain
	local bcf = cf * CFrame.new(0, 0, 50)
	local B = framer(bcf, f)
	local by = shell(f, bcf, 26, 16, 10, {
		Wall = Color3.fromRGB(240, 235, 220), WallMat = Enum.Material.Brick, Inner = Color3.fromRGB(250, 240, 220),
		Floor = Color3.fromRGB(220, 60, 60), FloorMat = Enum.Material.SmoothPlastic, Roof = Color3.fromRGB(200, 50, 60),
		Front = { { x = -8, w = 5, y0 = 0, y1 = 8 }, { x = 4, w = 10, y0 = 3.5, y1 = 7.5 } },
	})
	local snack = B("SnackSign", Vector3.new(18, 2.4, 0.4), 0, by + 9, -8.6, Color3.fromRGB(40, 30, 50), Enum.Material.SmoothPlastic)
	signText(snack, Enum.NormalId.Front, "POPCORN · HOT DOGS · SODA", Color3.fromRGB(255, 120, 200), Enum.Font.Bangers)
	B("NeonTrim", Vector3.new(26.4, 0.3, 0.3), 0, by + 10.4, -8.2, Color3.fromRGB(255, 80, 180), Enum.Material.Neon)
	counter(f, bcf * CFrame.new(4, by, -5.6), 12, Color3.fromRGB(220, 60, 60), Color3.fromRGB(240, 240, 240))
	B("PopcornMachine", Vector3.new(2.6, 3, 2.2), 0, by + 5.4, -2, Color3.fromRGB(250, 220, 120), Enum.Material.Glass, { Transparency = 0.25 })
	B("PopcornTop", Vector3.new(2.8, 0.6, 2.4), 0, by + 7.2, -2, Color3.fromRGB(200, 40, 40), Enum.Material.SmoothPlastic)
	B("PopcornBase", Vector3.new(2.8, 3.8, 2.4), 0, by + 1.9, -2, Color3.fromRGB(200, 40, 40), Enum.Material.SmoothPlastic)
	B("HotDogRoller", Vector3.new(3, 0.6, 2), 7, by + 4.1, -5.6, Color3.fromRGB(190, 190, 195), Enum.Material.Metal)
	for k = 0, 3 do
		B("HotDog", Vector3.new(2.6, 0.35, 0.35), 7, by + 4.6, -6.3 + k * 0.45, Color3.fromRGB(180, 80, 50), Enum.Material.SmoothPlastic)
	end
	B("SodaFountain", Vector3.new(4, 3, 1.6), 9, by + 5.4, 6.6, Color3.fromRGB(40, 40, 44), Enum.Material.Metal)
	for k = 0, 3 do
		B("SodaTap", Vector3.new(0.6, 0.8, 0.5), 7.6 + k * 0.9, by + 6.4, 5.7, ({ Color3.fromRGB(200, 30, 30), Color3.fromRGB(30, 90, 200), Color3.fromRGB(240, 200, 40), Color3.fromRGB(60, 170, 70) })[k + 1], Enum.Material.Neon)
	end
	local menuBoard = B("MenuBoard", Vector3.new(10, 3, 0.2), 4, by + 8, 7.3, Color3.fromRGB(30, 25, 30), Enum.Material.SmoothPlastic)
	signText(menuBoard, Enum.NormalId.Front, "POPCORN & SODA COMBO  $8", Color3.fromRGB(255, 230, 120), Enum.Font.Arcade)
	for k = 0, 2 do
		local poster = B("MoviePoster", Vector3.new(0.2, 4, 3), -12.3, by + 5, -4 + k * 4, ({ Color3.fromRGB(200, 60, 60), Color3.fromRGB(60, 80, 200), Color3.fromRGB(40, 140, 90) })[k + 1], Enum.Material.SmoothPlastic)
		signText(poster, Enum.NormalId.Right, ({ "ATTACK OF THE\nGIANT ARMADILLO", "LONE STAR\nLOVE STORY", "THE LAST\nRODEO" })[k + 1], WHITE, Enum.Font.Bangers)
	end
	local combo = B("ComboTray", Vector3.new(1.6, 0.3, 1.2), 4, by + 4.1, -6.4, Color3.fromRGB(240, 240, 240), Enum.Material.SmoothPlastic)
	chore(combo, "Buy popcorn & soda ($8)", "Lone Star Drive-In", { Key = "DriveInSnack", Cost = 8, Cooldown = 120, XP = 10, Events = { "Eat", "DriveInSnack" }, Done = "Grab a spot. The movie's about to start!" })
	for _, x in { -6, -2, 2, 6, 10 } do
		B("Stool", Vector3.new(1.4, 2.6, 1.4), x, 1.3, -10, Color3.fromRGB(220, 60, 60), Enum.Material.SmoothPlastic, { Shape = Enum.PartType.Cylinder, CFrame = bcf * CFrame.new(x, 1.3, -10) * CFrame.Angles(0, 0, math.rad(90)) })
	end
	B("WindowShelf", Vector3.new(10, 0.3, 1.4), 4, by + 3.4, -8.8, Color3.fromRGB(240, 240, 240), Enum.Material.SmoothPlastic)
	ceilingLights(f, bcf, 20, 10, by + 10, 10)
	addZone(cf * CFrame.new(0, 5, 0), Vector3.new(140, 12, 120), "Visit_DriveIn", "Lone Star Drive-In")
	-- Marquee at the entrance by the road
	local m = cf * CFrame.new(60, 0, 62)
	part("MarqueePole", Vector3.new(1.4, 20, 1.4), m * CFrame.new(0, 10, 0), Color3.fromRGB(80, 80, 85), Enum.Material.Metal, f)
	local marquee = part("Marquee", Vector3.new(16, 8, 1), m * CFrame.new(0, 22, 0), Color3.fromRGB(200, 40, 50), Enum.Material.SmoothPlastic, f)
	signText(marquee, Enum.NormalId.Back, "LONE STAR\nDRIVE-IN", Color3.fromRGB(255, 240, 170), Enum.Font.Bangers)
	signText(marquee, Enum.NormalId.Front, "LONE STAR\nDRIVE-IN", Color3.fromRGB(255, 240, 170), Enum.Font.Bangers)
	part("MarqueeLights", Vector3.new(16.4, 0.4, 1.2), m * CFrame.new(0, 26.2, 0), Color3.fromRGB(255, 230, 120), Enum.Material.Neon, f)
	table.insert(placed, { Center = center, Radius = 100 })
end

----------------------------------------------------------------------
-- Trinity Steel Works: an abandoned mill to explore
----------------------------------------------------------------------
local stashCooldown = 20 * 3600
local function stashPrompt(target, key, label, cash, xp, eventName)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = label
	prompt.ObjectText = "Trinity Steel Works"
	prompt.HoldDuration = 1.5
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.Parent = target
	prompt.Triggered:Connect(function(player)
		local data = DataService:GetData(player)
		if not data then
			return
		end
		data.Stats = data.Stats or {}
		local last = data.Stats[key] or 0
		local now = os.time()
		if now - last < stashCooldown then
			local left = stashCooldown - (now - last)
			RemoteService:FireClient(player, "Notify", string.format("Already searched. Come back in %dh %dm.", math.floor(left / 3600), math.floor(left % 3600 / 60)))
			return
		end
		data.Stats[key] = now
		EconomyService:AddCash(player, cash, "Steel mill: " .. label)
		ProgressionService:AddXP(player, xp, "Explored the steel mill")
		GameEvents.Fire(player, eventName, 1)
		RemoteService:FireClient(player, "Notify", string.format("You found %s! (+%d XP)", Format.Money(cash), xp))
	end)
end

local function steelMill(root)
	local f = folderOf("TrinitySteelWorks", root)
	local c = TownData.Mill.Center
	local cf = CFrame.new(c) -- long side along X, front (the big door) faces +X toward the road
	local P = framer(cf, f)
	-- Yard: cracked concrete with weeds, a fence and a gate
	P("Yard", Vector3.new(300, 0.3, 230), 0, 0.15, 0, Color3.fromRGB(140, 136, 128), Enum.Material.Concrete)
	for _ = 1, 25 do
		P("Crack", Vector3.new(rng:NextNumber(4, 14), 0.32, 0.3), rng:NextNumber(-140, 140), 0.16, rng:NextNumber(-110, 110), Color3.fromRGB(80, 78, 74), Enum.Material.SmoothPlastic, { CanCollide = false, CFrame = cf * CFrame.new(rng:NextNumber(-140, 140), 0.31, rng:NextNumber(-110, 110)) * CFrame.Angles(0, rng:NextNumber(0, math.pi), 0) })
		ball("Weeds", rng:NextNumber(1.5, 3), (cf * CFrame.new(rng:NextNumber(-145, 145), 0.6, rng:NextNumber(-112, 112))).Position, Color3.fromRGB(110, 130, 60), Enum.Material.Grass, f)
	end
	local fenceColor = Color3.fromRGB(150, 150, 155)
	for _, side in { { Vector3.new(-150, 0, -115), Vector3.new(150, 0, -115) }, { Vector3.new(-150, 0, 115), Vector3.new(150, 0, 115) }, { Vector3.new(-150, 0, -115), Vector3.new(-150, 0, 115) }, { Vector3.new(150, 0, -115), Vector3.new(150, 0, -20) }, { Vector3.new(150, 0, 20), Vector3.new(150, 0, 115) } } do
		local a, b = (cf * CFrame.new(side[1])).Position, (cf * CFrame.new(side[2])).Position
		local length = (b - a).Magnitude
		part("ChainLink", Vector3.new(0.2, 10, length), CFrame.lookAt((a + b) / 2 + Vector3.new(0, 5, 0), b + Vector3.new(0, 5, 0)), fenceColor, Enum.Material.DiamondPlate, f, { Transparency = 0.55 })
		part("BarbedWire", Vector3.new(0.3, 0.3, length), CFrame.lookAt((a + b) / 2 + Vector3.new(0, 10.4, 0), b + Vector3.new(0, 10.4, 0)), DARK, Enum.Material.Metal, f)
	end
	local gateSign = P("MillSign", Vector3.new(36, 6, 1), 150, 20, 0, Color3.fromRGB(60, 40, 30), Enum.Material.CorrodedMetal)
	gateSign.CFrame = cf * CFrame.new(150, 20, 0) * CFrame.Angles(0, math.rad(90), 0)
	signText(gateSign, Enum.NormalId.Back, "TRINITY STEEL WORKS  ·  EST. 1924", Color3.fromRGB(230, 170, 90), Enum.Font.Michroma)
	signText(gateSign, Enum.NormalId.Front, "TRINITY STEEL WORKS  ·  EST. 1924", Color3.fromRGB(230, 170, 90), Enum.Font.Michroma)
	for _, z in { -20, 20 } do
		P("GatePillar", Vector3.new(3, 22, 3), 150, 11, z, Color3.fromRGB(120, 60, 40), Enum.Material.Brick)
	end
	local keepOut = P("KeepOut", Vector3.new(0.3, 3, 6), 151, 4, -26, Color3.fromRGB(240, 220, 40), Enum.Material.SmoothPlastic)
	signText(keepOut, Enum.NormalId.Right, "DANGER\nKEEP OUT", Color3.fromRGB(20, 20, 20))

	-- Main hall: 160 long, 64 wide, 48 tall, rusty walls with broken windows
	local L, Wd, H = 160, 64, 48
	local hx = -20
	P("HallFloor", Vector3.new(L, 0.6, Wd), hx, 0.3, 0, Color3.fromRGB(110, 106, 100), Enum.Material.Concrete)
	for _, sz in { -1, 1 } do
		-- Long walls: solid base, window band, upper wall
		P("WallBase", Vector3.new(L, 14, 1.2), hx, 7, sz * Wd / 2, RUST, Enum.Material.CorrodedMetal)
		P("WallUpper", Vector3.new(L, 18, 1.2), hx, 39, sz * Wd / 2, RUST:Lerp(Color3.fromRGB(90, 90, 95), 0.4), Enum.Material.CorrodedMetal)
		for x = -L / 2 + 6, L / 2 - 6, 10 do
			local broken = rng:NextNumber() < 0.35
			P("Mullion", Vector3.new(1, 16, 1.4), hx + x - 5, 22, sz * Wd / 2, DARK, Enum.Material.Metal)
			if not broken then
				P("DirtyGlass", Vector3.new(9, 16, 0.4), hx + x, 22, sz * Wd / 2, Color3.fromRGB(120, 130, 110), Enum.Material.Glass, { Transparency = 0.45 })
			else
				P("BrokenGlass", Vector3.new(9, 5, 0.4), hx + x, 16.5, sz * Wd / 2, Color3.fromRGB(120, 130, 110), Enum.Material.Glass, { Transparency = 0.45 })
			end
		end
		P("WindowSill", Vector3.new(L, 1, 2), hx, 14, sz * Wd / 2, DARK, Enum.Material.Metal)
		P("WindowHead", Vector3.new(L, 1, 2), hx, 30, sz * Wd / 2, DARK, Enum.Material.Metal)
	end
	-- Back wall (west) solid; front wall (east) with a giant doorway
	P("BackWall", Vector3.new(1.2, H, Wd), hx - L / 2, H / 2, 0, RUST, Enum.Material.CorrodedMetal)
	local door = 34
	for _, sz in { -1, 1 } do
		P("FrontWall", Vector3.new(1.2, H, (Wd - door) / 2), hx + L / 2, H / 2, sz * (door / 2 + (Wd - door) / 4), RUST, Enum.Material.CorrodedMetal)
	end
	P("FrontHeader", Vector3.new(1.2, H - 30, door), hx + L / 2, 30 + (H - 30) / 2, 0, RUST, Enum.Material.CorrodedMetal)
	local hallSign = P("HallNumber", Vector3.new(0.5, 8, 14), hx + L / 2 + 0.7, 40, 0, Color3.fromRGB(230, 225, 210), Enum.Material.SmoothPlastic)
	signText(hallSign, Enum.NormalId.Right, "MELT SHOP 2", Color3.fromRGB(150, 40, 30), Enum.Font.Michroma)
	-- Roof with gaps (sunlight through the holes) and skylight strips
	for x = -L / 2 + 10, L / 2 - 10, 20 do
		if rng:NextNumber() < 0.8 and math.abs(x - 50) > 1 then
			P("RoofPanel", Vector3.new(19.6, 1, Wd + 2), hx + x, H + 0.5, 0, Color3.fromRGB(85, 80, 78), Enum.Material.CorrodedMetal)
		end
		P("Truss", Vector3.new(1, 3, Wd), hx + x + 10, H - 2, 0, STEEL, Enum.Material.Metal)
	end
	-- Steel columns, crane rails and an overhead bridge crane with a hook
	for x = -L / 2 + 10, L / 2 - 10, 20 do
		for _, sz in { -1, 1 } do
			P("Column", Vector3.new(2, H - 2, 2), hx + x, (H - 2) / 2, sz * (Wd / 2 - 3), STEEL, Enum.Material.Metal)
		end
	end
	for _, sz in { -1, 1 } do
		P("CraneRail", Vector3.new(L - 4, 2, 2), hx, 38, sz * (Wd / 2 - 3), Color3.fromRGB(200, 160, 40), Enum.Material.Metal)
	end
	P("BridgeCrane", Vector3.new(4, 3, Wd - 6), hx + 20, 40, 0, Color3.fromRGB(220, 170, 40), Enum.Material.Metal)
	P("Trolley", Vector3.new(5, 3, 5), hx + 20, 37.5, 4, Color3.fromRGB(80, 80, 85), Enum.Material.Metal)
	P("CraneCable", Vector3.new(0.3, 18, 0.3), hx + 20, 27, 4, DARK, Enum.Material.Metal)
	P("Hook", Vector3.new(1.6, 2.4, 0.8), hx + 20, 17, 4, Color3.fromRGB(200, 60, 30), Enum.Material.Metal)
	-- The ladle (a giant bucket) and the dead furnace with a faint glow still inside
	local ladle = pole("Ladle", 10, 12, (cf * CFrame.new(hx + 20, 0.6, 4)).Position, Color3.fromRGB(70, 60, 55), Enum.Material.CorrodedMetal, f)
	ladle.Name = "Ladle"
	local furnace = pole("Furnace", 26, 22, (cf * CFrame.new(hx - 25, 0.6, -2)).Position, Color3.fromRGB(80, 70, 65), Enum.Material.CorrodedMetal, f)
	furnace.Name = "Furnace"
	local mouth = P("FurnaceMouth", Vector3.new(0.6, 6, 8), hx - 13.8, 6, -2, Color3.fromRGB(255, 110, 30), Enum.Material.Neon)
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(255, 120, 40)
	glow.Range = 30
	glow.Brightness = 2
	glow.Parent = mouth
	local fire = Instance.new("Fire")
	fire.Size = 6
	fire.Heat = 6
	fire.Parent = mouth
	local smoke = Instance.new("Smoke")
	smoke.Opacity = 0.08
	smoke.RiseVelocity = 3
	smoke.Size = 6
	smoke.Parent = furnace
	-- Conveyor line, stacks of beams, barrels, puddles
	for x = 0, 50, 2.5 do
		P("Roller", Vector3.new(6, 1.2, 1.2), hx + x, 3.2, 18, Color3.fromRGB(110, 110, 115), Enum.Material.Metal, { Shape = Enum.PartType.Cylinder, CFrame = cf * CFrame.new(hx + x, 3.2, 18) * CFrame.Angles(0, math.rad(90), 0) })
	end
	P("ConveyorFrame", Vector3.new(52, 2.4, 7), hx + 25, 1.4, 18, Color3.fromRGB(200, 160, 40), Enum.Material.Metal)
	for k = 0, 4 do
		P("SteelBeams", Vector3.new(30, 1.6, 6), hx - 45, 1.4 + k * 1.6, 22, STEEL:Lerp(RUST, k * 0.15), Enum.Material.Metal)
	end
	for _ = 1, 14 do
		local x, z = rng:NextNumber(-70, 60), rng:NextNumber(-26, 26)
		if math.abs(z - 18) > 5 then
			local barrel = pole("Barrel", 3.4, 2.4, (cf * CFrame.new(hx + x, 0.6, z)).Position, ({ Color3.fromRGB(40, 70, 130), Color3.fromRGB(150, 40, 30), Color3.fromRGB(200, 160, 40) })[rng:NextInteger(1, 3)], Enum.Material.CorrodedMetal, f)
			barrel.Name = "Barrel"
		end
	end
	for _ = 1, 6 do
		local puddle = P("Puddle", Vector3.new(0.1, rng:NextNumber(4, 9), rng:NextNumber(4, 9)), 0, 0, 0, Color3.fromRGB(60, 70, 75), Enum.Material.Glass, { Transparency = 0.3, Reflectance = 0.3, Shape = Enum.PartType.Cylinder, CanCollide = false })
		puddle.CFrame = cf * CFrame.new(hx + rng:NextNumber(-60, 60), 0.62, rng:NextNumber(-24, 24)) * CFrame.Angles(0, 0, math.rad(90))
	end
	-- Hanging work lamps
	for x = -60, 60, 30 do
		P("LampCord", Vector3.new(0.2, 12, 0.2), hx + x, H - 7, -10, DARK, Enum.Material.Metal)
		local lamp = P("WorkLamp", Vector3.new(2, 1, 2), hx + x, H - 13.5, -10, Color3.fromRGB(255, 230, 170), Enum.Material.Neon)
		local light = Instance.new("PointLight")
		light.Range = 30
		light.Brightness = 0.9
		light.Color = Color3.fromRGB(255, 220, 160)
		light.Parent = lamp
	end

	-- Catwalks: level 1 (y=16) along both long walls; level 2 (y=32) along the north wall
	-- and across the middle. Stairs connect the floor, level 1 and level 2.
	local railColor = Color3.fromRGB(220, 170, 40)
	-- A catwalk from x1..x2, z1..z2 at height y. Long-X walkways get rails on both sides,
	-- with openings (gaps = { {xFrom, xTo} }) on the inner side where stairs or rooms join.
	local function catwalk(x1, x2, z1, z2, y, innerZ, gaps)
		local cx, cz = (x1 + x2) / 2, (z1 + z2) / 2
		local sx, sz = math.abs(x2 - x1), math.abs(z2 - z1)
		P("Catwalk", Vector3.new(sx, 0.5, sz), hx + cx, y, cz, Color3.fromRGB(90, 90, 95), Enum.Material.DiamondPlate)
		local function railRun(fromX, toX, z)
			if toX - fromX > 0.5 then
				P("CatRail", Vector3.new(toX - fromX, 0.3, 0.3), hx + (fromX + toX) / 2, y + 3.2, z, railColor, Enum.Material.Metal)
				P("CatRailLow", Vector3.new(toX - fromX, 0.2, 0.2), hx + (fromX + toX) / 2, y + 1.7, z, railColor, Enum.Material.Metal)
			end
		end
		if sx > sz then
			for _, z in { z1, z2 } do
				if z == innerZ and gaps then
					local from = x1
					for _, g in gaps do
						railRun(from, g[1], z)
						from = g[2]
					end
					railRun(from, x2, z)
				else
					railRun(x1, x2, z)
				end
			end
		else
			for _, x in { x1, x2 } do
				P("CatRail", Vector3.new(0.3, 0.3, sz), hx + x, y + 3.2, cz, railColor, Enum.Material.Metal)
			end
		end
	end
	local function stairs(x1, z, yFrom, yTo, dirX)
		local steps = math.floor(yTo - yFrom)
		for k = 0, steps - 1 do
			P("Stair", Vector3.new(1.4, 0.5, 5), hx + x1 + dirX * k * 1.4, yFrom + (k + 1) * (yTo - yFrom) / steps - 0.25, z, Color3.fromRGB(90, 90, 95), Enum.Material.DiamondPlate)
		end
		local run = steps * 1.4
		local a = cf * CFrame.new(hx + x1, yFrom + 3.4, z + 2.6)
		local b = cf * CFrame.new(hx + x1 + dirX * run, yTo + 3.4, z + 2.6)
		beam("StairRail", a.Position, b.Position, 0.3, railColor, Enum.Material.Metal, f)
		-- Landing at the top
		local landingX = x1 + dirX * (run + 1.6)
		P("StairLanding", Vector3.new(5, 0.5, 6), hx + landingX, yTo, z, Color3.fromRGB(90, 90, 95), Enum.Material.DiamondPlate)
		return landingX
	end
	local southIn, northIn = -Wd / 2 + 7, Wd / 2 - 7
	-- Stairs: floor -> level 1 (south side), level 1 -> level 2 (north side)
	local land1 = stairs(L / 2 - 30, southIn + 3.5, 0.6, 16, -1)
	local land2 = stairs(L / 2 - 26, northIn - 3.5, 16, 32, -1)
	-- Level 1: both long walls and the west end; level 2: the north wall and a bridge across
	catwalk(-L / 2 + 2, L / 2 - 2, -Wd / 2 + 1.5, southIn, 16, southIn, { { land1 - 3, land1 + 3 }, { -71, -49 } })
	catwalk(-L / 2 + 2, L / 2 - 2, northIn, Wd / 2 - 1.5, 16, northIn, { { L / 2 - 30, L / 2 - 22 } })
	catwalk(-L / 2 + 2, -L / 2 + 8, southIn, northIn, 16)
	catwalk(-L / 2 + 2, L / 2 - 2, northIn, Wd / 2 - 1.5, 32, northIn, { { land2 - 3, land2 + 3 }, { -7, 1 } })
	catwalk(-6, 0, southIn + 2, northIn, 32)

	-- Foreman's office up on level 1 at the west end (opens onto the south catwalk), with the old safe
	local ox, oz = -60, -18
	local plaster = Color3.fromRGB(190, 180, 160)
	P("OfficeFloor", Vector3.new(20, 0.5, 14), hx + ox, 16, oz, Color3.fromRGB(110, 90, 70), Enum.Material.WoodPlanks)
	P("OfficeWallN", Vector3.new(20, 3, 0.6), hx + ox, 17.6, oz + 7, plaster, Enum.Material.Plaster)
	P("OfficeWindow", Vector3.new(20, 4, 0.4), hx + ox, 21.1, oz + 7, Color3.fromRGB(150, 160, 140), Enum.Material.Glass, { Transparency = 0.5 })
	P("OfficeWallNTop", Vector3.new(20, 2, 0.6), hx + ox, 24.1, oz + 7, plaster, Enum.Material.Plaster)
	P("OfficeWallE", Vector3.new(0.6, 9, 14), hx + ox + 10, 20.7, oz, plaster, Enum.Material.Plaster)
	P("OfficeWallW", Vector3.new(0.6, 9, 14), hx + ox - 10, 20.7, oz, plaster, Enum.Material.Plaster)
	P("OfficeRoof", Vector3.new(21, 0.5, 15), hx + ox, 25.4, oz, Color3.fromRGB(120, 115, 110), Enum.Material.CorrodedMetal)
	local officeSign = P("OfficeSign", Vector3.new(8, 1.4, 0.3), hx + ox, 24, oz - 7, Color3.fromRGB(230, 225, 210), Enum.Material.SmoothPlastic)
	signText(officeSign, Enum.NormalId.Front, "FOREMAN", Color3.fromRGB(40, 40, 40), Enum.Font.Michroma)
	P("Desk", Vector3.new(6, 2.6, 3), hx + ox - 2, 17.55, oz + 2, Color3.fromRGB(90, 60, 40), Enum.Material.Wood)
	P("OldPhone", Vector3.new(1, 0.5, 1), hx + ox - 3.5, 19.1, oz + 2, DARK, Enum.Material.SmoothPlastic)
	P("Papers", Vector3.new(1.6, 0.1, 2), hx + ox - 1, 18.9, oz + 2, Color3.fromRGB(230, 220, 190), Enum.Material.SmoothPlastic)
	P("FilingCabinet", Vector3.new(2.4, 5, 2.4), hx + ox + 7.5, 18.75, oz + 5, Color3.fromRGB(110, 120, 110), Enum.Material.Metal)
	local calendar = P("Calendar", Vector3.new(2.6, 3.4, 0.2), hx + ox + 6, 21.5, oz + 6.5, WHITE, Enum.Material.SmoothPlastic)
	signText(calendar, Enum.NormalId.Front, "NOV\n1986", Color3.fromRGB(150, 30, 30))
	local safe = P("OldSafe", Vector3.new(3, 3.6, 3), hx + ox - 7.5, 18.05, oz + 4.5, Color3.fromRGB(50, 55, 50), Enum.Material.Metal)
	P("SafeDial", Vector3.new(0.3, 1, 1), hx + ox - 7.5, 18.4, oz + 2.9, GOLD, Enum.Material.Metal)
	stashPrompt(safe, "MillOffice", "Search the old safe", 1500, 120, "MillOffice")

	-- Roof access: a ladder from level 2 up through a gap in the roof to a hatch platform
	local ladderX = 44
	local ladder = Instance.new("TrussPart")
	ladder.Name = "RoofLadder"
	ladder.Anchored = true
	ladder.Size = Vector3.new(2, 18, 2)
	ladder.CFrame = cf * CFrame.new(hx + ladderX, 32 + 9.25, Wd / 2 - 3)
	ladder.Color = railColor
	ladder.Parent = f
	partCount += 1
	P("RoofHatch", Vector3.new(6, 1, 6), hx + ladderX, H + 1.5, Wd / 2 - 7, Color3.fromRGB(90, 90, 95), Enum.Material.DiamondPlate)
	P("RoofWalk", Vector3.new(4, 0.6, Wd - 2), hx + ladderX - 5, H + 1.3, 0, Color3.fromRGB(90, 90, 95), Enum.Material.DiamondPlate)
	P("RoofWalkX", Vector3.new(ladderX + 40, 0.6, 4), hx + (ladderX - 5 - 40) / 2 - 2, H + 1.3, -Wd / 2 + 4, Color3.fromRGB(90, 90, 95), Enum.Material.DiamondPlate)

	-- Three smokestacks behind the hall; the middle one has a ladder to a platform at the top
	for k = -1, 1 do
		local sx = hx - 40 + k * 32
		local base = (cf * CFrame.new(sx, 0, -Wd / 2 - 18)).Position
		local height = if k == 0 then 120 else 100
		pole("Smokestack", height, 11, base, Color3.fromRGB(140, 70, 50), Enum.Material.Brick, f)
		for band = 1, 3 do
			pole("StackBand", 1.6, 11.6, base + Vector3.new(0, height - band * 7, 0), if band % 2 == 1 then Color3.fromRGB(230, 225, 215) else Color3.fromRGB(180, 40, 30), Enum.Material.SmoothPlastic, f)
		end
		if k == 0 then
			-- Walkway from the roof to the stack, then the ladder up
			P("StackWalk", Vector3.new(4, 0.6, 18), sx, H + 1, -Wd / 2 - 8, Color3.fromRGB(90, 90, 95), Enum.Material.DiamondPlate)
			local stackLadder = Instance.new("TrussPart")
			stackLadder.Name = "StackLadder"
			stackLadder.Anchored = true
			stackLadder.Size = Vector3.new(2, height - H + 4, 2)
			stackLadder.CFrame = cf * CFrame.new(sx, H + 1 + (height - H + 4) / 2, -Wd / 2 - 11.5)
			stackLadder.Color = railColor
			stackLadder.Parent = f
			partCount += 1
			local top = base + Vector3.new(0, height, 0)
			local ring = part("StackPlatform", Vector3.new(1, 11, 11), CFrame.new(top + Vector3.new(0, 0.5, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(90, 90, 95), Enum.Material.DiamondPlate, f)
			ring.Shape = Enum.PartType.Cylinder
			for n = 0, 11 do
				local angle = n / 12 * math.pi * 2
				if n ~= 3 then
					part("StackRail", Vector3.new(0.3, 3, 0.3), top + Vector3.new(math.cos(angle) * 5.2, 2.5, math.sin(angle) * 5.2), railColor, Enum.Material.Metal, f)
				end
			end
			local stash = part("RustyLockbox", Vector3.new(2.4, 1.6, 1.6), top + Vector3.new(-2.5, 1.8, 0), Color3.fromRGB(150, 60, 30), Enum.Material.CorrodedMetal, f)
			stashPrompt(stash, "MillSummit", "Open the lockbox", 3000, 250, "MillSummit")
			local beacon = part("Beacon", Vector3.new(1, 1, 1), top + Vector3.new(0, 4, 0), Color3.fromRGB(255, 40, 40), Enum.Material.Neon, f, { CanCollide = false })
			local light = Instance.new("PointLight")
			light.Color = Color3.fromRGB(255, 50, 50)
			light.Range = 20
			light.Parent = beacon
		end
	end
	-- Water tower, rail spur with ore cars, and a rusty pickup in the yard
	local wt = (cf * CFrame.new(90, 0, 80)).Position
	for _, d in { Vector3.new(-6, 0, -6), Vector3.new(6, 0, -6), Vector3.new(-6, 0, 6), Vector3.new(6, 0, 6) } do
		part("TowerLeg", Vector3.new(1, 40, 1), wt + d + Vector3.new(0, 20, 0), STEEL, Enum.Material.Metal, f)
	end
	pole("WaterTank", 14, 18, wt + Vector3.new(0, 40, 0), RUST, Enum.Material.CorrodedMetal, f)
	for _, z in { -3, 3 } do
		P("Rail", Vector3.new(260, 0.6, 0.5), 0, 0.6, -95 + z, Color3.fromRGB(110, 90, 80), Enum.Material.Metal)
	end
	for x = -125, 125, 4 do
		P("Tie", Vector3.new(1.4, 0.4, 9), x, 0.4, -95, Color3.fromRGB(90, 70, 55), Enum.Material.Wood)
	end
	for k = 0, 2 do
		P("OreCar", Vector3.new(16, 7, 9), -40 + k * 18, 5, -95, RUST, Enum.Material.CorrodedMetal)
		P("Ore", Vector3.new(15, 1, 8), -40 + k * 18, 8.6, -95, Color3.fromRGB(60, 50, 45), Enum.Material.Slate)
	end
	-- Graffiti from urban explorers, a locker room corner, a broken-down forklift, warning signs
	local tags = { { "TRINITY\nLIVES", Color3.fromRGB(255, 90, 140) }, { "EXPLORE\nDALLAS", Color3.fromRGB(80, 220, 255) }, { "'86\nNEVER FORGET", Color3.fromRGB(255, 200, 60) }, { "CLIMB IT\nIF U DARE", Color3.fromRGB(140, 255, 120) } }
	for k, tag in tags do
		local x = -60 + (k - 1) * 36
		local panel = P("Graffiti", Vector3.new(14, 7, 0.2), hx + x, 7, -Wd / 2 + 0.75, Color3.fromRGB(70, 60, 55), Enum.Material.Concrete)
		signText(panel, Enum.NormalId.Back, tag[1], tag[2], Enum.Font.PermanentMarker)
	end
	for k = 0, 7 do
		P("OldLocker", Vector3.new(1.6, 6.5, 1.4), hx - L / 2 + 4 + k * 1.7, 3.85, Wd / 2 - 9, Color3.fromRGB(90, 110, 100):Lerp(RUST, rng:NextNumber() * 0.6), Enum.Material.CorrodedMetal, { CFrame = cf * CFrame.new(hx - L / 2 + 4 + k * 1.7, 3.85, Wd / 2 - 9) * CFrame.Angles(0, 0, if k == 5 then math.rad(8) else 0) })
	end
	P("HardHat", Vector3.new(1.4, 0.8, 1.6), hx - L / 2 + 6, 7.5, Wd / 2 - 9, Color3.fromRGB(240, 200, 40), Enum.Material.SmoothPlastic)
	local fl = framer(cf * CFrame.new(hx + 40, 0.6, -14) * CFrame.Angles(0, math.rad(30), 0), f)
	fl("ForkliftBody", Vector3.new(4, 3, 6), 0, 2.4, 0, Color3.fromRGB(220, 170, 40), Enum.Material.CorrodedMetal)
	fl("ForkliftCage", Vector3.new(4, 4, 0.3), 0, 5.9, 1, DARK, Enum.Material.Metal, { Transparency = 0.4 })
	fl("Mast", Vector3.new(3, 7, 0.6), 0, 3.5, -3.4, DARK, Enum.Material.Metal)
	for _, sx in { -1, 1 } do
		fl("Fork", Vector3.new(0.4, 0.3, 4), sx * 0.9, 0.5, -5.4, DARK, Enum.Material.Metal)
		fl("Wheel", Vector3.new(0.8, 1.8, 1.8), sx * 2, 0.9, -1.6, DARK, Enum.Material.Rubber, { Shape = Enum.PartType.Cylinder })
	end
	local danger = P("DangerSign", Vector3.new(0.3, 3, 5), hx + L / 2 - 1.2, 10, -10, Color3.fromRGB(240, 220, 40), Enum.Material.SmoothPlastic)
	signText(danger, Enum.NormalId.Left, "DANGER\nFALLING DEBRIS", DARK)
	addZone(cf * CFrame.new(hx, 20, 0), Vector3.new(L, 44, Wd), "Visit_Mill", "Trinity Steel Works")
	parkedCar(f, cf * CFrame.new(110, 0.3, -40) * CFrame.Angles(0, math.rad(25), 0), carSpec("Truck", Vector3.new(7.2, 3.1, 14.5), Color3.fromRGB(120, 80, 60)))
	table.insert(placed, { Center = c, Radius = 190 })
	return c
end

local function road(folder, a, b, width)
	local dir = b - a
	local mid = (a + b) / 2
	local cf = CFrame.lookAt(mid, b)
	part("CountryRoad", Vector3.new(width, 0.4, dir.Magnitude), cf, ASPHALT, Enum.Material.Asphalt, folder)
	part("CenterLine", Vector3.new(0.4, 0.05, dir.Magnitude), cf * CFrame.new(0, 0.225, 0), YELLOW, Enum.Material.SmoothPlastic, folder, { CanCollide = false })
end

----------------------------------------------------------------------
-- Terrain grass over the countryside
----------------------------------------------------------------------
local function skipZone(position)
	local flat = Vector3.new(position.X, 0, position.Z)
	if (flat - TownData.Lake.Center).Magnitude < TownData.Lake.Radius + 230 then
		return true
	end
	return false
end

local function terrainCountryside(root)
	local terrain = workspace.Terrain
	pcall(function()
		terrain.Decoration = true
	end)
	terrain:SetMaterialColor(Enum.Material.Grass, Color3.fromRGB(96, 142, 62))
	terrain:SetMaterialColor(Enum.Material.LeafyGrass, Color3.fromRGB(110, 140, 58))
	terrain:SetMaterialColor(Enum.Material.Ground, Color3.fromRGB(130, 105, 75))
	-- Push the old flat grass plates just under the terrain surface
	local countryside = root.Parent and root.Parent:FindFirstChild("Countryside", true)
	if countryside then
		for _, tile in countryside:GetChildren() do
			if tile.Name == "Grassland" and tile:IsA("BasePart") then
				tile.Position = Vector3.new(tile.Position.X, -1.15, tile.Position.Z)
			end
		end
	end
	local cell = 128
	local count = 0
	for x = -3072, 3072 - cell, cell do
		for z = -3072, 3072 - cell, cell do
			local cx, cz = x + cell / 2, z + cell / 2
			local inCity = x >= -1024 and x + cell <= 1024 and z >= -1024 and z + cell <= 1024
			if not inCity and not skipZone(Vector3.new(cx, 0, cz)) then
				terrain:FillBlock(CFrame.new(cx, -2, cz), Vector3.new(cell, 4, cell), Enum.Material.Grass)
				count += 1
				if count % 60 == 0 then
					task.wait()
				end
			end
		end
	end
	-- Patches of leafy grass and dirt so it doesn't look like a golf course
	for _ = 1, 220 do
		local p = Vector3.new(rng:NextNumber(-3000, 3000), 0, rng:NextNumber(-3000, 3000))
		if (math.abs(p.X) > 1060 or math.abs(p.Z) > 1060) and not skipZone(p) then
			local material = if rng:NextNumber() < 0.75 then Enum.Material.LeafyGrass else Enum.Material.Ground
			terrain:FillCylinder(CFrame.new(p.X, -2, p.Z), 4, rng:NextNumber(10, 34), material)
		end
	end
	task.wait()
	-- Carve the terrain out from under anything flat sitting on the ground (roads, lots, floors)
	-- so grass blades never poke up through them.
	local carved = 0
	local function carve(p)
		if not p:IsA("BasePart") or p.Name == "Grassland" or p.Name == "Baseplate" or p.Transparency >= 1 then
			return
		end
		local pos = p.Position
		if math.abs(pos.X) < 1030 and math.abs(pos.Z) < 1030 then
			return
		end
		if skipZone(pos) then
			return
		end
		local cf = p.CFrame
		local half = p.Size / 2
		local r = cf.RightVector
		local u = cf.UpVector
		local l = cf.LookVector
		local ey = math.abs(r.Y) * half.X + math.abs(u.Y) * half.Y + math.abs(l.Y) * half.Z
		local bottom = pos.Y - ey
		if bottom < -1.5 or bottom > 2.5 then
			return
		end
		if math.abs(u.Y) > 0.97 then
			if p.Size.X * p.Size.Z < 6 then
				return
			end
			local flatLook = Vector3.new(l.X, 0, l.Z)
			if flatLook.Magnitude < 0.01 then
				flatLook = Vector3.new(0, 0, -1)
			end
			local center = Vector3.new(pos.X, -2, pos.Z)
			terrain:FillBlock(CFrame.lookAt(center, center + flatLook), Vector3.new(p.Size.X + 1.5, 4, p.Size.Z + 1.5), Enum.Material.Air)
		else
			local ex = math.abs(r.X) * half.X + math.abs(u.X) * half.Y + math.abs(l.X) * half.Z
			local ez = math.abs(r.Z) * half.X + math.abs(u.Z) * half.Y + math.abs(l.Z) * half.Z
			if ex * ez * 4 < 6 or ex * ez > 4000 then
				return
			end
			terrain:FillBlock(CFrame.new(pos.X, -2, pos.Z), Vector3.new(ex * 2 + 1.5, 4, ez * 2 + 1.5), Enum.Material.Air)
		end
		carved += 1
		if carved % 250 == 0 then
			task.wait()
		end
	end
	for _, d in workspace:GetDescendants() do
		if d:IsA("BasePart") and not d:IsDescendantOf(workspace.Terrain) then
			local model = d:FindFirstAncestorOfClass("Model")
			if not (model and Players:GetPlayerFromCharacter(model)) then
				carve(d)
			end
		end
	end
	print(string.format("[CountryService] Terrain grass: %d cells, carved under %d flat parts", count, carved))
end

----------------------------------------------------------------------
-- Lifecycle
----------------------------------------------------------------------
function CountryService:Init() end

function CountryService:Start()
	local map = workspace:FindFirstChild("Map") or workspace
	local towns = map:FindFirstChild("Towns") or map
	local root = folderOf("Country", towns)
	for _, town in TownData.Towns do
		buildCivic(root, town)
	end
	local okMill, errMill = pcall(steelMill, root)
	if not okMill then
		warn("[CountryService] steel mill failed:", errMill)
	else
		-- Road from the I-635 corner out to the mill gate
		local h = TownData.Loop.Half
		road(root, Vector3.new(-h - 12, 0, h + 12), TownData.Mill.Center + Vector3.new(160, 0, 0), 24)
	end
	local okDrive, errDrive = pcall(driveIn, root)
	if not okDrive then
		warn("[CountryService] drive-in failed:", errDrive)
	else
		local h = TownData.Loop.Half
		road(root, Vector3.new(h + 12, 0, h + 12), TownData.DriveIn.Center + Vector3.new(-60, 0, 62), 24)
	end
	for _, town in TownData.Towns do
		local ok, err = pcall(travelStop, root, town)
		if not ok then
			warn("[CountryService] travel stop failed:", town.Id, err)
		end
	end
	pcall(powerLines, root)
	local counts = { Ranch = 0, Farm = 0, Oil = 0, Flowers = 0 }
	for _ = 1, 6 do
		local spot = findSpot(140)
		if spot then
			local okPlace, errPlace = pcall(ranch, root, spot)
			if not okPlace then
				warn("[CountryService] ranch failed:", errPlace)
			end
			counts.Ranch += 1
		end
	end
	for _ = 1, 7 do
		local spot = findSpot(75)
		if spot then
			local okPlace, errPlace = pcall(cropFarm, root, spot)
			if not okPlace then
				warn("[CountryService] cropFarm failed:", errPlace)
			end
			counts.Farm += 1
		end
	end
	for _ = 1, 6 do
		local spot = findSpot(50)
		if spot then
			local okPlace, errPlace = pcall(oilField, root, spot)
			if not okPlace then
				warn("[CountryService] oilField failed:", errPlace)
			end
			counts.Oil += 1
		end
	end
	for _ = 1, 45 do
		local spot = findSpot(14)
		if spot then
			local okPlace, errPlace = pcall(bluebonnets, root, spot)
			if not okPlace then
				warn("[CountryService] bluebonnets failed:", errPlace)
			end
			counts.Flowers += 1
		end
	end
	print(string.format("[CountryService] Built civic buildings in %d towns, steel mill, drive-in, %d travel stops, %d ranches, %d farms, %d oil fields, %d bluebonnet patches (%d parts)", #TownData.Towns, #TownData.Towns, counts.Ranch, counts.Farm, counts.Oil, counts.Flowers, partCount))
	-- Walking into a building or place fires its visit event (missions use these)
	local lastVisit = {}
	Players.PlayerRemoving:Connect(function(player)
		lastVisit[player] = nil
		choreTimes[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			for _, player in Players:GetPlayers() do
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				if root then
					local seen = lastVisit[player] or {}
					lastVisit[player] = seen
					for _, zone in zones do
						local p = zone.CFrame:PointToObjectSpace(root.Position)
						if math.abs(p.X) <= zone.Half.X and math.abs(p.Y) <= zone.Half.Y + 4 and math.abs(p.Z) <= zone.Half.Z then
							local now = os.clock()
							if not seen[zone] or now - seen[zone] > 90 then
								if not seen[zone] or now - seen[zone] > 300 then
									RemoteService:FireClient(player, "Notify", "Welcome to " .. zone.Label)
								end
								GameEvents.Fire(player, zone.Event, 1)
							end
							seen[zone] = now
						end
					end
				end
			end
		end
	end)
	print(string.format("[CountryService] %d walk-in places with visit zones", #zones))
	-- Terrain last, after every other service has put its things down
	task.delay(4, function()
		local ok, err = pcall(terrainCountryside, root)
		if not ok then
			warn("[CountryService] terrain failed:", err)
		end
	end)
end

return CountryService
