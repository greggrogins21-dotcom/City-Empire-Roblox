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
local HomeData = require(Shared:WaitForChild("HomeData"))
local infrastructure = script.Parent.Parent:WaitForChild("Infrastructure")
local ReceiptGrant = require(infrastructure:WaitForChild("ReceiptGrant"))
local Diagnostics = require(infrastructure:WaitForChild("Diagnostics"))

local StoreService = {}

local function notify(player, message)
	RemoteService:FireClient(player, "Notify", message)
end

local function processReceipt(receipt)
	local pending = Enum.ProductPurchaseDecision.NotProcessedYet
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	local data = player and DataService:GetData(player)
	local id = receipt.PurchaseId
	if not data or type(id) ~= "string" or id == "" then
		Diagnostics.increment("store.pending.profile")
		return pending
	end

	local product = ShopData.ProductById(receipt.ProductId)
	local rewards = product and product.Rewards
	local code, cash = ReceiptGrant.stage(data, id, receipt.ProductId, product,
		rewards ~= nil and rewards.Vehicle ~= nil and VehicleData.Get(rewards.Vehicle) ~= nil,
		rewards ~= nil and rewards.Unlock ~= nil and HomeData.GetHome(rewards.Unlock) ~= nil,
		function(amount)
			return EconomyService:ExchangeCash(player, 0, amount, id, "receipt")
		end)
	if code ~= "recorded" and code ~= "staged" then
		Diagnostics.increment("store.pending." .. code)
		warn(string.format("[StoreService] user=%d product=%d receipt=%s code=%s",
			player.UserId, receipt.ProductId, id, code))
		return pending
	end

	-- A concurrent retry can see a staged receipt. Both paths require a confirmed save.
	if not DataService:Flush(player) then
		Diagnostics.increment("store.pending.persistence")
		return pending
	end
	if product and product.OneTime then
		player:SetAttribute("Bought_" .. product.Key, true)
	end
	if code == "staged" and product then
		local message = "Purchase confirmed: " .. product.Name
		if cash and cash > 0 then
			message ..= " (" .. Format.Money(cash) .. ")"
		end
		notify(player, message)
	end
	Diagnostics.increment("store.confirmed")
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

-- Checks every game pass the player owns and sets attributes like DoubleCash = true
local function refreshPasses(player)
	for _, pass in ShopData.Passes do
		if pass.PassId ~= 0 then
			local ok, owns = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, pass.PassId)
			if ok and player.Parent == Players then
				player:SetAttribute(pass.Key, owns)
			end
		end
	end
end

----------------------------------------------------------------------
-- Lifecycle (called by ServerMain)
----------------------------------------------------------------------
function StoreService:Init() end

function StoreService:Start()
	if DataService:GetEnvironment() ~= "Production" then
		MarketplaceService.ProcessReceipt = function()
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		return
	end
	MarketplaceService.ProcessReceipt = processReceipt
	DataService:OnPlayerLoaded(function(player, data)
		for _, product in ShopData.Products do
			if product.OneTime then
				local key = "Bought_" .. product.Key
				player:SetAttribute(key, data.Unlocks[key] == true)
			end
		end
	end)

	Players.PlayerAdded:Connect(refreshPasses)
	for _, player in Players:GetPlayers() do
		task.spawn(refreshPasses, player)
	end

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		if not purchased then
			return
		end
		for _, pass in ShopData.Passes do
			if pass.PassId ~= 0 and pass.PassId == passId then
				refreshPasses(player)
				return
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
