local RunService = game:GetService("RunService")
if not RunService:IsStudio() or game.GameId ~= 0 or game.PlaceId ~= 0 then
	return
end

local player = game:GetService("Players").LocalPlayer
local Storage = game:GetService("ReplicatedStorage")
local Shared = Storage:WaitForChild("Shared")
local Probe = require(Shared:WaitForChild("StudioAcceptanceProbe"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local joinedAt = os.clock()
local ready = Probe.waitFor(function()
	local stats = player:FindFirstChild("leaderstats")
	return Storage:GetAttribute("ServerReady") and player:GetAttribute("ProfileLoaded")
		and stats and stats:FindFirstChild("Cash") and stats:FindFirstChild("Level")
end, 75)
Probe.check("A04", "local player received profile and leaderstats", ready)
if not ready then
	return
end
local required = { "MissionGui", "CareerGui", "NavigationGui", "OnboardingGui", "DFWInterface", "MotorWorksInterface", "DowntownInterface" }
local gui = player:WaitForChild("PlayerGui")
local interfaces = Probe.waitFor(function()
	for _, name in required do
		if not gui:FindFirstChild(name) then
			return false
		end
	end
	return true
end, 30)
Probe.check("A05", "current and regional interfaces mounted", interfaces)
local okCareer, career = Remotes.GetFunction("CareerAction"):InvokeServer("Board")
local okMission, journal = Remotes.GetFunction("MissionAction"):InvokeServer("Journal")
local okMap, locations = Remotes.GetFunction("PropertyAction"):InvokeServer("Locations")
Probe.check("A06", "six careers, mission journal and property locations available",
	okCareer and #career.Jobs == 6 and okMission and #journal > 0 and okMap and #locations > 0)
local skipOK, skipped = Remotes.GetFunction("OnboardingAction"):InvokeServer("Skip")
local resumeOK, resumed = Remotes.GetFunction("OnboardingAction"):InvokeServer("Resume")
Probe.check("B01", "onboarding pause and resume retain step",
	skipOK and skipped.Skipped and resumeOK and not resumed.Skipped and skipped.Step == resumed.Step)
local accepted, _, reason = Remotes.GetFunction("BankTransaction"):InvokeServer("Deposit", "invalid")
Probe.check("E01", "bank rejects a nonnumeric amount with invalid_arguments",
	accepted == false and reason == "invalid_arguments")
print(string.format("[DallasPerformance] context=client probe_to_synced_seconds=%.3f", os.clock() - joinedAt))
task.spawn(Probe.measure)
