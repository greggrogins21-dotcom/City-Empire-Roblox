-- CollectibleService
-- Location: ServerScriptService > Services > CollectibleService (ModuleScript)
-- Lone Star Tokens: gold stars hidden all over Dallas. Each one pays cash and XP once,
-- and every few tokens gives a big bonus. The client draws them; the server checks
-- that the player is really standing next to a token before paying.
-- Saved in data.Unlocks.Tokens = { ["12"] = true, ... }

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Format = require(Shared:WaitForChild("Format"))
local CollectibleData = require(Shared:WaitForChild("CollectibleData"))
local RemoteService = require(script.Parent:WaitForChild("RemoteService"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local EconomyService = require(script.Parent:WaitForChild("EconomyService"))
local ProgressionService = require(script.Parent:WaitForChild("ProgressionService"))

local CollectibleService = {}

local SETTINGS = Config.Collectibles

local function getTokens(data)
	data.Unlocks.Tokens = data.Unlocks.Tokens or {}
	return data.Unlocks.Tokens
end

local function countOf(tokens)
	local count = 0
	for _ in tokens do
		count += 1
	end
	return count
end

local function push(player, data)
	local tokens = getTokens(data)
	local list = {}
	for key in tokens do
		table.insert(list, tonumber(key))
	end
	RemoteService:FireClient(player, "TokensUpdated", { Collected = list, Total = #CollectibleData.Positions })
end

local function collect(player, index)
	local data = DataService:GetData(player)
	if not data or typeof(index) ~= "number" then
		return
	end
	local position = CollectibleData.Positions[index]
	local tokens = getTokens(data)
	local key = tostring(index)
	if not position or tokens[key] then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or (root.Position - position).Magnitude > SETTINGS.PickupRadius + 6 then
		return
	end

	tokens[key] = true
	local count = countOf(tokens)
	EconomyService:AddCash(player, SETTINGS.CashEach, "Lone Star Token")
	ProgressionService:AddXP(player, SETTINGS.XPEach, "Lone Star Token")
	local message = string.format("Lone Star Token %d/%d!  +%s", count, #CollectibleData.Positions, Format.Money(SETTINGS.CashEach))
	if count % SETTINGS.MilestoneEvery == 0 then
		EconomyService:AddCash(player, SETTINGS.MilestoneCash, "Token milestone")
		message ..= string.format("   MILESTONE BONUS +%s!", Format.Money(SETTINGS.MilestoneCash))
	end
	if count == #CollectibleData.Positions then
		message = "YOU FOUND EVERY LONE STAR TOKEN IN DALLAS! Legend."
	end
	RemoteService:FireClient(player, "Notify", message)
	push(player, data)
end

function CollectibleService:Init() end

function CollectibleService:Start()
	RemoteService:Connect("CollectToken", collect)
	DataService:OnPlayerLoaded(function(player, data)
		push(player, data)
	end)
	print(string.format("[CollectibleService] Ready: %d Lone Star Tokens hidden", #CollectibleData.Positions))
end

return CollectibleService
