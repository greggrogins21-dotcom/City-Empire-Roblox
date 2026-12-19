-- SideQuestController
-- Location: StarterPlayer > StarterPlayerScripts > Controllers > SideQuestController (ModuleScript)
-- Side quests on the player's screen: the "favor" popup when you talk to someone with a "!",
-- the tracker card (top right) with the current step, and glowing markers in the world with
-- the thing you're looking for (a cat, pizzas, crates...). The server decides when you've
-- reached a marker (SideQuestService); this script only draws.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local UIKit = require(Shared:WaitForChild("UIKit"))
local SideQuestData = require(Shared:WaitForChild("SideQuestData"))

local SideQuestController = {}

local YELLOW = Color3.fromRGB(255, 210, 50)
local WHITE = Color3.fromRGB(255, 255, 255)
local DARK = Color3.fromRGB(22, 22, 28)

local gui, popup, popupTitle, popupText, acceptButton, laterButton
local tracker, trackerTitle, trackerStep
local markerFolder
local offeredId

local function corner(parent, radius)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function ask(action, id)
	local ok, success, result = pcall(function()
		return Remotes.GetFunction("SideQuestAction"):InvokeServer(action, id)
	end)
	if not ok then
		return false, "Couldn't reach the server."
	end
	return success, result
end

----------------------------------------------------------------------
-- Little 3D items that sit on the markers
----------------------------------------------------------------------
local function piece(model, size, offset, color, material, shape)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = model:GetAttribute("Base") * CFrame.new(offset)
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.Parent = model
	return p
end

local ITEMS = {}
ITEMS.cat = function(m)
	local fur = Color3.fromRGB(230, 140, 60)
	piece(m, Vector3.new(1, 0.9, 2), Vector3.new(0, 0.6, 0), fur)
	piece(m, Vector3.new(0.9, 0.85, 0.85), Vector3.new(0, 1.2, -1.1), fur)
	piece(m, Vector3.new(0.25, 0.35, 0.2), Vector3.new(-0.28, 1.75, -1.1), fur)
	piece(m, Vector3.new(0.25, 0.35, 0.2), Vector3.new(0.28, 1.75, -1.1), fur)
	piece(m, Vector3.new(0.2, 0.2, 1.4), Vector3.new(0, 1.2, 1.4), fur)
	piece(m, Vector3.new(0.6, 0.1, 0.05), Vector3.new(0, 1.15, -1.55), Color3.fromRGB(40, 30, 30))
end
ITEMS.dog = function(m)
	local fur = Color3.fromRGB(150, 100, 55)
	piece(m, Vector3.new(1.3, 1.1, 2.4), Vector3.new(0, 1.2, 0), fur)
	for _, x in { -0.45, 0.45 } do
		for _, z in { -0.8, 0.8 } do
			piece(m, Vector3.new(0.35, 0.8, 0.35), Vector3.new(x, 0.4, z), fur)
		end
	end
	piece(m, Vector3.new(1, 1, 1), Vector3.new(0, 1.9, -1.3), fur)
	piece(m, Vector3.new(0.6, 0.5, 0.6), Vector3.new(0, 1.7, -1.9), Color3.fromRGB(120, 80, 45))
	piece(m, Vector3.new(0.2, 0.2, 0.15), Vector3.new(0, 1.85, -2.2), Color3.fromRGB(20, 20, 20))
	piece(m, Vector3.new(0.3, 0.7, 0.2), Vector3.new(-0.55, 1.8, -1.3), Color3.fromRGB(110, 70, 40))
	piece(m, Vector3.new(0.3, 0.7, 0.2), Vector3.new(0.55, 1.8, -1.3), Color3.fromRGB(110, 70, 40))
	piece(m, Vector3.new(0.25, 0.25, 0.9), Vector3.new(0, 1.7, 1.5), fur)
	piece(m, Vector3.new(1.05, 0.2, 0.3), Vector3.new(0, 1.55, -0.9), Color3.fromRGB(200, 40, 40))
