-- RaceController
-- Location: StarterPlayer > StarterPlayerScripts > Controllers > RaceController (ModuleScript)
-- The race screens: the START popup when you're in a start gate, the 3-2-1 countdown, the race
-- timer and checkpoint counter, glowing checkpoint rings in the world, and the results card.
-- The server does the real timing (RaceService); this only shows it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local Format = require(Shared:WaitForChild("Format"))
local UIKit = require(Shared:WaitForChild("UIKit"))
local RaceData = require(Shared:WaitForChild("RaceData"))

local RaceController = {}

local GREEN = Color3.fromRGB(80, 255, 140)
local DARK = Color3.fromRGB(20, 20, 26)
local MEDAL_COLORS = { Color3.fromRGB(255, 210, 60), Color3.fromRGB(200, 205, 215), Color3.fromRGB(205, 130, 70) }

local gui, offerCard, offerTitle, offerText, offerButton, hud, hudTitle, hudTime, hudCheck, bigText, resultCard, resultTitle, resultText
local markers
local race = nil -- { Id, Points, Index, Medals, StartClock }
local offeredId = nil

local function corner(parent, radius)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function label(parent, size, position, font, color, textSize)
	local l = Instance.new("TextLabel")
	l.Size = size
	l.Position = position
	l.BackgroundTransparency = 1
	l.Font = font
	l.TextColor3 = color
	if textSize then
		l.TextSize = textSize
		l.TextWrapped = true
	else
		l.TextScaled = true
	end
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.Parent = parent
	return l
end

local function timeText(seconds)
	return string.format("%d:%05.2f", math.floor(seconds / 60), seconds % 60)
end

local function medalLine(medals)
	return string.format("Gold %s  |  Silver %s  |  Bronze %s", timeText(medals[1]), timeText(medals[2]), timeText(medals[3]))
end

----------------------------------------------------------------------
-- Checkpoint rings
----------------------------------------------------------------------
local function clearMarkers()
	markers:ClearAllChildren()
end

local function ringAt(position, primary, isFinish, radius)
	local ring = Instance.new("Part")
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CastShadow = false
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.4, radius * 2, radius * 2)
	ring.CFrame = CFrame.new(position.X, position.Y - 1.5, position.Z) * CFrame.Angles(0, 0, math.rad(90))
	ring.Color = if isFinish then Color3.fromRGB(255, 255, 255) else GREEN
	ring.Material = Enum.Material.Neon
	ring.Transparency = if primary then 0.55 else 0.85
	ring.Parent = markers
	local beam = ring:Clone()
	beam.Name = "Beam"
	beam.Size = Vector3.new(80, 2.4, 2.4)
	beam.CFrame = CFrame.new(position.X, position.Y + 38, position.Z) * CFrame.Angles(0, 0, math.rad(90))
	beam.Transparency = if primary then 0.6 else 0.9
	beam.Parent = markers
end

