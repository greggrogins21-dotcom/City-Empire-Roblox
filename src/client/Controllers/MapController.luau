local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local CityLayout = require(Shared:WaitForChild("CityLayout"))
local TownData = require(Shared:WaitForChild("TownData"))
local CareerData = require(Shared:WaitForChild("CareerData"))
local Config = require(Shared:WaitForChild("Config"))
local Navigation = require(Shared:WaitForChild("NavigationMath"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local UIKit = require(Shared:WaitForChild("UIKit"))

local player = Players.LocalPlayer
local MapController = {}
local ACCENT = Color3.fromRGB(64, 149, 162)
local INK = Color3.fromRGB(19, 37, 43)
local ROAD = Color3.fromRGB(112, 124, 121)
local PALE = Color3.fromRGB(225, 244, 237)
local roads = CityLayout.RoadLines()
local plots = CityLayout.GetPlotSlots()
local panel, mapSurface, miniSurface, destinationLabel, list
local playerDots, pins, routeSegments = {}, {}, {}
local properties = {}
local tracked, missionTarget, careerTarget

local function label(parent, value, size)
	local widget = Instance.new("TextLabel")
	widget.BackgroundTransparency = 1
	widget.TextColor3 = PALE
	widget.TextSize = size
	widget.Text = value
	widget.Font = Enum.Font.GothamMedium
	widget.Parent = parent
	return widget
end

local function button(parent, text)
	local widget = Instance.new("TextButton")
	widget.Text = text
	widget.TextColor3 = PALE
	widget.Font = Enum.Font.GothamBold
	widget.TextSize = 13
	widget.BackgroundColor3 = Color3.fromRGB(37, 66, 73)
	widget.BorderSizePixel = 0
	widget.Parent = parent
	return widget
end

local function at(position)
	return UDim2.fromScale(Navigation.project(position.X), Navigation.project(position.Z))
end

local function segment(frame, a, b, width)
	local dx, dz = b.X - a.X, b.Z - a.Z
	local span = math.sqrt(dx * dx + dz * dz)
	frame.Position = UDim2.fromScale(Navigation.project((a.X + b.X) / 2), Navigation.project((a.Z + b.Z) / 2))
	frame.Size = UDim2.new(span / (2 * Navigation.Extent), 0, 0, width)
	frame.Rotation = math.deg(math.atan2(dz, dx))
	frame.Visible = span > 0
end

local function strip(parent, color, layer)
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	frame.ZIndex = layer
	frame.Parent = parent
	return frame
end

local function namedPoint(parent, position, title)
	local point = label(parent, title, 10)
	point.Size = UDim2.fromOffset(84, 20)
	point.AnchorPoint = Vector2.new(0.5, 0.5)
	point.Position = at(position)
	point.ZIndex = 4
end

local function drawSurface(parent, showNames)
	local surface = Instance.new("Frame")
	surface.Size = UDim2.fromScale(1, 1)
	surface.BackgroundColor3 = Color3.fromRGB(40, 72, 62)
	surface.BorderSizePixel = 0
	surface.Parent = parent
	local radius = Config.Map.GridRadius
	local regions = {}
	for x = -radius, radius do
		for z = -radius, radius do
			local district = CityLayout.GetDistrict(x, z)
			local center = CityLayout.GetBlockCenter(x, z)
			local tile = strip(surface, if district == "River" then Color3.fromRGB(45, 102, 134)
				elseif district == "Park" or district == "Prairie" then Color3.fromRGB(48, 88, 66)
				else Color3.fromRGB(59, 77, 79), 1)
			local width = Config.Map.BlockSize / (2 * Navigation.Extent)
			tile.Size = UDim2.fromScale(width, width)
			tile.Position = at(center)
			regions[district] = regions[district] or center
		end
	end
	local edge = roads[#roads]
	for _, line in roads do
		segment(strip(surface, ROAD, 2), { X = -edge, Z = line }, { X = edge, Z = line }, 1)
		segment(strip(surface, ROAD, 2), { X = line, Z = -edge }, { X = line, Z = edge }, 1)
	end
	local loop = TownData.Loop.Half
	for _, side in { -loop, loop } do
		segment(strip(surface, ROAD, 2), { X = -loop, Z = side }, { X = loop, Z = side }, 2)
		segment(strip(surface, ROAD, 2), { X = side, Z = -loop }, { X = side, Z = loop }, 2)
	end
	for _, town in TownData.Towns do
		local start, finish = TownData.HighwayEnds(town)
		segment(strip(surface, ROAD, 2), start, finish, 2)
		if showNames then
			namedPoint(surface, town.Center, town.Name)
		end
	end
	if showNames then
		for _, district in { "Downtown", "DeepEllum", "Uptown", "Industrial", "Southside", "FairGrounds" } do
			namedPoint(surface, regions[district], CityLayout.DisplayNames[district])
		end
	end
	local segments = {}
	for i = 1, 4 do
		segments[i] = strip(surface, Color3.fromRGB(246, 209, 98), 3)
		segments[i].Visible = false
	end
	table.insert(routeSegments, segments)
	local dot = strip(surface, Color3.fromRGB(92, 229, 242), 5)
	dot.Size = UDim2.fromOffset(8, 8)
	table.insert(playerDots, dot)
	local pin = strip(surface, Color3.fromRGB(255, 217, 112), 5)
	pin.Size = UDim2.fromOffset(10, 10)
	pin.Visible = false
	table.insert(pins, pin)
	return surface
end

local function track(title, position)
	tracked = if position then { Name = title, Position = position } else nil
	for _, pin in pins do
		pin.Visible = tracked ~= nil
		if tracked then
			pin.Position = at(position)
		end
	end
end

local function selectWaypoint(title, position)
	track(title, position)
	task.spawn(function()
		pcall(function()
			Remotes.GetFunction("OnboardingAction"):InvokeServer("MapUsed")
		end)
	end)
end

local function rebuildList()
	for _, child in list:GetChildren() do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end
	local function add(title, position)
		if typeof(position) == "Vector3" then
			local row = button(list, title)
			row.Size = UDim2.new(1, -8, 0, 30)
			row.TextWrapped = true
			row.Activated:Connect(function() selectWaypoint(title, position) end)
		end
	end
	add("Current mission", missionTarget)
	add("Current shift", careerTarget)
	local plot = plots[player:GetAttribute("PlotId") or 0]
	add("My business plot", plot and plot.Position)
	add("City Hall", Vector3.zero)
	add("Empire Motors", Config.Vehicles.DealershipPosition)
	add(TownData.Lake.Name, TownData.Lake.Center)
	add(TownData.Dome.Name, TownData.Dome.Center)
	add(TownData.Mill.Name, TownData.Mill.Center)
	add(TownData.Hill.Name, TownData.Hill.Center)
	for _, town in TownData.Towns do
		add(town.Name, town.Center)
	end
	for _, career in CareerData.List do
		if career.Route then
			add(career.Name, career.Route[1].Position)
		end
	end
	for _, property in properties do
		add((if property.Owned then "Owned · " else "") .. property.Name, property.Position)
	end
end

local function updatePosition()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local position = root and root.Position
	if position then
		local x = math.clamp(Navigation.project(position.X), 0, 1)
		local z = math.clamp(Navigation.project(position.Z), 0, 1)
		miniSurface.Position = UDim2.fromScale(0.5 - 4 * x, 0.5 - 4 * z)
		for _, dot in playerDots do
			dot.Position = UDim2.fromScale(x, z)
			dot.Visible = true
		end
	else
		for _, dot in playerDots do
			dot.Visible = false
		end
	end
	local to = tracked and tracked.Position
	local route = if position and to then Navigation.cityRoute({ X = position.X, Z = position.Z },
		{ X = to.X, Z = to.Z }, roads) else nil
	for _, frames in routeSegments do
		for i, frame in frames do
			if route then
				segment(frame, route[i], route[i + 1], 2)
			else
				frame.Visible = false
			end
		end
	end
	local distance = if position and to then math.floor(Vector3.new(position.X - to.X, 0, position.Z - to.Z).Magnitude) else nil
	destinationLabel.Text = if distance then string.format("%s · %d studs%s", tracked.Name, distance, if route then "" else " · direct")
		else "Map · North up"
end

function MapController:Init()
	local gui = UIKit.ScreenGui("NavigationGui")
	local open = UIKit.SideButton(gui, "MAP", ACCENT, 0)
	open.AnchorPoint = Vector2.new(1, 0)
	open.Position = UDim2.new(1, -136, 0, 12)
	open.Size = UDim2.fromOffset(76, 34)
	local minimap = Instance.new("Frame")
	minimap.AnchorPoint = Vector2.new(1, 0)
	minimap.Position = UDim2.new(1, -12, 0, 54)
	minimap.Size = UDim2.fromOffset(134, 134)
	minimap.ClipsDescendants = true
	minimap.BackgroundColor3 = INK
	minimap.Parent = gui
	miniSurface = drawSurface(minimap, false)
	miniSurface.Size = UDim2.fromScale(4, 4)
	destinationLabel = label(gui, "", 11)
	destinationLabel.AnchorPoint = Vector2.new(1, 0)
	destinationLabel.Position = UDim2.new(1, -12, 0, 190)
	destinationLabel.Size = UDim2.fromOffset(188, 24)
	destinationLabel.TextWrapped = true
	destinationLabel.TextXAlignment = Enum.TextXAlignment.Right

	panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromScale(0.92, 0.8)
	panel.BackgroundColor3 = INK
	panel.Visible = false
	panel.Parent = gui
	local title = label(panel, "Dallas · Tap the map to set a waypoint", 13)
	title.Position = UDim2.fromOffset(10, 0)
	title.Size = UDim2.new(0.7, -10, 0, 34)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextWrapped = true
	local clear = button(panel, "Clear")
	clear.Position = UDim2.new(1, -102, 0, 4)
	clear.Size = UDim2.fromOffset(48, 26)
	clear.Activated:Connect(function() track(nil, nil) end)
	local close = button(panel, "Close")
	close.Position = UDim2.new(1, -52, 0, 4)
	close.Size = UDim2.fromOffset(48, 26)
	close.Activated:Connect(function() panel.Visible = false end)

	local canvas = Instance.new("Frame")
	canvas.Size = UDim2.new(0.72, -10, 1, -42)
	canvas.Position = UDim2.fromOffset(7, 35)
	canvas.BackgroundTransparency = 1
	canvas.Parent = panel
	local square = Instance.new("UIAspectRatioConstraint")
	square.Parent = canvas
	mapSurface = drawSurface(canvas, true)
	mapSurface.Active = true
	mapSurface.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			local origin, size = mapSurface.AbsolutePosition, mapSurface.AbsoluteSize
			local x = Navigation.unproject((input.Position.X - origin.X) / size.X)
			local z = Navigation.unproject((input.Position.Y - origin.Y) / size.Y)
			selectWaypoint("Custom waypoint", Vector3.new(x, 0, z))
		end
	end)
	list = Instance.new("ScrollingFrame")
	list.Position = UDim2.new(0.72, 0, 0, 35)
	list.Size = UDim2.new(0.28, -6, 1, -42)
	list.BackgroundTransparency = 1
	list.CanvasSize = UDim2.fromOffset(0, 0)
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.ScrollBarThickness = 5
	list.Parent = panel
	local rows = Instance.new("UIListLayout")
	rows.Padding = UDim.new(0, 4)
	rows.Parent = list
	open.Activated:Connect(function()
		panel.Visible = not panel.Visible
		if not panel.Visible then
			return
		end
		rebuildList()
		local called, ok, result = pcall(function()
			return Remotes.GetFunction("PropertyAction"):InvokeServer("Locations")
		end)
		if called and ok then
			properties = result
			rebuildList()
		end
	end)
end

function MapController:Start()
	Remotes.GetEvent("MissionUpdated").OnClientEvent:Connect(function(state)
		missionTarget = state.Target
		if tracked and tracked.Name == "Current mission" then
			track("Current mission", missionTarget)
		end
		if panel.Visible then rebuildList() end
	end)
	Remotes.GetEvent("CareerUpdated").OnClientEvent:Connect(function(state)
		careerTarget = state.Shift and state.Shift.Target
		if tracked and tracked.Name == "Current shift" then
			track("Current shift", careerTarget)
		end
		if panel.Visible then rebuildList() end
	end)
	task.spawn(function()
		while true do
			updatePosition()
			task.wait(0.2)
		end
	end)
end

return MapController