end
ITEMS.pizza = function(m)
	for k = 0, 2 do
		piece(m, Vector3.new(2, 0.3, 2), Vector3.new(0, 0.9 + k * 0.32, 0), Color3.fromRGB(235, 225, 200), Enum.Material.Cardboard)
	end
	piece(m, Vector3.new(1.2, 0.05, 0.6), Vector3.new(0, 1.85, 0), Color3.fromRGB(200, 40, 40))
end
ITEMS.bag = function(m)
	piece(m, Vector3.new(1.4, 1.8, 0.9), Vector3.new(0, 0.9, 0), Color3.fromRGB(190, 150, 100), Enum.Material.Cardboard)
	piece(m, Vector3.new(0.3, 0.8, 0.3), Vector3.new(-0.3, 2.1, 0), Color3.fromRGB(240, 200, 60))
	piece(m, Vector3.new(0.5, 0.5, 0.5), Vector3.new(0.3, 1.9, 0), Color3.fromRGB(80, 170, 60), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
end
ITEMS.paint = function(m)
	for k, color in { Color3.fromRGB(230, 60, 90), Color3.fromRGB(60, 140, 230), Color3.fromRGB(250, 210, 50) } do
		local can = piece(m, Vector3.new(1.3, 0.55, 0.55), Vector3.new((k - 2) * 0.7, 0.65, 0), color, Enum.Material.Metal, Enum.PartType.Cylinder)
		can.CFrame = m:GetAttribute("Base") * CFrame.new((k - 2) * 0.7, 0.65, 0) * CFrame.Angles(0, 0, math.rad(90))
	end
end
ITEMS.guitar = function(m)
	local wood = Color3.fromRGB(170, 90, 40)
	piece(m, Vector3.new(1.5, 1.6, 0.4), Vector3.new(0, 1, 0), wood, Enum.Material.Wood)
	piece(m, Vector3.new(1.2, 1.1, 0.4), Vector3.new(0, 2.2, 0), wood, Enum.Material.Wood)
	piece(m, Vector3.new(0.25, 2.2, 0.25), Vector3.new(0, 3.7, 0), Color3.fromRGB(60, 35, 20), Enum.Material.Wood)
	piece(m, Vector3.new(0.45, 0.45, 0.1), Vector3.new(0, 1.5, -0.22), Color3.fromRGB(20, 20, 20), Enum.Material.SmoothPlastic)
end
ITEMS.crate = function(m)
	piece(m, Vector3.new(2.2, 1.8, 2.2), Vector3.new(0, 0.9, 0), Color3.fromRGB(180, 140, 90), Enum.Material.WoodPlanks)
	piece(m, Vector3.new(2.3, 0.2, 0.2), Vector3.new(0, 1.2, -1.12), Color3.fromRGB(120, 90, 55), Enum.Material.Wood)
	piece(m, Vector3.new(0.6, 0.6, 0.6), Vector3.new(-0.4, 2.1, 0), Color3.fromRGB(220, 60, 40), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	piece(m, Vector3.new(0.6, 0.6, 0.6), Vector3.new(0.4, 2.1, 0.2), Color3.fromRGB(110, 190, 60), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
end
ITEMS.paper = function(m)
	piece(m, Vector3.new(1.4, 0.6, 0.6), Vector3.new(0, 0.4, 0), Color3.fromRGB(235, 235, 230), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	piece(m, Vector3.new(0.15, 0.65, 0.65), Vector3.new(0, 0.4, 0), Color3.fromRGB(200, 40, 40), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
end

ITEMS.calf = function(m)
	local hide = Color3.fromRGB(240, 240, 235)
	local spots = Color3.fromRGB(40, 35, 30)
	piece(m, Vector3.new(1.6, 1.4, 2.8), Vector3.new(0, 1.7, 0), hide)
	piece(m, Vector3.new(0.9, 0.7, 1), Vector3.new(0.35, 2, 0.4), spots)
	piece(m, Vector3.new(1, 1.1, 1.2), Vector3.new(0, 2.3, -1.8), hide)
	piece(m, Vector3.new(0.8, 0.5, 0.4), Vector3.new(0, 2, -2.45), Color3.fromRGB(240, 170, 170))
	for _, x in { -0.5, 0.5 } do
		for _, z in { -0.9, 0.9 } do
			piece(m, Vector3.new(0.35, 1.1, 0.35), Vector3.new(x, 0.55, z), spots)
		end
	end
	piece(m, Vector3.new(1.6, 0.25, 0.3), Vector3.new(0, 2.9, -1.8), Color3.fromRGB(230, 220, 190))
end
ITEMS.ball = function(m)
	piece(m, Vector3.new(0.9, 0.9, 0.9), Vector3.new(0, 0.5, 0), Color3.fromRGB(245, 245, 240), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	piece(m, Vector3.new(0.92, 0.08, 0.5), Vector3.new(0, 0.5, 0), Color3.fromRGB(200, 40, 40))
end
ITEMS.drone = function(m)
	piece(m, Vector3.new(1.6, 0.4, 1.6), Vector3.new(0, 0.4, 0), Color3.fromRGB(40, 40, 46), Enum.Material.Metal)
	for _, x in { -1.1, 1.1 } do
		for _, z in { -1.1, 1.1 } do
			piece(m, Vector3.new(0.9, 0.08, 0.9), Vector3.new(x, 0.6, z), Color3.fromRGB(80, 200, 255), Enum.Material.Neon)
		end
	end
	piece(m, Vector3.new(0.3, 0.3, 0.3), Vector3.new(0, 0.7, -0.6), Color3.fromRGB(255, 60, 60), Enum.Material.Neon)
end

local function clearMarkers()
	if markerFolder then
		markerFolder:ClearAllChildren()
	end
end

local function marker(position, item, label, showItem)
	local model = Instance.new("Model")
	model.Name = "QuestMarker"
	model:SetAttribute("Base", CFrame.new(position))
	model.Parent = markerFolder
	-- A glowing ring on the ground and a tall light beam so you can spot it from far away
	local ring = Instance.new("Part")
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.15, 9, 9)
	ring.CFrame = CFrame.new(position + Vector3.new(0, 0.08, 0)) * CFrame.Angles(0, 0, math.rad(90))
	ring.Color = YELLOW
	ring.Material = Enum.Material.Neon
	ring.Transparency = 0.55
	ring.Parent = model
	local beam = ring:Clone()
	beam.Name = "Beam"
	beam.Size = Vector3.new(60, 1.6, 1.6)
	beam.CFrame = CFrame.new(position + Vector3.new(0, 30, 0)) * CFrame.Angles(0, 0, math.rad(90))
	beam.Transparency = 0.75
	beam.Parent = model
	if showItem and ITEMS[item] then
		ITEMS[item](model)
	end
	local tag = Instance.new("BillboardGui")
	tag.Size = UDim2.fromOffset(180, 40)
	tag.StudsOffset = Vector3.new(0, 5, 0)
	tag.AlwaysOnTop = true
	tag.MaxDistance = 600
	tag.Adornee = ring
	tag.Parent = ring
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Text = label
	text.TextColor3 = YELLOW
	text.TextStrokeTransparency = 0
	text.Font = Enum.Font.GothamBlack
	text.TextScaled = true
	text.Parent = tag
end

local LABELS = { cat = "MR. WHISKERS", dog = "BISCUIT", pizza = "DELIVER HERE", bag = "GRANNY'S PLACE", paint = "ART STOP", guitar = "RAY'S GEAR", crate = "CRATE", paper = "DROP OFF", calf = "RUNAWAY CALF", ball = "BASEBALL", drone = "DRONE PART" }

----------------------------------------------------------------------
-- Screens
----------------------------------------------------------------------
local function showActive(info)
	local quest = SideQuestData.Get(info.Id)
	if not quest then
		return
	end
	local step = quest.Steps[info.Step]
	clearMarkers()
	for _, index in info.Left do
		local position = step.Positions[index]
		if step.Type == "Back" then
			marker(position, nil, string.upper(quest.Giver.Name), false)
		else
			marker(position, step.Item, LABELS[step.Item] or "HERE", step.Type == "Find")
		end
	end
	trackerTitle.Text = "SIDE QUEST: " .. string.upper(quest.Title)
	local suffix = if #step.Positions > 1 then string.format("  (%d left)", #info.Left) else ""
	trackerStep.Text = step.Text .. suffix
	tracker.Visible = true
end

local function showOffer(info)
	local quest = SideQuestData.Get(info.Id)
	if not quest then
		return
	end
	offeredId = info.Id
	popupTitle.Text = quest.Giver.Name .. "  |  " .. quest.Title
	local extra = string.format("\n\nReward: $%s + %d XP", tostring(quest.Reward.Cash), quest.Reward.XP)
	if info.Busy then
		extra ..= "\n(This replaces the side quest you're on.)"
	end
	popupText.Text = '"' .. quest.Ask .. '"' .. extra
	acceptButton.Visible = true
	laterButton.Text = "NOT NOW"
	popup.Visible = true
end

local function showDone(info)
	clearMarkers()
	tracker.Visible = false
	offeredId = nil
	popupTitle.Text = "SIDE QUEST COMPLETE!"
	popupText.Text = '"' .. info.Line .. '"\n\n+' .. info.Reward
	acceptButton.Visible = false
	laterButton.Text = "NICE"
	popup.Visible = true
end

local function button(parent, text, color, position)
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(0.42, 0, 0, 40)
	b.Position = position
	b.BackgroundColor3 = color
	b.Text = text
	b.TextColor3 = WHITE
	b.Font = Enum.Font.GothamBlack
	b.TextScaled = true
	b.Parent = parent
	corner(b, 10)
	return b
end

function SideQuestController:Init()
	gui = UIKit.ScreenGui("SideQuestGui")
	markerFolder = Instance.new("Folder")
	markerFolder.Name = "SideQuestMarkers"
	markerFolder.Parent = workspace

	popup = Instance.new("Frame")
	popup.AnchorPoint = Vector2.new(0.5, 0.5)
	popup.Position = UDim2.fromScale(0.5, 0.55)
	popup.Size = UDim2.new(0.86, 0, 0, 260)
	popup.BackgroundColor3 = DARK
	popup.BackgroundTransparency = 0.05
	popup.Visible = false
	popup.Parent = gui
	corner(popup, 14)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(440, 260)
	limit.Parent = popup
	local stroke = Instance.new("UIStroke")
	stroke.Color = YELLOW
	stroke.Thickness = 2
	stroke.Parent = popup

	popupTitle = Instance.new("TextLabel")
	popupTitle.Size = UDim2.new(1, -24, 0, 30)
	popupTitle.Position = UDim2.fromOffset(12, 10)
	popupTitle.BackgroundTransparency = 1
	popupTitle.TextColor3 = YELLOW
	popupTitle.Font = Enum.Font.GothamBlack
	popupTitle.TextScaled = true
	popupTitle.TextXAlignment = Enum.TextXAlignment.Left
	popupTitle.Parent = popup

	popupText = Instance.new("TextLabel")
	popupText.Size = UDim2.new(1, -24, 1, -110)
	popupText.Position = UDim2.fromOffset(12, 46)
	popupText.BackgroundTransparency = 1
	popupText.TextColor3 = WHITE
	popupText.Font = Enum.Font.GothamMedium
	popupText.TextSize = 17
	popupText.TextWrapped = true
	popupText.TextXAlignment = Enum.TextXAlignment.Left
	popupText.TextYAlignment = Enum.TextYAlignment.Top
	popupText.Parent = popup

	acceptButton = button(popup, "I GOT YOU", Color3.fromRGB(60, 170, 90), UDim2.new(0.05, 0, 1, -52))
	laterButton = button(popup, "NOT NOW", Color3.fromRGB(110, 110, 118), UDim2.new(0.53, 0, 1, -52))
	acceptButton.Activated:Connect(function()
		if not offeredId then
			return
		end
		local ok, message = ask("Accept", offeredId)
		if ok then
			popup.Visible = false
		else
			popupText.Text = tostring(message)
		end
	end)
	laterButton.Activated:Connect(function()
		popup.Visible = false
	end)

	-- Tracker card in the top right
	tracker = Instance.new("Frame")
	-- Sits right under the Missions card (which is centered on the right edge, 104 tall)
	tracker.AnchorPoint = Vector2.new(1, 0)
	tracker.Position = UDim2.new(1, -12, 0.5, 60)
	tracker.Size = UDim2.fromOffset(250, 78)
	tracker.BackgroundColor3 = DARK
	tracker.BackgroundTransparency = 0.2
	tracker.Visible = false
	tracker.Parent = gui
	corner(tracker, 10)
	trackerTitle = Instance.new("TextLabel")
	trackerTitle.Size = UDim2.new(1, -46, 0, 20)
	trackerTitle.Position = UDim2.fromOffset(10, 6)
	trackerTitle.BackgroundTransparency = 1
	trackerTitle.TextColor3 = YELLOW
	trackerTitle.Font = Enum.Font.GothamBlack
	trackerTitle.TextScaled = true
	trackerTitle.TextXAlignment = Enum.TextXAlignment.Left
	trackerTitle.Parent = tracker
	trackerStep = Instance.new("TextLabel")
	trackerStep.Size = UDim2.new(1, -20, 0, 44)
	trackerStep.Position = UDim2.fromOffset(10, 28)
	trackerStep.BackgroundTransparency = 1
	trackerStep.TextColor3 = WHITE
	trackerStep.Font = Enum.Font.GothamMedium
	trackerStep.TextSize = 14
	trackerStep.TextWrapped = true
	trackerStep.TextXAlignment = Enum.TextXAlignment.Left
	trackerStep.TextYAlignment = Enum.TextYAlignment.Top
	trackerStep.Parent = tracker
	local quit = Instance.new("TextButton")
	quit.Size = UDim2.fromOffset(28, 22)
	quit.Position = UDim2.new(1, -34, 0, 5)
	quit.BackgroundColor3 = Color3.fromRGB(170, 50, 50)
	quit.Text = "X"
	quit.TextColor3 = WHITE
	quit.Font = Enum.Font.GothamBlack
	quit.TextScaled = true
	quit.Parent = tracker
	corner(quit, 6)
	quit.Activated:Connect(function()
		ask("Quit")
	end)
end

function SideQuestController:Start()
	Remotes.GetEvent("SideQuestUpdate").OnClientEvent:Connect(function(info)
		if type(info) ~= "table" then
			return
		end
		if info.Kind == "Offer" then
			showOffer(info)
		elseif info.Kind == "Active" then
			showActive(info)
		elseif info.Kind == "Done" then
			showDone(info)
		else
			clearMarkers()
			tracker.Visible = false
		end
	end)
	-- Make the markers' beams pulse gently
	local clock = 0
	RunService.RenderStepped:Connect(function(dt)
		clock += dt
		local alpha = 0.7 + math.sin(clock * 3) * 0.12
		for _, model in markerFolder:GetChildren() do
			local beam = model:FindFirstChild("Beam")
			if beam then
				beam.Transparency = alpha
			end
		end
	end)
end

return SideQuestController
