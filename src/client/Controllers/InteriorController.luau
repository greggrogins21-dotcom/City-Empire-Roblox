-- InteriorController
-- Location: StarterPlayer > StarterPlayerScripts > Controllers > InteriorController (ModuleScript)
-- When you walk into a building: shows the store's name as a title card and renames the
-- sign inside to match the door you used (one shared interior serves many stores).
-- Also handles the lounge's "Dance" prompt (plays a dance emote on your character).

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))

local player = Players.LocalPlayer

local InteriorController = {}

local card

local function showCard(text)
	card.Text = text
	card.TextTransparency = 1
	card.TextStrokeTransparency = 1
	card.Visible = true
	TweenService:Create(card, TweenInfo.new(0.4), { TextTransparency = 0, TextStrokeTransparency = 0.4 }):Play()
	task.delay(2.2, function()
		if card.Text == text then
			TweenService:Create(card, TweenInfo.new(0.6), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	end)
end

function InteriorController:Init()
	local gui = Instance.new("ScreenGui")
	gui.Name = "InteriorGui"
	gui.ResetOnSpawn = false
	gui.Parent = player:WaitForChild("PlayerGui")
	card = Instance.new("TextLabel")
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.3)
	card.Size = UDim2.fromScale(0.6, 0.09)
	card.BackgroundTransparency = 1
	card.Font = Enum.Font.GothamBlack
	card.TextScaled = true
	card.TextColor3 = Color3.fromRGB(255, 235, 190)
	card.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
	card.Visible = false
	card.Parent = gui
end

function InteriorController:Start()
	Remotes.GetEvent("InteriorEntered").OnClientEvent:Connect(function(storeName, typeName)
		if not storeName then
			return
		end
		showCard(string.upper(storeName))
		local interiors = workspace:FindFirstChild("Interiors")
		local room = interiors and interiors:FindFirstChild(typeName)
		local sign = room and room:FindFirstChild("StoreTitle")
		local label = sign and sign:FindFirstChildWhichIsA("SurfaceGui") and sign:FindFirstChildWhichIsA("SurfaceGui"):FindFirstChild("Text")
		if label then
			label.Text = string.upper(storeName) -- only changes on YOUR screen
		end
	end)

	ProximityPromptService.PromptTriggered:Connect(function(prompt, who)
		if who ~= player or not prompt:GetAttribute("Dance") then
			return
		end
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			local moves = { "dance", "dance2", "dance3" }
			pcall(function()
				humanoid:PlayEmote(moves[math.random(1, #moves)])
			end)
		end
	end)
end

return InteriorController
