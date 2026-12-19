-- VehicleService
-- Location: ServerScriptService > Services > VehicleService (ModuleScript)
-- Cars: the Empire Motors dealership (City Plaza), buying cars with cash, spawning your
-- car onto the nearest road, and driving. The server checks every purchase and spawn.
-- Saved in data.Vehicles = { Owned = { [vehicleId] = true } }
--
-- How driving works: each car has an invisible, frictionless "Base" that slides on the road.
-- Every frame the server reads the driver's throttle/steer from the VehicleSeat and sets the
-- car's LinearVelocity (speed) and AngularVelocity (turning). The driver's computer runs the
-- physics (network owner) so it feels smooth.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Format = require(Shared:WaitForChild("Format"))
local VehicleData = require(Shared:WaitForChild("VehicleData"))
local CarModels = require(Shared:WaitForChild("CarModels"))
local RemoteService = require(script.Parent:WaitForChild("RemoteService"))
local GameEvents = require(script.Parent:WaitForChild("GameEvents"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local EconomyService = require(script.Parent:WaitForChild("EconomyService"))
local ProgressionService = require(script.Parent:WaitForChild("ProgressionService"))

local VehicleService = {}

local SETTINGS = Config.Vehicles
local ROAD_TOP = 0.2
local CityLayout = require(Shared:WaitForChild("CityLayout"))
local ROAD_LINES = CityLayout.RoadLines() -- center lines of every road
local CITY_EDGE = ROAD_LINES[#ROAD_LINES]
local LANE_OFFSET = 7

local carsFolder
local cars = {} -- [player] = { Model, Base, Seat, Vehicle, Speed, Linear, Angular }
local lastSpawn = {} -- [player] = time

----------------------------------------------------------------------
-- Helpers
----------------------------------------------------------------------
local function notify(player, message)
	RemoteService:FireClient(player, "Notify", message)
end

local function getOwned(player)
	local data = DataService:GetData(player)
	if not data then
		return nil
	end
	data.Vehicles.Owned = data.Vehicles.Owned or {}
	return data.Vehicles.Owned, data
end

-- Callers validate dealership or showroom proximity before purchase.
function VehicleService:Purchase(player, vehicleId)
	local owned, data = getOwned(player)
	local vehicle = VehicleData.Get(vehicleId)
	if not owned or not vehicle then
		return false, "This vehicle is unavailable."
	end
	if vehicle.RobuxOnly then
		return false, vehicle.Name .. " is only available in the Shop."
	end
	if owned[vehicle.Id] then
		return false, "You already own this car."
	end
	if data.Level < vehicle.RequiredLevel then
		return false, string.format("%s unlocks at level %d.", vehicle.Name, vehicle.RequiredLevel)
	end
	local reason = "Buy car " .. vehicle.Name
	if not EconomyService:RemoveCash(player, vehicle.Price, reason) then
		return false, "You need " .. Format.Money(vehicle.Price) .. " cash."
	end
	owned[vehicle.Id] = true
	ProgressionService:AddXP(player, math.clamp(math.floor(vehicle.Price / 100), 20, 2000), reason)
	GameEvents.Fire(player, "BuyCar")
	return true, "You bought the " .. vehicle.Name .. "! Open your GARAGE to drive it."
end

local function rootOf(player)
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart")
end

local function addPart(model, base, name, size, localCFrame, color, material, origin)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = origin * localCFrame
	part.Color = color
	part.Material = material
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CanCollide = false
	part.Massless = true
	part.Parent = model
	if base then
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = base
		weld.Part1 = part
		weld.Parent = part
	end
	return part
end

-- Builds a car model at 'origin' (a CFrame on the road surface; the car faces origin.LookVector)
local function buildCar(vehicle, origin, anchored)
	local size = CarModels.RealSize(vehicle) -- cars are built bigger than their data so avatars fit
	local width, length = size.X, size.Z
	local model = Instance.new("Model")
	model.Name = vehicle.Id

	-- Invisible sliding base: the only part that touches the road
	local base = Instance.new("Part")
	base.Name = "Base"
	base.Size = Vector3.new(width - 0.6, 0.6, length - 1)
	base.CFrame = origin * CFrame.new(0, 0.35, 0)
	base.Transparency = 1
	base.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0, 0, 100, 1)
	base.Anchored = anchored
	base.Parent = model
	model.PrimaryPart = base

	local weldTo = if anchored then nil else base
	-- The detailed body, wheels, lights and style extras (Shared/CarModels)
	local seatOffset, passengerOffsets = CarModels.Build(vehicle, model, weldTo, origin)

	-- Driver's seat (front left, inside the cabin)
	local seat = Instance.new("VehicleSeat")
	seat.Name = "DriverSeat"
	seat.Size = Vector3.new(2, 0.6, 2)
	seat.CFrame = origin * seatOffset
	seat.Transparency = 1
	seat.Color = Color3.fromRGB(30, 30, 30)
	seat.MaxSpeed = 0 -- our own script drives the car, not the built-in seat motors
	seat.HeadsUpDisplay = false
	seat.Massless = true
	seat.Parent = model
	-- Passenger seats: any player can hop in and ride along (only the owner can drive)
	local seats = { seat }
	for index, offset in passengerOffsets or {} do
		local passenger = Instance.new("Seat")
		passenger.Name = "PassengerSeat" .. index
		passenger.Size = Vector3.new(2, 0.6, 2)
		passenger.CFrame = origin * offset
		passenger.Transparency = 1
		passenger.CanCollide = false
		passenger.Massless = true
		passenger.Parent = model
		table.insert(seats, passenger)
	end
	for index, each in seats do
		if not anchored then
			-- E to get in (easier than walking into the seat, and works on phones)
			local prompt = Instance.new("ProximityPrompt")
			prompt.ActionText = if index == 1 then "Drive" else "Ride"
			prompt.ObjectText = vehicle.Name
			prompt.HoldDuration = 0
			prompt.MaxActivationDistance = 9
			prompt.RequiresLineOfSight = false
			prompt.UIOffset = Vector2.new(0, (index - 1) * 60)
			prompt.Parent = each
			prompt.Triggered:Connect(function(player)
				local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
				if humanoid and humanoid.Health > 0 and not each.Occupant and not humanoid.SeatPart then
					each:Sit(humanoid)
				end
			end)
		end
	end
	seat.CanCollide = false
	for index = 2, #seats do
		local passenger = seats[index]
		if not anchored then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = base
			weld.Part1 = passenger
			weld.Parent = passenger
		else
			passenger.Anchored = true
			passenger.Disabled = true
		end
	end
	if not anchored then
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = base
		weld.Part1 = seat
		weld.Parent = seat
	else
		seat.Anchored = true
		seat.Disabled = true
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				part.Anchored = true
			end
		end
	end

	return model, base, seat
end

-- The nearest road lane to a position: returns a CFrame on the road, facing along the lane
local function nearestLane(position)
	local bestX, bestZ = ROAD_LINES[1], ROAD_LINES[1]
	for _, line in ROAD_LINES do
		if math.abs(position.X - line) < math.abs(position.X - bestX) then
			bestX = line
		end
		if math.abs(position.Z - line) < math.abs(position.Z - bestZ) then
			bestZ = line
		end
	end
	if math.abs(position.X - bestX) <= math.abs(position.Z - bestZ) then
		-- North/south road: drive toward -Z in the right-hand lane
		local z = math.clamp(position.Z, -CITY_EDGE, CITY_EDGE)
		return CFrame.new(bestX + LANE_OFFSET, ROAD_TOP, z)
	end
	-- East/west road: drive toward +X in the right-hand lane
	local x = math.clamp(position.X, -CITY_EDGE, CITY_EDGE)
	return CFrame.new(x, ROAD_TOP, bestZ + LANE_OFFSET) * CFrame.Angles(0, -math.pi / 2, 0)
end

----------------------------------------------------------------------
-- Spawning and driving
----------------------------------------------------------------------
local function despawn(player)
	local car = cars[player]
	if car then
		cars[player] = nil
		car.Model:Destroy()
	end
end

local function spawnCar(player, vehicle)
	despawn(player)
	local root = rootOf(player)
	local origin = nearestLane(root.Position)
	local model, base, seat = buildCar(vehicle, origin, false)

	local attachment = Instance.new("Attachment")
	attachment.Parent = base

	local linear = Instance.new("LinearVelocity")
	linear.Attachment0 = attachment
	linear.RelativeTo = Enum.ActuatorRelativeTo.World
	linear.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	linear.PrimaryTangentAxis = Vector3.new(1, 0, 0)
	linear.SecondaryTangentAxis = Vector3.new(0, 0, 1)
	linear.PlaneVelocity = Vector2.zero
	linear.MaxForce = 60000
	linear.Parent = base

	local angular = Instance.new("AngularVelocity")
	angular.Attachment0 = attachment
	angular.RelativeTo = Enum.ActuatorRelativeTo.World
	angular.AngularVelocity = Vector3.zero
	angular.MaxTorque = 400000
	angular.Parent = base

	-- Name tag
	local tag = Instance.new("BillboardGui")
	tag.Size = UDim2.fromOffset(200, 36)
	tag.StudsOffset = Vector3.new(0, 8, 0)
	tag.MaxDistance = 60
	tag.Parent = base
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = player.DisplayName .. "'s " .. vehicle.Name
	label.TextColor3 = Color3.fromRGB(255, 255, 255)
	label.TextStrokeTransparency = 0.3
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.Parent = tag

	model.Name = player.Name .. "_" .. vehicle.Id
	model.Parent = carsFolder

	local car = { Model = model, Base = base, Seat = seat, Vehicle = vehicle, Speed = 0, Linear = linear, Angular = angular }
	cars[player] = car

	-- Only the owner may drive. They also run the car's physics while driving.
	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		local humanoid = seat.Occupant
		if not humanoid then
			if base.Parent then
				base:SetNetworkOwner(nil)
			end
			return
		end
		local driver = Players:GetPlayerFromCharacter(humanoid.Parent)
		if driver ~= player then
			task.defer(function()
				local weld = seat:FindFirstChild("SeatWeld")
				if weld then
					weld:Destroy()
				end
				humanoid.Sit = false
			end)
			if driver then
				notify(driver, "That's " .. player.DisplayName .. "'s car!")
			end
			return
		end
		base:SetNetworkOwner(player)
	end)

	-- Put the player in the driver's seat
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		task.delay(0.2, function()
			if cars[player] == car and humanoid.Parent == player.Character and humanoid.Health > 0 and seat.Parent then
				seat:Sit(humanoid)
			end
		end)
	end
end

local function drive(deltaTime)
	for player, car in cars do
		if not car.Base.Parent then
			cars[player] = nil
			continue
		end
		local vehicle = car.Vehicle
		local throttle, steer = 0, 0
		if car.Seat.Occupant then
			throttle = car.Seat.ThrottleFloat
			steer = car.Seat.SteerFloat
		end

		local maxSpeed = vehicle.MaxSpeed
		local target = if throttle >= 0 then throttle * maxSpeed else throttle * maxSpeed * 0.4
		local rate = maxSpeed * 0.6 -- accelerating
		if target == 0 then
			rate = maxSpeed * 0.8 -- rolling to a stop
		elseif math.sign(target) ~= math.sign(car.Speed) and car.Speed ~= 0 then
			rate = maxSpeed * 1.6 -- braking
		end
		-- Wet roads (set by WeatherService): slower to speed up and much slower to stop
		rate *= workspace:GetAttribute("RoadGrip") or 1
		local difference = target - car.Speed
		car.Speed += math.clamp(difference, -rate * deltaTime, rate * deltaTime)

		local look = car.Base.CFrame.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		if flat.Magnitude > 0.01 then
			flat = flat.Unit
			car.Linear.PlaneVelocity = Vector2.new(flat.X, flat.Z) * car.Speed
		end
		local turnFactor = math.clamp(math.abs(car.Speed) / 12, 0, 1) * math.sign(car.Speed)
		car.Angular.AngularVelocity = Vector3.new(0, -steer * vehicle.TurnSpeed * turnFactor, 0)
	end
end

----------------------------------------------------------------------
-- Dealership (City Plaza)
----------------------------------------------------------------------
-- EMPIRE MOTORS: a glass showroom with a lit sign, three cars on spotlit turntables,
-- a sales desk (where you browse/buy), a pylon sign out front, flags and balloons.
local function buildDealership()
	local folder = Instance.new("Folder")
	folder.Name = "Dealership"
	folder.Parent = workspace

	local center = SETTINGS.DealershipPosition
	local W, D, H = 38, 22, 15
	local purple = Color3.fromRGB(140, 60, 230)
	local function part(name, size, cframe, color, material, props)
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
		p.Parent = folder
		return p
	end
	local function sign(p, face, text, color, font)
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 25
		gui.LightInfluence = 0
		gui.Parent = p
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Text = text
		label.TextColor3 = color
		label.Font = font or Enum.Font.GothamBlack
		label.TextScaled = true
		label.Parent = gui
	end
	local base = center + Vector3.new(0, 0, 0)

	-- Polished floor and a front apron
	local floor = part("Showroom", Vector3.new(W, 0.4, D), base + Vector3.new(0, 0.2, 0), Color3.fromRGB(240, 240, 244), Enum.Material.Marble, { Reflectance = 0.25 })
	part("Apron", Vector3.new(W, 0.3, 6), base + Vector3.new(0, 0.15, -D / 2 - 3), Color3.fromRGB(70, 70, 75), Enum.Material.Concrete)
	-- Back wall with the brand wall inside
	part("BackWall", Vector3.new(W, H, 1), base + Vector3.new(0, H / 2, D / 2 + 0.5), Color3.fromRGB(245, 245, 248), Enum.Material.SmoothPlastic)
	local brand = part("BrandWall", Vector3.new(24, 6, 0.3), base + Vector3.new(0, 9, D / 2 - 0.2), Color3.fromRGB(25, 20, 40), Enum.Material.SmoothPlastic)
	sign(brand, Enum.NormalId.Front, "EMPIRE MOTORS", Color3.fromRGB(200, 160, 255))
	part("BrandGlow", Vector3.new(24.4, 0.3, 0.2), base + Vector3.new(0, 5.9, D / 2 - 0.4), purple, Enum.Material.Neon)
	-- Glass side and front walls with chrome mullions (front has a wide doorway)
	for _, sx in { -1, 1 } do
		part("SideGlass", Vector3.new(0.3, H, D), base + Vector3.new(sx * (W / 2 + 0.15), H / 2, 0), Color3.fromRGB(170, 210, 235), Enum.Material.Glass, { Transparency = 0.6 })
		for z = -D / 2, D / 2, 5.5 do
			part("Mullion", Vector3.new(0.5, H, 0.5), base + Vector3.new(sx * (W / 2 + 0.15), H / 2, z), Color3.fromRGB(200, 205, 212), Enum.Material.Metal)
		end
		part("FrontGlass", Vector3.new(W / 2 - 6, H, 0.3), base + Vector3.new(sx * (W / 4 + 3), H / 2, -D / 2), Color3.fromRGB(170, 210, 235), Enum.Material.Glass, { Transparency = 0.6 })
		for x = 6, W / 2, 4.3 do
			part("Mullion", Vector3.new(0.5, H, 0.5), base + Vector3.new(sx * x, H / 2, -D / 2), Color3.fromRGB(200, 205, 212), Enum.Material.Metal)
		end
	end
	part("DoorHeader", Vector3.new(12, 3, 0.6), base + Vector3.new(0, H - 1.5, -D / 2), Color3.fromRGB(200, 205, 212), Enum.Material.Metal)
	-- Roof with an overhanging canopy, a purple neon band and the big front sign
	part("Roof", Vector3.new(W + 4, 1.2, D + 10), base + Vector3.new(0, H + 0.6, -3), Color3.fromRGB(245, 245, 248), Enum.Material.SmoothPlastic)
	part("RoofBandFront", Vector3.new(W + 4.2, 0.5, 0.3), base + Vector3.new(0, H + 0.2, -D / 2 - 8.2), purple, Enum.Material.Neon)
	for _, sx in { -1, 1 } do
		part("RoofBandSide", Vector3.new(0.3, 0.5, D + 10.2), base + Vector3.new(sx * (W / 2 + 2.1), H + 0.2, -3), purple, Enum.Material.Neon)
		part("CanopyPost", Vector3.new(0.8, H, 0.8), base + Vector3.new(sx * (W / 2 + 1), H / 2, -D / 2 - 7.5), Color3.fromRGB(200, 205, 212), Enum.Material.Metal)
	end
	local front = part("FrontSign", Vector3.new(30, 4.5, 0.6), base + Vector3.new(0, H + 3.4, -D / 2 - 7.9), Color3.fromRGB(25, 20, 40), Enum.Material.SmoothPlastic)
	sign(front, Enum.NormalId.Front, "EMPIRE MOTORS", Color3.fromRGB(220, 190, 255))
	-- Ceiling lights
	for x = -12, 12, 12 do
		local spot = part("CeilingSpot", Vector3.new(3, 0.3, 3), base + Vector3.new(x, H - 0.2, 0), Color3.fromRGB(255, 250, 240), Enum.Material.Neon)
		local light = Instance.new("SpotLight")
		light.Face = Enum.NormalId.Bottom
		light.Range = 22
		light.Brightness = 2.5
		light.Angle = 70
		light.Parent = spot
	end

	-- Three display cars on glowing turntables (can't be driven)
	for index, id in { "Muscle", "Hyper", "Cruiser" } do
		local spot = base + Vector3.new((index - 2) * 12.5, 0.4, -1)
		local turntable = part("Turntable", Vector3.new(0.3, 16, 16), CFrame.new(spot + Vector3.new(0, 0.1, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(30, 30, 36), Enum.Material.Metal, { Shape = Enum.PartType.Cylinder })
		part("TurntableRing", Vector3.new(0.32, 16.6, 16.6), CFrame.new(spot + Vector3.new(0, 0.05, 0)) * CFrame.Angles(0, 0, math.rad(90)), purple, Enum.Material.Neon, { Shape = Enum.PartType.Cylinder })
		-- Showroom models are built a little smaller so three fit on the floor
		local displaySpec = table.clone(VehicleData.Get(id))
		displaySpec.Size = displaySpec.Size * 0.85
		local display = buildCar(displaySpec, CFrame.new(spot + Vector3.new(0, 0.25, 0)) * CFrame.Angles(0, math.rad(-30 + (index - 2) * 25), 0), true)
		display.Name = "DisplayCar"
		display.Parent = folder
		local vehicle = VehicleData.Get(id)
		local tag = part("PriceTag", Vector3.new(4, 2.4, 0.3), CFrame.new(spot + Vector3.new(0, 1.6, -8.3)) * CFrame.Angles(math.rad(-20), 0, 0), Color3.fromRGB(250, 250, 250), Enum.Material.SmoothPlastic)
		sign(tag, Enum.NormalId.Front, vehicle.Name .. "\n" .. Format.Money(vehicle.Price), Color3.fromRGB(40, 30, 60), Enum.Font.GothamBold)
		local _ = turntable
	end

	-- Sales desk (browse and buy cars here)
	local desk = part("Kiosk", Vector3.new(8, 3.4, 2.6), base + Vector3.new(-12, 1.9, 8.5), Color3.fromRGB(30, 25, 45), Enum.Material.SmoothPlastic)
	part("DeskTop", Vector3.new(8.4, 0.25, 3), base + Vector3.new(-12, 3.7, 8.5), Color3.fromRGB(245, 245, 248), Enum.Material.Marble)
	part("DeskGlow", Vector3.new(8, 0.2, 0.2), base + Vector3.new(-12, 2.5, 7.15), purple, Enum.Material.Neon)
	part("Monitor", Vector3.new(2.6, 1.8, 0.2), base + Vector3.new(-13.5, 4.8, 9.2), Color3.fromRGB(20, 20, 24))
	part("MonitorScreen", Vector3.new(2.3, 1.5, 0.1), base + Vector3.new(-13.5, 4.8, 9.08), Color3.fromRGB(150, 110, 255), Enum.Material.Neon)
	part("BrochureStand", Vector3.new(1.2, 1, 0.8), base + Vector3.new(-9.5, 4.3, 8), Color3.fromRGB(240, 200, 80))

	-- Pylon sign out front, flags and balloons
	local pylonBase = base + Vector3.new(W / 2 + 6, 0, -D / 2 - 10)
	part("Pylon", Vector3.new(2, 22, 2), pylonBase + Vector3.new(0, 11, 0), Color3.fromRGB(200, 205, 212), Enum.Material.Metal)
	local box = part("PylonBox", Vector3.new(9, 6, 1.4), pylonBase + Vector3.new(0, 22, 0), Color3.fromRGB(25, 20, 40), Enum.Material.SmoothPlastic)
	sign(box, Enum.NormalId.Front, "EMPIRE\nMOTORS", Color3.fromRGB(220, 190, 255))
	sign(box, Enum.NormalId.Back, "EMPIRE\nMOTORS", Color3.fromRGB(220, 190, 255))
	part("PylonGlow", Vector3.new(9.4, 0.4, 1.6), pylonBase + Vector3.new(0, 18.8, 0), purple, Enum.Material.Neon)
	local flagColors = { Color3.fromRGB(230, 50, 60), Color3.fromRGB(250, 250, 250), Color3.fromRGB(40, 90, 200), purple }
	for n = 0, 9 do
		local x = -W / 2 + 2 + n * 3.8
		part("Pennant", Vector3.new(1.4, 1.6, 0.1), CFrame.new(base + Vector3.new(x, H - 2, -D / 2 - 7.6)) * CFrame.Angles(0, 0, math.rad(180)), flagColors[n % #flagColors + 1], Enum.Material.Fabric)
	end
	for n, x in { -W / 2 - 2, W / 2 + 2 } do
		for k = 0, 2 do
			part("Balloon", Vector3.new(1.8, 2.2, 1.8), base + Vector3.new(x + (k - 1) * 0.9, 7 + k * 1.2, -D / 2 - 9), flagColors[(n + k) % #flagColors + 1], Enum.Material.SmoothPlastic, { Shape = Enum.PartType.Ball, CanCollide = false })
		end
		part("BalloonString", Vector3.new(0.08, 6, 0.08), base + Vector3.new(x, 3, -D / 2 - 9), Color3.fromRGB(240, 240, 240), Enum.Material.SmoothPlastic, { CanCollide = false })
	end
	local _ = floor

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Browse Cars"
	prompt.ObjectText = "Empire Motors Sales"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = desk
	prompt.Triggered:Connect(function(player)
		local root = rootOf(player)
		if root and (root.Position - desk.Position).Magnitude <= SETTINGS.UseDistance then
			RemoteService:FireClient(player, "OpenDealership")
		end
	end)
	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(260, 50)
	billboard.StudsOffset = Vector3.new(0, 4, 0)
	billboard.MaxDistance = 40
	billboard.Parent = desk
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = "SALES DESK"
	label.TextColor3 = Color3.fromRGB(220, 190, 255)
	label.TextStrokeTransparency = 0.2
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.Parent = billboard
end

----------------------------------------------------------------------
-- Client requests: List / Buy / Spawn / Despawn
----------------------------------------------------------------------
local function listFor(player)
	local owned, data = getOwned(player)
	if not owned then
		return { Owned = {}, Level = 1 }
	end
	local list = {}
	for id in owned do
		table.insert(list, id)
	end
	local car = cars[player]
	return { Owned = list, Level = data.Level, Spawned = car and car.Vehicle.Id or nil, TestDrive = RunService:IsStudio() }
end

local function handleAction(player, action, vehicleId)
	if action == "List" then
		return true, listFor(player)
	end

	local owned, data = getOwned(player)
	if not owned then
		return false, "Your save is still loading."
	end

	if action == "Despawn" then
		despawn(player)
		return true, "Car put away."
	end

	local vehicle = typeof(vehicleId) == "string" and VehicleData.Get(vehicleId)
	if not vehicle then
		return false, "Unknown car."
	end

	if action == "Buy" then
		local root = rootOf(player)
		if not root or (root.Position - SETTINGS.DealershipPosition).Magnitude > SETTINGS.UseDistance + 15 then
			return false, "Visit Empire Motors on the City Plaza to buy cars."
		end
		return VehicleService:Purchase(player, vehicle.Id)
	end

	if action == "Spawn" then
		if not owned[vehicle.Id] and not (RunService:IsStudio() and DataService:GetEnvironment() == "Development") then
			return false, "You don't own that car."
		end
		local now = os.clock()
		if lastSpawn[player] and now - lastSpawn[player] < SETTINGS.SpawnCooldown then
			return false, "Wait a moment before spawning another car."
		end
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not humanoid or humanoid.Health <= 0 or humanoid.SeatPart or not rootOf(player)
			or player:GetAttribute("Indoors") or player:GetAttribute("Interior") or player:GetAttribute("RaceActive")
		then
			return false, "You can't do that right now."
		end
		lastSpawn[player] = now
		spawnCar(player, vehicle)
		return true, vehicle.Name .. " is on the nearest road!"
	end

	return false, "Unknown action."
end

----------------------------------------------------------------------
-- Lifecycle (called by ServerMain)
----------------------------------------------------------------------
function VehicleService:Init() end

function VehicleService:Start()
	carsFolder = Instance.new("Folder")
	carsFolder.Name = "Cars"
	carsFolder.Parent = workspace

	buildDealership()
	RemoteService:SetFunction("VehicleAction", handleAction)
	RunService.Heartbeat:Connect(drive)
	local function hookCharacter(player)
		player.CharacterRemoving:Connect(function()
			despawn(player)
		end)
	end
	Players.PlayerAdded:Connect(hookCharacter)
	for _, player in Players:GetPlayers() do
		hookCharacter(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		despawn(player)
		lastSpawn[player] = nil
	end)

	print(string.format("[VehicleService] Ready: %d cars", #VehicleData.List))
end

-- Used by StoreService: gives a car for free (Robux bundles). Returns false if already owned.
function VehicleService:GiveVehicle(player, vehicleId)
	local owned = getOwned(player)
	if not owned or not VehicleData.Get(vehicleId) or owned[vehicleId] then
		return false
	end
	owned[vehicleId] = true
	return true
end

function VehicleService:OwnsVehicle(player, vehicleId)
	local owned = getOwned(player)
	return owned ~= nil and owned[vehicleId] == true
end

function VehicleService:GetDrivenVehicle(player)
	local car = cars[player]
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if car and car.Model.Parent and humanoid and car.Seat.Occupant == humanoid
		and humanoid.SeatPart == car.Seat and self:OwnsVehicle(player, car.Vehicle.Id)
	then
		return car.Vehicle
	end
	return nil
end

return VehicleService
