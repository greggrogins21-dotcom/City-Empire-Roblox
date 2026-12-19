-- HustleController
-- Location: StarterPlayer > StarterPlayerScripts > Controllers > HustleController (ModuleScript)
-- The trade screen that opens when you talk to a trader (green "$"). Shows what they sell,
-- what they pay, what you carry, and a tip on who pays best. The server checks every trade.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local Format = require(Shared:WaitForChild("Format"))
local UIKit = require(Shared:WaitForChild("UIKit"))
local HustleData = require(Shared:WaitForChild("HustleData"))

local HustleController = {}

local GREEN = Color3.fromRGB(60, 170, 90)
local BLUE = Color3.fromRGB(50, 120, 210)
local GOLD = Color3.fromRGB(240, 190, 70)
local GREY = Color3.fromRGB(110, 110, 118)

local gui, panel
local current -- trader id

local function ask(action, itemId, amount)
	local ok, success, result = pcall(function()
		return Remotes.GetFunction("HustleAction"):InvokeServer(action, current, itemId, amount)
	end)
	if not ok then
		return false, "Couldn't reach the server."
	end
	return success, result
end

local render

local function act(action, itemId, amount)
	local _, result = ask(action, itemId, amount)
	if type(result) == "table" then
		render(result.Info, result.Message)
	else
		panel:SetStatus(tostring(result))
	end
end

render = function(info, message)
	panel:Clear()
	if not info then
		panel:SetStatus(message or "")
		return
	end
	local minutes = math.ceil(info.NextChange / 60)
	panel:AddRow(string.format("Bag: %d / %d", info.Carrying, info.Capacity), string.format("Prices change in %d min. Lifetime profit %s", minutes, Format.Money(info.Profit)), "$", GREY, nil)
	for _, entry in info.Items do
		local item = HustleData.Items[entry.Id]
		if entry.Locked then
			panel:AddRow(item.Name, "Unlocks at level " .. item.RequiredLevel, "LOCKED", GREY, nil)
		else
			local heat = ""
			if item.Heat >= 0.25 then
				heat = "  HOT!"
			elseif item.Heat > 0 then
				heat = "  (risky)"
			end
			if entry.BuyPrice then
				panel:AddRow("Buy " .. item.Name .. heat, Format.Money(entry.BuyPrice) .. " per " .. item.Unit .. ". You have " .. entry.Have, "BUY 1", BLUE, function()
					act("Buy", entry.Id, 1)
				end)
				panel:AddRow("Buy " .. item.Name .. " (fill bag)", "As many as you can carry and afford", "BUY MAX", BLUE, function()
					act("Buy", entry.Id, 100)
				end)
			end
			if entry.SellPrice then
				local paid = if entry.Paid then " (you paid " .. Format.Money(entry.Paid) .. ")" else ""
				if entry.Have > 0 then
					panel:AddRow("Sell " .. item.Name, Format.Money(entry.SellPrice) .. " each" .. paid, "SELL " .. entry.Have, GREEN, function()
						act("Sell", entry.Id)
					end)
				else
					panel:AddRow("Wants " .. item.Name, "Pays " .. Format.Money(entry.SellPrice) .. " per " .. item.Unit, "NONE", GREY, nil)
				end
			end
			if not entry.BuyPrice and not entry.SellPrice and entry.Have > 0 and entry.Tip then
				panel:AddRow("You carry " .. entry.Have .. " " .. item.Name, "Tip: " .. entry.Tip, "TIP", GOLD, nil)
			end
		end
	end
	panel:SetStatus(message or "")
end

function HustleController:Init()
	gui = UIKit.ScreenGui("HustleGui")
	panel = UIKit.Panel(gui, GREEN)
end

function HustleController:Start()
	Remotes.GetEvent("OpenHustle").OnClientEvent:Connect(function(traderId)
		local trader = HustleData.GetTrader(traderId)
		if not trader then
			return
		end
		current = traderId
		panel:Open(string.upper(trader.Trader .. " - " .. trader.Name))
		render(nil, "Loading prices...")
		local success, result = ask("Info")
		if type(result) == "table" then
			render(result.Info, result.Message)
		else
			panel:SetStatus(tostring(result))
		end
		local _ = success
	end)
end

return HustleController
