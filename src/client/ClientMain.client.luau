-- ClientMain
-- Location: StarterPlayer > StarterPlayerScripts > ClientMain (LocalScript)
-- The ONLY client script. Loads every controller in order,
-- runs Init() then Start(), then tells the server we're ready.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))
local ControllersFolder = script.Parent:WaitForChild("Controllers")

-- When we add a new controller, we add its name here.
local CONTROLLER_ORDER = {
	"NotifyController",
	"HUDController",
	"ATMController",
	"DistrictController",
	"DialogueController",
	"MissionController",
	"TycoonController",
	"VehicleController",
	"ShopController",
	"CollectibleController",
	"WeaponController",
	"WantedController",
	"WeatherController",
	"InteriorController",
	"HomeController", "PropertyController", "SideQuestController", "HustleController", "RaceController",
	"TrafficController",
	"PedestrianController",
	"CareerController",
	"MapController",
	"OnboardingController",
}

local controllers = {}

for _, name in CONTROLLER_ORDER do
	local module = ControllersFolder:WaitForChild(name, 10)
	if not module then
		warn("[ClientMain] Missing controller module: " .. name)
		continue
	end

	local ok, result = pcall(require, module)
	if ok then
		table.insert(controllers, { Name = name, Module = result })
	else
		warn("[ClientMain] Failed to load " .. name .. ": " .. tostring(result))
	end
end

local function runPhase(phase)
	for _, entry in controllers do
		local fn = entry.Module[phase]
		if typeof(fn) == "function" then
			local ok, err = pcall(fn, entry.Module)
			if not ok then
				warn(string.format("[ClientMain] %s:%s() failed: %s", entry.Name, phase, tostring(err)))
			end
		end
	end
end

runPhase("Init")
runPhase("Start")

print("[ClientMain] " .. #controllers .. " controllers started")

-- Wait for the server to register gameplay handlers before requesting state.
while not ReplicatedStorage:GetAttribute("ServerReady") do
	ReplicatedStorage:GetAttributeChangedSignal("ServerReady"):Wait()
end
Remotes.GetEvent("ClientReady"):FireServer()
