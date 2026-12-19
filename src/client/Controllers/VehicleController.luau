-- VehicleController
-- Location: StarterPlayer > StarterPlayerScripts > Controllers > VehicleController (ModuleScript)
-- The GARAGE button (drive the cars you own) and the Empire Motors dealership menu.
-- The client only ASKS (VehicleAction); the server decides everything.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local Format = require(Shared:WaitForChild("Format"))
local UIKit = require(Shared:WaitForChild("UIKit"))
local VehicleData = require(Shared:WaitForChild("VehicleData"))

local VehicleController = {}

local GREEN = Color3.fromRGB(60, 170, 90)
local BLUE = Color3.fromRGB(50, 120, 210)
local RED = Color3.fromRGB(190, 60, 60)

local gui
local garageButton
local panel
local mode = nil -- "Dealer" or "Garage"

local function ask(action, vehicleId)
	local ok, success, result = pcall(function()
		return Remotes.GetFunction("VehicleAction"):InvokeServer(action, vehicleId)
	end)
	if not ok then
		return false, "Couldn't reach the server. Try again."
	end
	return success, result
end

local refresh -- defined below

local function act(action, vehicleId)
	local success, message = ask(action, vehicleId)
	panel:SetStatus(message)
	if success and action == "Spawn" then
		panel:Close()
		return
	end
	refresh()
	if success and action == "Buy" then
		panel:SetStatus(message)
	end
end

function refresh()
	local ok, info = ask("List")
	if not ok or typeof(info) ~= "table" then
		panel:SetStatus("Couldn't load your cars.")
		return
	end
	local owned = {}
	for _, id in info.Owned do
		owned[id] = true
	end

	panel:Clear()
	if mode == "Dealer" then
		for _, vehicle in VehicleData.List do
			local subtitle = string.format("Top speed %d  |  Level %d", vehicle.MaxSpeed, vehicle.RequiredLevel)
			if vehicle.RobuxOnly then
				panel:AddRow(vehicle.Name, "Exclusive: get it in the SHOP", if owned[vehicle.Id] then "OWNED" else "SHOP", BLUE, nil)
			elseif owned[vehicle.Id] then
				panel:AddRow(vehicle.Name, subtitle, "OWNED", GREEN, nil)
			elseif info.Level < vehicle.RequiredLevel then
				panel:AddRow(vehicle.Name, subtitle, "LV " .. vehicle.RequiredLevel, GREEN, nil)
			else
				panel:AddRow(vehicle.Name, subtitle, Format.Money(vehicle.Price), GREEN, function()
					act("Buy", vehicle.Id)
				end)
			end
		end
	else
		if info.Spawned then
			panel:AddRow("Put away your car", "Removes your current car from the road", "PUT AWAY", RED, function()
				act("Despawn")
			end)
		end
		local any = false
		for _, vehicle in VehicleData.List do
			if owned[vehicle.Id] or info.TestDrive then
				any = true
				local buttonText = if owned[vehicle.Id] then "DRIVE" else "TEST (Studio)"
				panel:AddRow(vehicle.Name, string.format("Top speed %d", vehicle.MaxSpeed), buttonText, BLUE, function()
					act("Spawn", vehicle.Id)
				end)
			end
		end
		if not any then
			panel:AddRow("No cars yet", "Buy one at Empire Motors (City Plaza)", "--", BLUE, nil)
		end
	end
end

local function open(newMode)
	mode = newMode
	panel:Open(if newMode == "Dealer" then "EMPIRE MOTORS" else "MY GARAGE")
	refresh()
end

function VehicleController:Init()
	gui = UIKit.ScreenGui("VehicleGui")
	garageButton = UIKit.SideButton(gui, "GARAGE", BLUE, 0)
	panel = UIKit.Panel(gui, Color3.fromRGB(150, 200, 255))
end

function VehicleController:Start()
	garageButton.Activated:Connect(function()
		if panel:IsOpen() and mode == "Garage" then
			panel:Close()
		else
			open("Garage")
		end
	end)
	Remotes.GetEvent("OpenDealership").OnClientEvent:Connect(function()
		open("Dealer")
	end)
	-- While you sit in a car, hide the "Drive" / "Ride" buttons so they don't cover the view
	local function watch(character)
		local humanoid = character:WaitForChild("Humanoid", 10)
		if not humanoid then
			return
		end
		humanoid.Seated:Connect(function(active, seatPart)
			local inCar = active and seatPart ~= nil and (seatPart.Name == "DriverSeat" or string.sub(seatPart.Name, 1, 13) == "PassengerSeat")
			ProximityPromptService.Enabled = not inCar
		end)
		ProximityPromptService.Enabled = true
	end
	local player = Players.LocalPlayer
	if player.Character then
		task.spawn(watch, player.Character)
	end
	player.CharacterAdded:Connect(watch)
end

return VehicleController
