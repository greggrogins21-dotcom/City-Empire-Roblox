local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Format = require(Shared:WaitForChild("Format"))
local RemoteService = require(script.Parent:WaitForChild("RemoteService"))
local DataService = require(script.Parent:WaitForChild("DataService"))

local infrastructure = script.Parent.Parent:WaitForChild("Infrastructure")
local Money = require(infrastructure:WaitForChild("Money"))
local Diagnostics = require(infrastructure:WaitForChild("Diagnostics"))

local EconomyService = {}
local LIMIT = Config.Economy.MaxMoney

-- Sends the latest balances to the player's screen and the player list
local function pushMoney(player, data)
	local leaderstats = player:FindFirstChild("leaderstats")
	local cashValue = leaderstats and leaderstats:FindFirstChild("Cash")
	if cashValue then
		cashValue.Value = data.Cash
	end
	RemoteService:FireClient(player, "MoneyChanged", data.Cash, data.Bank)
end

function EconomyService:GetCash(player)
	local data = DataService:GetData(player)
	return if data then data.Cash else 0
end

function EconomyService:GetBank(player)
	local data = DataService:GetData(player)
	return if data then data.Bank else 0
end

local function record(player, category, reason, cashDelta, bankDelta)
	local metric = "economy." .. category
	Diagnostics.increment(metric .. ".operations")
	Diagnostics.increment(metric .. ".cash_delta", cashDelta)
	Diagnostics.increment(metric .. ".bank_delta", bankDelta)
	print(string.format("[EconomyService] user=%d category=%s reason=%q cash_delta=%d bank_delta=%d",
		player.UserId, category, reason, cashDelta, bankDelta))
end

function EconomyService:Sync(player)
	local data = DataService:GetData(player)
	if data then
		pushMoney(player, data)
	end
end

-- Checks the debit before applying any payout, then applies both amounts together.
function EconomyService:ExchangeCash(player, debit, credit, reason, category)
	local data = DataService:GetData(player)
	if not data then
		return false, "profile_unavailable"
	end
	local ok, code = Money.cash(data, debit, credit, LIMIT)
	if ok then
		record(player, category, reason or category, credit - debit, 0)
		task.defer(self.Sync, self, player)
	else
		Diagnostics.increment("economy.rejected." .. code)
	end
	return ok, code
end

function EconomyService:AddCash(player, amount, reason)
	local value = Money.amount(amount, LIMIT)
	if not value then
		return false, "invalid_amount"
	end
	return self:ExchangeCash(player, 0, value, reason, "credit")
end

function EconomyService:RemoveCash(player, amount, reason)
	local value = Money.amount(amount, LIMIT)
	if not value then
		return false, "invalid_amount"
	end
	return self:ExchangeCash(player, value, 0, reason, "debit")
end

local function transfer(player, amount, deposit)
	local data = DataService:GetData(player)
	if not data then
		return false, "Your save hasn't loaded yet."
	end
	local ok, code = Money.transfer(data, amount, deposit, LIMIT)
	if not ok then
		Diagnostics.increment("economy.rejected." .. code)
		if code == "balance_limit" then
			return false, if deposit then "Your bank balance would exceed its limit." else "Your cash balance would exceed its limit."
		elseif code == "insufficient_funds" then
			return false, if deposit then "You don't have that much cash." else "You don't have that much in the bank."
		end
		return false, "Enter a valid whole amount."
	end
	local cashDelta = if deposit then -amount else amount
	record(player, if deposit then "deposit" else "withdrawal", "ATM", cashDelta, -cashDelta)
	task.defer(EconomyService.Sync, EconomyService, player)
	return true, (if deposit then "Deposited " else "Withdrew ") .. Format.Money(amount)
end

function EconomyService:Deposit(player, amount)
	return transfer(player, amount, true)
end

function EconomyService:Withdraw(player, amount)
	return transfer(player, amount, false)
end

----------------------------------------------------------------------
-- Lifecycle (called by ServerMain)
----------------------------------------------------------------------
function EconomyService:Init() end

function EconomyService:Start()
	RemoteService:OnClientReady(function(player)
		self:Sync(player)
	end)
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
