-- TycoonController
-- Location: StarterPlayer > StarterPlayerScripts > Controllers > TycoonController (ModuleScript)
-- Under the money panel: "MY PLOT" (asks the server to take you to your plot) and "EMPIRE",
-- the tycoon screen: where your income comes from, hiring staff, empire upgrades and
-- franchising. The client only ASKS (TycoonAction); the server checks every purchase.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local Format = require(Shared:WaitForChild("Format"))
local UIKit = require(Shared:WaitForChild("UIKit"))
local BusinessData = require(Shared:WaitForChild("BusinessData"))
local TycoonData = require(Shared:WaitForChild("TycoonData"))

local player = Players.LocalPlayer

local TycoonController = {}

local button, empireButton, panel
local tab = "Overview"
local info -- last info table from the server

local GOLD = Color3.fromRGB(240, 190, 70)
local GREEN = Color3.fromRGB(60, 170, 90)
local BLUE = Color3.fromRGB(50, 120, 210)
local PURPLE = Color3.fromRGB(150, 70, 220)
local GREY = Color3.fromRGB(110, 110, 118)

function TycoonController:Init()
	local gui = Instance.new("ScreenGui")
	gui.Name = "TycoonGui"
	gui.ResetOnSpawn = false
	gui.Parent = player:WaitForChild("PlayerGui")

	-- Sits just under the money panel (which is 100 tall and centered on the left side)
	button = Instance.new("TextButton")
	button.Name = "MyPlotButton"
	button.AnchorPoint = Vector2.new(0, 0)
	button.Position = UDim2.new(0, 12, 0.5, 58)
	button.Size = UDim2.fromOffset(107, 36)
	button.BackgroundColor3 = Color3.fromRGB(60, 170, 90)
	button.Text = "MY PLOT"
	button.TextColor3 = Color3.fromRGB(255, 255, 255)
	button.Font = Enum.Font.GothamBlack
	button.TextScaled = true
	button.AutoButtonColor = true
	button.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = button

	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 6)
	padding.PaddingBottom = UDim.new(0, 6)
	padding.Parent = button

	-- EMPIRE button right next to MY PLOT
	empireButton = button:Clone()
	empireButton.Name = "EmpireButton"
	empireButton.Position = UDim2.new(0, 125, 0.5, 58)
	empireButton.BackgroundColor3 = GOLD
	empireButton.Text = "EMPIRE"
	empireButton.Parent = gui

	panel = UIKit.Panel(gui, GOLD)
end


----------------------------------------------------------------------
-- EMPIRE screen
----------------------------------------------------------------------
local render -- defined below

local function ask(action, arg)
	local ok, success, result = pcall(function()
		return Remotes.GetFunction("TycoonAction"):InvokeServer(action, arg)
	end)
	if not ok then
		return false, "Couldn't reach the server."
	end
	return success, result
end

local function percent(x)
	return "+" .. math.floor(x * 100 + 0.5) .. "%"
end

-- A row of tab buttons (built inside a normal panel row)
local TABS = { { "Overview", GOLD }, { "Staff", GREEN }, { "Upgrades", BLUE }, { "Franchise", PURPLE } }
local function tabsRow()
	local row = panel:AddRow("", "", "", GREY, nil)
	for _, child in row:GetChildren() do
		if child:IsA("TextLabel") or child:IsA("TextButton") then
			child:Destroy()
		end
	end
	row.BackgroundTransparency = 1
	for index, entry in TABS do
		local b = Instance.new("TextButton")
		b.Size = UDim2.new(0.25, -6, 0, 40)
		b.Position = UDim2.new((index - 1) * 0.25, 3, 0.5, -20)
		b.BackgroundColor3 = if tab == entry[1] then entry[2] else Color3.fromRGB(50, 50, 60)
		b.Text = string.upper(entry[1])
		b.TextColor3 = Color3.new(1, 1, 1)
		b.Font = Enum.Font.GothamBlack
		b.TextScaled = true
		b.Parent = row
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 8)
		c.Parent = b
		local p = Instance.new("UIPadding")
		p.PaddingTop = UDim.new(0, 10)
		p.PaddingBottom = UDim.new(0, 10)
		p.Parent = b
		b.Activated:Connect(function()
			tab = entry[1]
			render()
		end)
	end
end

local function act(action, arg)
	local success, result = ask(action, arg)
	if type(result) == "table" then
		info = result.Info or info
		render(result.Message)
	else
		render(tostring(result))
	end
	local _ = success
end

local function renderOverview()
	local b = info.Breakdown
	panel:AddRow("Income: " .. Format.Rate(info.Income) .. "/sec", "Your register holds " .. info.RegisterHours .. "h of income. Collect it!", "MY PLOT", GREEN, function()
		Remotes.GetEvent("GoToPlot"):FireServer()
		panel:Close()
	end)
	panel:AddRow("Businesses", "Base income from all your businesses", Format.Rate(b.Base) .. "/s", GREY, nil)
	panel:AddRow("Managers", "+30% at every business with a manager", "+" .. Format.Rate(b.Managers) .. "/s", GREY, nil)
	panel:AddRow("Empire upgrades", "Build them in the UPGRADES tab", percent(b.Upgrades), GREY, nil)
	panel:AddRow("Franchise bonus", info.Franchises .. " franchise(s). See the FRANCHISE tab", percent(b.Franchise), GREY, nil)
	panel:AddRow("Home comfort", "Furnish your home to raise this (up to +30%)", percent(b.Home), GREY, nil)
	if b.Double then
		panel:AddRow("2x Cash", "Double cash is active!", "x2", GOLD, nil)
	end
