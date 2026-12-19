-- WantedService
-- Location: ServerScriptService > Services > WantedService (ModuleScript)
-- Crime and the law: robbing store registers, the 0-5 star wanted level, Dallas police
-- officers who chase, shoot (2+ stars) and arrest you, plus BUSTED / WASTED penalties.
-- Wanted levels only last for the session (they're not saved).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Format = require(Shared:WaitForChild("Format"))
local CityLayout = require(Shared:WaitForChild("CityLayout"))
local TownData = require(Shared:WaitForChild("TownData"))
local InteriorData = require(Shared:WaitForChild("InteriorData"))
local RemoteService = require(script.Parent:WaitForChild("RemoteService"))
local GameEvents = require(script.Parent:WaitForChild("GameEvents"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local EconomyService = require(script.Parent:WaitForChild("EconomyService"))
local ProgressionService = require(script.Parent:WaitForChild("ProgressionService"))
local WeaponService = require(script.Parent:WaitForChild("WeaponService"))
local CombatUtil = require(script.Parent:WaitForChild("CombatUtil"))

local WantedService = {}

local MAX_STARS = 5
local DECAY_DELAY = 25 -- seconds without crime before stars start dropping
local DECAY_STEP = 12 -- seconds per star dropped
local MAX_COPS = 16
local ARREST_TIME = 1.5
local JAIL_SPOT = Vector3.new(0, 4, 75) -- just south of City Hall Plaza
local ROB_COOLDOWN = 300
local PUBLIC_DISTRICTS = { Downtown = true, Plaza = true, Uptown = true, DeepEllum = true, Highland = true, EmpireRow = true, Plano = true, Irving = true, Mesquite = true, Arlington = true }

local wanted = {} -- [player] = { Stars, LastCrime, LastDecay }
local cops = {} -- [model] = { Humanoid, Root, Target, LastShot, ArrestTimer }

local COP_LOOK = {
	Skin = Color3.fromRGB(198, 134, 86),
	Shirt = Color3.fromRGB(25, 40, 80),
	Pants = Color3.fromRGB(20, 25, 45),
	Outfit = { Hat = "Cap", HatColor = Color3.fromRGB(20, 25, 45), Glasses = true },
}
local COP_SKINS = {
	Color3.fromRGB(255, 224, 189), Color3.fromRGB(224, 172, 105), Color3.fromRGB(141, 85, 36), Color3.fromRGB(92, 60, 40),
}

local function notify(player, message)
	RemoteService:FireClient(player, "Notify", message)
end

local function getWanted(player)
	wanted[player] = wanted[player] or { Stars = 0, LastCrime = 0, LastDecay = 0 }
	return wanted[player]
end

local function push(player)
	player:SetAttribute("WantedStars", getWanted(player).Stars) -- other services can check this
	RemoteService:FireClient(player, "WantedChanged", getWanted(player).Stars)
end

local function rootOf(player)
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart")
end

local function removeCop(model)
	cops[model] = nil
	model:Destroy()
end

local function clearCopsFor(player)
	for model, cop in cops do
		if cop.Target == player then
			removeCop(model)
		end
	end
end

-- Raise a player's wanted level
function WantedService:AddHeat(player, stars, reason)
	local w = getWanted(player)
	local before = w.Stars
	w.Stars = math.clamp(w.Stars + stars, 0, MAX_STARS)
	w.LastCrime = os.clock()
	if w.Stars ~= before then
		push(player)
		if before == 0 then
			notify(player, "WANTED! " .. (reason or "The police are after you.") .. " Lose them!")
		end
	end
end

-- Wipe the wanted level and send the cops home
function WantedService:Clear(player)
	local w = getWanted(player)
	w.Stars = 0
	clearCopsFor(player)
	push(player)
end

function WantedService:GetStars(player)
	return getWanted(player).Stars
end

-- Lose a cut of your cash (busted / wasted)
local function penalty(player, fraction, label)
	local data = DataService:GetData(player)
	if not data then
		return 0
	end
	-- Studio testing: a wanted level set with the /wanted dev command never costs real cash
	if player:GetAttribute("DevWanted") and game:GetService("RunService"):IsStudio() then
		player:SetAttribute("DevWanted", nil)
		return 0
	end
	local amount = math.floor(data.Cash * fraction)
	if amount > 0 then
		EconomyService:RemoveCash(player, amount, label)
	end
	return amount
end

local function bust(player)
	local w = getWanted(player)
	if w.Stars == 0 then
		return
	end
	local fine = penalty(player, 0.15, "Police fine")
	w.Stars = 0
	push(player)
	clearCopsFor(player)
	local character = player.Character
	if character then
		character:PivotTo(CFrame.new(JAIL_SPOT))
	end
	notify(player, "BUSTED! You paid " .. Format.Money(fine) .. " in fines and got released downtown.")
	GameEvents.Fire(player, "Busted")
end

----------------------------------------------------------------------
-- Police officers
----------------------------------------------------------------------
-- A road spot 90-140 studs from the player (cops arrive from down the street)
local function copSpawnPoint(position)
	-- Outside Dallas: cops come down the town's main street or the highway
	if math.abs(position.X) > 950 or math.abs(position.Z) > 950 then
		for _, town in TownData.Towns do
			local offset = position - town.Center
			local along = offset:Dot(town.Axis)
			local across = offset:Dot(town.Side)
			if math.abs(across) <= TownData.Radius and along >= -(town.Center.Magnitude - TownData.CityEdge) and along <= TownData.Radius then
				local z = along + (if math.random() < 0.5 then -1 else 1) * math.random(90, 130)
				z = math.clamp(z, -(town.Center.Magnitude - TownData.CityEdge) + 20, TownData.Radius - 20)
				return TownData.ToWorld(town, if math.random() < 0.5 then -6 else 6, 3, z)
			end
		end
		return position + Vector3.new(0, 3, 0) + Vector3.new(math.random(-1, 1), 0, 1).Unit * 100
	end
	local lines = CityLayout.RoadLines()
	for _ = 1, 12 do
		local angle = math.random() * math.pi * 2
		local distance = math.random(90, 140)
		local spot = position + Vector3.new(math.cos(angle) * distance, 0, math.sin(angle) * distance)
		-- snap to the nearest road line
		local bestX, bestZ = lines[1], lines[1]
		for _, line in lines do
			if math.abs(spot.X - line) < math.abs(spot.X - bestX) then
				bestX = line
			end
			if math.abs(spot.Z - line) < math.abs(spot.Z - bestZ) then
				bestZ = line
			end
		end
		if math.abs(spot.X - bestX) < math.abs(spot.Z - bestZ) then
			spot = Vector3.new(bestX, 3, spot.Z)
		else
			spot = Vector3.new(spot.X, 3, bestZ)
		end
		if math.abs(spot.X) < 950 and math.abs(spot.Z) < 950 then
			return spot
		end
	end
	return position + Vector3.new(100, 3, 0)
end

local function spawnCop(player)
	local root = rootOf(player)
	if not root then
		return
	end
	local look = table.clone(COP_LOOK)
	look.Skin = COP_SKINS[math.random(1, #COP_SKINS)]
	local model, humanoid, copRoot = CombatUtil.MakeFighter("Dallas PD Officer", look, 120)
	if not model then
		return
	end
	model:SetAttribute("Faction", "Police")
	humanoid.WalkSpeed = 19
	model:PivotTo(CFrame.new(copSpawnPoint(root.Position)))
	model.Parent = CombatUtil.FightersFolder()
	copRoot:SetNetworkOwner(nil)
	cops[model] = { Humanoid = humanoid, Root = copRoot, Target = player, LastShot = 0, ArrestTimer = 0 }
	humanoid.Died:Connect(function()
		cops[model] = nil
		task.delay(4, function()
			model:Destroy()
		end)
	end)
end

local function copThink(model, cop, deltaTime)
	local player = cop.Target
	local stars = if player.Parent then getWanted(player).Stars else 0
	local targetRoot = player.Parent and rootOf(player)
	if stars == 0 or not targetRoot then
		removeCop(model)
		return
	end
	local offset = targetRoot.Position - cop.Root.Position
	local distance = offset.Magnitude
	if distance > 500 then
		removeCop(model)
		return
	end
	cop.Humanoid:MoveTo(targetRoot.Position)

	-- Arrest: stay right next to the player
	if distance < 5 then
		cop.ArrestTimer += deltaTime
		if cop.ArrestTimer >= ARREST_TIME then
			bust(player)
			return
		end
	else
		cop.ArrestTimer = 0
	end

	-- 2+ stars: officers open fire
	local now = os.clock()
	if stars >= 2 and distance < 55 and now - cop.LastShot > 1.1 then
		local head = model:FindFirstChild("Head")
		if head and CombatUtil.HasLineOfSight(head.Position, targetRoot.Position, { model, player.Character }) then
			cop.LastShot = now
			CombatUtil.NpcShoot(model, player.Character, 4 + stars, 0.35 + stars * 0.05, Color3.fromRGB(120, 170, 255))
		end
	end

	-- Seeing the player keeps the heat on
	if distance < 70 then
		getWanted(player).LastCrime = math.max(getWanted(player).LastCrime, now - DECAY_DELAY + 3)
	end
end

----------------------------------------------------------------------
-- Robberies: hold F at a store's register
----------------------------------------------------------------------
-- Hooks a "Rob Register" prompt up to the robbery rules (used outside AND by InteriorService)
function WantedService:AttachRobbery(prompt, part)
	prompt.Triggered:Connect(function(player)
		local data = DataService:GetData(player)
		local root = rootOf(player)
		if not data or not root or (root.Position - part.Position).Magnitude > 16 then
			return
		end
		if data.Level < 2 then
			notify(player, "You need to be level 2 to pull a robbery.")
			return
		end
		prompt.Enabled = false
		task.delay(ROB_COOLDOWN, function()
			prompt.Enabled = true
		end)
		local cash = math.floor((350 + data.Level * 90) * (0.8 + math.random() * 0.4))
		local night = workspace:GetAttribute("Night") == true
		if night then
			cash = math.floor(cash * 1.25) -- fewer witnesses, fuller registers
		end
		EconomyService:AddCash(player, cash, "Store robbery")
		ProgressionService:AddXP(player, 40 + data.Level * 4, "Store robbery")
		data.Stats.Robberies = (data.Stats.Robberies or 0) + 1
		GameEvents.Fire(player, "Robbery")
		notify(player, "You cleaned out the register: +" .. Format.Money(cash) .. (if night then " (night bonus!)" else "!"))
		WantedService:AddHeat(player, 2, "The store hit the silent alarm.")
	end)
end

local function setupRobberies()
	local map = workspace:FindFirstChild("Map")
	if not map then
		return 0
	end
	local count = 0
	for _, part in map:GetDescendants() do
		if part:IsA("BasePart") and part.Name == "Storefront" then
			local district = CityLayout.GetDistrictAt(part.Position)
			local storeName = part:GetAttribute("StoreName")
			local hasInterior = storeName and InteriorData.TypeFor(storeName)
			-- Stores you can walk into get their register inside instead
			if not hasInterior and (district == "Southside" or district == "DeepEllum" or district == "Uptown" or district == "Downtown") then
				local prompt = Instance.new("ProximityPrompt")
				prompt.ActionText = "Rob Register"
				prompt.ObjectText = "Store"
				prompt.KeyboardKeyCode = Enum.KeyCode.F
				prompt.HoldDuration = 4
				prompt.MaxActivationDistance = 9
				prompt.RequiresLineOfSight = false
				prompt.Parent = part
				WantedService:AttachRobbery(prompt, part)
				count += 1
			end
		end
	end
	return count
end

----------------------------------------------------------------------
-- Lifecycle
----------------------------------------------------------------------
function WantedService:Init() end

function WantedService:Start()
	local robberySpots = setupRobberies()

	-- Hitting a police officer is a crime; gang fights sometimes draw the police
	WeaponService:OnHit(function(player, model, knockedOut)
		local faction = model:GetAttribute("Faction")
		if faction == "Police" then
			WantedService:AddHeat(player, if knockedOut then 1 else 0, "You attacked an officer.")
			getWanted(player).LastCrime = os.clock()
			if getWanted(player).Stars == 0 then
				WantedService:AddHeat(player, 1, "You attacked an officer.")
			end
		end
	end)

	-- Dying: lose some cash (more if you were wanted)
	local function onCharacter(player, character)
		local humanoid = character:WaitForChild("Humanoid", 10)
		if not humanoid then
			return
		end
		humanoid.Died:Connect(function()
			local w = getWanted(player)
			local lost
			if w.Stars > 0 then
				lost = penalty(player, 0.15, "Wasted")
				notify(player, "WASTED. The hospital and the lawyers cost you " .. Format.Money(lost) .. ".")
			else
				lost = penalty(player, 0.05, "Hospital bill")
				notify(player, "You got knocked out. Hospital bill: " .. Format.Money(lost) .. ".")
			end
			w.Stars = 0
			push(player)
			clearCopsFor(player)
		end)
	end
	local function onPlayer(player)
		player.CharacterAdded:Connect(function(character)
			onCharacter(player, character)
		end)
		if player.Character then
			task.spawn(onCharacter, player, player.Character)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		clearCopsFor(player)
		wanted[player] = nil
	end)

	-- Police brains (4 times a second)
	task.spawn(function()
		while true do
			local deltaTime = task.wait(0.25)
			for model, cop in cops do
				if model.Parent and cop.Humanoid.Health > 0 then
					copThink(model, cop, deltaTime)
				end
			end
		end
	end)

	-- Once a second: gunfire in public, sending more officers, and letting stars cool down
	task.spawn(function()
		while true do
			task.wait(1)
			local now = os.clock()
			local copCount = 0
			for _ in cops do
				copCount += 1
			end
			local weather = workspace:GetAttribute("Weather")
			for _, player in Players:GetPlayers() do
				local w = getWanted(player)
				local root = rootOf(player)
				if root and player:GetAttribute("Indoors") then
					-- Hiding inside: the cops wait outside and your wanted level doesn't fade
					if w.Stars > 0 then
						w.LastCrime = now
						clearCopsFor(player)
					end
				elseif root then
					local shotTime = player:GetAttribute("LastShotTime")
					if shotTime and now - shotTime < 1.2 and PUBLIC_DISTRICTS[CityLayout.GetDistrictAt(root.Position)] then
						if w.Stars == 0 then
							WantedService:AddHeat(player, 1, "Shots fired in public!")
						else
							w.LastCrime = now
						end
					end

					local mine = 0
					for _, cop in cops do
						if cop.Target == player then
							mine += 1
						end
					end
					-- Thunderstorms leave the police short-handed
					local wantedCops = if weather == "Thunderstorm" then math.ceil(w.Stars / 2) else w.Stars
					if w.Stars > 0 and mine < wantedCops and copCount < MAX_COPS then
						spawnCop(player)
						copCount += 1
					end

					-- Fog makes you much easier to lose
					local decayDelay = if weather == "Fog" then DECAY_DELAY * 0.5 else DECAY_DELAY
					if w.Stars > 0 and now - w.LastCrime > decayDelay and now - w.LastDecay > DECAY_STEP then
						w.LastDecay = now
						w.Stars -= 1
						push(player)
						if w.Stars == 0 then
							notify(player, "You lost the cops. Wanted level cleared.")
							GameEvents.Fire(player, "LostCops")
						end
					end
				end
			end
		end
	end)

	print(string.format("[WantedService] Ready: %d stores can be robbed", robberySpots))
end

return WantedService
