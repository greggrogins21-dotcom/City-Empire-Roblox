-- PlayerService
-- Location: ServerScriptService > Services > PlayerService (ModuleScript)
-- Tracks when each player's client has finished loading.
-- Later, DataService will use this to know when it's safe to send a player their data.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local RemoteService = require(script.Parent:WaitForChild("RemoteService"))

local PlayerService = {}

local readyPlayers = {} -- [player] = true

function PlayerService:Init()
	Players.PlayerRemoving:Connect(function(player)
		readyPlayers[player] = nil
	end)
end

function PlayerService:Start()
	RemoteService:Connect("ClientReady", function(player)
		-- Only accept this once per player (ignore repeats / exploit spam)
		if readyPlayers[player] then
			return
		end
		readyPlayers[player] = true

		print("[PlayerService] " .. player.Name .. " is ready")
		RemoteService:FireClient(player, "Notify", "Welcome to " .. Config.GameName .. ", " .. player.DisplayName .. "!")
	end)
end

function PlayerService:IsReady(player)
	return readyPlayers[player] == true
end

return PlayerService
