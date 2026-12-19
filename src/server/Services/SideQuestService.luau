-- SideQuestService
-- Location: ServerScriptService > Services > SideQuestService (ModuleScript)
-- Small side quests (SideQuestData): eight people around Dallas with a "!" over their head.
-- Press E to talk, accept the favor, then walk to the glowing markers. The SERVER checks where
-- your character is (every half second), so the client can't skip steps. One side quest at a
-- time. Finishing pays cash + XP; each person has a new favor after a cooldown.
-- Saved: data.SideQuests = { [questId] = timesCompleted }

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Format = require(Shared:WaitForChild("Format"))
local SideQuestData = require(Shared:WaitForChild("SideQuestData"))
local BusinessModels = require(Shared:WaitForChild("BusinessModels"))
local RemoteService = require(script.Parent:WaitForChild("RemoteService"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local EconomyService = require(script.Parent:WaitForChild("EconomyService"))
local ProgressionService = require(script.Parent:WaitForChild("ProgressionService"))
local GameEvents = require(script.Parent:WaitForChild("GameEvents"))

local SideQuestService = {}

local REACH = 9 -- how close (studs) you must get to a marker
local TALK = 14 -- how close to the giver to accept
local active = {} -- [player] = { Id, Step, Done = { [index] = true } }
local function onCooldown(data, id)
	local availableAt = data and data.SideQuestCooldowns and data.SideQuestCooldowns[id]
	return type(availableAt) == "number" and os.time() < availableAt
end

local function notify(player, message)
	RemoteService:FireClient(player, "Notify", message)
end

local function rootOf(player)
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart")
end

-- What the client needs to draw markers: quest id, step index, and which targets are left
local function sendState(player)
	local state = active[player]
	if not state then
		RemoteService:FireClient(player, "SideQuestUpdate", { Kind = "None" })
		return
	end
	local quest = SideQuestData.Get(state.Id)
	local step = quest.Steps[state.Step]
	local left = {}
	for index in step.Positions do
		if not state.Done[index] then
			table.insert(left, index)
		end
	end
	RemoteService:FireClient(player, "SideQuestUpdate", { Kind = "Active", Id = state.Id, Step = state.Step, Left = left })
end

local function finish(player, state)
	local quest = SideQuestData.Get(state.Id)
	local data = DataService:GetData(player)
	if not data or not EconomyService:AddCash(player, quest.Reward.Cash, "SideQuest") then
		if not state.RewardPending then
			state.RewardPending = true
			notify(player, "Make room in your wallet to collect this reward.")
		end
		return
	end
	active[player] = nil
	data.SideQuestCooldowns = data.SideQuestCooldowns or {}
	data.SideQuestCooldowns[state.Id] = os.time() + SideQuestData.Cooldown
	data.SideQuests = data.SideQuests or {}
	data.SideQuests[state.Id] = (data.SideQuests[state.Id] or 0) + 1
	ProgressionService:AddXP(player, quest.Reward.XP, "SideQuest")
	GameEvents.Fire(player, "SideQuest", 1)
	RemoteService:FireClient(player, "SideQuestUpdate", {
		Kind = "Done",
		Id = state.Id,
		Line = quest.Giver.Name .. ": " .. quest.Thanks,
		Reward = Format.Money(quest.Reward.Cash) .. " + " .. quest.Reward.XP .. " XP",
	})
end

local function advance(player, state)
	local quest = SideQuestData.Get(state.Id)
	if state.Step == #quest.Steps then
		finish(player, state)
		return
	end
	state.Step += 1
	state.Done = {}
	notify(player, quest.Steps[state.Step].Text)
	sendState(player)
end

-- Runs twice a second: did anyone reach a marker?
local function check()
	for player, state in active do
		if state.RewardPending then
			finish(player, state)
			continue
		end
		local root = rootOf(player)
		if root then
			local quest = SideQuestData.Get(state.Id)
			local step = quest.Steps[state.Step]
			local changed = false
			for index, position in step.Positions do
				if not state.Done[index] then
					local flat = Vector3.new(root.Position.X - position.X, 0, root.Position.Z - position.Z)
					if flat.Magnitude <= REACH and math.abs(root.Position.Y - position.Y) < 14 then
						state.Done[index] = true
						changed = true
					end
				end
			end
			if changed then
				local remaining = 0
				for index in step.Positions do
					if not state.Done[index] then
						remaining += 1
					end
				end
				if remaining == 0 then
					advance(player, state)
				else
					notify(player, string.format("Nice! %d to go.", remaining))
					sendState(player)
				end
			end
		end
	end
end

----------------------------------------------------------------------
-- The people who give the quests
----------------------------------------------------------------------
local function buildGiver(folder, quest)
	local giver = quest.Giver
	-- Stand on the sidewalk, facing the street
	local position = giver.Position
	local cf = CFrame.lookAt(position, position + giver.Facing)
	local person = BusinessModels.Person(folder, cf, { Name = giver.Name, Shirt = giver.Shirt, Hat = giver.Hat, Hair = giver.Hair, Apron = giver.Apron })
	person:SetAttribute("SideQuest", quest.Id)

	local torso = person:FindFirstChild("Torso")
	local tag = Instance.new("BillboardGui")
	tag.Name = "QuestTag"
	tag.Size = UDim2.fromOffset(200, 70)
	tag.StudsOffset = Vector3.new(0, 4.2, 0)
	tag.MaxDistance = 120
	tag.Adornee = torso
	tag.Parent = torso
	local mark = Instance.new("TextLabel")
	mark.Name = "Mark"
	mark.Size = UDim2.new(1, 0, 0.6, 0)
	mark.BackgroundTransparency = 1
	mark.Text = "!"
	mark.TextColor3 = Color3.fromRGB(255, 215, 40)
	mark.TextStrokeTransparency = 0
	mark.Font = Enum.Font.GothamBlack
	mark.TextScaled = true
	mark.Parent = tag
	local name = Instance.new("TextLabel")
	name.Name = "Name"
	name.Size = UDim2.new(1, 0, 0.4, 0)
	name.Position = UDim2.fromScale(0, 0.6)
	name.BackgroundTransparency = 1
	name.Text = giver.Name
	name.TextColor3 = Color3.fromRGB(255, 255, 255)
	name.TextStrokeTransparency = 0.3
	name.Font = Enum.Font.GothamBold
	name.TextScaled = true
	name.Parent = tag

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Talk"
	prompt.ObjectText = giver.Name
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = torso
	prompt.Triggered:Connect(function(player)
		local state = active[player]
		if state and state.Id == quest.Id then
			notify(player, quest.Giver.Name .. ": Still waiting on you, friend! " .. quest.Steps[state.Step].Text)
			return
		end
		if onCooldown(DataService:GetData(player), quest.Id) then
			notify(player, quest.Giver.Name .. ": Thanks again for earlier! Come back in a bit.")
			return
		end
		RemoteService:FireClient(player, "SideQuestUpdate", {
			Kind = "Offer",
			Id = quest.Id,
			Busy = state ~= nil,
		})
	end)
end

----------------------------------------------------------------------
-- Client requests: Accept a quest (must be next to the giver), or Quit the current one
----------------------------------------------------------------------
local lastAction = {}
local function onAction(player, action, questId)
	if lastAction[player] and os.clock() - lastAction[player] < 0.5 then
		return false, "Slow down."
	end
	lastAction[player] = os.clock()
	if action == "Accept" then
		local quest = type(questId) == "string" and SideQuestData.Get(questId)
		if not quest then
			return false, "Unknown quest."
		end
		local root = rootOf(player)
		if not root or (root.Position - quest.Giver.Position).Magnitude > TALK then
			return false, "Walk up to " .. quest.Giver.Name .. " first."
		end
		if onCooldown(DataService:GetData(player), quest.Id) then
			return false, "Come back in a bit."
		end
		active[player] = { Id = quest.Id, Step = 1, Done = {} }
		notify(player, "Side quest: " .. quest.Title .. " - " .. quest.Steps[1].Text)
		sendState(player)
		return true, quest.Title
	elseif action == "Quit" then
		if active[player] then
			active[player] = nil
			sendState(player)
			return true, "Side quest dropped."
		end
		return false, "No side quest."
	elseif action == "State" then
		sendState(player)
		return true, nil
	end
	return false, "Unknown action."
end

function SideQuestService:Init() end

function SideQuestService:Start()
	local folder = Instance.new("Folder")
	folder.Name = "SideQuestGivers"
	folder.Parent = workspace
	for _, quest in SideQuestData.Quests do
		local ok, err = pcall(buildGiver, folder, quest)
		if not ok then
			warn("[SideQuestService] giver failed:", quest.Id, err)
		end
	end
	RemoteService:SetFunction("SideQuestAction", onAction)
	Players.PlayerRemoving:Connect(function(player)
		active[player] = nil
		lastAction[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(0.5)
			local ok, err = pcall(check)
			if not ok then
				warn("[SideQuestService] check failed:", err)
			end
		end
	end)
	local count = 0
	for _ in SideQuestData.Quests do
		count += 1
	end
	print("[SideQuestService] " .. count .. " side quests around the city")
end

return SideQuestService
