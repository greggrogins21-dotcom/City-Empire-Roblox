local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Steps = require(Shared:WaitForChild("OnboardingData"))
local CareerData = require(Shared:WaitForChild("CareerData"))
local infrastructure = script.Parent.Parent:WaitForChild("Infrastructure")
local Progress = require(infrastructure:WaitForChild("OnboardingProgress"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local RemoteService = require(script.Parent:WaitForChild("RemoteService"))
local NPCService = require(script.Parent:WaitForChild("NPCService"))
local PlotService = require(script.Parent:WaitForChild("PlotService"))
local GameEvents = require(script.Parent:WaitForChild("GameEvents"))

local OnboardingService = {}
local active = {}

local function ownsSomething(inventory)
	for _, owned in inventory or {} do
		if owned then
			return true
		end
	end
	return false
end

local function check(player, data)
	local state = data.Onboarding
	local hadMission = data.Missions.Active.Id ~= nil or next(data.Missions.Completed) ~= nil
	local plot = PlotService:GetPlot(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if plot and root and not player:GetAttribute("Indoors") and (root.Position - plot.Position).Magnitude <= 48 then
		state.Evidence.Plot = true
	end
	local hasJob = CareerData.Get(data.Job) ~= nil
	local hasWages = false
	for _, career in data.Careers do
		if (career.Shifts or 0) > 0 then
			hasJob, hasWages = true, true
			break
		end
	end
	return Progress.advance(state, Steps, {
		Meet = state.Evidence.Meet == true or hadMission,
		Mission = state.Evidence.Mission == true or hadMission,
		Employed = hasJob,
		Wages = hasWages,
		Banked = state.Evidence.Banked == true or data.Bank > 0,
		Plot = state.Evidence.Plot == true or ownsSomething(data.Businesses.Owned),
		Business = ownsSomething(data.Businesses.Owned),
		Vehicle = ownsSomething(data.Vehicles.Owned),
		Map = state.Evidence.Map == true,
	})
end

local function view(state)
	return { Step = state.Step, Task = Steps[state.Step], Total = #Steps, Skipped = state.Skipped }
end

local function sync(player)
	local data = DataService:GetData(player)
	if data then
		check(player, data)
		local state = data.Onboarding
		active[player] = not state.Skipped and state.Step <= #Steps or nil
		RemoteService:FireClient(player, "OnboardingUpdated", view(state))
	end
end

function OnboardingService:Start()
	DataService:OnPlayerLoaded(sync)
	RemoteService:OnClientReady(sync)
	Players.PlayerRemoving:Connect(function(player)
		active[player] = nil
	end)
	NPCService:OnTalk(function(player)
		local data = DataService:GetData(player)
		if data and not data.Onboarding.Evidence.Meet then
			data.Onboarding.Evidence.Meet = true
			sync(player)
		end
	end)
	GameEvents.Connect(function(player, event)
		local field = if event == "Deposit" then "Banked" elseif event == "MissionAccepted" then "Mission" else nil
		local data = field and DataService:GetData(player)
		if data and not data.Onboarding.Evidence[field] then
			data.Onboarding.Evidence[field] = true
			sync(player)
		end
	end)
	RemoteService:SetFunction("OnboardingAction", function(player, action)
		local data = DataService:GetData(player)
		if not data then
			return false, "Your save is still loading."
		end
		local state = data.Onboarding
		if action == "Skip" then
			state.Skipped = true
		elseif action == "Resume" then
			state.Skipped = false
		elseif action == "MapUsed" and state.Step == #Steps and not state.Skipped then
			-- The map is local UI. This acknowledgement only advances the tutorial.
			state.Evidence.Map = true
		end
		sync(player)
		return true, view(state)
	end)
	task.spawn(function()
		while true do
			task.wait(2)
			for player in active do
				local data = DataService:GetData(player)
				if not data then
					active[player] = nil
				elseif check(player, data) then
					local state = data.Onboarding
					active[player] = state.Step <= #Steps or nil
					RemoteService:FireClient(player, "OnboardingUpdated", view(state))
				end
			end
		end
	end)
end

return OnboardingService
