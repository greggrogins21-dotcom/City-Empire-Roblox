-- DevService
-- Location: ServerScriptService > Services > DevService (ModuleScript)
-- STUDIO-ONLY test commands, typed in the chat box while play-testing in Studio.
-- Does NOTHING in the live game (it checks RunService:IsStudio() first).
-- Nothing here touches saved data: no free cash, XP or permanent items.
--
--   /tp plaza | dealership | southside | crew | rob | cop
--   /tp reunion | banktower | stadium | park | wheel   (landmarks)
--   /viewhome <id>   walk through any home's floor plan (nothing saved)
--   /tp mart | diner | bank | gunstore | lounge   (outside the nearest door)
--   /in mart | diner | bank | gunstore | lounge   (straight inside)
--   /weather Clear | Cloudy | Rain | Thunderstorm | Fog | HeatWave
--   /time 0-24
--   /wanted 0-5          set your wanted level
--   /gun <weaponId>      temporary weapon for this session (Bat, Pistol, SMG, Shotgun, Rifle, Marksman)
--   /heal                full health
--   /help                list commands

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WeaponData = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("WeaponData"))
local RemoteService = require(script.Parent:WaitForChild("RemoteService"))
local WantedService = require(script.Parent:WaitForChild("WantedService"))
local WeaponService = require(script.Parent:WaitForChild("WeaponService"))
local InteriorService = require(script.Parent:WaitForChild("InteriorService"))
local WeatherService = require(script.Parent:WaitForChild("WeatherService"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local infrastructure = script.Parent.Parent:WaitForChild("Infrastructure")
local Diagnostics = require(infrastructure:WaitForChild("Diagnostics"))

local INTERIOR_TYPES = { mart = "Mart", diner = "Diner", bank = "Bank", gunstore = "GunStore", gunshop = "GunStore", lounge = "Lounge", realty = "Realty", barber = "Barber", boutique = "Boutique", spa = "Spa", laundromat = "Laundromat", autoshop = "AutoShop", gym = "Gym", hotel = "Hotel", cinema = "Cinema", arcade = "Arcade", taqueria = "Taqueria", tacos = "Taqueria", bbq = "BBQ", pizza = "Pizzeria", pizzeria = "Pizzeria", burger = "BurgerJoint", wok = "Wok", cafe = "Cafe", coffee = "Cafe" }

local DevService = {}

local PLACES = {
	reunion = Vector3.new(-340, 5, -150),
	banktower = Vector3.new(170, 5, -122),
	stadium = Vector3.new(776, 5, 0),
	park = Vector3.new(780, 5, 170),
	wheel = Vector3.new(860, 5, 143),
	plaza = Vector3.new(0, 5, 30),
	dealership = Vector3.new(38, 5, 55),
	southside = Vector3.new(-170, 5, 430),
	skytower = Vector3.new(-170, 5, 112),
}
-- Towns: /tp plano | irving | mesquite | arlington (lands on the main street)
do
	local TownData = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("TownData"))
	for _, town in TownData.Towns do
		PLACES[string.lower(town.Id)] = TownData.ToWorld(town, 0, 5, -60)
	end
	PLACES.dome = TownData.Dome.Center + Vector3.new(-230, 5, 0)
	PLACES.lake = TownData.Lake.Center + Vector3.new(0, 14, TownData.Lake.Radius + 10)
	PLACES.ridge = TownData.Hill.Center + Vector3.new(190, 8, 190)
	PLACES.loop = Vector3.new(85, 5, -1150)
	PLACES.mill = TownData.Mill.Center + Vector3.new(130, 5, 0)
	PLACES.drivein = TownData.DriveIn.Center + Vector3.new(0, 5, 40)
	PLACES.truckstop = TownData.TravelStop(TownData.Get("Mesquite")) + Vector3.new(0, 5, 0)
	PLACES.civic = TownData.ToWorld(TownData.Get("Plano"), 178, 5, -45)
	PLACES.river = Vector3.new(-510, 5, -85)
end

local function say(player, text)
	RemoteService:FireClient(player, "Notify", "[DEV] " .. text)
end

local function nearestFighter(origin, faction)
	local folder = workspace:FindFirstChild("Fighters")
	local best, bestDistance = nil, math.huge
	for _, model in (folder and folder:GetChildren() or {}) do
		local root = model:FindFirstChild("HumanoidRootPart")
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		if root and humanoid and humanoid.Health > 0 and model:GetAttribute("Faction") == faction then
			local distance = (root.Position - origin).Magnitude
			if distance < bestDistance then
				best, bestDistance = root, distance
			end
		end
	end
	return best
end

local function nearestRobSpot(origin)
	local map = workspace:FindFirstChild("Map")
	local best, bestDistance = nil, math.huge
	for _, prompt in (map and map:GetDescendants() or {}) do
		if prompt:IsA("ProximityPrompt") and prompt.ActionText == "Rob Register" then
			local distance = (prompt.Parent.Position - origin).Magnitude
			if distance < bestDistance then
				best, bestDistance = prompt.Parent, distance
			end
		end
	end
	return best
end

local function teleport(player, position)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.SeatPart then
		-- Get out of any seat first, or the seat (a car, a ride) comes along for the trip
		local weld = humanoid.SeatPart:FindFirstChild("SeatWeld")
		if weld then
			weld:Destroy()
		end
		humanoid.Sit = false
		task.wait(0.1)
	end
	if character then
		character:PivotTo(CFrame.new(position))
	end
end

local function findWeapon(name)
	name = string.lower(name or "")
	for _, weapon in WeaponData.List do
		if string.lower(weapon.Id) == name or string.find(string.lower(weapon.Name), name, 1, true) then
			return weapon
		end
	end
	return nil
end

local function handle(player, message)
	local command, argument = string.match(string.lower(message), "^/(%a+)%s*(%S*)")
	if not command then
		return
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local here = if root then root.Position else Vector3.zero

	if command == "help" then
		say(player, "/tp plaza|southside|crew|rob|cop|mart|diner|bank|gunstore|lounge  /in <store>  /weather <type>  /time <hour>  /wanted 0-5  /gun name  /heal")
	elseif command == "tp" then
		if argument == "ranch" and workspace:GetAttribute("RanchSpot") then
			PLACES.ranch = workspace:GetAttribute("RanchSpot")
		end
		if PLACES[argument] then
			teleport(player, PLACES[argument])
		elseif INTERIOR_TYPES[argument] then
			local door = InteriorService:FindDoor(INTERIOR_TYPES[argument], here)
			if not door then
				return say(player, "No door of that kind in the city.")
			end
			local out = Vector3.new(door:GetAttribute("OutX") or 0, 0, door:GetAttribute("OutZ") or 1)
			teleport(player, door.Position + out * 7 + Vector3.new(0, 1, 0))
		elseif argument == "crew" or argument == "cop" then
			local target = nearestFighter(here, if argument == "crew" then "Crew" else "Police")
			if not target then
				return say(player, "None spawned right now. Try /tp southside first.")
			end
			teleport(player, target.Position + target.CFrame.LookVector * 18 + Vector3.new(0, 3, 0))
		elseif argument == "rob" then
			local spot = nearestRobSpot(here)
			if not spot then
				return say(player, "No robbery spots found.")
			end
			teleport(player, spot.Position + spot.CFrame.LookVector * 5 + Vector3.new(0, 2, 0))
		else
			return say(player, "Unknown place. Try: gunshop, plaza, dealership, southside, crew, rob, cop")
		end
		say(player, "Teleported to " .. argument)
	elseif command == "wanted" then
		local stars = math.clamp(tonumber(argument) or 0, 0, 5)
		player:SetAttribute("DevWanted", stars > 0 or nil) -- test arrests won't fine your save
		local current = WantedService:GetStars(player)
		if stars > current then
			WantedService:AddHeat(player, stars - current, "Dev command")
		else
			WantedService:Clear(player)
			if stars > 0 then
				WantedService:AddHeat(player, stars, "Dev command")
			end
		end
		say(player, "Wanted level set to " .. stars)
	elseif command == "gun" then
		local weapon = findWeapon(argument)
		if not weapon then
			return say(player, "Unknown weapon.")
		end
		WeaponService:GiveTemporary(player, weapon.Id)
		say(player, "Gave a temporary " .. weapon.Name .. " (not saved)")
	elseif command == "in" then
		if not INTERIOR_TYPES[argument] then
			return say(player, "Try: /in mart, diner, bank, gunstore, lounge")
		end
		InteriorService:EnterType(player, INTERIOR_TYPES[argument])
	elseif command == "weather" then
		local names = { clear = "Clear", cloudy = "Cloudy", rain = "Rain", thunderstorm = "Thunderstorm", storm = "Thunderstorm", fog = "Fog", heatwave = "HeatWave", heat = "HeatWave" }
		if not WeatherService:Set(names[argument] or "") then
			return say(player, "Try: clear, cloudy, rain, storm, fog, heat")
		end
	elseif command == "time" then
		local hour = tonumber(argument)
		if hour then
			game:GetService("Lighting").ClockTime = math.clamp(hour, 0, 23.99)
		end
	elseif command == "tycoonpreview" then
		-- Shows every empire upgrade and staff member on your plot (look only: nothing is saved or bought)
		local BusinessService = require(script.Parent:WaitForChild("BusinessService"))
		if BusinessService:Preview(player) then
			say(player, "Preview built on your plot. It disappears when you leave. Nothing was bought.")
		else
			say(player, "No plot yet.")
		end
	elseif command == "xray" then
		-- Hide the ceiling of the home you're standing in, to see the floor plan from above
		local homes = workspace:FindFirstChild("Homes")
		local model = homes and homes:FindFirstChild(player.Name .. "_Home")
		if model then
			for _, part in model:GetDescendants() do
				if part:IsA("BasePart") and (part.Name == "Ceiling" or part.Name == "CeilingLight" or part.Name == "Crystal" or part.Name == "ChandelierChain" or part.Name == "ChandelierGlow" or part.Name == "Pendant" or part.Name == "RoomName" or part.Name == "LogBeam" or part.Name == "WallBackTop") then
					part.Transparency = 1
					part.CastShadow = false
				end
			end
			say(player, "Ceiling hidden (until you rebuild the home).")
		end
	elseif command == "viewhome" then
		local HomeService = require(script.Parent:WaitForChild("HomeService"))
		local HomeData = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("HomeData"))
		local found
		for _, home in HomeData.Homes do
			if string.lower(home.Id) == string.lower(argument or "") then
				found = home.Id
			end
		end
		local _, message = HomeService:Preview(player, found or "")
		say(player, message or "Try: /viewhome trailer|studio|house|ranch|loft|villa|mansion|penthouse")
	elseif command == "home" then
		local HomeService = require(script.Parent:WaitForChild("HomeService"))
		local _, message = HomeService:GoHome(player)
		say(player, message or "")
	elseif command == "diagnostics" then
		local items = {}
		for name, value in Diagnostics.snapshot() do
			table.insert(items, string.format("%s=%d", name, value))
		end
		table.sort(items)
		print("[Diagnostics] " .. table.concat(items, " "))
		say(player, "Server diagnostics written to Studio Output.")
	elseif command == "heal" then
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.Health = humanoid.MaxHealth
		end
	end
end

function DevService:Init() end

function DevService:Start()
	if not RunService:IsStudio() or DataService:GetEnvironment() ~= "Development" then
		return -- never active in the real game
	end
	local function hook(player)
		player.Chatted:Connect(function(message)
			local ok, err = pcall(handle, player, message)
			if not ok then
				warn("[DevService] " .. tostring(err))
			end
		end)
	end
	for _, player in Players:GetPlayers() do
		hook(player)
	end
	Players.PlayerAdded:Connect(hook)
	print("[DevService] Studio test commands on (type /help in chat)")
end

return DevService
