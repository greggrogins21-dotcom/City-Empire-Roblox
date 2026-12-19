-- ProgressionService
-- Location: ServerScriptService > Services > ProgressionService (ModuleScript)
-- The ONLY code allowed to change a player's XP and Level.
-- XP needed for the next level = Config.Progression.XPPerLevel x current level.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local RemoteService = require(script.Parent:WaitForChild("RemoteService"))
local DataService = require(script.Parent:WaitForChild("DataService"))

local ProgressionService = {}

-- How much XP is needed to go from 'level' to the next level
function ProgressionService.XPToNext(level)
	return Config.Progression.XPPerLevel * level
end

-- Sends level + XP to the player's screen and the player list
local function push(player, data)
	local leaderstats = player:FindFirstChild("leaderstats")
	local levelValue = leaderstats and leaderstats:FindFirstChild("Level")
	if levelValue then
		levelValue.Value = data.Level
	end
	RemoteService:FireClient(player, "ProgressChanged", data.Level, data.XP, ProgressionService.XPToNext(data.Level))
end

function ProgressionService:GetLevel(player)
	local data = DataService:GetData(player)
	return if data then data.Level else 1
end

-- Gives XP and handles level-ups. reason is a short label for the log.
function ProgressionService:AddXP(player, amount, reason)
	local data = DataService:GetData(player)
	if not data or typeof(amount) ~= "number" or amount ~= amount or amount <= 0 or amount == math.huge then
		return false
	end
	amount = math.floor(amount)

	data.XP += amount
	local leveledUp = false
	while data.Level < Config.Progression.MaxLevel and data.XP >= ProgressionService.XPToNext(data.Level) do
		data.XP -= ProgressionService.XPToNext(data.Level)
		data.Level += 1
		leveledUp = true
	end

	print(string.format("[ProgressionService] %s +%d XP (%s) -> level %d", player.Name, amount, reason or "no reason", data.Level))
	push(player, data)
	if leveledUp then
		RemoteService:FireClient(player, "Notify", "LEVEL UP! You are now level " .. data.Level)
	end
	return true
end

----------------------------------------------------------------------
-- Lifecycle (called by ServerMain)
----------------------------------------------------------------------
function ProgressionService:Init() end

function ProgressionService:Start()
	RemoteService:OnClientReady(function(player)
		local data = DataService:GetData(player)
		if data then
			push(player, data)
		end
	end)
	DataService:OnPlayerLoaded(function(player, data)
		-- EconomyService creates leaderstats first; add a Level stat next to Cash
		local leaderstats = player:FindFirstChild("leaderstats") or player:WaitForChild("leaderstats", 5)
		if leaderstats and not leaderstats:FindFirstChild("Level") then
			local levelValue = Instance.new("IntValue")
			levelValue.Name = "Level"
			levelValue.Value = data.Level
			levelValue.Parent = leaderstats
		end
		push(player, data)
	end)
end

return ProgressionService
