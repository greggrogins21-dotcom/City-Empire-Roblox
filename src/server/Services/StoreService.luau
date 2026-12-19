-- StoreService
-- Location: ServerScriptService > Services > StoreService (ModuleScript)
-- Handles Robux purchases safely:
--   * Developer Products go through ProcessReceipt. Each receipt is granted exactly once
--     (we remember receipt IDs in the player's save), and if the save isn't loaded yet we
--     tell Roblox "not yet" so it retries later. The player never loses a purchase.
--   * Game Passes are checked when the player joins and right after they buy one,
--     and shown as player attributes (DoubleCash, VIP) that other services read.
-- IMPORTANT: only ONE script in the whole game may set MarketplaceService.ProcessReceipt.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Format = require(Shared:WaitForChild("Format"))
local ShopData = require(Shared:WaitForChild("ShopData"))
local VehicleData = require(Shared:WaitForChild("VehicleData"))
local RemoteService = require(script.Parent:WaitForChild("RemoteService"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local EconomyService = require(script.Parent:WaitForChild("EconomyService"))
local VehicleService = require(script.Parent:WaitForChild("VehicleService"))

local StoreService = {}

local MAX_REMEMBERED_RECEIPTS = 100

local function notify(player, message)
	RemoteService:FireClient(player, "Notify", message)
end

-- Gives everything in a product's Rewards table. Returns a short description for the player.
local function grant(player, data, product)
	local rewards = product.Rewards
	local given = {}
	local bonusCash = 0

	if rewards.Vehicle then
		if VehicleService:GiveVehicle(player, rewards.Vehicle) then
			table.insert(given, VehicleData.Get(rewards.Vehicle).Name)
		else
			-- Already owned (e.g. bought the bundle twice): give its value as cash instead
			bonusCash += 50000
		end
	end
	if rewards.Unlock then
		data.Unlocks[rewards.Unlock] = true
		table.insert(given, rewards.Unlock .. " deed")
	end
	local cash = (rewards.Cash or 0) + bonusCash
	if cash > 0 then
		EconomyService:AddCash(player, cash, "Robux: " .. product.Name)
		table.insert(given, Format.Money(cash))
	end
	if product.OneTime then
		data.Unlocks["Bought_" .. product.Key] = true
	end
	return table.concat(given, " + ")
end

local function processReceipt(receipt)
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet -- Roblox will retry next time they join
	end
	local data = DataService:GetData(player)
	if not data then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	data.Unlocks.Receipts = data.Unlocks.Receipts or {}
	local receipts = data.Unlocks.Receipts
	if table.find(receipts, receipt.PurchaseId) then
		return Enum.ProductPurchaseDecision.PurchaseGranted -- already given earlier
	end

	local product = ShopData.ProductById(receipt.ProductId)
	if not product then
		warn("[StoreService] Unknown product id " .. tostring(receipt.ProductId) .. " - add it to ShopData")
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local ok, result = pcall(grant, player, data, product)
	if not ok then
		warn("[StoreService] Failed to grant " .. product.Key .. ": " .. tostring(result))
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	table.insert(receipts, receipt.PurchaseId)
	while #receipts > MAX_REMEMBERED_RECEIPTS do
		table.remove(receipts, 1)
	end
	print(string.format("[StoreService] %s bought %s (%s)", player.Name, product.Key, receipt.PurchaseId))
	notify(player, "Thank you! You got: " .. result)
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

-- Checks every game pass the player owns and sets attributes like DoubleCash = true
local function refreshPasses(player)
	for _, pass in ShopData.Passes do
		if pass.PassId ~= 0 then
			local ok, owns = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, pass.PassId)
			if ok and owns then
				player:SetAttribute(pass.Key, true)
			end
		end
	end
end

----------------------------------------------------------------------
-- Lifecycle (called by ServerMain)
----------------------------------------------------------------------
function StoreService:Init() end

function StoreService:Start()
	MarketplaceService.ProcessReceipt = processReceipt

	Players.PlayerAdded:Connect(refreshPasses)
	for _, player in Players:GetPlayers() do
		task.spawn(refreshPasses, player)
	end

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		if not purchased then
			return
		end
		for _, pass in ShopData.Passes do
			if pass.PassId == passId then
				player:SetAttribute(pass.Key, true)
				notify(player, "Thank you! " .. pass.Name .. " is now active.")
			end
		end
	end)

	local ready = 0
	for _, product in ShopData.Products do
		if product.ProductId ~= 0 then
			ready += 1
		end
	end
	print(string.format("[StoreService] Ready: %d/%d products set up", ready, #ShopData.Products))
end

return StoreService
