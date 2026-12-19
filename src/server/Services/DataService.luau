local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local infrastructure = script.Parent.Parent:WaitForChild("Infrastructure")
local ProfileLease = require(infrastructure:WaitForChild("ProfileLease"))
local ProfileSchema = require(infrastructure:WaitForChild("ProfileSchema"))
local Diagnostics = require(infrastructure:WaitForChild("Diagnostics"))
local Environment = require(infrastructure:WaitForChild("Environment"))
local EnvironmentConfig = require(infrastructure:WaitForChild("EnvironmentConfig"))
local MemoryProfileStore = require(infrastructure:WaitForChild("MemoryProfileStore"))

local DataService = {}
local SERVER_ID = if game.JobId ~= "" then game.JobId else "Studio"
local SAVE_INTERVAL = math.clamp(Config.Data.AutosaveInterval, 15, ProfileLease.Duration / 3)
local MAX_RETRIES = 3

local store
local environment
local profiles = {}
local loading = {}
local loadedCallbacks = {}
local closing = false

local function report(player, operation, code)
	Diagnostics.increment("data." .. operation .. ".errors")
	warn(string.format("[DataService] user=%d operation=%s code=%s", player.UserId, operation, tostring(code)))
end

local function request(player, operation, transform)
	for attempt = 1, MAX_RETRIES do
		local ok, result = pcall(function()
			return store:UpdateAsync("Player_" .. player.UserId, function(record, keyInfo)
				local updated = transform(record)
				if not updated then
					return nil
				end
				if keyInfo then
					return updated, keyInfo:GetUserIds(), keyInfo:GetMetadata()
				end
				return updated
			end)
		end)
		if ok then
			return true, result
		end
		report(player, operation, "datastore_error_" .. attempt)
		if attempt < MAX_RETRIES then
			task.wait(2 ^ (attempt - 1) + math.random() * 0.25)
		end
	end
	return false, nil
end

local function acquire(player, token)
	for attempt = 1, 7 do
		if closing or player.Parent ~= Players then
			return nil, "load_cancelled"
		end
		local rejection
		local ok, stored = request(player, "acquire", function(current)
			local now = os.time()
			local data, reason = ProfileSchema.load(current, Config.Economy)
			if not data then
				rejection = reason
				return nil
			end
			if current and not ProfileLease.canAcquire(current.Lock, token, now) then
				rejection = "already_locked"
				return nil
			end
			local record = if current then table.clone(current) else {}
			record.Version = ProfileSchema.Version
			record.Data = data
			record.Lock = ProfileLease.new(SERVER_ID, token, now)
			return record
		end)
		if ok and stored and ProfileLease.owns(stored.Lock, token, os.time()) then
			return stored
		end
		if not ok or rejection ~= "already_locked" then
			return nil, rejection or "acquire_failed"
		end
		if attempt < 7 then
			task.wait(5)
		end
	end
	return nil, "already_locked"
end

local function retire(player, profile, code)
	if profiles[player] ~= profile then
		return
	end
	profiles[player] = nil
	player:SetAttribute("ProfileLoaded", false)
	if code then
		report(player, "retire", code)
		if player.Parent == Players and not closing then
			task.defer(function()
				if player.Parent == Players then
					player:Kick("Your Dallas Empire save session expired. Please rejoin to reconnect to your save.")
				end
			end)
		end
	end
end

local function save(player, profile, release)
	while profiles[player] == profile and profile.Saving do
		task.wait()
	end
	if profiles[player] ~= profile or (profile.Closing and not release) then
		return false
	end
	if os.time() >= profile.ExpiresAt then
		retire(player, profile, "lease_expired")
		return false
	end

	profile.Saving = true
	local playTime = math.floor(os.clock() - profile.LastPlayTick)
	profile.LastPlayTick += playTime
	profile.Data.Stats.PlayTime += playTime
	local snapshot = ProfileSchema.copy(profile.Data)

	local releasedPreviously = false
	local ok, stored = request(player, if release then "release" else "save", function(current)
		releasedPreviously = false
		local now = os.time()
		if type(current) ~= "table" then
			return nil
		end
		if release and current.LastReleasedToken == profile.Token then
			-- An earlier attempt committed but its response may have been lost.
			releasedPreviously = true
			return nil
		end
		if current.Version ~= ProfileSchema.Version or not ProfileLease.owns(current.Lock, profile.Token, now) then
			return nil
		end
		local record = table.clone(current)
		record.Data = snapshot
		if release then
			record.Lock = nil
			record.LastReleasedToken = profile.Token
		else
			record.Lock = ProfileLease.new(SERVER_ID, profile.Token, now)
		end
		return record
	end)

	profile.Saving = false
	if not ok then
		profile.NextSave = os.clock() + 5
		return false
	end
	if release and (releasedPreviously or (stored and stored.LastReleasedToken == profile.Token)) then
		retire(player, profile)
		return true
	end
	if not stored or not ProfileLease.owns(stored.Lock, profile.Token, os.time()) then
		retire(player, profile, "lease_lost")
		return false
	end
	profile.ExpiresAt = stored.Lock.ExpiresAt
	profile.NextSave = os.clock() + SAVE_INTERVAL
	return true
