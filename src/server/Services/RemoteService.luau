-- RemoteService
-- Location: ServerScriptService > Services > RemoteService (ModuleScript)
-- Creates every remote listed in Shared > Remotes, and is the ONLY way
-- other server code should listen to or talk to clients.
-- Every incoming request is rate-limited (anti-spam) and error-protected.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local RemoteService = {}

local events = {}    -- [name] = RemoteEvent
local functions = {} -- [name] = RemoteFunction
local callLog = {}   -- [player] = { [remoteName] = { count = n, windowStart = t } }

-- Returns true if this player is sending this remote too fast
local function isRateLimited(player, remoteName)
	local now = os.clock()
	local playerLog = callLog[player]
	if not playerLog then
		playerLog = {}
		callLog[player] = playerLog
	end

	local entry = playerLog[remoteName]
	if not entry or (now - entry.windowStart) >= Config.Network.RateLimitWindow then
		playerLog[remoteName] = { count = 1, windowStart = now }
		return false
	end

	entry.count += 1
	if entry.count == Config.Network.RateLimitMaxCalls + 1 then
		warn(string.format("[RemoteService] %s is spamming '%s' - ignoring extra calls", player.Name, remoteName))
	end
	return entry.count > Config.Network.RateLimitMaxCalls
end

local function getOrCreate(folder, className, name)
	local existing = folder:FindFirstChild(name)
	if existing and existing:IsA(className) then
		return existing
	end
	if existing then
		existing:Destroy()
	end
	local remote = Instance.new(className)
	remote.Name = name
	remote.Parent = folder
	return remote
end

function RemoteService:Init()
	local folder = ReplicatedStorage:FindFirstChild(Remotes.FOLDER_NAME)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = Remotes.FOLDER_NAME
		folder.Parent = ReplicatedStorage
	end

	for _, name in Remotes.Events do
		events[name] = getOrCreate(folder, "RemoteEvent", name)
	end
	for _, name in Remotes.Functions do
		functions[name] = getOrCreate(folder, "RemoteFunction", name)
	end

	Players.PlayerRemoving:Connect(function(player)
		callLog[player] = nil
	end)

	print(string.format("[RemoteService] Ready: %d events, %d functions", #Remotes.Events, #Remotes.Functions))
end

function RemoteService:Start()
	-- Nothing to start; other services call Connect/SetFunction during their Start()
end

-- Listen for a RemoteEvent from clients.
-- handler(player, ...) - remember: everything after 'player' comes from the client and can't be trusted!
function RemoteService:Connect(name, handler)
	local remote = events[name]
	if not remote then
		error("[RemoteService] Unknown RemoteEvent '" .. tostring(name) .. "' - add it to Shared > Remotes", 2)
	end

	remote.OnServerEvent:Connect(function(player, ...)
		if isRateLimited(player, name) then
			return
		end
		local ok, err = pcall(handler, player, ...)
		if not ok then
			warn(string.format("[RemoteService] Error handling '%s' from %s: %s", name, player.Name, tostring(err)))
		end
	end)
end

-- Answer a RemoteFunction from clients (client asks, server returns a reply)
function RemoteService:SetFunction(name, handler)
	local remote = functions[name]
	if not remote then
		error("[RemoteService] Unknown RemoteFunction '" .. tostring(name) .. "' - add it to Shared > Remotes", 2)
	end

	remote.OnServerInvoke = function(player, ...)
		if isRateLimited(player, name) then
			return nil
		end
		local results = table.pack(pcall(handler, player, ...))
		if not results[1] then
			warn(string.format("[RemoteService] Error in function '%s' from %s: %s", name, player.Name, tostring(results[2])))
			return nil
		end
		return table.unpack(results, 2, results.n)
	end
end

-- Send a message to one player
function RemoteService:FireClient(player, name, ...)
	local remote = events[name]
	if not remote then
		warn("[RemoteService] Tried to fire unknown event '" .. tostring(name) .. "'")
		return
	end
	if player.Parent ~= Players then
		return -- player already left
	end
	remote:FireClient(player, ...)
end

-- Send a message to everyone
function RemoteService:FireAllClients(name, ...)
	local remote = events[name]
	if not remote then
		warn("[RemoteService] Tried to fire unknown event '" .. tostring(name) .. "'")
		return
	end
	remote:FireAllClients(...)
end

return RemoteService
