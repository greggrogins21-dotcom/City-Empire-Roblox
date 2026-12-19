-- CrewService
-- Location: ServerScriptService > Services > CrewService (ModuleScript)
-- The Red River Kings: a rival crew holding turf in Southside Flats and the Design District.
-- Members appear on their turf near players, patrol, and fight anyone level 3+ who walks
-- too close (or anyone who attacks them). Knocking them out pays cash and XP, and can
-- bring the police. Everything runs on the server.

local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Format = require(Shared:WaitForChild("Format"))
local CityLayout = require(Shared:WaitForChild("CityLayout"))
local NPCData = require(Shared:WaitForChild("NPCData"))
local RemoteService = require(script.Parent:WaitForChild("RemoteService"))
local GameEvents = require(script.Parent:WaitForChild("GameEvents"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local EconomyService = require(script.Parent:WaitForChild("EconomyService"))
local ProgressionService = require(script.Parent:WaitForChild("ProgressionService"))
local WeaponService = require(script.Parent:WaitForChild("WeaponService"))
local WantedService = require(script.Parent:WaitForChild("WantedService"))
local CombatUtil = require(script.Parent:WaitForChild("CombatUtil"))

local CrewService = {}

local CREW_NAME = "Red River Kings"
local TURF = { Southside = true, Industrial = true }
local MAX_MEMBERS = 14
local PER_PLAYER = 4
local SPAWN_RANGE = 260
local DESPAWN_RANGE = 420
local NOTICE_RANGE = 40 -- they get aggressive when you come this close
local MIN_LEVEL = 3 -- they leave brand-new players alone unless attacked

local members = {} -- [model] = { Humanoid, Root, Home, Aggro, LastShot, NextWander }
local turfBlocks = {}

local CREW_LOOKS = {
	{ Shirt = Color3.fromRGB(170, 30, 35), Pants = Color3.fromRGB(25, 25, 30), Outfit = { Hat = "Beanie", HatColor = Color3.fromRGB(170, 30, 35) } },
	{ Shirt = Color3.fromRGB(25, 25, 30), Pants = Color3.fromRGB(60, 60, 70), Outfit = { Hat = "Cap", HatColor = Color3.fromRGB(170, 30, 35), Chain = true } },
	{ Shirt = Color3.fromRGB(120, 20, 25), Pants = Color3.fromRGB(40, 50, 80), Outfit = { Hair = Color3.fromRGB(25, 20, 18), Glasses = true } },
}
local SKINS = {
	Color3.fromRGB(255, 224, 189), Color3.fromRGB(224, 172, 105), Color3.fromRGB(198, 134, 66), Color3.fromRGB(141, 85, 36), Color3.fromRGB(92, 60, 40),
}

local function rootOf(player)
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart")
end

-- Bosses' corners are neutral ground: the crew won't start trouble there
local function inSafeZone(position)
	for _, npc in NPCData.NPCs do
		if (npc.Position - position).Magnitude < 45 then
			return true
		end
	end
	return false
end

local function levelOf(player)
	local data = DataService:GetData(player)
	return data and data.Level or 1
end

local function turfPoint(nearPosition)
	local options = {}
	for _, block in turfBlocks do
		local center = CityLayout.GetBlockCenter(block.X, block.Y)
		local distance = (center - Vector3.new(nearPosition.X, 0, nearPosition.Z)).Magnitude
		if distance < SPAWN_RANGE then
			table.insert(options, center)
		end
	end
	if #options == 0 then
		return nil
	end
	local center = options[math.random(1, #options)]
	local side = if math.random() < 0.5 then -66 else 66
	local along = math.random(-50, 50)
	local spot = if math.random() < 0.5 then center + Vector3.new(side, 3, along) else center + Vector3.new(along, 3, side)
	if (spot - nearPosition).Magnitude < 60 then
		return nil -- don't pop up right next to the player
	end
	return spot
end

local function spawnMember(nearPosition)
	local spot = turfPoint(nearPosition)
	if not spot then
		return
	end
	local look = table.clone(CREW_LOOKS[math.random(1, #CREW_LOOKS)])
	look.Skin = SKINS[math.random(1, #SKINS)]
	local model, humanoid, root = CombatUtil.MakeFighter(CREW_NAME, look, 100)
	if not model then
		return
	end
	model:SetAttribute("Faction", "Crew")
	humanoid.WalkSpeed = 15
	model:PivotTo(CFrame.new(spot))
	model.Parent = CombatUtil.FightersFolder()
	root:SetNetworkOwner(nil)
	members[model] = {
		Humanoid = humanoid, Root = root, Home = spot, Aggro = nil, LastShot = 0, NextWander = 0,
		LastPos = spot, StuckSince = nil, Path = nil, PathIndex = 0, Pathing = false,
	}

	humanoid.Died:Connect(function()
		members[model] = nil
		local attacker = Players:GetPlayerByUserId(model:GetAttribute("LastAttacker") or 0)
		if attacker then
			local level = levelOf(attacker)
			local cash = 120 + level * 25
			EconomyService:AddCash(attacker, cash, "Crew knockout")
			ProgressionService:AddXP(attacker, 25 + level * 3, "Crew knockout")
			local data = DataService:GetData(attacker)
			if data then
				data.Stats.CrewKOs = (data.Stats.CrewKOs or 0) + 1
			end
			GameEvents.Fire(attacker, "CrewKO")
			RemoteService:FireClient(attacker, "Notify", "Knocked out a " .. CREW_NAME .. " member! +" .. Format.Money(cash))
			if math.random() < 0.35 then
				WantedService:AddHeat(attacker, 1, "Someone called the cops on the fight.")
			end
		end
		task.delay(4, function()
			model:Destroy()
		end)
	end)
end

-- Make every crew member near 'model' go after 'player'
local function alertCrew(position, player)
	for _, member in members do
		if (member.Root.Position - position).Magnitude < 60 then
			member.Aggro = player
		end
	end
end

-- Walk toward a spot. Straight line first; if they get stuck on a wall for a
-- second and a half, work out a path around it (at most once every 3 seconds).
local function chase(member, goal)
	local now = os.clock()
	local root = member.Root
	if member.Path then
		local waypoint = member.Path[member.PathIndex]
		if waypoint and (waypoint.Position - goal).Magnitude < 60 then
			if (Vector3.new(waypoint.Position.X, root.Position.Y, waypoint.Position.Z) - root.Position).Magnitude < 4 then
				member.PathIndex += 1
				waypoint = member.Path[member.PathIndex]
			end
			if waypoint then
				if waypoint.Action == Enum.PathWaypointAction.Jump then
					member.Humanoid.Jump = true
				end
				member.Humanoid:MoveTo(waypoint.Position)
				return
			end
		end
		member.Path = nil -- finished, or the target moved too far from the path's end
	end

	member.Humanoid:MoveTo(goal)
	if (root.Position - member.LastPos).Magnitude > 1 then
		member.LastPos = root.Position
		member.StuckSince = nil
		return
	end
	member.StuckSince = member.StuckSince or now
	if now - member.StuckSince > 1.5 and not member.Pathing and now - (member.LastPathTry or 0) > 3 then
		member.Pathing = true
		member.LastPathTry = now
		task.spawn(function()
			local path = PathfindingService:CreatePath({ AgentRadius = 2, AgentHeight = 5, AgentCanJump = true })
			local ok = pcall(function()
				path:ComputeAsync(root.Position, goal)
			end)
			if ok and path.Status == Enum.PathStatus.Success then
				member.Path = path:GetWaypoints()
				member.PathIndex = 2
			end
			member.Pathing = false
			member.StuckSince = nil
		end)
	end
end

local function think(model, member)
	local now = os.clock()
	local target = member.Aggro
	if target and (not target.Parent or not rootOf(target)) then
		target = nil
		member.Aggro = nil
	end

	-- Look for trespassers
	if not target then
		local best, bestDistance = nil, NOTICE_RANGE
		for _, player in Players:GetPlayers() do
			local root = rootOf(player)
			if root and levelOf(player) >= MIN_LEVEL and not inSafeZone(root.Position) then
				local distance = (root.Position - member.Root.Position).Magnitude
				if distance < bestDistance then
					best, bestDistance = player, distance
				end
			end
		end
		target = best
	end

	if target then
		local targetRoot = rootOf(target)
		local humanoid = target.Character and target.Character:FindFirstChildOfClass("Humanoid")
		if not targetRoot or not humanoid or humanoid.Health <= 0 then
			member.Aggro = nil
			return
		end
		local distance = (targetRoot.Position - member.Root.Position).Magnitude
		if distance > 120 then
			member.Aggro = nil -- they gave up the chase
			member.Humanoid:MoveTo(member.Home)
			return
		end
		if distance > 28 then
			chase(member, targetRoot.Position)
		else
			member.Humanoid:MoveTo(member.Root.Position)
		end
		if distance < 70 and now - member.LastShot > 1.3 then
			local head = model:FindFirstChild("Head")
			if head and CombatUtil.HasLineOfSight(head.Position, targetRoot.Position, { model, target.Character }) then
				member.LastShot = now
				CombatUtil.NpcShoot(model, target.Character, 5, 0.42, Color3.fromRGB(255, 120, 90))
			end
		end
	elseif now > member.NextWander then
		member.NextWander = now + math.random(4, 9)
		member.Humanoid:MoveTo(member.Home + Vector3.new(math.random(-30, 30), 0, math.random(-30, 30)))
	end
end

function CrewService:Init() end

function CrewService:Start()
	local radius = Config.Map.GridRadius
	for i = -radius, radius do
		for j = -radius, radius do
			if TURF[CityLayout.GetDistrict(i, j)] then
				table.insert(turfBlocks, Vector2.new(i, j))
			end
		end
	end

	-- Getting hit makes the whole group angry at the attacker
	WeaponService:OnHit(function(player, model)
		if model:GetAttribute("Faction") == "Crew" and members[model] then
			members[model].Aggro = player
			alertCrew(members[model].Root.Position, player)
		end
	end)

	-- Brains (4 times a second)
	task.spawn(function()
		while true do
			task.wait(0.25)
			for model, member in members do
				if model.Parent and member.Humanoid.Health > 0 then
					think(model, member)
				end
			end
		end
	end)

	-- Every 2 seconds: spawn members near players on turf, remove ones nobody is near
	task.spawn(function()
		while true do
			task.wait(2)
			local total = 0
			for _ in members do
				total += 1
			end
			for _, player in Players:GetPlayers() do
				local root = rootOf(player)
				if root and total < MAX_MEMBERS then
					local nearby = 0
					for _, member in members do
						if (member.Root.Position - root.Position).Magnitude < SPAWN_RANGE then
							nearby += 1
						end
					end
					local cap = if workspace:GetAttribute("Night") then PER_PLAYER + 2 else PER_PLAYER -- rougher at night
					if nearby < cap and not player:GetAttribute("Indoors") then
						spawnMember(root.Position)
						total += 1
					end
				end
			end
			for model, member in members do
				local anyoneNear = false
				for _, player in Players:GetPlayers() do
					local root = rootOf(player)
					if root and (root.Position - member.Root.Position).Magnitude < DESPAWN_RANGE then
						anyoneNear = true
						break
					end
				end
				if not anyoneNear and member.Humanoid.Health > 0 then
					members[model] = nil
					model:Destroy()
				end
			end
		end
	end)

	print(string.format("[CrewService] Ready: %s hold %d turf blocks", CREW_NAME, #turfBlocks))
end

return CrewService
