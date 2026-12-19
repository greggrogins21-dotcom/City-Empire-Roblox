local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CareerData = require(Shared:WaitForChild("CareerData"))
local Format = require(Shared:WaitForChild("Format"))
local infrastructure = script.Parent.Parent:WaitForChild("Infrastructure")
local CareerProgress = require(infrastructure:WaitForChild("CareerProgress"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local EconomyService = require(script.Parent:WaitForChild("EconomyService"))
local ProgressionService = require(script.Parent:WaitForChild("ProgressionService"))
local RemoteService = require(script.Parent:WaitForChild("RemoteService"))
local GameEvents = require(script.Parent:WaitForChild("GameEvents"))

local CareerService = {}
local SHIFT_SECONDS = 15 * 60
local MIN_SHIFT_SECONDS = 30
local SHIFT_COOLDOWN = 45
local WORK_XP = 30
local shifts = {}

local function profileCareer(data, id)
	return data.Careers[id] or { XP = 0, Shifts = 0, NextShift = 0 }
end

local function rootOf(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 or humanoid.SeatPart then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart")
end

local function currentShift(player)
	local shift = shifts[player]
	if shift and shift.Done < shift.Required and os.clock() >= shift.Started + SHIFT_SECONDS then
		shifts[player] = nil
		return nil
	end
	return shift
end

local function nearbyChore(player, shift)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local origin = root and root.Position or Vector3.zero
	local closest, distance
	for _, target in CollectionService:GetTagged("Career_" .. shift.Career.ChoreEvent) do
		if target:IsDescendantOf(workspace) and not shift.CompletedSites[target] then
			local gap = (target.Position - origin).Magnitude
			if not distance or gap < distance then
				closest, distance = target, gap
			end
		end
	end
	return closest
end

local function stateFor(player, data)
	local jobs = {}
	for _, career in CareerData.List do
		local progress = profileCareer(data, career.Id)
		local rank, nextRank = CareerProgress.rank(CareerData.Ranks, progress.XP)
		table.insert(jobs, {
			Id = career.Id, Name = career.Name, Area = career.Area, Level = career.Level,
			Rank = rank.Name, XP = progress.XP, NextXP = nextRank and nextRank.XP or nil,
			Wage = CareerProgress.wage(career.Wage, rank),
		})
	end
	local shift = currentShift(player)
	local view
	if shift then
		local done = shift.Done >= shift.Required
		local taskInfo = shift.Career.Route and shift.Career.Route[shift.Done + 1]
		local chore = if not done and shift.Career.ChoreEvent then nearbyChore(player, shift) else nil
		local prompt = chore and chore:FindFirstChildOfClass("ProximityPrompt")
		view = {
			Name = shift.Career.Name, Done = shift.Done, Required = shift.Required, Finished = done,
			Task = if done then "Collect your shift wages"
				elseif taskInfo then taskInfo.Task
				elseif prompt then prompt.ActionText .. " · " .. prompt.ObjectText else "Find another marked chore",
			Target = if done then nil elseif chore then chore.Position elseif taskInfo then taskInfo.Position else nil,
			UsePrompt = shift.Career.ChoreEvent ~= nil,
		}
	end
	return { Jobs = jobs, Current = data.Job, Level = data.Level, Shift = view }
end

local function push(player)
	local data = DataService:GetData(player)
	if data then
		RemoteService:FireClient(player, "CareerUpdated", stateFor(player, data))
	end
end

local function handle(player, action, careerId)
	local data = DataService:GetData(player)
	if not data then
		return false, "Your save is still loading."
	end
	local shift = currentShift(player)
	if action == "Board" then
		return true, stateFor(player, data)
	elseif action == "Apply" then
		local career = CareerData.Get(careerId)
		if not career or data.Level < career.Level then
			return false, "This job is unavailable at your level."
		end
		if shift then
			return false, "Finish or cancel your current shift first."
		end
		data.Job = career.Id
		return true, "Hired by " .. career.Name .. "."
	elseif action == "Resign" or action == "Cancel" then
		if shift and shift.Done >= shift.Required then
			return false, "Collect your earned wages first."
		end
		shifts[player] = nil
		if action == "Resign" then
			data.Job = ""
		end
		return true, if action == "Resign" then "You left your job." else "Shift cancelled."
	elseif action == "Start" then
		local career = CareerData.Get(data.Job)
		if not career or data.Level < career.Level then
			return false, "Apply for a job first."
		end
		if shift then
			return false, "You already have a shift."
		end
		if career.ChoreEvent and #CollectionService:GetTagged("Career_" .. career.ChoreEvent) == 0 then
			return false, "No work sites are available on this server."
		end
		local progress = profileCareer(data, career.Id)
		if os.time() < progress.NextShift then
			return false, "Your next shift starts in a moment."
		end
		local rank = CareerProgress.rank(CareerData.Ranks, progress.XP)
		shifts[player] = {
			Career = career, Started = os.clock(), Done = 0, Required = rank.Chores,
			CompletedSites = {}, Wage = CareerProgress.wage(career.Wage, rank),
		}
		return true, "Shift started. Follow the work marker."
	end

	if not shift or data.Job ~= shift.Career.Id then
		return false, "Start a shift first."
	end
	if action == "Work" then
		local taskInfo = shift.Career.Route and shift.Career.Route[shift.Done + 1]
		local root = rootOf(player)
		if shift.Done >= shift.Required or not taskInfo or not root
			or not ((root.Position - taskInfo.Position).Magnitude <= 16)
		then
			return false, "Stand near your current work marker."
		end
		shift.Done += 1
		return true, "Task complete."
	elseif action == "CollectPay" then
		if shift.Done < shift.Required or os.clock() < shift.Started + MIN_SHIFT_SECONDS then
			return false, "Finish all tasks before collecting wages. Shifts last at least 30 seconds."
		end
		if not EconomyService:AddCash(player, shift.Wage, "Shift wages: " .. shift.Career.Name) then
			return false, "Make room in your wallet for your wages."
		end
		local progress = profileCareer(data, shift.Career.Id)
		local oldRank = CareerProgress.rank(CareerData.Ranks, progress.XP)
		progress.XP += WORK_XP
		progress.Shifts += 1
		progress.NextShift = os.time() + SHIFT_COOLDOWN
		data.Careers[shift.Career.Id] = progress
		shifts[player] = nil
		ProgressionService:AddXP(player, 60, "Shift completed")
		GameEvents.Fire(player, "CareerShift")
		local rank = CareerProgress.rank(CareerData.Ranks, progress.XP)
		return true, "Earned " .. Format.Money(shift.Wage) .. " and " .. WORK_XP .. " career XP."
			.. (if rank ~= oldRank then " Promoted to " .. rank.Name .. "!" else "")
	end
	return false, "Unknown career action."
end

function CareerService:Start()
	RemoteService:SetFunction("CareerAction", handle)
	RemoteService:OnClientReady(push)
	Players.PlayerRemoving:Connect(function(player)
		shifts[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(10)
			for player in shifts do
				if not currentShift(player) then
					push(player)
				end
			end
		end
	end)
	GameEvents.Connect(function(player, event, _, source)
		local shift = currentShift(player)
		local data = DataService:GetData(player)
		if not shift or not data or data.Job ~= shift.Career.Id or shift.Done >= shift.Required
			or event ~= shift.Career.ChoreEvent or not source or shift.CompletedSites[source]
			or not CollectionService:HasTag(source, "Career_" .. event)
		then
			return
		end
		shift.CompletedSites[source] = true
		shift.Done += 1
		push(player)
	end)
end

return CareerService
