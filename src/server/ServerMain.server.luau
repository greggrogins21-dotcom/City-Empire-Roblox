-- ServerMain
-- Location: ServerScriptService > ServerMain (Script)
-- The ONLY server Script in the game. It loads every service in order,
-- runs Init() on all of them, then Start() on all of them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local startup = os.clock()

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
	"DataService",
	"CountryService",
	"PedestrianService",
	"EconomyService",
	"ProgressionService",
	"BankService",
	"TravelService",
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
	"CareerService",
	"OnboardingService",
}

-- These dependencies must have completed the same lifecycle phase.
-- Requires that only consume module functions are resolved by Luau require.
local dependencies = {
	PlayerService = { "RemoteService" },
	LandmarkService = { "MapService" },
	TownService = { "MapService" },
	CountryService = { "TownService", "DataService" },
	EconomyService = { "DataService", "RemoteService" },
	ProgressionService = { "DataService", "EconomyService" },
	BankService = { "EconomyService" },
	TravelService = { "DataService" },
	PlotService = { "MapService", "DataService", "RemoteService", "TravelService" },
	BusinessService = { "EconomyService", "PlotService", "ProgressionService" },
	VehicleService = { "EconomyService", "ProgressionService" },
	StoreService = { "EconomyService" },
	CollectibleService = { "EconomyService", "ProgressionService" },
	WeaponService = { "EconomyService", "ProgressionService" },
	WantedService = { "MapService", "WeaponService" },
	CrewService = { "WantedService", "WeaponService" },
	WeatherService = { "RemoteService" },
	InteriorService = { "TownService", "EconomyService", "WantedService", "WeatherService" },
	PropertyService = { "InteriorService", "EconomyService", "ProgressionService" },
	SideQuestService = { "TownService", "EconomyService", "ProgressionService" },
	HustleService = { "InteriorService", "EconomyService", "WantedService" },
	HeistService = { "InteriorService", "WantedService", "ProgressionService" },
	RaceService = { "TownService", "VehicleService", "ProgressionService" },
	HomeService = { "InteriorService", "EconomyService", "WantedService", "TravelService" },
	DevService = { "BusinessService", "HomeService", "WeaponService", "WeatherService" },
	MissionService = { "NPCService", "EconomyService", "ProgressionService" },
	CareerService = { "CountryService", "EconomyService", "ProgressionService" },
	OnboardingService = { "CareerService", "MissionService", "PlotService" },
}
local critical = {
	RemoteService = true, PlayerService = true, DataService = true, MapService = true,
	EconomyService = true, ProgressionService = true,
}
local services = {}
local initialized = {}
local started = {}
ReplicatedStorage:SetAttribute("ServerReady", false)

local function report(name, phase, detail)
	local message = string.format("[ServerMain] service=%s phase=%s error=%s", name, phase, tostring(detail))
	if critical[name] then
		error(message, 0)
	end
	warn(message)
end

for _, name in SERVICE_ORDER do
	local module = ServicesFolder:FindFirstChild(name)
	local ok, result
	if module then
		ok, result = pcall(require, module)
	end
	if not ok or type(result) ~= "table" then
		report(name, "require", result or "missing module")
	else
		services[name] = result
	end
end

local function runPhase(phase, results, eligible)
	for _, name in SERVICE_ORDER do
		local service = services[name]
		if service and (not eligible or eligible[name]) then
			local missing
			for _, prerequisite in dependencies[name] or {} do
				if not results[prerequisite] then
					missing = prerequisite
					break
				end
			end
			if missing then
				report(name, phase, "unavailable dependency " .. missing)
			else
				local method = service[phase]
				local ok, err = true, nil
				if type(method) == "function" then
					ok, err = pcall(method, service)
				end
				if ok then
					results[name] = true
				else
					report(name, phase, err)
				end
			end
		end
	end
end

runPhase("Init", initialized)
runPhase("Start", started, initialized)
ReplicatedStorage:SetAttribute("ServerStartupSeconds", os.clock() - startup)
ReplicatedStorage:SetAttribute("ServerReady", true)
local count = 0
for _ in started do
	count += 1
end
print(string.format("[ServerMain] %s v%s - %d services started", Config.GameName, Config.Version, count))