end

local function renderStaff()
	local any = false
	for _, entry in info.Businesses do
		if entry.Level then
			any = true
			local business = BusinessData.Get(entry.Id)
			local worker = TycoonData.Staff.Worker
			local manager = TycoonData.Staff.Manager
			if entry.Worker then
				panel:AddRow(business.Name .. " - Worker", "Serving customers for you", "HIRED", GREY, nil)
			elseif entry.Level < worker.RequiredBusinessLevel then
				panel:AddRow(business.Name .. " - Worker", "Upgrade to Lv " .. worker.RequiredBusinessLevel .. " to hire", "LOCKED", GREY, nil)
			else
				panel:AddRow(business.Name .. " - Worker", "Serves a customer every 10s (tips to register)", Format.Money(entry.WorkerCost), GREEN, function()
					act("HireWorker", entry.Id)
				end)
			end
			if entry.Manager then
				panel:AddRow(business.Name .. " - Manager", "+30% income, worker 2x faster", "HIRED", GREY, nil)
			elseif not entry.Worker or entry.Level < manager.RequiredBusinessLevel then
				panel:AddRow(business.Name .. " - Manager", "Needs a worker and Lv " .. manager.RequiredBusinessLevel, "LOCKED", GREY, nil)
			else
				panel:AddRow(business.Name .. " - Manager", "+30% income here, worker serves 2x faster", Format.Money(entry.ManagerCost), GOLD, function()
					act("HireManager", entry.Id)
				end)
			end
		end
	end
	if not any then
		panel:AddRow("No businesses yet", "Buy a business on your plot first", "-", GREY, nil)
	end
end

local function renderUpgrades()
	for index, upgrade in TycoonData.Upgrades do
		local owned = info.Upgrades[index] and info.Upgrades[index].Owned
		local subtitle = percent(upgrade.Bonus) .. " all income. " .. upgrade.Text
		if owned then
			panel:AddRow(upgrade.Name, subtitle, "BUILT", GREY, nil)
		elseif info.Level < upgrade.RequiredLevel then
			panel:AddRow(upgrade.Name, subtitle, "LEVEL " .. upgrade.RequiredLevel, GREY, nil)
		else
			panel:AddRow(upgrade.Name, subtitle, Format.Money(upgrade.Price), BLUE, function()
				act("BuyUpgrade", upgrade.Id)
			end)
		end
	end
end

local function renderFranchise()
	local bonus = percent(info.Franchises * TycoonData.FranchiseBonus)
	panel:AddRow("Franchises: " .. info.Franchises .. " / " .. TycoonData.MaxFranchises, "Permanent income bonus: " .. bonus, bonus, GREY, nil)
	panel:AddRow("How it works", "Max EVERY business to Lv 10, then franchise:", "?", GREY, nil)
	panel:AddRow("You lose", "Your businesses and staff (rebuild them!)", "RESET", GREY, nil)
	panel:AddRow("You keep", "Upgrades, register cash, +50% income FOREVER", "KEEP", GREY, nil)
	if info.Franchises >= TycoonData.MaxFranchises then
		panel:AddRow("Fully franchised", "You are a Dallas legend.", "MAX", GREY, nil)
	elseif info.CanFranchise then
		panel:AddRow("FRANCHISE NOW", "Costs " .. Format.Money(info.FranchiseCost), Format.Money(info.FranchiseCost), PURPLE, function()
			act("Franchise")
		end)
	else
		panel:AddRow("Not ready yet", "Costs " .. Format.Money(info.FranchiseCost) .. " once all are Lv 10", "LOCKED", GREY, nil)
	end
	for _, entry in info.Businesses do
		local level = entry.Level or 0
		panel:AddRow(entry.Name, string.format("Level %d / %d", level, BusinessData.MaxLevel), if level >= BusinessData.MaxLevel then "MAX" else level .. "/10", if level >= BusinessData.MaxLevel then GREEN else GREY, nil)
	end
end

render = function(message)
	panel:Clear()
	tabsRow()
	if not info then
		panel:AddRow("Loading...", "", "-", GREY, nil)
	elseif tab == "Overview" then
		renderOverview()
	elseif tab == "Staff" then
		renderStaff()
	elseif tab == "Upgrades" then
		renderUpgrades()
	else
		renderFranchise()
	end
	panel:SetStatus(message or "")
end

local function openEmpire()
	panel:Open("MY EMPIRE")
	render()
	local success, result = ask("Info")
	if success and type(result) == "table" then
		info = result
		render()
	else
		render(tostring(result))
	end
end

function TycoonController:Start()
	local goToPlot = Remotes.GetEvent("GoToPlot")
	local lastPress = 0
	button.Activated:Connect(function()
		if os.clock() - lastPress < 1 then
			return
		end
		lastPress = os.clock()
		goToPlot:FireServer()
	end)
	empireButton.Activated:Connect(function()
		if panel:IsOpen() then
			panel:Close()
		else
			openEmpire()
		end
	end)
end

return TycoonController