end

function DataService:GetData(player)
	local profile = profiles[player]
	if not profile or profile.Closing or closing then
		return nil
	end
	if os.time() >= profile.ExpiresAt - ProfileLease.Margin then
		-- A renewal in flight can still finish. Pause access until we know its outcome.
		if not profile.Saving then
			retire(player, profile, "lease_expiring")
		end
		return nil
	end
	return profile.Data
end

function DataService:IsLoaded(player)
	return self:GetData(player) ~= nil
end

-- Save a stable snapshot under the current fence. False includes unknown write outcomes.
function DataService:Flush(player)
	local profile = profiles[player]
	return profile ~= nil and self:GetData(player) ~= nil and save(player, profile, false)
end

local function dispatchLoaded(player, callback)
	task.spawn(function()
		local data = DataService:GetData(player)
		if data then
			local ok, err = pcall(callback, player, data)
			if not ok then
				report(player, "loaded_callback", err)
			end
		end
	end)
end

function DataService:OnPlayerLoaded(callback)
	table.insert(loadedCallbacks, callback)
	for player in profiles do
		dispatchLoaded(player, callback)
	end
end

local function loadPlayer(player)
	if closing or loading[player] or profiles[player] or player.Parent ~= Players then
		return
	end
	loading[player] = true
	player:SetAttribute("ProfileLoaded", false)
	local token = HttpService:GenerateGUID(false)
	local record, reason = acquire(player, token)
	loading[player] = nil
	if not record then
		report(player, "load", reason)
		if player.Parent == Players and not closing then
			player:Kick("Dallas Empire could not safely load your save. Please rejoin in a minute.")
		end
		return
	end

	local profile = {
		Data = record.Data,
		Token = token,
		ExpiresAt = record.Lock.ExpiresAt,
		LastPlayTick = os.clock(),
		NextSave = os.clock() + SAVE_INTERVAL + math.random() * 10,
	}
	profiles[player] = profile
	if closing or player.Parent ~= Players then
		profile.Closing = true
		task.spawn(save, player, profile, true)
		return
	end
	profile.Data.Stats.Joins += 1
	Diagnostics.increment("data.profiles_loaded")
	player:SetAttribute("ProfileLoaded", true)
	for _, callback in loadedCallbacks do
		dispatchLoaded(player, callback)
	end
end

function DataService:Init()
	environment = Environment.select(RunService:IsStudio(), game.GameId, game.PlaceId, EnvironmentConfig)
	assert(environment.Name ~= "Blocked", "Profile storage is disabled for this experience/place")
	store = if environment.StoreName then DataStoreService:GetDataStore(environment.StoreName)
		else MemoryProfileStore.new(ProfileSchema.copy)
	print("[DataService] environment=" .. environment.Name .. " store=" .. (environment.StoreName or "memory"))
end

function DataService:GetEnvironment()
	return environment and environment.Name
end

function DataService:Start()
	assert(store, "Profile store was not initialized")
	Players.PlayerAdded:Connect(loadPlayer)
	Players.PlayerRemoving:Connect(function(player)
		local profile = profiles[player]
		if profile then
			profile.Closing = true
			profile.NextSave = os.clock()
			player:SetAttribute("ProfileLoaded", false)
			task.defer(save, player, profile, true)
		end
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(loadPlayer, player)
	end

	task.spawn(function()
		while not closing do
			task.wait(1)
			local now = os.clock()
			for player, profile in profiles do
				if not profile.Saving and now >= profile.NextSave then
					task.spawn(save, player, profile, profile.Closing == true)
				end
			end
		end
	end)

	game:BindToClose(function()
		closing = true
		local deadline = os.clock() + 25
		while (next(profiles) or next(loading)) and os.clock() < deadline do
			local now = os.clock()
			for player, profile in profiles do
				if not profile.Closing then
					profile.Closing = true
					profile.NextSave = now
				end
				if not profile.Saving and now >= profile.NextSave then
					task.spawn(save, player, profile, true)
				end
			end
			task.wait(0.5)
		end
		for player in profiles do
			report(player, "shutdown", "save_unconfirmed")
		end
	end)
end

return DataService
