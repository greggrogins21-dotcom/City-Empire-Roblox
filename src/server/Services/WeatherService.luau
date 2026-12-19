-- WeatherService
-- Location: ServerScriptService > Services > WeatherService (ModuleScript)
-- Runs Dallas's clock and weather for the whole server. Everyone sees the same sky.
--   Day/night: one full day lasts Config.Weather.DayLengthMinutes real minutes.
--   Weather: Clear, Cloudy, Rain, Thunderstorm, Fog and Heat Wave, each lasting a few minutes.
-- The server only decides WHAT the weather is (workspace attributes); each player's
-- WeatherController draws the rain, lightning, fog and night lights on their own screen.
--
-- Gameplay effects (other services read these):
--   RoadGrip  (workspace attribute) cars brake and accelerate worse on wet roads
--   Night     robberies pay +25%, the crew is out in bigger numbers
--   Fog       easier to lose the cops (wanted level drops faster)
--   Storm     the police are short-handed (fewer officers per star)
--   Heat Wave cold drinks at the food marts are half price

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local RemoteService = require(script.Parent:WaitForChild("RemoteService"))

local WeatherService = {}

-- Name, how likely it is (weights), how long it lasts (minutes), road grip, announcement
local WEATHER = {
	Clear = { Weight = 40, Minutes = { 5, 9 }, Grip = 1, Message = nil },
	Cloudy = { Weight = 22, Minutes = { 3, 6 }, Grip = 1, Message = "Clouds rolling in over Dallas." },
	Rain = { Weight = 16, Minutes = { 3, 5 }, Grip = 0.6, Message = "Rain's coming down. Roads are slick, drive careful!" },
	Thunderstorm = { Weight = 8, Minutes = { 2, 4 }, Grip = 0.45, Message = "THUNDERSTORM WARNING! The cops are stretched thin..." },
	Fog = { Weight = 8, Minutes = { 2, 4 }, Grip = 0.85, Message = "Thick fog over the Trinity. Easy to slip away from the police." },
	HeatWave = { Weight = 6, Minutes = { 3, 5 }, Grip = 1, Message = "Texas heat wave! Cold drinks are half price at the marts." },
}

local current = "Clear"
local endsAt = 0

local function pickWeather()
	local total = 0
	for name, info in WEATHER do
		if name ~= current then
			total += info.Weight
		end
	end
	local roll = math.random() * total
	for name, info in WEATHER do
		if name ~= current then
			roll -= info.Weight
			if roll <= 0 then
				return name
			end
		end
	end
	return "Clear"
end

function WeatherService:Set(name)
	local info = WEATHER[name]
	if not info then
		return false
	end
	current = name
	endsAt = os.clock() + math.random(info.Minutes[1] * 60, info.Minutes[2] * 60)
	workspace:SetAttribute("Weather", name)
	workspace:SetAttribute("RoadGrip", info.Grip)
	if info.Message then
		RemoteService:FireAllClients("Notify", info.Message)
	end
	return true
end

function WeatherService:Get()
	return current
end

function WeatherService:IsNight()
	local t = Lighting.ClockTime
	return t >= 19.5 or t < 6
end

function WeatherService:Init()
	workspace:SetAttribute("Weather", "Clear")
	workspace:SetAttribute("RoadGrip", 1)
end

function WeatherService:Start()
	local dayMinutes = (Config.Weather and Config.Weather.DayLengthMinutes) or 24
	local hoursPerSecond = 24 / (dayMinutes * 60)
	Lighting.ClockTime = (Config.Weather and Config.Weather.StartHour) or 15.5
	endsAt = os.clock() + 300

	local wasNight = WeatherService:IsNight()
	task.spawn(function()
		while true do
			local deltaTime = task.wait(0.5)
			Lighting.ClockTime = (Lighting.ClockTime + deltaTime * hoursPerSecond) % 24
			local night = WeatherService:IsNight()
			workspace:SetAttribute("Night", night)
			if night ~= wasNight then
				wasNight = night
				RemoteService:FireAllClients("Notify", if night
					then "Night falls on Dallas. Stores pay more... and the streets get rougher."
					else "The sun's up over Dallas. New day, new money.")
			end
			if os.clock() >= endsAt then
				WeatherService:Set(pickWeather())
			end
		end
	end)
	print(string.format("[WeatherService] Ready: %d-minute days, %d weather types", dayMinutes, 6))
end

return WeatherService
