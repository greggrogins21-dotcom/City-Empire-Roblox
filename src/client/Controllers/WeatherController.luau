-- WeatherController
-- Location: StarterPlayer > StarterPlayerScripts > Controllers > WeatherController (ModuleScript)
-- Draws the weather the server picked (workspace attribute "Weather") on THIS player's screen:
-- rain around the camera, lightning, clouds, fog, heat haze, wet shiny roads, plus night
-- time: street lamps light up and office windows glow. Shows a small clock + weather label.
-- Nothing here affects gameplay; it is all visuals. Inside buildings the rain and fog stop.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local isMobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

local WeatherController = {}

-- How each weather looks: fog density, haze, cloud cover, color tint, rain amount
local LOOKS = {
	Clear = { Density = 0.28, Haze = 1.2, Cover = 0.35, CloudDensity = 0.2, Tint = Color3.new(1, 1, 1), Brightness = 0.02, Saturation = 0.12, Rain = 0 },
	Cloudy = { Density = 0.34, Haze = 1.8, Cover = 0.8, CloudDensity = 0.55, Tint = Color3.fromRGB(225, 230, 240), Brightness = -0.02, Saturation = -0.05, Rain = 0 },
	Rain = { Density = 0.42, Haze = 2.4, Cover = 0.92, CloudDensity = 0.75, Tint = Color3.fromRGB(200, 212, 230), Brightness = -0.06, Saturation = -0.18, Rain = 1 },
	Thunderstorm = { Density = 0.48, Haze = 2.8, Cover = 1, CloudDensity = 0.95, Tint = Color3.fromRGB(180, 192, 215), Brightness = -0.1, Saturation = -0.25, Rain = 1.7 },
	Fog = { Density = 0.62, Haze = 3.5, Cover = 0.7, CloudDensity = 0.4, Tint = Color3.fromRGB(225, 228, 232), Brightness = 0, Saturation = -0.2, Rain = 0 },
	HeatWave = { Density = 0.33, Haze = 2.2, Cover = 0.1, CloudDensity = 0.1, Tint = Color3.fromRGB(255, 232, 200), Brightness = 0.04, Saturation = 0.2, Rain = 0 },
}
local INDOOR = { Density = 0, Haze = 0, Cover = 0, CloudDensity = 0, Tint = Color3.new(1, 1, 1), Brightness = 0.02, Saturation = 0.1, Rain = 0 }

local ICONS = { Clear = "☀", Cloudy = "☁", Rain = "🌧", Thunderstorm = "⛈", Fog = "🌫", HeatWave = "🔥" }
local NAMES = { Clear = "Clear", Cloudy = "Cloudy", Rain = "Rain", Thunderstorm = "Storm", Fog = "Fog", HeatWave = "Heat Wave" }

local rainPart
local DROP_POOL = if isMobile then 140 else 320
local drops = {} -- { Part, Position, Speed }
local rainAmount = 0 -- 0 = dry, 1 = rain, 1.7 = storm
local clouds
local clockLabel
local lamps = {} -- [LampHead part] = PointLight
local windows = {} -- [Windows part] = { Material, Color, Transparency }
local nightOn = false
local stormFlashing = false

local function tween(object, info, goal)
	if object then
		TweenService:Create(object, TweenInfo.new(info, Enum.EasingStyle.Sine), goal):Play()
	end
end

local function indoors()
	return player:GetAttribute("Indoors") == true
end

----------------------------------------------------------------------
-- Weather look
----------------------------------------------------------------------
local function applyLook(seconds)
	local name = workspace:GetAttribute("Weather") or "Clear"
	local look = if indoors() then INDOOR else (LOOKS[name] or LOOKS.Clear)

	tween(Lighting:FindFirstChildOfClass("Atmosphere"), seconds, { Density = look.Density, Haze = look.Haze })
	tween(Lighting:FindFirstChild("CityColors"), seconds, { TintColor = look.Tint, Brightness = look.Brightness, Saturation = look.Saturation })
	if clouds then
		tween(clouds, seconds, { Cover = look.Cover, Density = look.CloudDensity })
	end
	rainAmount = look.Rain -- the raindrop loop reads this every frame

	-- Wet roads shine in the rain
	local map = workspace:FindFirstChild("Map")
	local asphalt = map and map:FindFirstChild("Roads") and map.Roads:FindFirstChild("Asphalt")
	if asphalt then
		asphalt.Reflectance = if look.Rain > 0 then 0.18 else 0
	end
end

