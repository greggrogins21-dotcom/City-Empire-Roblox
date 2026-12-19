-- DataService
-- Location: ServerScriptService > Services > DataService (ModuleScript)
-- Loads, autosaves and saves every player's data safely.
-- Other server systems read data with DataService:GetData(player).
-- RULE: only EconomyService may change Cash or Bank; only ProgressionService may change XP or Level.

local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local RemoteService = require(script.Parent:WaitForChild("RemoteService"))

local DataService = {}

----------------------------------------------------------------------
-- Settings
----------------------------------------------------------------------
local STORE_NAME = "PlayerData_v1"   -- NEVER rename this after players have played, or everyone's save "disappears"
local KEY_PREFIX = "Player_"
local DATA_VERSION = 1               -- bump this when we change the save layout in a big way
local MAX_RETRIES = 3                -- attempts per DataStore request
local LOCK_WAIT_ATTEMPTS = 6         -- how many times to wait for another server to let go of a save
local LOCK_WAIT_SECONDS = 5          -- seconds between those waits
local SERVER_ID = if game.JobId ~= "" then game.JobId else "Studio"

-- What a brand-new player starts with.
-- To add a new saved value later, add it here; old saves get it automatically.
local TEMPLATE = {
	Cash = Config.Economy.StartingCash,
	Bank = Config.Economy.StartingBank,
	Level = 1,
	XP = 0,
	Reputation = 0,
	Job = "",
	Properties = {},
	Businesses = {},
	Vehicles = {},
	Unlocks = {},
	Missions = {
		Completed = {}, -- [missionId] = true
		Active = {}, -- { Id, Step, Progress, Collected } or empty when no mission
	},
	Stats = {
		Joins = 0,
		PlayTime = 0, -- seconds
		TotalEarned = 0,
	},
	Settings = {},
}

----------------------------------------------------------------------
-- Internal state
----------------------------------------------------------------------
local store = nil
local profiles = {}         -- [player] = { Data, LastPlayTick, Saving, Released }
local loadedCallbacks = {}  -- functions to call when a player's data finishes loading

----------------------------------------------------------------------
-- Helpers
----------------------------------------------------------------------
local function deepCopy(original)
	local copy = {}
	for key, value in original do
		copy[key] = if typeof(value) == "table" then deepCopy(value) else value
	end
	return copy
end

-- Adds any fields from the template that an older save is missing
local function reconcile(data, template)
	for key, value in template do
		if data[key] == nil then
			data[key] = if typeof(value) == "table" then deepCopy(value) else value
		elseif typeof(value) == "table" and typeof(data[key]) == "table" then
			reconcile(data[key], value)
		end
	end
end

-- Upgrades old save layouts to the current one (nothing to upgrade yet)
local function migrate(record)
	-- Example for the future:
	-- if record.Version < 2 then ... change record.Data ... end
	record.Version = DATA_VERSION
end

local function getKey(player)
	return KEY_PREFIX .. player.UserId
end

-- Runs a DataStore request, retrying if Roblox's servers have a hiccup
local function withRetries(requestFunction)
	local lastError = nil
	for attempt = 1, MAX_RETRIES do
		local ok, result = pcall(requestFunction)
		if ok then
			return true, result
		end
		lastError = result
		warn(string.format("[DataService] DataStore request failed (attempt %d/%d): %s", attempt, MAX_RETRIES, tostring(result)))
		if attempt < MAX_RETRIES then
			task.wait(attempt * 2)
		end
	end
	return false, lastError
end

-- Adds the time played since the last save to Stats.PlayTime
local function updatePlayTime(profile)
	local elapsed = os.clock() - profile.LastPlayTick
	local wholeSeconds = math.floor(elapsed)
	profile.Data.Stats.PlayTime += wholeSeconds
	profile.LastPlayTick += wholeSeconds
end

----------------------------------------------------------------------
-- Loading
----------------------------------------------------------------------
-- Loads a player's save and "checks it out" (session lock) for this server.
-- Returns the record, or nil + error message.
local function loadRecord(player)
	local key = getKey(player)

	for lockAttempt = 1, LOCK_WAIT_ATTEMPTS + 1 do
		-- After waiting long enough, assume the other server crashed and take over the save
		local takeOverLock = lockAttempt > LOCK_WAIT_ATTEMPTS
		local lockedElsewhere = false

		local ok, result = withRetries(function()
			return store:UpdateAsync(key, function(record)
				lockedElsewhere = false
				record = record or { Version = DATA_VERSION, Data = deepCopy(TEMPLATE) }

				local lock = record.Lock
				local lockTime = lock and tonumber(lock.Time)
				local stale = if lockTime then os.time() - lockTime >= math.max(120, Config.Data.AutosaveInterval * 3) else takeOverLock
				if lock and lock.ServerId ~= SERVER_ID and not stale then
					lockedElsewhere = true
					return nil -- cancel: don't write anything
				end

				record.Lock = { ServerId = SERVER_ID, Time = os.time() }
				return record
			end)
		end)

		if not ok then
			return nil, result
		end
		if not lockedElsewhere then
			return result
		end
		if player.Parent ~= Players then
			return nil, "player left while waiting"
		end

		warn(string.format("[DataService] %s's data is still in use by another server, waiting (%d/%d)", player.Name, lockAttempt, LOCK_WAIT_ATTEMPTS))
		task.wait(LOCK_WAIT_SECONDS)
	end

	return nil, "could not get the session lock"
