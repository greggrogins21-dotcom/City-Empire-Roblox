-- HomeController
-- Location: StarterPlayer > StarterPlayerScripts > Controllers > HomeController (ModuleScript)
-- The HOME button (go inside your home), the Lone Star Realty menu (buy homes / move in)
-- and the furniture menu that opens when you step on an empty spot in your home.
-- Every purchase is checked by HomeService on the server.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local Format = require(Shared:WaitForChild("Format"))
local UIKit = require(Shared:WaitForChild("UIKit"))
local HomeData = require(Shared:WaitForChild("HomeData"))

local HomeController = {}

local GOLD = Color3.fromRGB(240, 190, 70)
local GREEN = Color3.fromRGB(60, 170, 90)
local GREY = Color3.fromRGB(110, 110, 118)

local gui, realtyPanel, furniturePanel, homePanel
local currentSpot = nil

local function ask(action, a, b)
	local ok, success, result = pcall(function()
		return Remotes.GetFunction("HomeAction"):InvokeServer(action, a, b)
	end)
	if not ok then
		return false, "Couldn't reach the server."
	end
	return success, result
end

local function comfortLine(info)
	return string.format("Comfort %d  =  +%d%% business income", info.Comfort or 0, math.floor((info.Bonus or 0) * 100 + 0.5))
end

local function refreshRealty(status)
	local ok, info = ask("List")
	if not ok or typeof(info) ~= "table" then
		realtyPanel:SetStatus("Couldn't load listings.")
		return
	end
	realtyPanel:Clear()
	for index, home in HomeData.Homes do
		local state = info.Homes[index]
		local subtitle = string.format("Lv %d  |  %d furniture spots  |  %s", home.RequiredLevel, home.Slots, home.Blurb)
		if state.Active then
			realtyPanel:AddRow(home.Name, subtitle, "LIVING HERE", GREY, nil)
		elseif state.Owned then
			realtyPanel:AddRow(home.Name, subtitle, "MOVE IN", GREEN, function()
				local _, message = ask("MoveIn", home.Id)
				refreshRealty(message)
			end)
		elseif info.Level < home.RequiredLevel then
			realtyPanel:AddRow(home.Name, subtitle, "LV " .. home.RequiredLevel, GREY, nil)
		else
			realtyPanel:AddRow(home.Name, subtitle, Format.Money(home.Price), GOLD, function()
				local _, message = ask("BuyHome", home.Id)
				refreshRealty(message)
			end)
		end
	end
	realtyPanel:SetStatus(status or comfortLine(info))
end

local function refreshFurniture(status)
	local ok, info = ask("List")
	if not ok or typeof(info) ~= "table" then
		furniturePanel:SetStatus("Couldn't load furniture.")
		return
	end
	local home = info.Active and HomeData.GetHome(info.Active)
	local tier = home and home.Tier or 1
	furniturePanel:Clear()
	for _, item in HomeData.Furniture do
		local stored = info.Storage and info.Storage[item.Id] or 0
		local subtitle = string.format("+%d Comfort%s", item.Comfort, if item.Note then "  |  " .. item.Note else "")
		if item.Tier > tier then
			local needs = HomeData.FirstWithTier(item.Tier)
			furniturePanel:AddRow(item.Name, subtitle, "NEEDS " .. string.upper(needs.Id), GREY, nil)
		else
			local label = if stored > 0 then "PLACE (" .. stored .. ")" else Format.Money(item.Price)
			furniturePanel:AddRow(item.Name, subtitle, label, if stored > 0 then GREEN else GOLD, function()
				local success, message = ask("Furnish", item.Id, currentSpot)
				if success then
					furniturePanel:Close()
				else
					refreshFurniture(message)
				end
			end)
		end
	end
	furniturePanel:SetStatus(status or comfortLine(info))
end

-- HOME menu: go to your own home, or visit someone who is home right now
local function refreshHomeMenu()
	homePanel:Clear()
	local okList, info = ask("List")
	local active = okList and typeof(info) == "table" and info.Active and HomeData.GetHome(info.Active)
	if active then
		homePanel:AddRow("My Home", active.Name, "GO", GREEN, function()
			homePanel:Close()
			ask("GoHome")
		end)
		local allowed = info.GuestsAllowed == true
		homePanel:AddRow("Visitors", if allowed then "Open when you're home" else "Private", if allowed then "CLOSE" else "OPEN", GOLD, function()
			local success, message = ask("SetGuests", not allowed)
			if success then
				refreshHomeMenu()
			end
			homePanel:SetStatus(message)
		end)
	else
		homePanel:AddRow("My Home", "You don't own a home yet. Visit Lone Star Realty in Uptown!", "NONE", GREY, nil)
	end
	local ok, list = ask("Visitable")
	if ok and typeof(list) == "table" and #list > 0 then
		for _, entry in list do
			homePanel:AddRow("Visit " .. tostring(entry.Name), tostring(entry.Home), "VISIT", GOLD, function()
				homePanel:Close()
				ask("Visit", entry.UserId)
			end)
		end
		homePanel:SetStatus("These players are home and welcoming visitors.")
	else
		homePanel:SetStatus("Nobody else is home right now. When friends go home, you can visit them here.")
	end
end

function HomeController:Init()
	gui = UIKit.ScreenGui("HomeGui")
	realtyPanel = UIKit.Panel(gui, GOLD)
	furniturePanel = UIKit.Panel(gui, Color3.fromRGB(120, 220, 255))
	local homeButton = UIKit.SideButton(gui, "HOME", Color3.fromRGB(170, 90, 200), 2)
	homePanel = UIKit.Panel(gui, Color3.fromRGB(170, 90, 200))
	homeButton.MouseButton1Click:Connect(function()
		realtyPanel:Close()
		furniturePanel:Close()
		homePanel:Open("HOMES")
		refreshHomeMenu()
	end)
end

function HomeController:Start()
	Remotes.GetEvent("OpenRealty").OnClientEvent:Connect(function()
		furniturePanel:Close()
		realtyPanel:Open("LONE STAR REALTY")
		refreshRealty()
	end)
	Remotes.GetEvent("OpenFurniture").OnClientEvent:Connect(function(spot)
		currentSpot = spot
		realtyPanel:Close()
		furniturePanel:Open("FURNISH THIS SPOT")
		refreshFurniture()
	end)
end

return HomeController
