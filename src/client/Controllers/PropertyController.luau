-- PropertyController
-- Location: StarterPlayer > StarterPlayerScripts > Controllers > PropertyController (ModuleScript)
-- The PROPERTIES button (a list of every store you can buy around the city and what your
-- tills hold) and the menu that opens at a property's FOR SALE sign (buy, collect, upgrade).
-- Owned signs turn gold on your screen. The server checks every purchase (PropertyService).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local Format = require(Shared:WaitForChild("Format"))
local UIKit = require(Shared:WaitForChild("UIKit"))
local PropertyData = require(Shared:WaitForChild("PropertyData"))

local PropertyController = {}

local TEAL = Color3.fromRGB(40, 160, 150)
local GOLD = Color3.fromRGB(240, 190, 70)
local GREEN = Color3.fromRGB(60, 170, 90)
local GREY = Color3.fromRGB(110, 110, 118)

local gui, panel
local current -- property id shown in the panel (nil = the full list)

local function ask(action, id)
	local ok, success, result = pcall(function()
		return Remotes.GetFunction("PropertyAction"):InvokeServer(action, id)
	end)
	if not ok then
		return false, "Couldn't reach the server."
	end
	return success, result
end

-- Owned signs turn gold and say YOURS (only on this player's screen)
local function paintSigns(info)
	local folder = workspace:FindFirstChild("PropertySigns")
	if not folder or not info then
		return
	end
	for _, board in folder:GetChildren() do
		local id = board:GetAttribute("PropertyId")
		if id then
			local property = PropertyData.Get(id)
			local mine = info.Owned[id]
			board.Color = if mine then Color3.fromRGB(210, 160, 40) else Color3.fromRGB(200, 40, 40)
			for _, gui2 in board:GetChildren() do
				if gui2:IsA("SurfaceGui") then
					local text = gui2:FindFirstChild("Text")
					if text then
						text.Text = if mine then "YOURS\nLv " .. mine.Level else "FOR SALE\n" .. Format.Money(property.Price)
					end
				end
			end
		end
	end
end

local function showList(status)
	current = nil
	local ok, info = ask("List")
	panel:Clear()
	if not ok or typeof(info) ~= "table" then
		panel:SetStatus("Couldn't load properties.")
		return
	end
	paintSigns(info)
	local total, waiting = 0, 0
	for _, property in PropertyData.List do
		local mine = info.Owned[property.Id]
		if mine then
			local income = PropertyData.IncomeAt(property, mine.Level)
			total += income
			waiting += mine.Till
			panel:AddRow((info.Names and info.Names[property.Id] or property.Store) .. "  Lv " .. mine.Level, string.format("%s  |  %s/sec  |  till: %s", property.District, Format.Rate(income), Format.Money(mine.Till)), "OWNED", GREEN, nil)
		end
	end
	for _, property in PropertyData.List do
		if not info.Owned[property.Id] then
			local where = if info.OnMap[property.Id] then property.District else property.District .. " (closed today)"
			local locked = info.Level < property.RequiredLevel
			panel:AddRow(info.Names and info.Names[property.Id] or property.Store, string.format("%s  |  earns %s/sec", where, Format.Rate(property.Income)), if locked then "LV " .. property.RequiredLevel else Format.Money(property.Price), if locked then GREY else GOLD, nil)
		end
	end
	panel:SetStatus(status or string.format("You earn %s/sec from properties. %s waiting in tills.", Format.Rate(total), Format.Money(waiting)))
end

local function showProperty(id, status)
	current = id
	local property = PropertyData.Get(id)
	local ok, info = ask("List")
	panel:Clear()
	if not property or not ok or typeof(info) ~= "table" then
		panel:SetStatus("Couldn't load this property.")
		return
	end
	paintSigns(info)
	local mine = info.Owned[id]
	panel:AddRow(info.Names and info.Names[id] or property.Store, property.District .. "  |  max level " .. PropertyData.MaxLevel, "", GREY, nil)
	if not mine then
		panel:AddRow("Earns " .. Format.Rate(property.Income) .. "/sec", "Fills its till for up to " .. PropertyData.TillHours .. " hours, even while you're offline", "", GREY, nil)
		if info.Level < property.RequiredLevel then
			panel:AddRow("Buy this property", "Unlocks at level " .. property.RequiredLevel, "LV " .. property.RequiredLevel, GREY, nil)
		else
			panel:AddRow("Buy this property", "Pay " .. Format.Money(property.Price) .. " cash", Format.Money(property.Price), GOLD, function()
				local _, message = ask("Buy", id)
				showProperty(id, message)
			end)
		end
	else
		local income = PropertyData.IncomeAt(property, mine.Level)
		panel:AddRow("Level " .. mine.Level .. "  |  " .. Format.Rate(income) .. "/sec", "The till holds up to " .. Format.Money(income * PropertyData.TillHours * 3600), "", GREY, nil)
		panel:AddRow("Collect the till", Format.Money(mine.Till) .. " waiting", "COLLECT", GREEN, function()
			local _, message = ask("Collect", id)
			showProperty(id, message)
		end)
		if mine.Level < PropertyData.MaxLevel then
			local cost = PropertyData.UpgradeCost(property, mine.Level)
			panel:AddRow("Upgrade to level " .. (mine.Level + 1), "Earns " .. Format.Rate(PropertyData.IncomeAt(property, mine.Level + 1)) .. "/sec", Format.Money(cost), GOLD, function()
				local _, message = ask("Upgrade", id)
				showProperty(id, message)
			end)
		else
			panel:AddRow("Fully upgraded", "This property is at max level.", "MAX", GREY, nil)
		end
	end
	panel:SetStatus(status or "")
end

function PropertyController:Init()
	gui = UIKit.ScreenGui("PropertyGui")
	panel = UIKit.Panel(gui, TEAL)
	local button = UIKit.SideButton(gui, "PROPERTIES", TEAL, 3)
	button.MouseButton1Click:Connect(function()
		if panel:IsOpen() and current == nil then
			panel:Close()
			return
		end
		panel:Open("CITY PROPERTIES")
		showList()
	end)
end

function PropertyController:Start()
	Remotes.GetEvent("OpenProperty").OnClientEvent:Connect(function(id)
		local property = PropertyData.Get(id)
		if property then
			panel:Open(string.upper(property.Store))
			showProperty(id)
		end
	end)
	-- Paint owned signs once the city has loaded
	task.delay(8, function()
		local ok, info = ask("List")
		if ok then
			paintSigns(info)
		end
	end)
	local _ = Players
end

return PropertyController
