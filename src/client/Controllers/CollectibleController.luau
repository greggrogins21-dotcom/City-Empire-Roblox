-- CollectibleController
-- Location: StarterPlayer > StarterPlayerScripts > Controllers > CollectibleController (ModuleScript)
-- Draws the Lone Star Tokens you haven't found yet (only on your screen), spins them,
-- and tells the server when you walk into one. Also shows a "Tokens x/75" counter.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local CollectibleData = require(Shared:WaitForChild("CollectibleData"))

local player = Players.LocalPlayer

local CollectibleController = {}

local folder
local tokens = {} -- [index] = part
local counter
local requested = {} -- [index] = time we asked the server (so we can retry if it said no)

local function makeToken(index, position)
	local token = Instance.new("Part")
	token.Name = "LoneStarToken" .. index
	token.Shape = Enum.PartType.Cylinder
	token.Size = Vector3.new(0.4, 3, 3)
	token.Color = Color3.fromRGB(255, 200, 40)
	token.Material = Enum.Material.Neon
	token.Anchored = true
	token.CanCollide = false
	token.CanQuery = false
	token.CanTouch = false
	token.CFrame = CFrame.new(position)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 210, 90)
	light.Range = 10
	light.Brightness = 1.5
	light.Parent = token
	token.Parent = folder
	return token
end

local function apply(info)
	local collected = {}
	for _, index in info.Collected do
		collected[index] = true
	end
	for index, position in CollectibleData.Positions do
		if collected[index] then
			if tokens[index] then
				tokens[index]:Destroy()
				tokens[index] = nil
			end
		elseif not tokens[index] then
			tokens[index] = makeToken(index, position)
		end
		requested[index] = nil
	end
	counter.Text = string.format("LONE STAR TOKENS  %d/%d", #info.Collected, info.Total)
end

function CollectibleController:Init()
	folder = Instance.new("Folder")
	folder.Name = "MyTokens"
	folder.Parent = workspace

	local gui = Instance.new("ScreenGui")
	gui.Name = "TokenGui"
	gui.ResetOnSpawn = false
	gui.Parent = player:WaitForChild("PlayerGui")

	counter = Instance.new("TextLabel")
	counter.Position = UDim2.new(0, 12, 0.5, 270)
	counter.Size = UDim2.fromOffset(220, 24)
	counter.BackgroundColor3 = Color3.fromRGB(25, 25, 32)
	counter.BackgroundTransparency = 0.25
	counter.TextColor3 = Color3.fromRGB(255, 210, 90)
	counter.Font = Enum.Font.GothamBold
	counter.TextScaled = true
	counter.Text = "LONE STAR TOKENS"
	counter.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = counter
end

function CollectibleController:Start()
	local collectEvent = Remotes.GetEvent("CollectToken")
	Remotes.GetEvent("TokensUpdated").OnClientEvent:Connect(apply)

	-- Spin the tokens
	local angle = 0
	RunService.RenderStepped:Connect(function(deltaTime)
		angle += deltaTime * 2
		for index, token in tokens do
			local position = CollectibleData.Positions[index]
			token.CFrame = CFrame.new(position + Vector3.new(0, math.sin(angle + index) * 0.4, 0)) * CFrame.Angles(0, angle, 0)
		end
	end)

	-- Pick up tokens you walk (or drive) into
	task.spawn(function()
		while true do
			task.wait(0.2)
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if root then
				for index, token in tokens do
					if (not requested[index] or os.clock() - requested[index] > 3) and (root.Position - CollectibleData.Positions[index]).Magnitude <= Config.Collectibles.PickupRadius then
						requested[index] = os.clock()
						token.Transparency = 0.7
						collectEvent:FireServer(index)
					end
				end
			end
		end
	end)
end

return CollectibleController
