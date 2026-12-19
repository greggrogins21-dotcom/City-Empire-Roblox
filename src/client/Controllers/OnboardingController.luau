local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local UIKit = require(Shared:WaitForChild("UIKit"))

local OnboardingController = {}
local panel, title, instructions, toggle
local skipped = false

local function render(state)
	if not state.Task then
		panel.Visible = false
		return
	end
	skipped = state.Skipped
	panel.Visible = true
	title.Text = if skipped then "Getting started is paused" else string.format("%s · %d of %d", state.Task.Title, state.Step, state.Total)
	instructions.Visible = not skipped
	instructions.Text = state.Task.Text
	toggle.Text = if skipped then "Resume" else "Skip"
	panel.Size = UDim2.new(0.56, 0, 0, if skipped then 32 else 75)
end

function OnboardingController:Init()
	local gui = UIKit.ScreenGui("OnboardingGui")
	panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(0.5, 1)
	panel.Position = UDim2.new(0.5, 0, 1, -14)
	panel.BackgroundColor3 = Color3.fromRGB(20, 42, 38)
	panel.Visible = false
	panel.Parent = gui
	local max = Instance.new("UISizeConstraint")
	max.MaxSize = Vector2.new(410, 90)
	max.Parent = panel
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = panel

	title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -76, 0, 30)
	title.Position = UDim2.fromOffset(8, 0)
	title.BackgroundTransparency = 1
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextColor3 = Color3.fromRGB(229, 251, 239)
	title.TextSize = 13
	title.TextTruncate = Enum.TextTruncate.AtEnd
	title.Font = Enum.Font.GothamBold
	title.Parent = panel

	instructions = Instance.new("TextLabel")
	instructions.Size = UDim2.new(1, -16, 0, 40)
	instructions.Position = UDim2.fromOffset(8, 30)
	instructions.BackgroundTransparency = 1
	instructions.TextWrapped = true
	instructions.TextXAlignment = Enum.TextXAlignment.Left
	instructions.TextYAlignment = Enum.TextYAlignment.Top
	instructions.TextColor3 = Color3.fromRGB(238, 245, 236)
	instructions.TextSize = 12
	instructions.Font = Enum.Font.Gotham
	instructions.Parent = panel

	toggle = Instance.new("TextButton")
	toggle.AnchorPoint = Vector2.new(1, 0)
	toggle.Position = UDim2.new(1, -5, 0, 4)
	toggle.Size = UDim2.fromOffset(62, 24)
	toggle.BackgroundColor3 = Color3.fromRGB(43, 99, 83)
	toggle.TextColor3 = Color3.fromRGB(238, 245, 236)
	toggle.TextSize = 12
	toggle.Font = Enum.Font.GothamBold
	toggle.Parent = panel
	toggle.Activated:Connect(function()
		local called, ok, state = pcall(function()
			return Remotes.GetFunction("OnboardingAction"):InvokeServer(if skipped then "Resume" else "Skip")
		end)
		if called and ok then
			render(state)
		end
	end)
end

function OnboardingController:Start()
	Remotes.GetEvent("OnboardingUpdated").OnClientEvent:Connect(render)
end

return OnboardingController