end

----------------------------------------------------------------------
-- Saving
----------------------------------------------------------------------
-- release = true means this is the final save (player leaving / server closing)
local function saveProfile(player, profile, release)
	-- Wait if a save for this player is already running
	while profile.Saving do
		task.wait()
	end
	if profile.Released then
		return true -- already did the final save
	end

	profile.Saving = true
	updatePlayTime(profile)

	local lostLock = false
	local ok, err = withRetries(function()
		return store:UpdateAsync(getKey(player), function(record)
			lostLock = false
			-- Never overwrite a save that another server has taken over
			if not record or not record.Lock or record.Lock.ServerId ~= SERVER_ID then
				lostLock = true
				return nil
			end
			record = record or {}
			record.Version = DATA_VERSION
			record.Data = profile.Data
			record.Lock = if release then nil else { ServerId = SERVER_ID, Time = os.time() }
			return record
		end)
	end)

	if lostLock or (release and ok) then
		profile.Released = true
	end
	profile.Saving = false

	if lostLock then
		warn("[DataService] Another server took over " .. player.Name .. "'s data; this server will stop saving it")
		return false
	end
	if not ok then
		warn("[DataService] Could not save " .. player.Name .. ": " .. tostring(err))
		return false
	end

	print(string.format("[DataService] Saved %s's data%s", player.Name, if release then " (final save)" else ""))
	return true
end

----------------------------------------------------------------------
-- Player join / leave
----------------------------------------------------------------------
local function onPlayerAdded(player)
	local record, err = loadRecord(player)

	local profile = nil
	if record then
		migrate(record)
		reconcile(record.Data, TEMPLATE)
		profile = {
			Data = record.Data,
			LastPlayTick = os.clock(),
			Saving = false,
			Released = false,
		}
	end

	-- Player left while we were loading: give the save back and stop
	if player.Parent ~= Players then
		if profile then
			saveProfile(player, profile, true)
		end
		return
	end

	-- Loading failed: kick rather than let them play on a blank save
	if not profile then
		warn("[DataService] Failed to load " .. player.Name .. ": " .. tostring(err))
		player:Kick("City Empire couldn't load your save, so we stopped you from playing on a blank one. Please rejoin in a minute.")
		return
	end

	profiles[player] = profile
	profile.Data.Stats.Joins += 1

	print(string.format("[DataService] Loaded %s's data (visit #%d, cash $%d)", player.Name, profile.Data.Stats.Joins, profile.Data.Cash))
	RemoteService:FireClient(player, "Notify", string.format("Save loaded! Visit #%d", profile.Data.Stats.Joins))

	for _, callback in loadedCallbacks do
		task.spawn(callback, player, profile.Data)
	end
end

local function onPlayerRemoving(player)
	local profile = profiles[player]
	if not profile then
		return -- still loading; onPlayerAdded handles this case
	end
	local saved = saveProfile(player, profile, true)
	if saved or profile.Released then
		profiles[player] = nil
	end
end

----------------------------------------------------------------------
-- Lifecycle (called by ServerMain)
----------------------------------------------------------------------
function DataService:Init()
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = result
	else
		warn("[DataService] Could not open DataStore: " .. tostring(result))
	end
end

function DataService:Start()
	if not store then
		warn("[DataService] No DataStore available - saving is OFF. Is the game published with API access enabled?")
		return
	end

	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)

	-- Players who joined before this script started (common in Studio)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end

	-- Autosave loop
	task.spawn(function()
		while true do
			task.wait(Config.Data.AutosaveInterval)
			local snapshot = {}
			for player, profile in profiles do
				table.insert(snapshot, { player, profile })
			end
			for _, entry in snapshot do
				task.spawn(function()
					local player, profile = entry[1], entry[2]
					local leaving = player.Parent ~= Players
					local saved = saveProfile(player, profile, leaving)
					if leaving and (saved or profile.Released) and profiles[player] == profile then
						profiles[player] = nil
					end
				end)
				task.wait(0.5) -- spread saves out so we don't hit Roblox's request limits
			end
		end
	end)

	-- Server shutting down: final-save everyone before it closes (Roblox allows ~30 seconds)
	game:BindToClose(function()
		local pending = 0
		for player, profile in profiles do
			pending += 1
			task.spawn(function()
				saveProfile(player, profile, true)
				pending -= 1
			end)
		end
		local started = os.clock()
		while pending > 0 and os.clock() - started < 25 do
			task.wait()
		end
	end)

	print("[DataService] Ready (store: " .. STORE_NAME .. ")")
end

----------------------------------------------------------------------
-- Public API for other services
----------------------------------------------------------------------
-- Returns the player's data table, or nil if not loaded yet
function DataService:GetData(player)
	local profile = profiles[player]
	return if profile then profile.Data else nil
end

function DataService:IsLoaded(player)
	return profiles[player] ~= nil
end

-- callback(player, data) runs for every player whose data loads (including ones already loaded)
function DataService:OnPlayerLoaded(callback)
	table.insert(loadedCallbacks, callback)
	for player, profile in profiles do
		task.spawn(callback, player, profile.Data)
	end
end

return DataService
