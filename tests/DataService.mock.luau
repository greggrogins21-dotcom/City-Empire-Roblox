local Schema = require("../src/server/Infrastructure/ProfileSchema")
local Lease = require("../src/server/Infrastructure/ProfileLease")
local ReceiptGrant = require("../src/server/Infrastructure/ReceiptGrant")
local Money = require("../src/server/Infrastructure/Money")
local Diagnostics = require("../src/server/Infrastructure/Diagnostics")
local Environment = require("../src/server/Infrastructure/Environment")
local MemoryProfileStore = require("../src/server/Infrastructure/MemoryProfileStore")
local defaults = { StartingCash = 100, StartingBank = 200, MaxMoney = 1000 }

local function makeStore()
	local store = { records = {}, failAfterWrite = 0, blocked = false }
	function store:UpdateAsync(key, transform)
		assert(not self.blocked, "mock store unavailable")
		local old = self.records[key]
		local updated = transform(if old then Schema.copy(old) else nil)
		if not updated then
			return nil
		end
		self.records[key] = Schema.copy(updated)
		if self.failAfterWrite > 0 then
			self.failAfterWrite -= 1
			error("mock lost response after commit")
		end
		return Schema.copy(updated)
	end
	return store
end

local function harness(store, token)
	local now = 100
	local queue = {}
	local function spawn(fn, ...)
		table.insert(queue, { thread = coroutine.create(fn), args = table.pack(...), at = now })
	end
	local function advance(seconds)
		local deadline = now + seconds
		while true do
			local index
			for i, entry in queue do
				if entry.at <= deadline and (not index or entry.at < queue[index].at) then
					index = i
				end
			end
			if not index then
				break
			end
			local entry = table.remove(queue, index)
			now = math.max(now, entry.at)
			local ok, delay = coroutine.resume(entry.thread, table.unpack(entry.args, 1, entry.args.n))
			assert(ok, delay)
			if coroutine.status(entry.thread) ~= "dead" then
				table.insert(queue, { thread = entry.thread, args = {}, at = now + delay })
			end
		end
		now = deadline
	end
	local function signal()
		local listeners = {}
		local signal = {
			callback = function(...)
				for _, listener in listeners do
					spawn(listener, ...)
				end
			end,
		}
		function signal:Connect(callback)
			table.insert(listeners, callback)
		end
		return signal
	end
	local players = { PlayerAdded = signal(), PlayerRemoving = signal(), GetPlayers = function() return {} end }
	local objects = {}
	function objects:WaitForChild(name)
		return name
	end
	local modules = {
		ProfileLease = Lease, ProfileSchema = Schema, Diagnostics = Diagnostics,
		Environment = Environment, MemoryProfileStore = MemoryProfileStore,
		EnvironmentConfig = {
			ProductionUniverseId = 10, ProductionPlaceId = 11, ProductionEnabled = false,
			StagingUniverseId = 20, StagingPlaceId = 21,
		},
		Config = { Economy = defaults, Data = { AutosaveInterval = 180 } },
	}
	local selectedStore
	local services = {
		Players = players,
		RunService = { IsStudio = function() return true end },
		HttpService = { GenerateGUID = function() return token end },
		DataStoreService = {
			GetDataStore = function(_, name)
				selectedStore = name
				return store
			end,
		},
		ReplicatedStorage = { WaitForChild = function() return objects end },
	}
	local fakeGame = {
		JobId = "",
		GameId = 20,
		PlaceId = 21,
		GetService = function(_, name) return services[name] end,
		BindToClose = function(self, callback) self.close = callback end,
	}
	local env = setmetatable({
		game = fakeGame,
		script = { Parent = { Parent = { WaitForChild = function() return objects end } } },
		require = function(name) return assert(modules[name], name) end,
		warn = function() end,
		task = { wait = function(n) coroutine.yield(n or 0.01) end, spawn = spawn, defer = spawn },
		os = { time = function() return math.floor(now) end, clock = function() return now end },
	}, { __index = getfenv() })
	local service = setfenv(loadDataService, env)()
	service:Init()
	service:Start()
	assert(selectedStore == "PlayerData_Staging_v1" and service:GetEnvironment() == "Staging")

	local player = {
		UserId = 42,
		Parent = players,
		SetAttribute = function(self, name, value) self[name] = value end,
		Kick = function(self) self.kicked = true end,
	}
	function players:GetPlayerByUserId(id)
		return if player.UserId == id and player.Parent == self then player else nil
	end
	return {
		player = player,
		service = service,
		join = function() spawn(players.PlayerAdded.callback, player) end,
		leave = function()
			spawn(players.PlayerRemoving.callback, player)
			player.Parent = nil
		end,
		advance = advance,
		jump = function(seconds) now += seconds end,
		flush = function()
			local success
			spawn(function() success = service:Flush(player) end)
			advance(10)
			return success
		end,
		close = function()
			spawn(fakeGame.close)
			advance(26)
		end,
		attachStoreService = function()
			local marketplace = {
				PromptGamePassPurchaseFinished = signal(),
			}
			services.MarketplaceService = marketplace
			local bundle = { Key = "Bundle", Name = "Mock Bundle", OneTime = true, Rewards = { Cash = 20, Vehicle = "Sedan" } }
			modules.ShopData = {
				Products = { bundle },
				Passes = {},
				ProductById = function(id) return if id == 7 then bundle else nil end,
			}
			modules.DataService = setmetatable({ GetEnvironment = function() return "Production" end }, { __index = service })
			modules.VehicleData = { Get = function() return {} end }
			modules.HomeData = {}
			modules.Format = { Money = tostring }
			modules.RemoteService = { FireClient = function() end }
			modules.EconomyService = {
				ExchangeCash = function(_, target, debit, credit)
					local data = service:GetData(target)
					return Money.cash(data, debit, credit, 1000)
				end,
			}
			modules.ReceiptGrant = ReceiptGrant
			env.script.Parent.WaitForChild = objects.WaitForChild
			env.Enum = { ProductPurchaseDecision = { NotProcessedYet = "pending", PurchaseGranted = "granted" } }
			setfenv(loadStoreService, env)():Start()
			return function(id)
				local result
				spawn(function()
					result = marketplace.ProcessReceipt({ PlayerId = player.UserId, ProductId = 7, PurchaseId = id })
				end)
				advance(6)
				return result
			end
		end,
	}
