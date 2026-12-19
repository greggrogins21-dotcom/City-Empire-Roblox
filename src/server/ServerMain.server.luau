-- ServerMain
-- Location: ServerScriptService > ServerMain (Script)
-- The ONLY server Script in the game. It loads every service in order,
-- runs Init() on all of them, then Start() on all of them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local ServicesFolder = ServerScriptService:WaitForChild("Services")

-- Load order matters: services lower in the list can rely on ones above them.
-- When we add a new service, we add its name here.
local SERVICE_ORDER = {
	"RemoteService",
	"PlayerService",
	"MapService",
	"LandmarkService",
	"TownService",
	"CountryService",
	"PedestrianService",
	"DataService",
	"EconomyService",
	"ProgressionService",
	"BankService",
	"PlotService",
	"BusinessService",
	"VehicleService",
	"StoreService",
	"CollectibleService",
	"WeaponService",
	"WantedService",
	"CrewService",
	"WeatherService",
	"InteriorService", "PropertyService", "SideQuestService", "HustleService", "HeistService", "RaceService",
	"HomeService",
	"DevService",
	"NPCService",
	"MissionService",
}

local services = {}

-- Step 1: load (require) every service module
for _, name in SERVICE_ORDER do
	local module = ServicesFolder:FindFirstChild(name)
	if not module then
		warn("[ServerMain] Missing service module: " .. name)
		continue
	end

	local ok, result = pcall(require, module)
	if ok then
		table.insert(services, { Name = name, Module = result })
	else
		warn("[ServerMain] Failed to load " .. name .. ": " .. tostring(result))
	end
end

-- Runs one phase ("Init" or "Start") on every loaded service
local function runPhase(phase)
	for _, entry in services do
		local fn = entry.Module[phase]
		if typeof(fn) == "function" then
			local ok, err = pcall(fn, entry.Module)
			if not ok then
				warn(string.format("[ServerMain] %s:%s() failed: %s", entry.Name, phase, tostring(err)))
			end
		end
	end
end

-- Step 2: Init = set things up (create remotes, prepare tables)
runPhase("Init")
-- Step 3: Start = begin running (connect events, start loops)
runPhase("Start")

print(string.format("[ServerMain] %s v%s - %d services started", Config.GameName, Config.Version, #services))
