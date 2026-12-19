-- NotifyController
-- Location: StarterPlayer > StarterPlayerScripts > Controllers > NotifyController (ModuleScript)
-- Shows short pop-up messages at the top of the screen when the server sends a "Notify" event.
-- Messages wait in a queue so none get skipped (e.g. "Mission complete" then "Level up").

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))

local player = Players.LocalPlayer

local NotifyController = {}

local SHOW_SECONDS = 3
local MAX_QUEUE = 5

local label
local queue = {}
local showing = false

function NotifyController:Init()
	local gui = Instance.new("ScreenGui")
	gui.Name = "NotifyGui"
	gui.ResetOnSpawn = false -- keep the GUI when the player respawns
	gui.DisplayOrder = 10 -- draw above other screens
	gui.Parent = player:WaitForChild("PlayerGui")

	label = Instance.new("TextLabel")
	label.Name = "Message"
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.Position = UDim2.fromScale(0.5, 0.1)
	label.Size = UDim2.fromScale(0.6, 0.08) -- scales with screen size (works on mobile)
	label.BackgroundColor3 = Color3.fromRGB(20, 20, 25)
	label.BackgroundTransparency = 0.2
	label.TextColor3 = Color3.fromRGB(255, 255, 255)
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.Visible = false
	label.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = label

	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 12)
	padding.PaddingRight = UDim.new(0, 12)
	padding.PaddingTop = UDim.new(0, 6)
	padding.PaddingBottom = UDim.new(0, 6)
	padding.Parent = label

	local textLimit = Instance.new("UITextSizeConstraint")
	textLimit.MaxTextSize = 28
	textLimit.Parent = label
end

-- Adds a message to the queue; messages show one after another
function NotifyController:Show(message, duration)
	table.insert(queue, { Text = message, Duration = duration or SHOW_SECONDS })
	if #queue > MAX_QUEUE then
		table.remove(queue, 1) -- drop the oldest if too many pile up
	end
	if showing then
		return
	end

	showing = true
	task.spawn(function()
		while #queue > 0 do
			local item = table.remove(queue, 1)
			label.Text = item.Text
			label.Visible = true
			task.wait(item.Duration)
		end
		label.Visible = false
		showing = false
	end)
end

function NotifyController:Start()
	Remotes.GetEvent("Notify").OnClientEvent:Connect(function(message)
		if typeof(message) ~= "string" then
			return
		end
		self:Show(message)
	end)
end

return NotifyController
