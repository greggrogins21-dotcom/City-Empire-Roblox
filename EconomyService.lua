-- EconomyService
-- Location: ServerScriptService > Services > EconomyService (ModuleScript)
-- The ONLY code allowed to change a player's Cash or Bank.
-- Every change is validated, logged with a reason, and sent to the player's screen.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Format = require(Shared:WaitForChild("Format"))
local RemoteService = require(script.Parent:WaitForChild("RemoteService"))
local DataService = require(script.Parent:WaitForChild("DataService"))

local EconomyService = {}

-- Makes sure an amount is a real, positive whole number.
-- Returns the cleaned number, or nil if it's not acceptable.
-- (Exploiters may send things like -500, 0/0 (NaN), or huge numbers.)
function EconomyService.CleanAmount(amount)
	if typeof(amount) ~= "number" then
		return nil
	end
	if amount ~= amount or amount == math.huge or amount == -math.huge then
		return nil -- NaN or infinity
	end
	amount = math.floor(amount)
	if amount <= 0 or amount > Config.Economy.MaxMoney then
		return nil
	end
	return amount
end

local cleanAmount = EconomyService.CleanAmount

-- Sends the latest balances to the player's screen and the player list
local function pushMoney(player, data)
	local leaderstats = player:FindFirstChild("leaderstats")
	local cashValue = leaderstats and leaderstats:FindFirstChild("Cash")
	if cashValue then
		cashValue.Value = data.Cash
	end
	RemoteService:FireClient(player, "MoneyChanged", data.Cash, data.Bank)
end

local function log(player, change, reason)
	print(string.format("[EconomyService] %s %s (%s)", player.Name, change, reason or "no reason"))
end

----------------------------------------------------------------------
-- Public API (server only)
----------------------------------------------------------------------
function EconomyService:GetCash(player)
	local data = DataService:GetData(player)
	return if data then data.Cash else 0
end

function EconomyService:GetBank(player)
	local data = DataService:GetData(player)
	return if data then data.Bank else 0
end

-- Gives a player cash. reason is a short label like "Salary" for the log.
function EconomyService:AddCash(player, amount, reason)
	local data = DataService:GetData(player)
	amount = cleanAmount(amount)
	if not data or not amount then
		return false
	end
	data.Cash = math.min(data.Cash + amount, Config.Economy.MaxMoney)
	data.Stats.TotalEarned += amount
	log(player, "+" .. Format.Money(amount), reason)
	pushMoney(player, data)
	return true
end

-- Takes cash from a player. Fails (returns false) if they can't afford it.
function EconomyService:RemoveCash(player, amount, reason)
	local data = DataService:GetData(player)
	amount = cleanAmount(amount)
	if not data or not amount or data.Cash < amount then
		return false
	end
	data.Cash -= amount
	log(player, "-" .. Format.Money(amount), reason)
	pushMoney(player, data)
	return true
end

-- Moves money from Cash to Bank. Returns (success, message for the player).
function EconomyService:Deposit(player, amount)
	local data = DataService:GetData(player)
	amount = cleanAmount(amount)
	if not data then
		return false, "Your save hasn't loaded yet."
	end
	if not amount then
		return false, "Enter a valid amount."
	end
	if data.Cash < amount then
		return false, "You don't have that much cash."
	end
	if data.Bank + amount > Config.Economy.MaxMoney then
		return false, "Your bank balance would exceed the limit."
	end
	data.Cash -= amount
	data.Bank = math.min(data.Bank + amount, Config.Economy.MaxMoney)
	log(player, "deposited " .. Format.Money(amount), "ATM")
	pushMoney(player, data)
	return true, "Deposited " .. Format.Money(amount)
end

-- Moves money from Bank to Cash. Returns (success, message for the player).
function EconomyService:Withdraw(player, amount)
	local data = DataService:GetData(player)
	amount = cleanAmount(amount)
	if not data then
		return false, "Your save hasn't loaded yet."
	end
	if not amount then
		return false, "Enter a valid amount."
	end
	if data.Bank < amount then
		return false, "You don't have that much in the bank."
	end
	if data.Cash + amount > Config.Economy.MaxMoney then
		return false, "Your cash balance would exceed the limit."
	end
	data.Bank -= amount
	data.Cash = math.min(data.Cash + amount, Config.Economy.MaxMoney)
	log(player, "withdrew " .. Format.Money(amount), "ATM")
	pushMoney(player, data)
	return true, "Withdrew " .. Format.Money(amount)
end

----------------------------------------------------------------------
-- Lifecycle (called by ServerMain)
----------------------------------------------------------------------
function EconomyService:Init() end

function EconomyService:Start()
	-- When a player's save loads: create the player-list "Cash" stat and show their money
	DataService:OnPlayerLoaded(function(player, data)
		local leaderstats = Instance.new("Folder")
		leaderstats.Name = "leaderstats"
		local cashValue = Instance.new("IntValue")
		cashValue.Name = "Cash"
		cashValue.Value = data.Cash
		cashValue.Parent = leaderstats
		leaderstats.Parent = player

		pushMoney(player, data)
	end)

	-- Unemployment benefit: a small income for players without a job (jobs come in a later stage)
	task.spawn(function()
		while true do
			task.wait(Config.Economy.BenefitInterval)
			for _, player in Players:GetPlayers() do
				local data = DataService:GetData(player)
				if data and data.Job == "" then
					self:AddCash(player, Config.Economy.BenefitAmount, "Unemployment benefit")
				end
			end
		end
	end)
end

return EconomyService
