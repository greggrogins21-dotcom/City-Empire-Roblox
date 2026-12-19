-- HeistService
-- Location: ServerScriptService > Services > HeistService (ModuleScript)
-- BANK HEISTS. Every bank in Dallas and the towns leads into the bank interior, where the big
-- vault sits behind the tellers. Hold F for 10 seconds to crack it (level 8+). The alarm goes
-- off (3 wanted stars) and the door swings open: four carts of cash roll out, only for you.
-- Grab them (each grab adds heat) and get out. Each player can pull one heist every 10 minutes
-- (saved, so rejoining doesn't reset it). Busted = you lose some of the cash you're carrying.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Format = require(Shared:WaitForChild("Format"))
local RemoteService = require(script.Parent:WaitForChild("RemoteService"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local EconomyService = require(script.Parent:WaitForChild("EconomyService"))
local ProgressionService = require(script.Parent:WaitForChild("ProgressionService"))
local WantedService = require(script.Parent:WaitForChild("WantedService"))
local GameEvents = require(script.Parent:WaitForChild("GameEvents"))

local HeistService = {}

local REQUIRED_LEVEL = 8
local COOLDOWN = 600 -- seconds between heists, per player
local OPEN_TIME = 45 -- how long the vault stays open
local CARTS = 4

local active = {} -- [player] = { Carts = { parts }, Ends = os.clock() }
local vaultParts = {} -- door + spokes, with their closed CFrames
local vaultOpenUntil = 0

local function notify(player, message)
	RemoteService:FireClient(player, "Notify", message)
end

local function closeVault()
	for p, closed in vaultParts do
		p.CFrame = closed
	end
end

local function openVault()
	vaultOpenUntil = os.clock() + OPEN_TIME
	for p, closed in vaultParts do
		-- The door swings aside
		p.CFrame = closed + Vector3.new(-12, 0, -1.5)
	end
	task.delay(OPEN_TIME + 0.5, function()
		if os.clock() >= vaultOpenUntil then
			closeVault()
		end
	end)
end

local function clearHeist(player)
	local heist = active[player]
	if heist then
		for _, cart in heist.Carts do
			if cart.Parent then
				cart:Destroy()
			end
		end
		active[player] = nil
	end
end

local function grab(player, cart, value)
	local heist = active[player]
	if not heist or not cart.Parent then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or (root.Position - cart.Position).Magnitude > 12 then
		return
	end
	cart:Destroy()
	EconomyService:AddCash(player, value, "Bank heist")
	ProgressionService:AddXP(player, 150, "Bank heist")
	WantedService:AddHeat(player, 1, "Bank security is closing in!")
	heist.Grabbed += 1
	if heist.Grabbed >= CARTS then
		notify(player, string.format("You cleaned out the vault: +%s! Now GET OUT and lose the cops!", Format.Money(value)))
		GameEvents.Fire(player, "HeistClean")
		clearHeist(player)
	else
		notify(player, string.format("+%s  (%d/%d carts)", Format.Money(value), heist.Grabbed, CARTS))
	end
end

local function startHeist(player, vault)
	local data = DataService:GetData(player)
	if not data or player:GetAttribute("Interior") ~= "Bank" then
		return
	end
	if data.Level < REQUIRED_LEVEL then
		notify(player, "You need to be level " .. REQUIRED_LEVEL .. " to crack a bank vault.")
		return
	end
	data.Stats = data.Stats or {}
	local wait = (tonumber(data.Stats.LastHeist) or 0) + COOLDOWN - os.time()
	if wait > 0 then
		notify(player, string.format("The bank is on high alert. Lie low for %d more minute(s).", math.ceil(wait / 60)))
		return
	end
	if active[player] then
		return
	end
	data.Stats.LastHeist = os.time()
	data.Stats.Heists = (data.Stats.Heists or 0) + 1
	openVault()
	WantedService:AddHeat(player, 3, "The vault alarm is screaming!")
	GameEvents.Fire(player, "BankHeist")
	ProgressionService:AddXP(player, 600, "Cracked a vault")
	notify(player, "VAULT CRACKED! Grab the cash carts before security arrives!")

	-- Cash carts roll out in front of the vault (only you can grab them)
	local heist = { Carts = {}, Grabbed = 0 }
	active[player] = heist
	local folder = vault.Parent
	local floorY = vault.Position.Y - 9
	local value = math.floor((1800 + data.Level * 180) * (0.85 + math.random() * 0.3))
	for k = 1, CARTS do
		local x = (k - (CARTS + 1) / 2) * 5
		local cart = Instance.new("Part")
		cart.Name = "CashCart"
		cart.Anchored = true
		cart.Size = Vector3.new(3, 1.6, 2.2)
		cart.CFrame = CFrame.new(vault.Position.X + x, floorY + 1.6, vault.Position.Z - 6)
		cart.Color = Color3.fromRGB(150, 150, 158)
		cart.Material = Enum.Material.DiamondPlate
		cart.Parent = folder
		local cash = Instance.new("Part")
		cash.Name = "CashPile"
		cash.Anchored = true
		cash.CanCollide = false
		cash.Size = Vector3.new(2.6, 1.2, 1.8)
		cash.CFrame = cart.CFrame * CFrame.new(0, 1.4, 0)
		cash.Color = Color3.fromRGB(90, 170, 80)
		cash.Material = Enum.Material.SmoothPlastic
		cash.Parent = cart
		local sparkle = Instance.new("Sparkles")
		sparkle.SparkleColor = Color3.fromRGB(120, 255, 140)
		sparkle.Parent = cash
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Grab Cash"
		prompt.ObjectText = Format.Money(value)
		prompt.HoldDuration = 1.5
		prompt.MaxActivationDistance = 8
		prompt.RequiresLineOfSight = false
		prompt.Parent = cart
		prompt.Triggered:Connect(function(who)
			if who == player then
				grab(player, cart, value)
			else
				notify(who, "That's not your heist!")
			end
		end)
		table.insert(heist.Carts, cart)
	end
	task.delay(OPEN_TIME, function()
		if active[player] == heist then
			notify(player, "The vault slammed shut!")
			clearHeist(player)
		end
	end)
end

function HeistService:Init() end

function HeistService:Start()
	task.spawn(function()
		local interiors = workspace:WaitForChild("Interiors", 30)
		local bank = interiors and interiors:WaitForChild("Bank", 30)
		local vault = bank and bank:FindFirstChild("VaultDoor")
		local prompt = vault and vault:FindFirstChild("VaultPrompt")
		if not prompt then
			warn("[HeistService] No bank vault found")
			return
		end
		vaultParts[vault] = vault.CFrame
		for _, p in bank:GetChildren() do
			if p:IsA("BasePart") and p.Name == "VaultSpoke" then
				vaultParts[p] = p.CFrame
			end
		end
		prompt.Triggered:Connect(function(player)
			startHeist(player, vault)
		end)
		print("[HeistService] Bank vault ready for heists")
	end)
	-- Busted with stolen cash on you: the police keep part of it (WantedService already fines you)
	Players.PlayerRemoving:Connect(clearHeist)
	GameEvents.Connect(function(player, eventName)
		if eventName == "Busted" then
			clearHeist(player)
		end
	end)
end

return HeistService
