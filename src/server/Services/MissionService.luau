-- MissionService
-- Location: ServerScriptService > Services > MissionService (ModuleScript)
-- Runs missions: offering them through NPC dialogue, tracking each step,
-- checking progress on the SERVER, and paying rewards.
-- Mission progress is saved, so players can leave and continue later.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Format = require(Shared:WaitForChild("Format"))
local MissionData = require(Shared:WaitForChild("MissionData"))
local PropertyData = require(Shared:WaitForChild("PropertyData"))
local HomeData = require(Shared:WaitForChild("HomeData"))
local infrastructure = script.Parent.Parent:WaitForChild("Infrastructure")
local MissionOwnership = require(infrastructure:WaitForChild("MissionOwnership"))
local NPCData = require(Shared:WaitForChild("NPCData"))

local RemoteService = require(script.Parent:WaitForChild("RemoteService"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local EconomyService = require(script.Parent:WaitForChild("EconomyService"))
local ProgressionService = require(script.Parent:WaitForChild("ProgressionService"))
local NPCService = require(script.Parent:WaitForChild("NPCService"))
local GameEvents = require(script.Parent:WaitForChild("GameEvents"))

local MissionService = {}

local MISSIONS = MissionData.Missions
local CityLayout = require(Shared:WaitForChild("CityLayout"))
local CONTRACTS = Config.Contracts
local JOB_ID = "JOB"
local GROUND = CityLayout.GroundTop

local pendingJobs = {} -- [player] = { [npcId] = { Job = job, Time = os.clock() } }
local jobRandom = Random.new()

----------------------------------------------------------------------
-- Contracts: endless generated jobs. Saved in data.Missions.Active.Job using plain
-- numbers (DataStores can't save Vector3), and turned back into a mission when used.
----------------------------------------------------------------------
local CONTRACT_TITLES = {
	Errand = { "City Hall Errand", "Quiet Favor", "Damage Control", "Political Favor" },
	Appraisal = { "Property Appraisal", "Land Scout", "Hot Listings", "Market Survey" },
	Race = { "Street Run", "Midnight Run", "Checkpoint Rush", "Ellum Loop" },
	Freight = { "Freight Pickup", "Lost Cargo", "Rail Yard Haul", "Scattered Shipment" },
	Promo = { "Poster Run", "Street Team", "Hype Machine", "Flyer Blitz" },
	Turf = { "Corner Watch", "Show of Colors", "Neighborhood Check", "Street Respect" },
}
local CONTRACT_DISTRICTS = {
	Appraisal = { Uptown = true, Highland = true, Suburbs = true, EmpireRow = true },
	Freight = { Southside = true, Industrial = true, Prairie = true },
	Turf = { Southside = true },
}

-- All blocks of the city, sorted by district (built once)
local blocksByDistrict
local function getBlocks(allowed)
	if not blocksByDistrict then
		blocksByDistrict = {}
		local radius = Config.Map.GridRadius
		for i = -radius, radius do
			for j = -radius, radius do
				local district = CityLayout.GetDistrict(i, j)
				if district ~= "River" then
					blocksByDistrict[district] = blocksByDistrict[district] or {}
					table.insert(blocksByDistrict[district], Vector2.new(i, j))
				end
			end
		end
	end
	local list = {}
	for district, blocks in blocksByDistrict do
		if not allowed or allowed[district] then
			for _, block in blocks do
				table.insert(list, block)
			end
		end
	end
	return list
end

-- A random spot on the sidewalk of a random block (optionally only in some districts)
local function sidewalkPoint(allowed)
	local blocks = getBlocks(allowed)
	local block = blocks[jobRandom:NextInteger(1, #blocks)]
	local center = CityLayout.GetBlockCenter(block.X, block.Y)
	local along = jobRandom:NextNumber(-50, 50)
	local side = if jobRandom:NextInteger(0, 1) == 0 then -66 else 66
	if jobRandom:NextInteger(0, 1) == 0 then
		return { center.X + side, center.Z + along }
	end
	return { center.X + along, center.Z + side }
end

-- A random road crossing inside the city
local function crossingPoint()
	local lines = CityLayout.RoadLines()
	return { lines[jobRandom:NextInteger(2, #lines - 1)], lines[jobRandom:NextInteger(2, #lines - 1)] }
end

local function generateJob(npcId, level)
	local npc = NPCData.NPCs[npcId]
	local style = npc.ContractStyle or "Errand"
	local extra = math.floor(level / 10) -- higher level = longer jobs
	local steps = {}
	local allowed = CONTRACT_DISTRICTS[style]

	if style == "Race" then
		for n = 1, 4 + math.min(extra, 4) do
			table.insert(steps, { Type = "GoTo", Text = "Checkpoint " .. n, P = crossingPoint() })
		end
	elseif style == "Freight" or style == "Promo" then
		local points = {}
		for _ = 1, 4 + math.min(extra * 2, 8) do
			table.insert(points, sidewalkPoint(allowed))
		end
		local text = if style == "Promo" then "Put up the posters around town" else "Collect the scattered freight"
		table.insert(steps, { Type = "Collect", Text = text, Item = if style == "Promo" then "Package" else "Scrap", Ps = points })
	else
		local labels = {
			Errand = "Check on the spot",
			Appraisal = "Appraise the property",
			Turf = "Watch the corner",
		}
		for n = 1, 2 + math.min(extra, 4) do
			table.insert(steps, { Type = "GoTo", Text = (labels[style] or "Go to the spot") .. " (" .. n .. ")", P = sidewalkPoint(allowed) })
		end
	end
	table.insert(steps, { Type = "TalkTo", Text = "Report back to " .. npc.Name, Npc = npcId, Reply = "Good work. Come see me any time, there's always more." })

	local size = #steps
	local randomFactor = jobRandom:NextNumber(0.85, 1.15)
	local titles = CONTRACT_TITLES[style] or CONTRACT_TITLES.Errand
	return {
		Title = "Contract: " .. titles[jobRandom:NextInteger(1, #titles)],
		Giver = npcId,
		Cash = math.floor((CONTRACTS.BaseCash + CONTRACTS.CashPerLevel * level) * randomFactor * (1 + 0.08 * size)),
		XP = math.floor((CONTRACTS.BaseXP + CONTRACTS.XPPerLevel * level) * (1 + 0.08 * size)),
		Offer = npc.ContractLines and npc.ContractLines[jobRandom:NextInteger(1, #npc.ContractLines)] or "Got a job for you.",
		Steps = steps,
	}
end

-- Turns a saved job back into a mission definition (with Vector3 positions)
local function jobToMission(job)
	local steps = {}
	for _, step in job.Steps do
		local copy = { Type = step.Type, Text = step.Text, Npc = step.Npc, Reply = step.Reply, Item = step.Item }
		if step.P then
			copy.Position = Vector3.new(step.P[1], GROUND, step.P[2])
		end
		if step.Ps then
			copy.Positions = {}
			for _, point in step.Ps do
				table.insert(copy.Positions, Vector3.new(point[1], GROUND, point[2]))
			end
		end
		table.insert(steps, copy)
	end
	return { Title = job.Title, Giver = job.Giver, Steps = steps, Reward = { Cash = job.Cash, XP = job.XP }, IsJob = true }
end

----------------------------------------------------------------------
-- Helpers
----------------------------------------------------------------------
local function notify(player, message)
	RemoteService:FireClient(player, "Notify", message)
end

-- Distance check that ignores height
local function isNear(player, position, radius)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return false
	end
	local offset = root.Position - position
	return Vector3.new(offset.X, 0, offset.Z).Magnitude <= radius
end

-- Returns (activeState, missionDefinition) or nil
local function getActive(data)
	local active = data.Missions.Active
	local mission
	if active.Id == JOB_ID and typeof(active.Job) == "table" then
		mission = jobToMission(active.Job)
	elseif active.Id then
		mission = MISSIONS[active.Id]
	end
	local step = active.Step
	if mission and type(step) == "number" and step >= 1 and step <= #mission.Steps + 1 and step % 1 == 0 then
		return active, mission
	end
	return nil
end

local function isAvailable(data, id)
	local mission = MISSIONS[id]
	if not mission then
		return false
	end
	if data.Missions.Completed[id] or data.Missions.Active.Id == id then
		return false
	end
	if data.Level < mission.RequiredLevel then
		return false
	end
	if mission.Requires and not data.Missions.Completed[mission.Requires] then
		return false
	end
	return true
end

-- Everything the client needs to draw the mission tracker and markers
-- "Have" steps check what the player owns right now (so they can never get stuck)
local function haveCount(data, what)
	local tycoon = data.Businesses or {}
	local count = 0
	if what == "Workers" or what == "Managers" then
		local role = if what == "Workers" then "Worker" else "Manager"
		for _, staff in tycoon.Staff or {} do
			if staff[role] then
				count += 1
			end
		end
	elseif what == "Upgrades" then
		for _ in tycoon.Upgrades or {} do
			count += 1
		end
	elseif what == "Businesses" then
		for _ in tycoon.Owned or {} do
			count += 1
		end
	elseif what == "Franchises" then
		count = tonumber(tycoon.Franchises) or 0
	else
		return MissionOwnership.count(data, what, PropertyData.Get, HomeData.GetHome)
	end
	return count
end

local function buildState(data)
	local active, mission = getActive(data)

	if not active then
		for _, id in MissionData.Order do
			if isAvailable(data, id) then
				local giver = NPCData.NPCs[MISSIONS[id].Giver]
				return {
					Hint = "New mission! Talk to " .. giver.Name .. " " .. giver.LocationHint .. ".",
					Target = giver.Position,
				}
			end
		end
		if data.Missions.Completed.Welcome then
			return { Hint = "No story mission ready. Talk to any boss for a Contract: there's always work in Dallas!" }
		end
		return { Hint = "Level up to unlock the next story mission." }
	end

	local step = mission.Steps[active.Step]
	if not step then
		return {
			Id = active.Id,
			Title = mission.Title,
			StepIndex = #mission.Steps,
			StepCount = #mission.Steps,
			Text = "Reward ready. Make room in your wallet to collect it.",
			Type = "Reward",
		}
	end
	local state = {
		Id = active.Id,
		Title = mission.Title,
		StepIndex = active.Step,
		StepCount = #mission.Steps,
		Text = step.Text,
		Type = step.Type,
	}

	if step.Type == "GoTo" then
		state.Target = step.Position
	elseif step.Type == "TalkTo" then
		state.Target = NPCData.NPCs[step.Npc].Position
	elseif step.Type == "Collect" then
		state.Items = {}
		for index, position in step.Positions do
			table.insert(state.Items, {
				Index = index,
				Position = position,
				Item = step.Item,
				Collected = active.Collected[tostring(index)] == true,
			})
		end
		state.Progress = active.Progress
		state.Needed = #step.Positions
	elseif step.Type == "Have" then
		state.Progress = math.min(haveCount(data, step.Have), step.Count or 1)
		state.Needed = step.Count or 1
	elseif step.Type == "Event" then
		state.Target = step.Position -- optional: where to go to do it
		if (step.Count or 1) > 1 then
			state.Progress = active.Progress
			state.Needed = step.Count
		end
	end

	return state
end

local function push(player)
	local data = DataService:GetData(player)
	if data then
		RemoteService:FireClient(player, "MissionUpdated", buildState(data))
	end
end

----------------------------------------------------------------------
-- Mission flow
----------------------------------------------------------------------
local function startMission(player, data, id)
	data.Missions.Active = { Id = id, Step = 1, Progress = 0, Collected = {} }
	GameEvents.Fire(player, "MissionAccepted")
	print(string.format("[MissionService] %s started %s", player.Name, id))
	notify(player, "Mission started: " .. MISSIONS[id].Title)
	push(player)
end

local function completeMission(player, data, active, mission)
	if active.RewardCash == nil then
		local cash = if player:GetAttribute("VIP") then math.floor(mission.Reward.Cash * 1.5) else mission.Reward.Cash
		if os.time() < (player:GetAttribute("WellFedUntil") or 0) then
			cash = math.floor(cash * 1.1)
		end
		active.RewardCash = cash
	end
	local cash = active.RewardCash
	if cash > 0 and not EconomyService:AddCash(player, cash, "Mission: " .. mission.Title) then
		return false
	end
	if mission.IsJob then
		data.Stats.Contracts = (data.Stats.Contracts or 0) + 1
	else
		data.Missions.Completed[active.Id] = true
	end
	data.Missions.Active = {}

	print(string.format("[MissionService] %s completed %s", player.Name, active.Id))
	notify(player, string.format("MISSION COMPLETE: %s  (+%s, +%d XP)", mission.Title, Format.Money(cash), mission.Reward.XP))
	ProgressionService:AddXP(player, mission.Reward.XP, "Mission: " .. mission.Title)
	return true
end

-- Moves the active mission to its next step (or finishes it)
local function advance(player, data)
	local active, mission = getActive(data)
	if not active then
		return
	end

	active.Step += 1
	active.Progress = 0
	active.Collected = {}

	if active.Step > #mission.Steps then
		completeMission(player, data, active, mission)
	else
		notify(player, mission.Steps[active.Step].Text)
	end
	push(player)
end

-- A player talked to an NPC
local function onTalk(player, npcId)
	local data = DataService:GetData(player)
	local npc = NPCData.NPCs[npcId]
	if not data or not npc then
		return
	end

	-- 1) Is the current mission step "talk to this NPC"?
	local active, mission = getActive(data)
	if active then
		local step = mission.Steps[active.Step]
		if step and step.Type == "TalkTo" and step.Npc == npcId then
			RemoteService:FireClient(player, "OpenDialogue", {
				Name = npc.Name,
				Title = npc.Title,
				Position = npc.Position,
				Text = step.Reply or "Thanks, that's exactly what I needed.",
			})
			advance(player, data)
			return
		end
	end

	-- 2) Does this NPC have a mission to offer?
	for _, id in MissionData.Order do
		local offer = MISSIONS[id]
		if offer.Giver == npcId and isAvailable(data, id) then
			RemoteService:FireClient(player, "OpenDialogue", {
				Name = npc.Name,
				Title = npc.Title,
				Position = npc.Position,
				Text = offer.Offer,
				Offer = { Id = id, Title = offer.Title, Cash = offer.Reward.Cash, XP = offer.Reward.XP },
				Busy = active ~= nil,
			})
			return
		end
	end

	-- 3) A never-ending Contract (after the first story mission)
	if data.Missions.Completed.Welcome and npc.ContractStyle then
		pendingJobs[player] = pendingJobs[player] or {}
		local pending = pendingJobs[player][npcId]
		if not pending or os.clock() - pending.Time > 600 then
			pending = { Job = generateJob(npcId, data.Level), Time = os.clock() }
			pendingJobs[player][npcId] = pending
		end
		local job = pending.Job
		RemoteService:FireClient(player, "OpenDialogue", {
			Name = npc.Name,
			Title = npc.Title,
			Position = npc.Position,
			Text = job.Offer,
			Offer = { Id = JOB_ID .. ":" .. npcId, Title = job.Title, Cash = job.Cash, XP = job.XP },
			Busy = active ~= nil,
		})
		return
	end

	-- 4) Nothing to offer: just chat
	local hasWorkedWith = false
	for id in data.Missions.Completed do
		if MISSIONS[id] and MISSIONS[id].Giver == npcId then
			hasWorkedWith = true
			break
		end
	end
	RemoteService:FireClient(player, "OpenDialogue", {
		Name = npc.Name,
		Title = npc.Title,
		Position = npc.Position,
		Text = if hasWorkedWith then npc.Idle else npc.Greeting,
	})
end

----------------------------------------------------------------------
-- Lifecycle (called by ServerMain)
----------------------------------------------------------------------
function MissionService:Init() end

function MissionService:Start()
	NPCService:OnTalk(onTalk)
	RemoteService:OnClientReady(push)

	-- "Event" steps: other services report what players do (GameEvents)
	GameEvents.Connect(function(player, eventName, amount)
		local data = DataService:GetData(player)
		if not data then
			return
		end
		local active, mission = getActive(data)
		if not active then
			return
		end
		local step = mission.Steps[active.Step]
		if step and step.Type == "Event" and step.Event == eventName then
			active.Progress = (active.Progress or 0) + amount
			if active.Progress >= (step.Count or 1) then
				advance(player, data)
			else
				push(player)
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		pendingJobs[player] = nil
	end)

	-- Send each player their mission state when their save loads
	DataService:OnPlayerLoaded(function(player)
		push(player)
	end)

	-- Accept / abandon missions (client asks, server checks)
	RemoteService:SetFunction("MissionAction", function(player, action, missionId)
		local data = DataService:GetData(player)
		if not data then
			return false, "Your save is still loading."
		end
		if action == "Journal" then
			local entries = {}
			for _, id in MissionData.Order do
				local mission = MISSIONS[id]
				local status = if data.Missions.Completed[id] then "Completed"
					elseif data.Missions.Active.Id == id then "Active"
					elseif isAvailable(data, id) then "Available" else "Locked"
				table.insert(entries, {
					Title = mission.Title,
					Giver = NPCData.NPCs[mission.Giver].Name,
					Status = status,
					Level = mission.RequiredLevel,
					Requires = if mission.Requires then MISSIONS[mission.Requires].Title else nil,
				})
			end
			return true, entries
		end

		if action == "Accept" and typeof(missionId) == "string" and string.sub(missionId, 1, #JOB_ID + 1) == JOB_ID .. ":" then
			local npcId = string.sub(missionId, #JOB_ID + 2)
			local pending = pendingJobs[player] and pendingJobs[player][npcId]
			local npc = NPCData.NPCs[npcId]
			if not pending or not npc or os.clock() - pending.Time > 600 then
				return false, "That contract isn't available anymore. Talk to them again."
			end
			if getActive(data) then
				return false, "Finish or abandon your current mission first."
			end
			if not isNear(player, npc.Position, 16) then
				return false, "You need to be talking to " .. npc.Name .. "."
			end
			pendingJobs[player][npcId] = nil
			data.Missions.Active = { Id = JOB_ID, Step = 1, Progress = 0, Collected = {}, Job = pending.Job }
			GameEvents.Fire(player, "MissionAccepted")
			notify(player, "Contract started: " .. pending.Job.Title)
			push(player)
			return true, "Contract accepted!"
		end

		if action == "Accept" then
			if typeof(missionId) ~= "string" or not MISSIONS[missionId] then
				return false, "Unknown mission."
			end
			if getActive(data) then
				return false, "Finish or abandon your current mission first."
			end
			if not isAvailable(data, missionId) then
				return false, "You can't take this mission yet."
			end
			local giver = NPCData.NPCs[MISSIONS[missionId].Giver]
			if not isNear(player, giver.Position, 16) then
				return false, "You need to be talking to " .. giver.Name .. "."
			end
			startMission(player, data, missionId)
			return true, "Mission accepted!"
		elseif action == "Abandon" then
			local active, mission = getActive(data)
			if not active then
				return false, "You don't have an active mission."
			end
			if active.Step > #mission.Steps then
				return false, "Your mission is finished. Make room in your wallet to collect its reward."
			end
			data.Missions.Active = {}
			push(player)
			return true, "Mission abandoned."
		end

		return false, "Unknown action."
	end)

	-- Client says "I picked up item #index". The server checks it's real.
	RemoteService:Connect("CollectItem", function(player, index)
		local data = DataService:GetData(player)
		if not data then
			return
		end
		local active, mission = getActive(data)
		if not active then
			return
		end
		local step = mission.Steps[active.Step]
		if not step or step.Type ~= "Collect" or typeof(index) ~= "number" then
			return
		end
		local position = step.Positions[index]
		local key = tostring(index)
		if not position or active.Collected[key] then
			return
		end
		if not isNear(player, position, Config.Missions.CollectRadius) then
			return
		end

		active.Collected[key] = true
		active.Progress += 1
		if active.Progress >= #step.Positions then
			advance(player, data)
		else
			push(player)
		end
	end)

	-- Check "GoTo" steps twice a second
	task.spawn(function()
		while true do
			task.wait(0.5)
			for _, player in Players:GetPlayers() do
				local data = DataService:GetData(player)
				if data then
					local active, mission = getActive(data)
					if active then
						local step = mission.Steps[active.Step]
						if not step then
							if completeMission(player, data, active, mission) then
								push(player)
							end
						elseif step.Type == "GoTo" and isNear(player, step.Position, step.Radius or Config.Missions.GoToRadius) then
							advance(player, data)
						elseif step.Type == "Have" then
							local have = haveCount(data, step.Have)
							if have >= (step.Count or 1) then
								advance(player, data)
							elseif have ~= active.LastHave then
								active.LastHave = have
								push(player)
							end
						end
					end
				end
			end
		end
	end)

	print("[MissionService] Ready: " .. #MissionData.Order .. " story missions + endless contracts")
end

return MissionService
