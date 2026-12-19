-- TrafficController
-- Location: StarterPlayer > StarterPlayerScripts > Controllers > TrafficController (ModuleScript)
-- City traffic, drawn on each player's own screen (like the pedestrians), so it costs the
-- server nothing:
--   * AI cars (sedans, taxis, pickups, SUVs, DART buses...) drive in the right-hand lanes
--     around the camera, keep their distance, and stop for anyone standing in the road.
--   * Traffic lights in the busy middle of the city: cars stop on red.
--   * When you're WANTED, Dallas PD cruisers with flashing red/blue light bars come down
--     the road at you (the officers that arrest you are still run by the server).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CityLayout = require(Shared:WaitForChild("CityLayout"))
local CarModels = require(Shared:WaitForChild("CarModels"))

local player = Players.LocalPlayer
local isMobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

local TrafficController = {}

local ROAD_Y = 0.2
local LANE = 7
local LINES = CityLayout.RoadLines()
local EDGE = LINES[#LINES] + 5
local LIT = 430 -- intersections closer than this to the city center have traffic lights
local MAX_CARS = if isMobile then 12 else 28
local SPAWN_MIN, SPAWN_MAX = 70, 320
local DESPAWN = 420

local TYPES = {
	{ Weight = 26, Spec = { Id = "Sedan", Style = "Sedan", Size = Vector3.new(6.5, 2.3, 13) }, Colors = true },
	{ Weight = 12, Spec = { Id = "Hatch", Style = "Hatch", Size = Vector3.new(6, 2.2, 11) }, Colors = true },
	{ Weight = 14, Spec = { Id = "Taxi", Style = "Taxi", Size = Vector3.new(6.5, 2.3, 13), Color = Color3.fromRGB(250, 200, 30) } },
	{ Weight = 14, Spec = { Id = "Truck", Style = "Truck", Size = Vector3.new(7.5, 3.2, 15) }, Colors = true },
	{ Weight = 12, Spec = { Id = "SUV", Style = "SUV", Size = Vector3.new(7.4, 3, 15) }, Colors = true },
	{ Weight = 6, Spec = { Id = "Muscle", Style = "Muscle", Size = Vector3.new(7, 2.1, 14) }, Colors = true },
	{ Weight = 5, Spec = { Id = "Bus", Style = "Bus", Size = Vector3.new(8.5, 5.5, 30), Color = Color3.fromRGB(245, 245, 245) } },
	{ Weight = 4, Spec = { Id = "Police", Style = "Police", Size = Vector3.new(6.6, 2.3, 13.4), Color = Color3.fromRGB(20, 22, 28) }, Police = true },
}
local PAINT = {
	Color3.fromRGB(200, 40, 45), Color3.fromRGB(40, 70, 150), Color3.fromRGB(230, 230, 235), Color3.fromRGB(30, 30, 34),
	Color3.fromRGB(120, 125, 130), Color3.fromRGB(60, 110, 70), Color3.fromRGB(150, 110, 70), Color3.fromRGB(90, 40, 120),
	Color3.fromRGB(220, 140, 40), Color3.fromRGB(110, 170, 200),
}

local folder
local cars = {} -- list of car records
local chasers = {} -- police cruisers chasing a wanted player
local lightHeads = {} -- traffic light lamps: { Axis = "X"|"Z", Color = "R"|"Y"|"G", Part }
local random = Random.new()

----------------------------------------------------------------------
-- Helpers
----------------------------------------------------------------------
local function pickType()
	local total = 0
	for _, t in TYPES do
		total += t.Weight
	end
	local roll = random:NextNumber() * total
	for _, t in TYPES do
		roll -= t.Weight
		if roll <= 0 then
			return t
		end
	end
	return TYPES[1]
end

-- Position + facing for a car on lane (axis, line, dir) at distance s along the road
local function laneCFrame(axis, line, dir, s)
	if axis == "X" then
		local position = Vector3.new(s, ROAD_Y, line + LANE * dir)
		return CFrame.lookAt(position, position + Vector3.new(dir, 0, 0))
	end
	local position = Vector3.new(line - LANE * dir, ROAD_Y, s)
	return CFrame.lookAt(position, position + Vector3.new(0, 0, dir))
end

local function nearestLine(value)
	local best = LINES[1]
	for _, line in LINES do
		if math.abs(value - line) < math.abs(value - best) then
			best = line
		end
	end
	return best
end

-- Which light phase is on right now: everyone sees the same lights (server clock)
local CYCLE = 24
local function lightFor(axis)
	local t = workspace:GetServerTimeNow() % CYCLE
	if axis == "Z" then
		return if t < 10 then "G" elseif t < 12 then "Y" else "R"
	end
	return if t < 12 then "R" elseif t < 22 then "G" else "Y"
end

----------------------------------------------------------------------
-- Building car models (anchored, moved every frame with BulkMoveTo)
----------------------------------------------------------------------
local function buildCar(spec, color)
	local vehicle = table.clone(spec)
	vehicle.Color = color or spec.Color or PAINT[random:NextInteger(1, #PAINT)]
	local model = Instance.new("Model")
	model.Name = "Traffic_" .. spec.Id
	CarModels.Build(vehicle, model, nil, CFrame.new(), true)
	local parts, offsets = {}, {}
	local red, blue = {}, {}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.CanCollide = part.Name == "Body" -- your car bumps into them; people never get stuck in them
			part.CanTouch = false
			part.CanQuery = false
			table.insert(parts, part)
			table.insert(offsets, part.CFrame)
			if part.Name == "PoliceLightRed" then
				table.insert(red, part)
			elseif part.Name == "PoliceLightBlue" then
				table.insert(blue, part)
			end
		end
	end
	model.Parent = folder
	return model, parts, offsets, red, blue
end

local function place(car)
	local cframe = laneCFrame(car.Axis, car.Line, car.Dir, car.S)
	car.CFrame = cframe
	local targets = car.Targets
	for i, offset in car.Offsets do
		targets[i] = cframe * offset
	end
	workspace:BulkMoveTo(car.Parts, targets, Enum.BulkMoveMode.FireCFrameChanged)
end

local function newCar(typeInfo, axis, line, dir, s, speed)
	local model, parts, offsets, red, blue = buildCar(typeInfo.Spec, if typeInfo.Colors then PAINT[random:NextInteger(1, #PAINT)] else nil)
	local car = {
		Model = model, Parts = parts, Offsets = offsets, Targets = table.create(#parts),
		Red = red, Blue = blue, Police = typeInfo.Police == true,
		Axis = axis, Line = line, Dir = dir, S = s,
		Cruise = speed, Speed = speed, Length = typeInfo.Spec.Size.Z * CarModels.Scale,
	}
	place(car)
	return car
end

local function removeCar(car)
	car.Model:Destroy()
end

----------------------------------------------------------------------
-- Spawning around the camera
----------------------------------------------------------------------
local function spawnAround(center)
	local axis = if random:NextNumber() < 0.5 then "X" else "Z"
	local perpendicular = if axis == "X" then center.Z else center.X
	local along = if axis == "X" then center.X else center.Z
	local candidates = {}
	for _, line in LINES do
		if math.abs(line - perpendicular) < SPAWN_MAX then
			table.insert(candidates, line)
		end
	end
	if #candidates == 0 then
		return nil
	end
	-- Half the cars go on the roads closest to you, so your street always has traffic
	local line = if random:NextNumber() < 0.5 then nearestLine(perpendicular) else candidates[random:NextInteger(1, #candidates)]
	local dir = if random:NextNumber() < 0.5 then 1 else -1
	local s = along + (if random:NextNumber() < 0.5 then 1 else -1) * random:NextNumber(SPAWN_MIN, SPAWN_MAX)
	if math.abs(s) > EDGE - 20 then
		return nil
	end
	-- Don't drop a car right on top of another one
	for _, other in cars do
		if other.Axis == axis and other.Line == line and other.Dir == dir and math.abs(other.S - s) < 30 then
			return nil
		end
	end
	local typeInfo = pickType()
	return newCar(typeInfo, axis, line, dir, s, random:NextNumber(24, 36) * (if typeInfo.Spec.Id == "Bus" then 0.75 else 1))
end

----------------------------------------------------------------------
-- Traffic lights (built locally at the busy intersections)
----------------------------------------------------------------------
local function lamp(parent, cframe, axis, colorName)
	local part = Instance.new("Part")
	part.Name = "Lamp"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.new(1.2, 1.2, 1.2)
	part.CFrame = cframe
	part.Material = Enum.Material.SmoothPlastic
	part.Color = Color3.fromRGB(40, 40, 40)
	part.Parent = parent
	table.insert(lightHeads, { Axis = axis, Color = colorName, Part = part })
end

local LAMP_COLORS = { R = Color3.fromRGB(255, 40, 40), Y = Color3.fromRGB(255, 190, 30), G = Color3.fromRGB(40, 230, 90) }

local function signalPart(parent, name, size, cframe, color, material)
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material or Enum.Material.Metal
	part.Parent = parent
	return part
end

-- Texas-style signals: a pole on two opposite corners, each with two mast arms reaching
-- out over the lanes; the signal heads hang at the ends facing the oncoming cars.
local function buildLights()
	local lightsFolder = Instance.new("Folder")
	lightsFolder.Name = "TrafficLights"
	lightsFolder.Parent = folder
	local poleColor = Color3.fromRGB(60, 62, 66)
	for _, x in LINES do
		for _, z in LINES do
			if math.abs(x) < LIT and math.abs(z) < LIT then
				for _, s in { 1, -1 } do
					local foot = Vector3.new(x + s * 17, 0.6, z + s * 17)
					signalPart(lightsFolder, "SignalPole", Vector3.new(1, 15, 1), CFrame.new(foot + Vector3.new(0, 7.5, 0)), poleColor)
					-- Arm over the north/south road (for cars moving along Z) and over the east/west road
					for _, arm in { { Axis = "Z", Dir = Vector3.new(-s, 0, 0), Face = Vector3.new(0, 0, s) }, { Axis = "X", Dir = Vector3.new(0, 0, -s), Face = Vector3.new(s, 0, 0) } } do
						local armEnd = foot + arm.Dir * 12 + Vector3.new(0, 14, 0)
						local armStart = foot + Vector3.new(0, 14, 0)
						signalPart(lightsFolder, "SignalArm", Vector3.new(0.5, 0.5, 12), CFrame.lookAt((armStart + armEnd) / 2, armEnd), poleColor)
						local headCenter = armEnd - Vector3.new(0, 2.6, 0)
						signalPart(lightsFolder, "SignalHead", Vector3.new(1.8, 4.6, 1.8), CFrame.lookAt(headCenter, headCenter + arm.Face), Color3.fromRGB(35, 35, 30), Enum.Material.SmoothPlastic)
						signalPart(lightsFolder, "Backplate", Vector3.new(2.8, 5.4, 0.15), CFrame.lookAt(headCenter - arm.Face * 0.9, headCenter), Color3.fromRGB(20, 20, 20), Enum.Material.SmoothPlastic)
						for i, colorName in { "R", "Y", "G" } do
							local y = 1.4 - (i - 1) * 1.4
							lamp(lightsFolder, CFrame.new(headCenter + arm.Face * 0.85 + Vector3.new(0, y, 0)), arm.Axis, colorName)
						end
					end
				end
			end
		end
	end
end

local currentPhase = { X = "", Z = "" }
local function updateLights()
	for _, axis in { "X", "Z" } do
		local phase = lightFor(axis)
		if phase ~= currentPhase[axis] then
			currentPhase[axis] = phase
			for _, headLamp in lightHeads do
				if headLamp.Axis == axis then
					local on = headLamp.Color == phase
					headLamp.Part.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
					headLamp.Part.Color = if on then LAMP_COLORS[headLamp.Color] else Color3.fromRGB(40, 40, 40)
				end
			end
		end
	end
end

----------------------------------------------------------------------
-- Driving
----------------------------------------------------------------------
local function peopleAhead(car, characters)
	-- Is anyone standing in this car's lane just ahead? (then it stops)
	local look = car.CFrame.LookVector
	for _, root in characters do
		local offset = root.Position - car.CFrame.Position
		local ahead = offset:Dot(look)
		if ahead > 0 and ahead < car.Length / 2 + 12 then
			local side = (offset - look * ahead).Magnitude
			if side < 4.5 and math.abs(offset.Y) < 8 then
				return true
			end
		end
	end
	return false
end

local function drive(car, deltaTime, characters, ignoreLights)
	local target = car.Cruise
	-- Keep distance from the car in front
	for _, other in cars do
		if other ~= car and other.Axis == car.Axis and other.Line == car.Line and other.Dir == car.Dir then
			local gap = (other.S - car.S) * car.Dir - (other.Length + car.Length) / 2
			if gap > -2 and gap < 14 then
				target = math.min(target, math.max(0, (gap - 3) * 2))
			end
		end
	end
	-- Red lights
	if not ignoreLights and math.abs(car.Line) < LIT then
		for _, cross in LINES do
			if math.abs(cross) < LIT then
				local stopAt = cross - car.Dir * (18 + car.Length / 2)
				local distance = (stopAt - car.S) * car.Dir
				if distance > -1 and distance < 45 then
					local phase = lightFor(car.Axis)
					if phase == "R" or (phase == "Y" and distance > 8) then
						target = math.min(target, math.max(0, distance * 1.2))
					end
				end
			end
		end
	end
	if peopleAhead(car, characters) then
		target = 0
	end
	local rate = if target < car.Speed then 40 else 14
	car.Speed += math.clamp(target - car.Speed, -rate * deltaTime, rate * deltaTime)
	car.S += car.Speed * car.Dir * deltaTime
	place(car)
end

local flashTime = 0
local function flash(car)
	local on = math.floor(flashTime * 5) % 2 == 0
	for _, part in car.Red do
		part.Transparency = if on then 0 else 0.8
	end
	for _, part in car.Blue do
		part.Transparency = if on then 0.8 else 0
	end
end

----------------------------------------------------------------------
-- Police chasing a wanted player
----------------------------------------------------------------------
local POLICE_TYPE = nil
local function spawnChaser(target)
	-- Put a cruiser on the road nearest the player, ~170 studs away, heading toward them
	local lineX, lineZ = nearestLine(target.X), nearestLine(target.Z)
	local axis, line, along
	if math.abs(target.Z - lineZ) < math.abs(target.X - lineX) then
		axis, line, along = "X", lineZ, target.X
	else
		axis, line, along = "Z", lineX, target.Z
	end
	local dir = if random:NextNumber() < 0.5 then 1 else -1
	local s = along - dir * random:NextNumber(150, 200)
	if math.abs(s) > EDGE - 10 then
		dir = -dir
		s = along - dir * 170
	end
	local car = newCar(POLICE_TYPE, axis, line, dir, s, 70)
	car.Chaser = true
	return car
end

----------------------------------------------------------------------
function TrafficController:Init()
	folder = Instance.new("Folder")
	folder.Name = "Traffic" -- made by this LocalScript: only this player sees it
	folder.Parent = workspace
	for _, t in TYPES do
		if t.Police then
			POLICE_TYPE = t
		end
	end
end

function TrafficController:Start()
	buildLights()
	local spawnTimer = 0
	local characters = {}
	RunService.Heartbeat:Connect(function(deltaTime)
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		flashTime += deltaTime
		local center = camera.CFrame.Position
		local indoors = player:GetAttribute("Indoors") == true

		table.clear(characters)
		for _, other in Players:GetPlayers() do
			local root = other.Character and other.Character:FindFirstChild("HumanoidRootPart")
			local humanoid = other.Character and other.Character:FindFirstChildOfClass("Humanoid")
			if root and not (humanoid and humanoid.SeatPart) then
				table.insert(characters, root)
			end
		end

		-- Normal traffic
		for i = #cars, 1, -1 do
			local car = cars[i]
			local far = (car.CFrame.Position - center).Magnitude > DESPAWN
			if far or math.abs(car.S) > EDGE or indoors then
				removeCar(car)
				table.remove(cars, i)
			else
				drive(car, deltaTime, characters, false)
				if car.Police then
					flash(car)
				end
			end
		end
		spawnTimer += deltaTime
		if spawnTimer > 0.35 and not indoors and center.Y < 150 then
			spawnTimer = 0
			if #cars < MAX_CARS then
				local car = spawnAround(center)
				if car then
					table.insert(cars, car)
				end
			end
		end

		-- Police cruisers while you're wanted (one per star, up to 3)
		local stars = player:GetAttribute("WantedStars") or 0
		local wanted = if indoors then 0 else math.min(stars, 3)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		for i = #chasers, 1, -1 do
			local car = chasers[i]
			local passed = root and (car.S - (if car.Axis == "X" then root.Position.X else root.Position.Z)) * car.Dir > 140
			if i > wanted or not root or passed or (car.CFrame.Position - center).Magnitude > 600 then
				removeCar(car)
				table.remove(chasers, i)
			else
				drive(car, deltaTime, characters, true)
				flash(car)
			end
		end
		if root and #chasers < wanted then
			table.insert(chasers, spawnChaser(root.Position))
		end
	end)

	-- Traffic lights change a few times a second at most
	task.spawn(function()
		while true do
			updateLights()
			task.wait(0.25)
		end
	end)
end

return TrafficController
