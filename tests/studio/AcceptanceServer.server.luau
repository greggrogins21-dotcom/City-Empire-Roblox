local RunService = game:GetService("RunService")
if not RunService:IsStudio() or game.GameId ~= 0 or game.PlaceId ~= 0 then
	return
end

local Players = game:GetService("Players")
local Storage = game:GetService("ReplicatedStorage")
local Services = game:GetService("ServerScriptService"):WaitForChild("Services")
local Shared = Storage:WaitForChild("Shared")
local Probe = require(Shared:WaitForChild("StudioAcceptanceProbe"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local DataService = require(Services:WaitForChild("DataService"))

local ready = Probe.waitFor(function() return Storage:GetAttribute("ServerReady") end, 75)
Probe.check("A01", "server ready and development memory store", ready and DataService:GetEnvironment() == "Development")
if not ready then
	return
end

local world = Probe.waitFor(function()
	local map = workspace:FindFirstChild("Map")
	return map and map:FindFirstChild("Towns") and workspace:FindFirstChild("TrinityExchange")
		and workspace:FindFirstChild("TrinityMotorWorks") and workspace:FindFirstChild("DallasDowntown")
		and workspace:FindFirstChild("Plots")
end, 45)
Probe.check("A02", "city, towns, plots, DFW, Motor Works and Downtown generated", world)
local remotes = Storage:FindFirstChild(Remotes.FOLDER_NAME)
local correct = remotes ~= nil
for _, name in Remotes.Events do
	local child = remotes and remotes:FindFirstChild(name)
	correct = correct and child and child:IsA("RemoteEvent")
end
for _, name in Remotes.Functions do
	local child = remotes and remotes:FindFirstChild(name)
	correct = correct and child and child:IsA("RemoteFunction")
end
Probe.check("A03", "all declared remotes with the expected classes", correct)
task.spawn(Probe.measure)

local clients = Probe.waitFor(function()
	local players = Players:GetPlayers()
	if #players < 2 then
		return nil
	end
	for _, player in players do
		if not DataService:IsLoaded(player) or not player:GetAttribute("PlotId") then
			return nil
		end
	end
	return players
end, 75)
if clients then
	local a, b = clients[1], clients[2]
	local profileA, profileB = DataService:GetData(a), DataService:GetData(b)
	Probe.check("C01", "two clients own independent loaded profiles and distinct plots",
		profileA ~= profileB and a:GetAttribute("PlotId") ~= b:GetAttribute("PlotId"))
else
	print("[DallasAcceptance] id=C01 result=blocked context=server expected=two loaded clients required")
end
