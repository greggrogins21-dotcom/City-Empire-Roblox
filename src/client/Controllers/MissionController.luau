-- MissionController
-- Location: StarterPlayer > StarterPlayerScripts > Controllers > MissionController (ModuleScript)
-- The mission tracker on the right side of the screen, the floating waypoint marker,
-- and the pick-up items for "collect" missions. Items and markers only exist on YOUR
-- screen, and the server double-checks every pick-up.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))
local UIKit = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UIKit"))

local player = Players.LocalPlayer

local MissionController = {}

local ITEM_STYLES = {
	Package = { Color = Color3.fromRGB(190, 140, 80), Material = Enum.Material.Cardboard, Label = "Package" },
	Scrap = { Color = Color3.fromRGB(150, 155, 160), Material = Enum.Material.CorrodedMetal, Label = "Scrap" },
}

local titleLabel
local stepLabel
local abandonButton
local markerFolder
local waypointPart
local waypointLabel
local itemParts = {}

local function clearMarkers()
	for _, part in itemParts do
		part:Destroy()
	end
	itemParts = {}
	waypointPart.Parent = nil
end

-- Floating "go here" marker
local function setWaypoint(position)
	waypointPart.Position = position + Vector3.new(0, 4, 0)
	waypointPart.Parent = markerFolder
end

-- Spinning pick-up items for a Collect step
local function spawnItems(items)
	for _, item in items do
		if not item.Collected then
			local style = ITEM_STYLES[item.Item] or ITEM_STYLES.Package
			local part = Instance.new("Part")
			part.Name = "MissionItem"
			part.Size = Vector3.new(1.8, 1.8, 1.8)
			part.Anchored = true
			part.CanCollide = false
			part.Color = style.Color
			part.Material = style.Material
			part.Position = item.Position + Vector3.new(0, 1.6, 0)
			part.Parent = markerFolder

			local glow = Instance.new("Highlight")
			glow.FillTransparency = 1
			glow.OutlineColor = Color3.fromRGB(255, 220, 90)
			glow.Parent = part

			local tag = Instance.new("BillboardGui")
			tag.Size = UDim2.fromOffset(40, 40)
			tag.StudsOffset = Vector3.new(0, 2.5, 0)
			tag.AlwaysOnTop = true
			tag.Parent = part
			local icon = Instance.new("TextLabel")
			icon.Size = UDim2.fromScale(1, 1)
			icon.BackgroundTransparency = 1
			icon.Text = "v"
			icon.Font = Enum.Font.GothamBlack
			icon.TextColor3 = Color3.fromRGB(255, 220, 90)
			icon.TextStrokeTransparency = 0.3
			icon.TextScaled = true
			icon.Parent = tag

			local prompt = Instance.new("ProximityPrompt")
			prompt.ActionText = "Pick up"
			prompt.ObjectText = style.Label
			prompt.HoldDuration = 0.3
			prompt.MaxActivationDistance = 8
			prompt.RequiresLineOfSight = false
			prompt.Parent = part

			prompt.Triggered:Connect(function()
				prompt.Enabled = false
				Remotes.GetEvent("CollectItem"):FireServer(item.Index)
				-- If the server didn't accept it (e.g. too far away), let the player try again
				task.delay(2, function()
					if part.Parent then
						prompt.Enabled = true
					end
				end)
			end)

			table.insert(itemParts, part)
		end
	end
end

function MissionController:Update(state)
	clearMarkers()

	if state.Id then
		titleLabel.Text = state.Title .. string.format("  (%d/%d)", state.StepIndex, state.StepCount)
		local text = state.Text
		if state.Needed then
			text ..= string.format("  [%d/%d]", state.Progress or 0, state.Needed)
		end
		stepLabel.Text = text
		abandonButton.Visible = true
	else
		titleLabel.Text = "Missions"
		stepLabel.Text = state.Hint or ""
		abandonButton.Visible = false
	end

	if state.Items then
		spawnItems(state.Items)
	elseif typeof(state.Target) == "Vector3" then
		setWaypoint(state.Target)
	end
end

