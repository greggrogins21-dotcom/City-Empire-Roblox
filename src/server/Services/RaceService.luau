-- RaceService
-- Location: ServerScriptService > Services > RaceService (ModuleScript)
-- Runs street races and timed activities (RaceData). A glowing start gate stands at the start
-- of every course. Roll (or walk) into it and the client offers a START button. The SERVER
-- times everything and checks every checkpoint against where your character really is, so
-- times can't be faked. Finish fast for a medal and cash; your best times are saved.
-- Saved: data.Races = { [raceId] = { Best = seconds, Last = os.time() } }

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Format = require(Shared:WaitForChild("Format"))
local RaceData = require(Shared:WaitForChild("RaceData"))
local RemoteService = require(script.Parent:WaitForChild("RemoteService"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local EconomyService = require(script.Parent:WaitForChild("EconomyService"))
local ProgressionService = require(script.Parent:WaitForChild("ProgressionService"))
local GameEvents = require(script.Parent:WaitForChild("GameEvents"))
local VehicleService = require(script.Parent:WaitForChild("VehicleService"))

local RaceService = {}

local START_RADIUS = 22
local COUNTDOWN = 3
local courses = {} -- [raceId] = { Points = { Vector3 }, Medals = { g, s, b } }
local racing = {} -- [player] = { Id, Index, StartAt }
local offered = {} -- [player] = raceId currently offered (inside a start gate)
local lastAction = {}

local function notify(player, message)
	RemoteService:FireClient(player, "Notify", message)
end

local function rootOf(player)
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart")
end

local function humanoidOf(player)
	local character = player.Character
	return character and character:FindFirstChildOfClass("Humanoid")
end

-- Is the player in the right state for this race (driving their car / on foot)?
local function modeOk(player, race)
	local humanoid = humanoidOf(player)
	if not humanoid or humanoid.Health <= 0 then
		return false
	end
	local seat = humanoid.SeatPart
	if race.Mode == "Car" then
		return VehicleService:GetDrivenVehicle(player) ~= nil
	end
	return seat == nil
end

-- Long straight stretches get extra checkpoints so you can always see where to go
local function subdivide(points, maxGap)
	local out = { points[1] }
	for k = 2, #points do
		local a, b = points[k - 1], points[k]
		local steps = math.max(1, math.ceil((b - a).Magnitude / maxGap))
		for s = 1, steps do
			table.insert(out, a:Lerp(b, s / steps))
		end
	end
	return out
end

local function reached(race, position, target)
	local flat = Vector3.new(position.X - target.X, 0, position.Z - target.Z).Magnitude
	local radius = 10
	if race.Mode == "Car" then
		radius = 26
	elseif race.Mode == "Swim" then
		radius = 11
	end
	return flat <= radius and math.abs(position.Y - target.Y) < 20
end

local function sendState(player)
	local state = racing[player]
	if not state then
		RemoteService:FireClient(player, "RaceUpdate", { Kind = "None" })
		return
	end
	local course = courses[state.Id]
	RemoteService:FireClient(player, "RaceUpdate", {
		Kind = "Racing",
		Id = state.Id,
		Index = state.Index,
		Points = course.Points,
		Medals = course.Medals,
		StartIn = math.max(0, state.StartAt - os.clock()),
	})
end

local function stop(player, reason)
	if racing[player] then
		racing[player] = nil
		player:SetAttribute("RaceActive", nil)
		RemoteService:FireClient(player, "RaceUpdate", { Kind = "Ended", Reason = reason })
	end
end

local function finish(player, state)
	local race = RaceData.Get(state.Id)
	local course = courses[state.Id]
	local time = os.clock() - state.StartAt
	racing[player] = nil
	player:SetAttribute("RaceActive", nil)
	local data = DataService:GetData(player)
	if not data then
		return
	end
	data.Races = data.Races or {}
	local record = data.Races[race.Id] or {}
	local medal = nil
	for k = 1, 3 do
		if time <= course.Medals[k] then
			medal = k
			break
		end
	end
	local reward = 0
	if medal then
		reward = race.Rewards[medal]
		if record.Last and os.time() - record.Last < RaceData.RepeatCooldown then
			reward = math.floor(reward / 2)
		end
	end
	local newBest = not record.Best or time < record.Best
	if newBest then
		record.Best = math.min(record.Best or math.huge, time)
	end
	record.Last = os.time()
	data.Races[race.Id] = record
	if reward > 0 then
		if not EconomyService:AddCash(player, reward, "Race: " .. race.Name) then
			notify(player, "No room in your wallet for the race payout.")
			reward = 0
		end
	end
	local XP_FOR = { 600, 350, 200 }
	ProgressionService:AddXP(player, XP_FOR[medal or 0] or 80, "Race")
	GameEvents.Fire(player, "RaceFinish")
	GameEvents.Fire(player, "Race_" .. race.Id)
	if medal == 1 then
		GameEvents.Fire(player, "RaceGold")
	end
	if race.Mode == "Foot" then
		GameEvents.Fire(player, "HikeSummit")
	elseif race.Mode == "Swim" then
		GameEvents.Fire(player, "SwimFinish")
	else
		GameEvents.Fire(player, "StreetRace")
	end
	RemoteService:FireClient(player, "RaceUpdate", {
		Kind = "Finished",
		Id = race.Id,
		Time = time,
		Medal = medal,
		Reward = reward,
		Best = record.Best,
		NewBest = newBest,
	})
end

local function onAction(player, action, raceId)
	if lastAction[player] and os.clock() - lastAction[player] < 0.5 then
		return false, "Slow down."
	end
	lastAction[player] = os.clock()
	if action == "Quit" then
		stop(player, "You quit the race.")
		return true, nil
	end
	if action ~= "Start" then
		return false, "Unknown action."
	end
	local race = type(raceId) == "string" and RaceData.Get(raceId)
	local course = race and courses[race.Id]
	if not race or not course then
		return false, "Unknown race."
	end
	local data = DataService:GetData(player)
	if not data then
		return false, "Your save isn't loaded yet."
	end
	if data.Level < race.RequiredLevel then
		return false, "Unlocks at level " .. race.RequiredLevel .. "."
	end
	if racing[player] then
		return false, "You're already racing."
	end
	local root = rootOf(player)
	if not root or (root.Position - course.Points[1]).Magnitude > START_RADIUS + 10 then
		return false, "Get to the start gate first."
	end
	if not modeOk(player, race) then
		return false, if race.Mode == "Car" then "You need to be driving your car." else "Get out of your car for this one."
	end
	local now = os.clock()
	local vehicle = if race.Mode == "Car" then VehicleService:GetDrivenVehicle(player) else nil
	racing[player] = {
		Id = race.Id, Index = 2, StartAt = now + COUNTDOWN, LastPosition = root.Position, LastTick = now,
		SpeedLimit = if vehicle then vehicle.MaxSpeed * 1.8 else 45,
	}
	player:SetAttribute("RaceActive", true)
	offered[player] = nil
	sendState(player)
	return true, nil
end

-- Runs 5 times a second: start-gate offers, checkpoints, finishing, dropping out
local function tick()
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		local state = racing[player]
		if state and not root then
			stop(player, "Your character is unavailable. Race over.")
		elseif root and state then
			local race = RaceData.Get(state.Id)
			local course = courses[state.Id]
			local now = os.clock()
			local displacement = (root.Position - state.LastPosition).Magnitude
			local allowed = 80 + state.SpeedLimit * (now - state.LastTick)
			state.LastTick = now
			state.LastPosition = root.Position
			if not (displacement <= allowed) then
				stop(player, "Your position changed too quickly. Race over.")
			elseif (root.Position - course.Points[state.Index]).Magnitude > 1600 then
				stop(player, "You left the course. Race over.")
			elseif not modeOk(player, race) then
				stop(player, if race.Mode == "Car" then "You left your car. Race over." else "Race over.")
			elseif os.clock() - state.StartAt > course.Medals[3] * 2.5 + 30 then
				stop(player, "Too slow. Race timed out.")
			elseif os.clock() >= state.StartAt and reached(race, root.Position, course.Points[state.Index]) then
				state.Index += 1
				if state.Index > #course.Points then
					finish(player, state)
				else
					RemoteService:FireClient(player, "RaceUpdate", { Kind = "Checkpoint", Index = state.Index })
				end
			end
		elseif root then
			-- Standing (or parked) in a start gate?
			local inside = nil
			for id, course in courses do
				if (root.Position - course.Points[1]).Magnitude < START_RADIUS then
					inside = id
					break
				end
			end
			if inside ~= offered[player] then
				offered[player] = inside
				if inside then
					local data = DataService:GetData(player)
					local record = data and data.Races and data.Races[inside]
					RemoteService:FireClient(player, "RaceUpdate", { Kind = "Offer", Id = inside, Medals = courses[inside].Medals, Best = record and record.Best })
				else
					RemoteService:FireClient(player, "RaceUpdate", { Kind = "Leave" })
				end
			end
		end
	end
end

----------------------------------------------------------------------
-- Start gates: a checkered arch with the race name
----------------------------------------------------------------------
local function buildGate(folder, race, points)
	local start, nextPoint = points[1], points[2]
	local flat = Vector3.new(nextPoint.X - start.X, 0, nextPoint.Z - start.Z)
	local dir = if flat.Magnitude > 0.1 then flat.Unit else Vector3.new(0, 0, -1)
	local lift = 1.5
	if race.Mode == "Car" then
		lift = 2
	elseif race.Mode == "Foot" then
		lift = 3
	end
	local ground = start - Vector3.new(0, lift, 0)
	local cf = CFrame.lookAt(ground, ground + dir)
	local width = if race.Mode == "Car" then 30 else 12
	local function p(name, size, offset, color, material)
		local part = Instance.new("Part")
		part.Name = name
		part.Anchored = true
		part.CanCollide = false
		part.Size = size
		part.CFrame = cf * CFrame.new(offset)
		part.Color = color
		part.Material = material or Enum.Material.SmoothPlastic
		part.Parent = folder
		return part
	end
	for _, sx in { -1, 1 } do
		p("GatePost", Vector3.new(1.2, 14, 1.2), Vector3.new(sx * width / 2, 7, 0), Color3.fromRGB(30, 30, 34), Enum.Material.Metal)
		p("GateNeon", Vector3.new(0.3, 12, 0.3), Vector3.new(sx * width / 2, 7, -0.7), Color3.fromRGB(80, 255, 140), Enum.Material.Neon)
	end
	local banner = p("GateBanner", Vector3.new(width, 3, 0.4), Vector3.new(0, 13.5, 0), Color3.fromRGB(20, 20, 24))
	for k = 0, math.floor(width / 1.5) - 1 do
		if k % 2 == 0 then
			p("Check", Vector3.new(1.5, 1, 0.45), Vector3.new(-width / 2 + 0.75 + k * 1.5, 14.5, 0), Color3.fromRGB(245, 245, 245))
			p("Check", Vector3.new(1.5, 1, 0.45), Vector3.new(-width / 2 + 2.25 + k * 1.5, 12.5, 0), Color3.fromRGB(245, 245, 245))
		end
	end
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.Parent = banner
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 0.34)
		label.Position = UDim2.fromScale(0, 0.33)
		label.BackgroundTransparency = 0.2
		label.BackgroundColor3 = Color3.fromRGB(20, 20, 24)
		label.Text = string.upper(race.Name)
		label.TextColor3 = Color3.fromRGB(80, 255, 140)
		label.Font = Enum.Font.GothamBlack
		label.TextScaled = true
		label.Parent = gui
	end
	p("StartLine", Vector3.new(width, 0.06, 2), Vector3.new(0, if race.Mode == "Car" then 2.23 else 0.2, 0), Color3.fromRGB(245, 245, 245))
end

function RaceService:Init() end

function RaceService:Start()
	-- The hike follows the trail TownService built; everything else is fixed
	local TownService = require(script.Parent:WaitForChild("TownService"))
	for _, race in RaceData.List do
		local points = race.Points
		local medals = race.Medals
		if points == "Trail" then
			local trail = TownService.TrailPoints or {}
			if #trail >= 2 then
				points = {}
				for k = 1, #trail, 7 do
					table.insert(points, trail[k] + Vector3.new(0, 3, 0))
				end
				table.insert(points, trail[#trail] + Vector3.new(0, 3, 0))
				local length = 0
				for k = 2, #trail do
					length += (trail[k] - trail[k - 1]).Magnitude
				end
				medals = { math.floor(length / 13), math.floor(length / 10), math.floor(length / 7.5) }
			else
				points = nil
			end
		elseif race.Mode == "Car" then
			points = subdivide(points, 320)
		end
		if points then
			courses[race.Id] = { Points = points, Medals = medals }
		end
	end
	local folder = Instance.new("Folder")
	folder.Name = "RaceGates"
	folder.Parent = workspace
	for id, course in courses do
		local ok, err = pcall(buildGate, folder, RaceData.Get(id), course.Points)
		if not ok then
			warn("[RaceService] gate failed:", id, err)
		end
	end
	RemoteService:SetFunction("RaceAction", onAction)
	Players.PlayerRemoving:Connect(function(player)
		racing[player] = nil
		offered[player] = nil
		lastAction[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(0.2)
			local ok, err = pcall(tick)
			if not ok then
				warn("[RaceService] tick failed:", err)
			end
		end
	end)
	local count = 0
	for _ in courses do
		count += 1
	end
	print(string.format("[RaceService] Ready: %d races and activities", count))
end

return RaceService