----------------------------------------------------------------------
-- Rain: an invisible sheet above the camera that sprays thin fast streaks
----------------------------------------------------------------------
local function placeDrop(drop, around, anywhereHigh)
	local angle = math.random() * math.pi * 2
	local radius = math.sqrt(math.random()) * 55
	local height = if anywhereHigh then math.random(-8, 35) else math.random(25, 40)
	drop.Position = around + Vector3.new(math.cos(angle) * radius, height, math.sin(angle) * radius)
	drop.Speed = math.random(85, 105)
end

local function buildRain()
	local folder = Instance.new("Folder")
	folder.Name = "RainDrops" -- made by this LocalScript, so only this player has them
	folder.Parent = workspace
	for i = 1, DROP_POOL do
		local part = Instance.new("Part")
		part.Name = "Drop"
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Material = Enum.Material.SmoothPlastic
		part.Color = Color3.fromRGB(200, 215, 235)
		part.Transparency = 1
		part.Size = Vector3.new(0.07, 2.6, 0.07)
		part.Parent = folder
		drops[i] = { Part = part, Position = Vector3.zero, Speed = 95 }
	end
	rainPart = folder

	local parts, cframes = {}, {}
	local wasRaining = false
	RunService.RenderStepped:Connect(function(deltaTime)
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local active = math.floor(DROP_POOL * math.clamp(rainAmount / 1.7, 0, 1))
		local around = camera.CFrame.Position
		if active == 0 then
			if wasRaining then
				for _, drop in drops do
					drop.Part.Transparency = 1
				end
				wasRaining = false
			end
			return
		end
		table.clear(parts)
		table.clear(cframes)
		for i, drop in drops do
			if i <= active then
				if not wasRaining or drop.Part.Transparency == 1 then
					drop.Part.Transparency = 0.45
					placeDrop(drop, around, true)
				end
				drop.Position += Vector3.new(1.2, -drop.Speed, 0.6) * deltaTime -- falls fast, drifts a little with the wind
				local offset = drop.Position - around
				if offset.Y < -12 or offset.X * offset.X + offset.Z * offset.Z > 3600 then
					placeDrop(drop, around, false)
				end
				table.insert(parts, drop.Part)
				table.insert(cframes, CFrame.new(drop.Position) * CFrame.Angles(0.06, 0, 0.04))
			elseif drop.Part.Transparency ~= 1 then
				drop.Part.Transparency = 1
			end
		end
		workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
		wasRaining = true
	end)
end

----------------------------------------------------------------------
-- Lightning (thunderstorms only)
----------------------------------------------------------------------
local function lightningBolt()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local angle = math.random() * math.pi * 2
	local base = camera.CFrame.Position + Vector3.new(math.cos(angle) * 450, 0, math.sin(angle) * 450)
	local point = Vector3.new(base.X, 420, base.Z)
	local parts = {}
	while point.Y > 10 do
		local nextPoint = point + Vector3.new(math.random(-25, 25), -math.random(35, 60), math.random(-25, 25))
		local segment = Instance.new("Part")
		segment.Anchored = true
		segment.CanCollide = false
		segment.CanQuery = false
		segment.CanTouch = false
		segment.Material = Enum.Material.Neon
		segment.Color = Color3.fromRGB(215, 225, 255)
		segment.Size = Vector3.new(1.4, 1.4, (nextPoint - point).Magnitude)
		segment.CFrame = CFrame.lookAt((point + nextPoint) / 2, nextPoint)
		segment.Parent = workspace.CurrentCamera
		table.insert(parts, segment)
		point = nextPoint
	end
	local colors = Lighting:FindFirstChild("CityColors")
	local before = if colors then colors.Brightness else 0
	if colors then
		colors.Brightness = before + 0.35
	end
	task.wait(0.08)
	if colors then
		colors.Brightness = before + 0.1
	end
	task.wait(0.07)
	if colors then
		colors.Brightness = before
	end
	for _, segment in parts do
		segment:Destroy()
	end
end

local function stormLoop()
	if stormFlashing then
		return
	end
	stormFlashing = true
	task.spawn(function()
		while workspace:GetAttribute("Weather") == "Thunderstorm" do
			task.wait(math.random(6, 16))
			if workspace:GetAttribute("Weather") == "Thunderstorm" and not indoors() then
				lightningBolt()
			end
		end
		stormFlashing = false
	end)
end