function MissionController:Init()
	markerFolder = Instance.new("Folder")
	markerFolder.Name = "MyMissionMarkers"
	markerFolder.Parent = workspace

	waypointPart = Instance.new("Part")
	waypointPart.Name = "Waypoint"
	waypointPart.Size = Vector3.new(1, 1, 1)
	waypointPart.Anchored = true
	waypointPart.CanCollide = false
	waypointPart.CanQuery = false
	waypointPart.Transparency = 1

	local marker = Instance.new("BillboardGui")
	marker.Size = UDim2.fromOffset(120, 50)
	marker.AlwaysOnTop = true
	marker.Parent = waypointPart

	waypointLabel = Instance.new("TextLabel")
	waypointLabel.Size = UDim2.fromScale(1, 1)
	waypointLabel.BackgroundTransparency = 1
	waypointLabel.Font = Enum.Font.GothamBlack
	waypointLabel.TextColor3 = Color3.fromRGB(255, 220, 90)
	waypointLabel.TextStrokeTransparency = 0.2
	waypointLabel.TextScaled = true
	waypointLabel.Text = "v"
	waypointLabel.Parent = marker

	-- Tracker panel (right side)
	local gui = Instance.new("ScreenGui")
	gui.Name = "MissionGui"
	gui.ResetOnSpawn = false
	gui.Parent = player:WaitForChild("PlayerGui")

	local panel = Instance.new("Frame")
	panel.Name = "Tracker"
	panel.AnchorPoint = Vector2.new(1, 0.5)
	panel.Position = UDim2.new(1, -12, 0.5, 0)
	panel.Size = UDim2.fromOffset(250, 104)
	panel.BackgroundColor3 = Color3.fromRGB(20, 20, 25)
	panel.BackgroundTransparency = 0.25
	panel.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = panel

	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 12)
	padding.PaddingRight = UDim.new(0, 12)
	padding.PaddingTop = UDim.new(0, 8)
	padding.PaddingBottom = UDim.new(0, 8)
	padding.Parent = panel

	titleLabel = Instance.new("TextLabel")
	titleLabel.Size = UDim2.new(1, 0, 0, 20)
	titleLabel.BackgroundTransparency = 1
	titleLabel.Font = Enum.Font.GothamBold
	titleLabel.TextColor3 = Color3.fromRGB(255, 220, 120)
	titleLabel.TextSize = 16
	titleLabel.TextXAlignment = Enum.TextXAlignment.Left
	titleLabel.Text = "Missions"
	titleLabel.Parent = panel

	stepLabel = Instance.new("TextLabel")
	stepLabel.Position = UDim2.fromOffset(0, 24)
	stepLabel.Size = UDim2.new(1, 0, 0, 44)
	stepLabel.BackgroundTransparency = 1
	stepLabel.Font = Enum.Font.Gotham
	stepLabel.TextColor3 = Color3.fromRGB(235, 235, 235)
	stepLabel.TextSize = 14
	stepLabel.TextWrapped = true
	stepLabel.TextXAlignment = Enum.TextXAlignment.Left
	stepLabel.TextYAlignment = Enum.TextYAlignment.Top
	stepLabel.Text = "Loading..."
	stepLabel.Parent = panel

	abandonButton = Instance.new("TextButton")
	abandonButton.AnchorPoint = Vector2.new(1, 1)
	abandonButton.Position = UDim2.fromScale(1, 1)
	abandonButton.Size = UDim2.fromOffset(80, 20)
	abandonButton.BackgroundColor3 = Color3.fromRGB(120, 50, 50)
	abandonButton.TextColor3 = Color3.fromRGB(255, 255, 255)
	abandonButton.Font = Enum.Font.GothamBold
	abandonButton.TextSize = 12
	abandonButton.Text = "Abandon"
	abandonButton.Visible = false
	abandonButton.Parent = panel
	local buttonCorner = Instance.new("UICorner")
	buttonCorner.CornerRadius = UDim.new(0, 6)
	buttonCorner.Parent = abandonButton

	abandonButton.Activated:Connect(function()
		pcall(function()
			Remotes.GetFunction("MissionAction"):InvokeServer("Abandon")
		end)
	end)

	local journalPanel = UIKit.Panel(gui, Color3.fromRGB(255, 220, 120))
	local journalButton = abandonButton:Clone()
	journalButton.Name = "Journal"
	journalButton.AnchorPoint = Vector2.new(0, 1)
	journalButton.Position = UDim2.fromScale(0, 1)
	journalButton.Text = "Journal"
	journalButton.BackgroundColor3 = Color3.fromRGB(72, 64, 48)
	journalButton.Visible = true
	journalButton.Parent = panel
	journalButton.Activated:Connect(function()
		if journalPanel:IsOpen() then
			journalPanel:Close()
			return
		end
		journalPanel:Clear()
		journalPanel:Open("Mission Journal")
		journalPanel:SetStatus("Loading missions...")
		local called, success, entries = pcall(function()
			return Remotes.GetFunction("MissionAction"):InvokeServer("Journal")
		end)
		if not called or not success then
			journalPanel:SetStatus(if called then entries else "Couldn't load the journal.")
			return
		end
		journalPanel:SetStatus("")
		for _, entry in entries do
			local details = entry.Giver
			if entry.Status == "Locked" then
				details ..= " · Level " .. entry.Level
				if entry.Requires then
					details ..= " · " .. entry.Requires
				end
			end
			journalPanel:AddRow(entry.Title, details, entry.Status, Color3.fromRGB(112, 106, 94), nil)
		end
	end)
end

function MissionController:Start()
	Remotes.GetEvent("MissionUpdated").OnClientEvent:Connect(function(state)
		if typeof(state) == "table" then
			self:Update(state)
		end
	end)

	-- Spin the items and keep the waypoint distance up to date
	local elapsed = 0
	RunService.RenderStepped:Connect(function(deltaTime)
		for _, part in itemParts do
			part.CFrame *= CFrame.Angles(0, deltaTime * 2, 0)
		end

		elapsed += deltaTime
		if elapsed >= 0.25 and waypointPart.Parent then
			elapsed = 0
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if root then
				local distance = (waypointPart.Position - root.Position).Magnitude
				waypointLabel.Text = string.format("v  %d", math.floor(distance))
			end
		end
	end)
end

return MissionController
