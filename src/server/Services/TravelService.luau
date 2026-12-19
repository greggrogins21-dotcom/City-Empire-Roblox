local Players = game:GetService("Players")
local DataService = require(script.Parent:WaitForChild("DataService"))
local infrastructure = script.Parent.Parent:WaitForChild("Infrastructure")
local TeleportPolicy = require(infrastructure:WaitForChild("TeleportPolicy"))

local TravelService = {}
local nextTravel = {}
local COOLDOWN = 5

function TravelService:Start()
	Players.PlayerRemoving:Connect(function(player)
		nextTravel[player] = nil
	end)
end

function TravelService:Check(player)
	if not DataService:IsLoaded(player) then
		return nil, nil, "Your save is still loading."
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local reason = TeleportPolicy.check({
		alive = humanoid ~= nil and humanoid.Health > 0 and root ~= nil,
		seated = humanoid ~= nil and humanoid.SeatPart ~= nil,
		wanted = (player:GetAttribute("WantedStars") or 0) > 0,
		indoors = player:GetAttribute("Indoors") == true or player:GetAttribute("Interior") ~= nil,
		racing = player:GetAttribute("RaceActive") == true,
		nextTravel = nextTravel[player] or 0,
	}, os.clock())
	if reason then
		return nil, nil, reason
	end
	return character, root, nil
end

function TravelService:Record(player)
	nextTravel[player] = os.clock() + COOLDOWN
end

return TravelService
