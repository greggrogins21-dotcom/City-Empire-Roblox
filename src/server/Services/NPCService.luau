-- NPCService
-- Location: ServerScriptService > Services > NPCService (ModuleScript)
-- Spawns the story NPCs from Shared > NPCData and lets other services
-- know when a player talks to one (NPCService:OnTalk).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NPCData = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("NPCData"))
local Outfits = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Outfits"))

local NPCService = {}

local TALK_DISTANCE = 14 -- server-side check: how close a player must be to talk

local talkCallbacks = {}

local function isNear(player, position, radius)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return root ~= nil and (root.Position - position).Magnitude <= radius
end

-- Builds one NPC character standing at its spot
local function buildNPC(id, info, folder)
	local description = Instance.new("HumanoidDescription")
	description.HeadColor = info.Skin
	description.LeftArmColor = info.Skin
	description.RightArmColor = info.Skin
	description.TorsoColor = info.Shirt
	description.LeftLegColor = info.Pants
	description.RightLegColor = info.Pants

	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescription(description, Enum.HumanoidRigType.R15)
	end)
	if not ok or not model then
		warn("[NPCService] Could not build NPC " .. id .. ": " .. tostring(model))
		return
	end

	model.Name = info.Name
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	root.Anchored = true -- NPCs stand still and can't be pushed around

	local rootHeight = humanoid.HipHeight + root.Size.Y / 2
	local standPosition = info.Position + Vector3.new(0, rootHeight, 0)
	model:PivotTo(CFrame.lookAt(standPosition, standPosition + info.Facing))
	Outfits.Apply(model, info.Outfit) -- hats, hair, glasses, chains... each boss looks unique

	-- Name tag above the head
	local head = model:FindFirstChild("Head")
	local tag = Instance.new("BillboardGui")
	tag.Size = UDim2.fromOffset(200, 50)
	tag.StudsOffset = Vector3.new(0, 2.4, 0)
	tag.MaxDistance = 60
	tag.Parent = head

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Size = UDim2.fromScale(1, 0.6)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Text = info.Name
	nameLabel.TextColor3 = Color3.fromRGB(255, 220, 120)
	nameLabel.TextStrokeTransparency = 0.3
	nameLabel.Font = Enum.Font.GothamBold
	nameLabel.TextScaled = true
	nameLabel.Parent = tag

	local titleLabel = Instance.new("TextLabel")
	titleLabel.Size = UDim2.fromScale(1, 0.4)
	titleLabel.Position = UDim2.fromScale(0, 0.6)
	titleLabel.BackgroundTransparency = 1
	titleLabel.Text = info.Title
	titleLabel.TextColor3 = Color3.fromRGB(230, 230, 230)
	titleLabel.TextStrokeTransparency = 0.4
	titleLabel.Font = Enum.Font.Gotham
	titleLabel.TextScaled = true
	titleLabel.Parent = tag

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Talk"
	prompt.ObjectText = info.Name
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = root

	prompt.Triggered:Connect(function(player)
		if not isNear(player, root.Position, TALK_DISTANCE) then
			return
		end
		for _, callback in talkCallbacks do
			task.spawn(callback, player, id)
		end
	end)

	model.Parent = folder
end

----------------------------------------------------------------------
-- Lifecycle (called by ServerMain)
----------------------------------------------------------------------
function NPCService:Init() end

function NPCService:Start()
	local folder = workspace:FindFirstChild("NPCs")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "NPCs"
		folder.Parent = workspace
	end

	local count = 0
	for id, info in NPCData.NPCs do
		task.spawn(buildNPC, id, info, folder)
		count += 1
	end
	print("[NPCService] Spawning " .. count .. " NPCs")
end

----------------------------------------------------------------------
-- Public API for other services
----------------------------------------------------------------------
-- callback(player, npcId) runs whenever a player talks to an NPC
function NPCService:OnTalk(callback)
	table.insert(talkCallbacks, callback)
end

return NPCService