end

local key = "Player_42"
local store = makeStore()
store.records[key] = { Version = 1, Data = { Cash = 250, Vehicles = { Sedan = true } } }
store.failAfterWrite = 1
local first = harness(store, "first")
local callbacks = 0
first.service:OnPlayerLoaded(function() callbacks += 1 end)
first.join()
first.join()
first.advance(3)
assert(callbacks == 1 and first.player.ProfileLoaded)
assert(store.records[key].Version == 2 and first.service:GetData(first.player).Vehicles.Sedan)
assert(first.service:GetData(first.player).Stats.Joins == 1)

local second = harness(store, "second")
second.join()
second.advance(32)
assert(second.player.kicked and not second.service:IsLoaded(second.player))
assert(store.records[key].Lock.Token == "first")

first.service:GetData(first.player).Cash = 999
store.failAfterWrite = 1
first.leave()
first.advance(5)
assert(store.records[key].Data.Cash == 999 and store.records[key].Lock == nil)
assert(not first.service:IsLoaded(first.player))

local third = harness(store, "third")
third.join()
third.advance(0)
third.service:GetData(third.player).Cash = 800
third.close()
assert(store.records[key].Data.Cash == 800 and store.records[key].Lock == nil)

for _, replaceLock in { false, true } do
	local stale = harness(store, "stale")
	stale.join()
	stale.advance(0)
	stale.service:GetData(stale.player).Cash = 500
	store.records[key].Lock = if replaceLock then Lease.new("other", "other", 100) else nil
	assert(stale.flush() == false and not stale.service:IsLoaded(stale.player) and stale.player.kicked)
	assert(store.records[key].Data.Cash == 800)
	store.records[key].Lock = nil
end

local unavailable = harness(makeStore(), "unavailable")
unavailable.join()
unavailable.advance(0)
unavailable.jump(Lease.Duration)
assert(not unavailable.service:IsLoaded(unavailable.player))

local failedStore = makeStore()
failedStore.blocked = true
local failedJoin = harness(failedStore, "blocked")
failedJoin.join()
failedJoin.advance(5)
assert(failedJoin.player.kicked and failedStore.records[key] == nil)
print("DataService mocked acquisition, retry, fencing, release and shutdown passed")

local purchases = makeStore()
local buyer = harness(purchases, "buyer")
local receipt = buyer.attachStoreService()
assert(receipt("receipt-1") == "pending")
buyer.join()
buyer.advance(0)
purchases.blocked = true
assert(receipt("receipt-1") == "pending")
assert(purchases.records[key].Data.Cash == 100 and not purchases.records[key].Data.Unlocks.ReceiptLedger)
purchases.blocked = false
purchases.failAfterWrite = 3
assert(receipt("receipt-1") == "pending")
assert(purchases.records[key].Data.Cash == 120 and purchases.records[key].Data.Vehicles.Owned.Sedan)
assert(purchases.records[key].Data.Unlocks.ReceiptLedger["receipt-1"] == 7)
assert(receipt("receipt-1") == "granted")
assert(receipt("receipt-2") == "pending")
assert(purchases.records[key].Data.Cash == 120)
buyer.leave()
buyer.advance(0)
local returning = harness(purchases, "returning")
returning.join()
returning.advance(0)
assert(returning.attachStoreService()("receipt-1") == "granted")
assert(purchases.records[key].Data.Cash == 120)
print("StoreService mocked deferred receipt, unknown write outcome and replay passed")
