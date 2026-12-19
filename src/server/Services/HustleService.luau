-- HustleService
-- Location: ServerScriptService > Services > HustleService (ModuleScript)
-- The trade hustle (HustleData): traders around Dallas and the towns buy and sell hyped goods.
-- Walk up to a trader (green "$" over their head) and press E to trade. Everything is checked
-- here: that you're standing at that trader, your level, your cash and how much you can carry.
-- Selling "hot" goods can get you snitched on (wanted stars), and getting busted means the
-- police take your hot goods.
-- Saved in data.Hustle = { Items = { [itemId] = count }, Profit = lifetime money made }

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Format = require(Shared:WaitForChild("Format"))
local HustleData = require(Shared:WaitForChild("HustleData"))
local BusinessModels = require(Shared:WaitForChild("BusinessModels"))
local RemoteService = require(script.Parent:WaitForChild("RemoteService"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local EconomyService = require(script.Parent:WaitForChild("EconomyService"))
local ProgressionService = require(script.Parent:WaitForChild("ProgressionService"))
local WantedService = require(script.Parent:WaitForChild("WantedService"))
local GameEvents = require(script.Parent:WaitForChild("GameEvents"))

local HustleService = {}

local TRADE_DISTANCE = 14
local lastAction = {}

local function notify(player, message)
	RemoteService:FireClient(player, "Notify", message)
end

local function hustleOf(player)
	local data = DataService:GetData(player)
	if not data then
		return nil
	end
	data.Hustle = data.Hustle or {}
	data.Hustle.Items = data.Hustle.Items or {}
	data.Hustle.Profit = tonumber(data.Hustle.Profit) or 0
	data.Hustle.Paid = data.Hustle.Paid or {} -- average price paid per item (to show profit)
	return data.Hustle, data
end

local function carried(hustle)
	local total = 0
	for _, count in hustle.Items do
		total += count
	end
	return total
end

local function nearTrader(player, trader)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return root ~= nil and (root.Position - trader.Position).Magnitude <= TRADE_DISTANCE
end

-- Everything the trade screen needs for one trader
local function info(player, trader)
	local hustle, data = hustleOf(player)
	local now = os.time()
	local items = {}
	for _, id in HustleData.Order do
		local item = HustleData.Items[id]
		local best, bestPrice = HustleData.BestBuyer(id, now)
		table.insert(items, {
			Id = id,
			Have = hustle.Items[id] or 0,
			BuyPrice = HustleData.Price(trader.Id, id, "Sells", now),
			SellPrice = HustleData.Price(trader.Id, id, "Buys", now),
			Paid = hustle.Paid[id],
			Locked = data.Level < item.RequiredLevel,
			Tip = if best then string.format("%s pays %s", best.Where, Format.Money(bestPrice)) else nil,
		})
	end
	return {
		Trader = trader.Id,
		Items = items,
		Carrying = carried(hustle),
		Capacity = HustleData.Capacity(data.Level),
		Profit = hustle.Profit,
		NextChange = HustleData.PriceWindow - (now % HustleData.PriceWindow),
	}
end

local function buy(player, trader, itemId, amount)
	local hustle, data = hustleOf(player)
	local item = HustleData.Items[itemId]
	local price = HustleData.Price(trader.Id, itemId, "Sells")
	if not item or not price then
		return false, trader.Trader .. " doesn't sell that."
	end
	if data.Level < item.RequiredLevel then
		return false, string.format("%s unlocks at level %d.", item.Name, item.RequiredLevel)
	end
	local room = HustleData.Capacity(data.Level) - carried(hustle)
	amount = math.clamp(math.floor(tonumber(amount) or 1), 1, 100)
	amount = math.min(amount, room, math.floor(EconomyService:GetCash(player) / price))
	if room <= 0 then
		return false, "Your bag is full. Sell something first."
	end
	if amount <= 0 then
		return false, "You need " .. Format.Money(price) .. " cash for one " .. item.Unit .. "."
	end
	local cost = price * amount
	if not EconomyService:RemoveCash(player, cost, "Hustle: buy " .. item.Name) then
		return false, "Not enough cash."
	end
	-- Remember the average price paid so the screen can show profit
	local had = hustle.Items[itemId] or 0
	hustle.Paid[itemId] = math.floor(((hustle.Paid[itemId] or price) * had + cost) / (had + amount))
	hustle.Items[itemId] = had + amount
	GameEvents.Fire(player, "HustleBuy", amount)
	return true, string.format("Bought %d x %s for %s.", amount, item.Name, Format.Money(cost))
end

local function sell(player, trader, itemId)
	local hustle, data = hustleOf(player)
	local item = HustleData.Items[itemId]
	local price = HustleData.Price(trader.Id, itemId, "Buys")
	if not item or not price then
		return false, trader.Trader .. " isn't buying that."
	end
	local amount = hustle.Items[itemId] or 0
	if amount <= 0 then
		return false, "You don't have any " .. item.Name .. "."
	end
	local total = price * amount
	local profit = total - (hustle.Paid[itemId] or price) * amount
	if not EconomyService:AddCash(player, total, "Hustle: sell " .. item.Name) then
		return false, "Make room in your wallet before selling."
	end
	hustle.Items[itemId] = nil
	hustle.Paid[itemId] = nil
	ProgressionService:AddXP(player, math.clamp(math.floor(total / 60), 5, 800), "Hustle sale")
	if profit > 0 then
		hustle.Profit += profit
		GameEvents.Fire(player, "HustleProfit", profit)
	end
	GameEvents.Fire(player, "HustleSale")
	GameEvents.Fire(player, "Hustle_" .. itemId)
	data.Stats = data.Stats or {}
	data.Stats.Deals = (data.Stats.Deals or 0) + 1
	local message = string.format("Sold %d x %s for %s (%s%s profit).", amount, item.Name, Format.Money(total), if profit >= 0 then "+" else "-", Format.Money(math.abs(profit)))
	-- Hot goods: somebody might snitch
	if item.Heat > 0 and math.random() < item.Heat then
		task.delay(1.5, function()
			WantedService:AddHeat(player, if item.Heat >= 0.3 then 2 else 1, "Somebody snitched on the deal!")
		end)
	end
	return true, message
end

local function onAction(player, action, traderId, itemId, amount)
	if lastAction[player] and os.clock() - lastAction[player] < 0.35 then
		return false, "Slow down."
	end
	lastAction[player] = os.clock()
	local trader = type(traderId) == "string" and HustleData.GetTrader(traderId)
	if not trader then
		return false, "Unknown trader."
	end
	if not hustleOf(player) then
		return false, "Your save isn't loaded yet."
	end
	if not nearTrader(player, trader) then
		return false, "Walk up to " .. trader.Trader .. " to trade."
	end
	local ok, message = true, nil
	if action == "Buy" then
		ok, message = buy(player, trader, itemId, amount)
	elseif action == "Sell" then
		ok, message = sell(player, trader, itemId)
	elseif action ~= "Info" then
		return false, "Unknown action."
	end
	return ok, { Message = message, Info = info(player, trader) }
end

----------------------------------------------------------------------
-- Trader NPCs
----------------------------------------------------------------------
local LOOKS = {
	Depot = { Shirt = Color3.fromRGB(240, 140, 30), Pants = Color3.fromRGB(40, 50, 70), Hat = Color3.fromRGB(240, 140, 30) },
	Ellum = { Shirt = Color3.fromRGB(30, 30, 35), Pants = Color3.fromRGB(30, 30, 35), Hat = Color3.fromRGB(200, 40, 120) },
	Plano = { Shirt = Color3.fromRGB(200, 220, 240), Pants = Color3.fromRGB(200, 190, 160) },
	Irving = { Shirt = Color3.fromRGB(160, 40, 40), Pants = Color3.fromRGB(40, 40, 50), Hat = Color3.fromRGB(20, 20, 25) },
	Mesquite = { Shirt = Color3.fromRGB(150, 100, 60), Pants = Color3.fromRGB(50, 60, 90), Hat = Color3.fromRGB(150, 110, 70) },
	Arlington = { Shirt = Color3.fromRGB(40, 70, 160), Pants = Color3.fromRGB(30, 30, 40), Hat = Color3.fromRGB(200, 30, 40) },
}

local function buildTrader(folder, trader)
	local look = table.clone(LOOKS[trader.Id] or {})
	look.Name = trader.Trader
	local cf = CFrame.lookAt(trader.Position, trader.Position + trader.Facing)
	local person = BusinessModels.Person(folder, cf, look)
	local torso = person:FindFirstChild("Torso")
	-- A crate of goods and a folding table beside them
	local function part(name, size, offset, color, material)
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.Size = size
		p.CFrame = cf * CFrame.new(offset)
		p.Color = color
		p.Material = material or Enum.Material.SmoothPlastic
		p.Parent = person
		return p
	end
	part("TradeTable", Vector3.new(5, 0.3, 2.5), Vector3.new(3.6, 2.8, 0), Color3.fromRGB(70, 70, 76), Enum.Material.Metal)
	part("TableLegs", Vector3.new(4.6, 2.6, 0.3), Vector3.new(3.6, 1.35, 0), Color3.fromRGB(50, 50, 56), Enum.Material.Metal)
	local colors = {}
	for id in trader.Sells do
		table.insert(colors, HustleData.Items[id].Color)
	end
	for k, color in colors do
		part("GoodsBox", Vector3.new(1.4, 1, 1.4), Vector3.new(2.4 + (k - 1) * 1.7, 3.45, 0), color, Enum.Material.SmoothPlastic)
	end
	local tag = Instance.new("BillboardGui")
	tag.Size = UDim2.fromOffset(220, 70)
	tag.StudsOffset = Vector3.new(0, 4.4, 0)
	tag.MaxDistance = 140
	tag.Adornee = torso
	tag.Parent = torso
	local mark = Instance.new("TextLabel")
	mark.Size = UDim2.new(1, 0, 0.55, 0)
	mark.BackgroundTransparency = 1
	mark.Text = "$"
	mark.TextColor3 = Color3.fromRGB(90, 255, 140)
	mark.TextStrokeTransparency = 0
	mark.Font = Enum.Font.GothamBlack
	mark.TextScaled = true
	mark.Parent = tag
	local name = Instance.new("TextLabel")
	name.Size = UDim2.new(1, 0, 0.45, 0)
	name.Position = UDim2.fromScale(0, 0.55)
	name.BackgroundTransparency = 1
	name.Text = trader.Trader .. " - " .. trader.Name
	name.TextColor3 = Color3.new(1, 1, 1)
	name.TextStrokeTransparency = 0.3
	name.Font = Enum.Font.GothamBold
	name.TextScaled = true
	name.Parent = tag
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Trade"
	prompt.ObjectText = trader.Trader
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = torso
	prompt.Triggered:Connect(function(player)
		local data = DataService:GetData(player)
		if data and data.Level < HustleData.Items.Fizz.RequiredLevel then
			notify(player, trader.Trader .. ": Come back when you're level " .. HustleData.Items.Fizz.RequiredLevel .. ", rookie.")
			return
		end
		RemoteService:FireClient(player, "OpenHustle", trader.Id)
	end)
end

function HustleService:Init() end

function HustleService:Start()
	local folder = Instance.new("Folder")
	folder.Name = "HustleTraders"
	folder.Parent = workspace
	for _, trader in HustleData.Traders do
		local ok, err = pcall(buildTrader, folder, trader)
		if not ok then
			warn("[HustleService] trader failed:", trader.Id, err)
		end
	end
	RemoteService:SetFunction("HustleAction", onAction)
	-- Busted: the police take your hot goods
	GameEvents.Connect(function(player, eventName)
		if eventName ~= "Busted" then
			return
		end
		local hustle = hustleOf(player)
		if not hustle then
			return
		end
		local lost = 0
		for id, count in hustle.Items do
			local item = HustleData.Items[id]
			if item and item.Heat > 0 then
				lost += count
				hustle.Items[id] = nil
				hustle.Paid[id] = nil
			end
		end
		if lost > 0 then
			notify(player, string.format("The police took %d hot items you were carrying.", lost))
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastAction[player] = nil
	end)
	print(string.format("[HustleService] Ready: %d traders, %d goods", #HustleData.Traders, #HustleData.Order))
end

return HustleService