local function drawCheckpoints()
	clearMarkers()
	if not race then
		return
	end
	local info = RaceData.Get(race.Id)
	local radius = if info.Mode == "Car" then 14 else 6
	for k = race.Index, math.min(race.Index + 1, #race.Points) do
		ringAt(race.Points[k], k == race.Index, k == #race.Points, radius)
	end
end

----------------------------------------------------------------------
-- Screens
----------------------------------------------------------------------
local function showOffer(info)
	local data = RaceData.Get(info.Id)
	if not data then
		return
	end
	offeredId = info.Id
	offerTitle.Text = string.upper(data.Name)
	local mode = "On foot, hike"
	if data.Mode == "Car" then
		mode = "Drive your car"
	elseif data.Mode == "Swim" then
		mode = "On foot, swim"
	end
	local best = if info.Best then "\nYour best: " .. timeText(info.Best) else ""
	offerText.Text = data.Text .. "\n" .. mode .. "  |  Lv " .. data.RequiredLevel .. "+\n" .. medalLine(info.Medals) .. "\nGold pays " .. Format.Money(data.Rewards[1]) .. best
	offerCard.Visible = true
end

local function startRace(info)
	offerCard.Visible = false
	resultCard.Visible = false
	race = { Id = info.Id, Points = info.Points, Index = info.Index, Medals = info.Medals, StartClock = os.clock() + (info.StartIn or 0) }
	local data = RaceData.Get(info.Id)
	hudTitle.Text = string.upper(data.Name)
	hudCheck.Text = string.format("Checkpoint %d / %d", race.Index - 1, #race.Points - 1)
	hud.Visible = true
	drawCheckpoints()
	-- 3, 2, 1, GO!
	task.spawn(function()
		while race and os.clock() < race.StartClock do
			bigText.Text = tostring(math.ceil(race.StartClock - os.clock()))
			bigText.TextColor3 = Color3.fromRGB(255, 220, 60)
			bigText.Visible = true
			task.wait(0.1)
		end
		if race then
			bigText.Text = "GO!"
			bigText.TextColor3 = GREEN
			task.wait(0.8)
		end
		bigText.Visible = false
	end)
end

local function endRace()
	race = nil
	hud.Visible = false
	bigText.Visible = false
	clearMarkers()
end

local function showResult(info)
	endRace()
	local data = RaceData.Get(info.Id)
	if info.Medal then
		resultTitle.Text = RaceData.MedalNames[info.Medal] .. " MEDAL!"
		resultTitle.TextColor3 = MEDAL_COLORS[info.Medal]
	else
		resultTitle.Text = "FINISHED"
		resultTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
	end
	local lines = { data.Name, "Time: " .. timeText(info.Time) .. (if info.NewBest then "  (NEW BEST!)" else "") }
	if info.Reward and info.Reward > 0 then
		table.insert(lines, "+" .. Format.Money(info.Reward))
	else
		table.insert(lines, "No medal this time. Go again!")
	end
	resultText.Text = table.concat(lines, "\n")
	resultCard.Visible = true
	task.delay(7, function()
		resultCard.Visible = false
	end)
end

function RaceController:Init()
	gui = UIKit.ScreenGui("RaceGui")
	markers = Instance.new("Folder")
	markers.Name = "RaceMarkers"
	markers.Parent = workspace

	offerCard = Instance.new("Frame")
	offerCard.AnchorPoint = Vector2.new(0.5, 1)
	offerCard.Position = UDim2.new(0.5, 0, 1, -110)
	offerCard.Size = UDim2.fromOffset(380, 170)
	offerCard.BackgroundColor3 = DARK
	offerCard.BackgroundTransparency = 0.1
	offerCard.Visible = false
	offerCard.Parent = gui
	corner(offerCard, 12)
	local stroke = Instance.new("UIStroke")
	stroke.Color = GREEN
	stroke.Thickness = 2
	stroke.Parent = offerCard
	offerTitle = label(offerCard, UDim2.new(1, -20, 0, 28), UDim2.fromOffset(10, 8), Enum.Font.GothamBlack, GREEN)
	offerText = label(offerCard, UDim2.new(1, -20, 0, 80), UDim2.fromOffset(10, 38), Enum.Font.GothamMedium, Color3.new(1, 1, 1), 14)
	offerText.TextYAlignment = Enum.TextYAlignment.Top
	offerButton = Instance.new("TextButton")
	offerButton.Size = UDim2.new(1, -20, 0, 38)
	offerButton.Position = UDim2.new(0, 10, 1, -46)
	offerButton.BackgroundColor3 = Color3.fromRGB(40, 170, 90)
	offerButton.Text = "START RACE"
	offerButton.TextColor3 = Color3.new(1, 1, 1)
	offerButton.Font = Enum.Font.GothamBlack
	offerButton.TextScaled = true
	offerButton.Parent = offerCard
	corner(offerButton, 10)
	offerButton.Activated:Connect(function()
		if not offeredId then
			return
		end
		local ok, success, message = pcall(function()
			return Remotes.GetFunction("RaceAction"):InvokeServer("Start", offeredId)
		end)
		if ok and not success and message then
			offerText.Text = tostring(message)
		end
	end)

	hud = Instance.new("Frame")
	hud.AnchorPoint = Vector2.new(0.5, 0)
	hud.Position = UDim2.new(0.5, 0, 0, 60)
	hud.Size = UDim2.fromOffset(300, 92)
	hud.BackgroundColor3 = DARK
	hud.BackgroundTransparency = 0.2
	hud.Visible = false
	hud.Parent = gui
	corner(hud, 10)
	hudTitle = label(hud, UDim2.new(1, -60, 0, 20), UDim2.fromOffset(10, 6), Enum.Font.GothamBlack, GREEN)
	hudTime = label(hud, UDim2.new(1, -20, 0, 36), UDim2.fromOffset(10, 28), Enum.Font.Arcade, Color3.new(1, 1, 1))
	hudCheck = label(hud, UDim2.new(1, -20, 0, 20), UDim2.fromOffset(10, 66), Enum.Font.GothamBold, Color3.fromRGB(220, 220, 220))
	local quit = Instance.new("TextButton")
	quit.Size = UDim2.fromOffset(44, 22)
	quit.Position = UDim2.new(1, -50, 0, 6)
	quit.BackgroundColor3 = Color3.fromRGB(170, 50, 50)
	quit.Text = "QUIT"
	quit.TextColor3 = Color3.new(1, 1, 1)
	quit.Font = Enum.Font.GothamBlack
	quit.TextScaled = true
	quit.Parent = hud
	corner(quit, 6)
	quit.Activated:Connect(function()
		pcall(function()
			Remotes.GetFunction("RaceAction"):InvokeServer("Quit")
		end)
	end)

	bigText = Instance.new("TextLabel")
	bigText.AnchorPoint = Vector2.new(0.5, 0.5)
	bigText.Position = UDim2.fromScale(0.5, 0.4)
	bigText.Size = UDim2.fromOffset(300, 160)
	bigText.BackgroundTransparency = 1
	bigText.Font = Enum.Font.LuckiestGuy
	bigText.TextScaled = true
	bigText.TextStrokeTransparency = 0
	bigText.Visible = false
	bigText.Parent = gui

	resultCard = Instance.new("Frame")
	resultCard.AnchorPoint = Vector2.new(0.5, 0.5)
	resultCard.Position = UDim2.fromScale(0.5, 0.45)
	resultCard.Size = UDim2.fromOffset(340, 150)
	resultCard.BackgroundColor3 = DARK
	resultCard.BackgroundTransparency = 0.05
	resultCard.Visible = false
	resultCard.Parent = gui
	corner(resultCard, 14)
	resultTitle = label(resultCard, UDim2.new(1, -20, 0, 44), UDim2.fromOffset(10, 10), Enum.Font.LuckiestGuy, Color3.new(1, 1, 1))
	resultTitle.TextXAlignment = Enum.TextXAlignment.Center
	resultText = label(resultCard, UDim2.new(1, -20, 0, 80), UDim2.fromOffset(10, 60), Enum.Font.GothamBold, Color3.new(1, 1, 1), 18)
	resultText.TextXAlignment = Enum.TextXAlignment.Center
end

function RaceController:Start()
	Remotes.GetEvent("RaceUpdate").OnClientEvent:Connect(function(info)
		if type(info) ~= "table" then
			return
		end
		if info.Kind == "Offer" then
			if not race then
				showOffer(info)
			end
		elseif info.Kind == "Leave" then
			offerCard.Visible = false
			offeredId = nil
		elseif info.Kind == "Racing" then
			startRace(info)
		elseif info.Kind == "Checkpoint" then
			if race then
				race.Index = info.Index
				hudCheck.Text = string.format("Checkpoint %d / %d", race.Index - 1, #race.Points - 1)
				drawCheckpoints()
			end
		elseif info.Kind == "Finished" then
			showResult(info)
		elseif info.Kind == "Ended" then
			endRace()
			if info.Reason then
				bigText.Text = "RACE OVER"
				bigText.TextColor3 = Color3.fromRGB(255, 80, 80)
				bigText.Visible = true
				task.delay(2, function()
					bigText.Visible = false
				end)
			end
		end
	end)
	-- Live timer with the medal you're on pace for
	RunService.RenderStepped:Connect(function()
		if race and hud.Visible then
			local t = math.max(0, os.clock() - race.StartClock)
			local pace = "BRONZE MISSED"
			local color = Color3.fromRGB(255, 120, 120)
			for k = 1, 3 do
				if t <= race.Medals[k] then
					pace = RaceData.MedalNames[k] .. " PACE"
					color = MEDAL_COLORS[k]
					break
				end
			end
			hudTime.Text = timeText(t) .. "   " .. pace
			hudTime.TextColor3 = color
		end
	end)
end

return RaceController
