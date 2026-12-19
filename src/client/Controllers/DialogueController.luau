-- DialogueController
-- Location: StarterPlayer > StarterPlayerScripts > Controllers > DialogueController (ModuleScript)
-- The conversation window that opens when you talk to an NPC.
-- If the NPC offers a mission, shows the reward and an "Accept" button.
-- Accepting only ASKS the server; the server checks everything.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local Format = require(Shared:WaitForChild("Format"))

local player = Players.LocalPlayer

local DialogueController = {}

local AUTO_CLOSE_DISTANCE = 18 -- close the window if the player walks away

local gui
local nameLabel
local bodyLabel
local rewardLabel
local acceptButton
local currentOffer = nil
local npcPosition = nil
local busy = false

local function makeButton(name, text, color, parent)
	local button = Instance.new("TextButton")
	button.Name = name
	button.Text = text
	button.BackgroundColor3 = color
	button.TextColor3 = Color3.fromRGB(255, 255, 255)
	button.Font = Enum.Font.GothamBold
	button.TextScaled = true
	button.AutoButtonColor = true
	button.Size = UDim2.fromOffset(130, 38)
	button.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = button

	local textLimit = Instance.new("UITextSizeConstraint")
	textLimit.MaxTextSize = 20
	textLimit.Parent = button
	return button
end

function DialogueController:Close()
	gui.Enabled = false
	currentOffer = nil
	npcPosition = nil
end

function DialogueController:Open(info)
	nameLabel.Text = info.Name .. "  -  " .. info.Title
	bodyLabel.Text = info.Text
	npcPosition = info.Position
	currentOffer = info.Offer

	if currentOffer then
		rewardLabel.Visible = true
		rewardLabel.Text = string.format("Mission: %s   |   Reward: %s + %d XP", currentOffer.Title, Format.Money(currentOffer.Cash), currentOffer.XP)
		acceptButton.Visible = true
		if info.Busy then
			acceptButton.Text = "Busy"
			acceptButton.BackgroundColor3 = Color3.fromRGB(90, 90, 95)
			rewardLabel.Text ..= "   (finish your current mission first)"
		else
			acceptButton.Text = "Accept"
			acceptButton.BackgroundColor3 = Color3.fromRGB(40, 140, 80)
		end
	else
		rewardLabel.Visible = false
		acceptButton.Visible = false
	end

	gui.Enabled = true
end

function DialogueController:Accept()
	if busy or not currentOffer then
		return
	end
	busy = true
	local ok, success, message = pcall(function()
		return Remotes.GetFunction("MissionAction"):InvokeServer("Accept", currentOffer.Id)
	end)
	busy = false

	if ok and success then
		self:Close()
	else
		bodyLabel.Text = if ok then (message or "You can't take this mission yet.") else "Something went wrong. Try again."
	end
end

function DialogueController:Init()
	gui = Instance.new("ScreenGui")
	gui.Name = "DialogueGui"
	gui.ResetOnSpawn = false
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")

	local window = Instance.new("Frame")
	window.Name = "Window"
	window.AnchorPoint = Vector2.new(0.5, 1)
	window.Position = UDim2.fromScale(0.5, 0.8)
	window.Size = UDim2.new(0.9, 0, 0, 190)
	window.BackgroundColor3 = Color3.fromRGB(25, 30, 40)
	window.BackgroundTransparency = 0.05
	window.Parent = gui

	local sizeLimit = Instance.new("UISizeConstraint")
	sizeLimit.MaxSize = Vector2.new(560, 190)
	sizeLimit.Parent = window

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = window

	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 16)
	padding.PaddingRight = UDim.new(0, 16)
	padding.PaddingTop = UDim.new(0, 12)
	padding.PaddingBottom = UDim.new(0, 12)
	padding.Parent = window

	nameLabel = Instance.new("TextLabel")
	nameLabel.Size = UDim2.new(1, 0, 0, 24)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Font = Enum.Font.GothamBold
	nameLabel.TextColor3 = Color3.fromRGB(255, 220, 120)
	nameLabel.TextSize = 20
	nameLabel.TextXAlignment = Enum.TextXAlignment.Left
	nameLabel.Parent = window

	bodyLabel = Instance.new("TextLabel")
	bodyLabel.Position = UDim2.fromOffset(0, 30)
	bodyLabel.Size = UDim2.new(1, 0, 0, 64)
	bodyLabel.BackgroundTransparency = 1
	bodyLabel.Font = Enum.Font.Gotham
	bodyLabel.TextColor3 = Color3.fromRGB(240, 240, 240)
	bodyLabel.TextSize = 17
	bodyLabel.TextWrapped = true
	bodyLabel.TextXAlignment = Enum.TextXAlignment.Left
	bodyLabel.TextYAlignment = Enum.TextYAlignment.Top
	bodyLabel.Parent = window

	rewardLabel = Instance.new("TextLabel")
	rewardLabel.Position = UDim2.fromOffset(0, 98)
	rewardLabel.Size = UDim2.new(1, 0, 0, 20)
	rewardLabel.BackgroundTransparency = 1
	rewardLabel.Font = Enum.Font.GothamBold
	rewardLabel.TextColor3 = Color3.fromRGB(120, 255, 140)
	rewardLabel.TextSize = 15
	rewardLabel.TextWrapped = true
	rewardLabel.TextXAlignment = Enum.TextXAlignment.Left
	rewardLabel.Parent = window

	local buttonRow = Instance.new("Frame")
	buttonRow.AnchorPoint = Vector2.new(1, 1)
	buttonRow.Position = UDim2.fromScale(1, 1)
	buttonRow.Size = UDim2.new(1, 0, 0, 38)
	buttonRow.BackgroundTransparency = 1
	buttonRow.Parent = window

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	layout.Padding = UDim.new(0, 10)
	layout.Parent = buttonRow

	acceptButton = makeButton("Accept", "Accept", Color3.fromRGB(40, 140, 80), buttonRow)
	local closeButton = makeButton("Close", "Goodbye", Color3.fromRGB(90, 90, 100), buttonRow)

	acceptButton.Activated:Connect(function()
		self:Accept()
	end)
	closeButton.Activated:Connect(function()
		self:Close()
	end)
end

function DialogueController:Start()
	Remotes.GetEvent("OpenDialogue").OnClientEvent:Connect(function(info)
		if typeof(info) == "table" and typeof(info.Name) == "string" and typeof(info.Text) == "string" then
			self:Open(info)
		end
	end)

	-- Auto-close when the player walks away from the NPC
	task.spawn(function()
		while true do
			task.wait(0.5)
			if gui.Enabled and npcPosition then
				local character = player.Character
				local root = character and character:FindFirstChild("HumanoidRootPart")
				if not root or (root.Position - npcPosition).Magnitude > AUTO_CLOSE_DISTANCE then
					self:Close()
				end
			end
		end
	end)
end

return DialogueController
