-- WantedController
-- Location: StarterPlayer > StarterPlayerScripts > Controllers > WantedController (ModuleScript)
-- Shows your wanted level as 5 stars at the top of the screen. The stars flash when it goes up.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))

local player = Players.LocalPlayer

local WantedController = {}

local stars = {}
local frame
local current = 0

local function show(level)
	local wentUp = level > current
	current = level
	frame.Visible = level > 0
	for index, label in stars do
		label.TextColor3 = if index <= level then Color3.fromRGB(255, 215, 60) else Color3.fromRGB(70, 70, 80)
	end
	if wentUp then
		task.spawn(function()
			for _ = 1, 4 do
				frame.BackgroundColor3 = Color3.fromRGB(180, 30, 40)
				task.wait(0.15)
				frame.BackgroundColor3 = Color3.fromRGB(20, 40, 120)
				task.wait(0.15)
			end
			frame.BackgroundColor3 = Color3.fromRGB(20, 20, 28)
		end)
	end
end

function WantedController:Init()
	local gui = Instance.new("ScreenGui")
	gui.Name = "WantedGui"
	gui.ResetOnSpawn = false
	gui.Parent = player:WaitForChild("PlayerGui")

	frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0)
	frame.Position = UDim2.new(0.5, 0, 0, 8)
	frame.Size = UDim2.fromOffset(230, 46)
	frame.BackgroundColor3 = Color3.fromRGB(20, 20, 28)
	frame.BackgroundTransparency = 0.25
	frame.Visible = false
	frame.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = frame
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Parent = frame

	for index = 1, 5 do
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromOffset(42, 42)
		label.BackgroundTransparency = 1
		label.Text = "★"
		label.TextScaled = true
		label.Font = Enum.Font.GothamBlack
		label.TextColor3 = Color3.fromRGB(70, 70, 80)
		label.LayoutOrder = index
		label.Parent = frame
		stars[index] = label
	end
end

function WantedController:Start()
	Remotes.GetEvent("WantedChanged").OnClientEvent:Connect(show)
end

return WantedController
