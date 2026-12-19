-- PlayerService
-- Location: ServerScriptService > Services > PlayerService (ModuleScript)
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local RemoteService = require(script.Parent:WaitForChild("RemoteService"))

local PlayerService = {}

function PlayerService:Start()
	RemoteService:Connect("ClientReady", function(player)
		if RemoteService:MarkClientReady(player) then
			RemoteService:FireClient(player, "Notify", "Welcome to " .. Config.GameName .. ", " .. player.DisplayName .. "!")
		end
	end)
end

return PlayerService