----------------------------------------------------------------------
-- Night: lamps and windows
----------------------------------------------------------------------
local function trackPart(part)
	if not part:IsA("BasePart") then
		return
	end
	if part.Name == "LampHead" and not lamps[part] then
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 214, 160)
		light.Range = 32
		light.Brightness = 1.4
		light.Shadows = false
		light.Enabled = nightOn
		light.Parent = part
		lamps[part] = light
	elseif part.Name == "Windows" and not windows[part] then
		-- About 60% of floors have their lights on at night (decided by position so it never flickers)
		local hash = math.floor(part.Position.X * 7 + part.Position.Y * 13 + part.Position.Z * 3) % 10
		if hash < 6 then
			windows[part] = { Material = part.Material, Color = part.Color, Transparency = part.Transparency }
			if nightOn then
				part.Material = Enum.Material.Neon
				part.Color = Color3.fromRGB(150, 118, 70)
			end
		end
	end
end

local function untrackPart(part)
	local light = lamps[part]
	if light then
		lamps[part] = nil
		light:Destroy()
	end
	local original = windows[part]
	if original then
		windows[part] = nil
		part.Material = original.Material
		part.Color = original.Color
	end
end

local function setNight(on)
	if on == nightOn then
		return
	end
	nightOn = on
	for part, light in lamps do
		if part.Parent then
			light.Enabled = on
		else
			lamps[part] = nil
		end
	end
	for part, original in windows do
		if part.Parent then
			if on then
				part.Material = Enum.Material.Neon
				part.Color = Color3.fromRGB(150, 118, 70)
			else
				part.Material = original.Material
				part.Color = original.Color
			end
		else
			windows[part] = nil
		end
	end
	-- Darker streets at night, but never pitch black
	tween(Lighting, 4, { OutdoorAmbient = if on then Color3.fromRGB(70, 75, 95) else Color3.fromRGB(135, 135, 140) })
end

----------------------------------------------------------------------
-- Clock + weather label
----------------------------------------------------------------------
local function buildLabel()
	local gui = Instance.new("ScreenGui")
	gui.Name = "WeatherGui"
	gui.ResetOnSpawn = false
	gui.Parent = player:WaitForChild("PlayerGui")
	clockLabel = Instance.new("TextLabel")
	clockLabel.AnchorPoint = Vector2.new(0.5, 0)
	clockLabel.Position = UDim2.new(0.5, 0, 0, 58)
	clockLabel.Size = UDim2.fromOffset(190, 24)
	clockLabel.BackgroundColor3 = Color3.fromRGB(20, 20, 28)
	clockLabel.BackgroundTransparency = 0.35
	clockLabel.TextColor3 = Color3.fromRGB(240, 240, 245)
	clockLabel.Font = Enum.Font.GothamBold
	clockLabel.TextScaled = true
	clockLabel.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = clockLabel
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 6)
	padding.PaddingRight = UDim.new(0, 6)
	padding.Parent = clockLabel
end

local function updateLabel()
	local t = Lighting.ClockTime
	local hour = math.floor(t)
	local minute = math.floor((t - hour) * 60 / 5) * 5
	local suffix = if hour >= 12 then "PM" else "AM"
	local shown = hour % 12
	if shown == 0 then
		shown = 12
	end
	local name = workspace:GetAttribute("Weather") or "Clear"
	clockLabel.Text = string.format("%s %s   %d:%02d %s", ICONS[name] or "", NAMES[name] or name, shown, minute, suffix)
end

----------------------------------------------------------------------
function WeatherController:Init()
	buildLabel()
	buildRain()
	clouds = workspace.Terrain:FindFirstChildOfClass("Clouds")
	if not clouds then
		clouds = Instance.new("Clouds")
		clouds.Cover = 0.35
		clouds.Density = 0.2
		clouds.Color = Color3.fromRGB(235, 238, 245)
		clouds.Parent = workspace.Terrain
	end
end

function WeatherController:Start()
	local map = workspace:WaitForChild("Map", 30)
	if map then
		for _, part in map:GetDescendants() do
			trackPart(part)
		end
		map.DescendantAdded:Connect(trackPart) -- parts streaming in later
		map.DescendantRemoving:Connect(untrackPart)
	end

	workspace:GetAttributeChangedSignal("Night"):Connect(function()
		setNight(workspace:GetAttribute("Night") == true)
	end)
	setNight(workspace:GetAttribute("Night") == true)
	workspace:GetAttributeChangedSignal("Weather"):Connect(function()
		applyLook(6)
		if workspace:GetAttribute("Weather") == "Thunderstorm" then
			stormLoop()
		end
	end)
	player:GetAttributeChangedSignal("Indoors"):Connect(function()
		applyLook(0.3)
	end)
	applyLook(0)
	if workspace:GetAttribute("Weather") == "Thunderstorm" then
		stormLoop()
	end

	task.spawn(function()
		while true do
			updateLabel()
			task.wait(1)
		end
	end)
end

return WeatherController
