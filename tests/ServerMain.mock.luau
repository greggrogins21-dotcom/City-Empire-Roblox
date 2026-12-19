local function run(failAt)
	local started = {}
	local attributes = {}
	local services = {}
	function services:FindFirstChild(name)
		return name
	end
	local replication = {}
	function replication:WaitForChild()
		return self
	end
	function replication:SetAttribute(name, value)
		attributes[name] = value
	end
	local env = setmetatable({
		game = {
			GetService = function(_, name)
				if name == "ServerScriptService" then
					return { WaitForChild = function() return services end }
				end
				return replication
			end,
		},
		require = function(name)
			if name == replication then
				return { GameName = "Mock", Version = "1" }
			end
			return {
				Init = function()
					assert(failAt ~= name .. ".Init", "mock init failure")
				end,
				Start = function()
					assert(failAt ~= name .. ".Start", "mock start failure")
					started[name] = true
				end,
			}
		end,
		warn = function() end,
	}, { __index = getfenv() })
	local ok = pcall(setfenv(loadServerMain, env))
	return ok, started, attributes.ServerReady
end

local ok, started, ready = run(nil)
assert(ok and ready and started.BusinessService and started.RaceService and started.MissionService)
ok, started, ready = run("TownService.Start")
assert(ok and ready and not started.CountryService and not started.RaceService and not started.InteriorService)
assert(started.EconomyService and started.MissionService)
ok, started, ready = run("DataService.Init")
assert(not ok and ready == false and next(started) == nil)
ok, started, ready = run("DataService.Start")
assert(not ok and ready == false and not started.EconomyService and not started.BusinessService)
print("ServerMain mocked service prerequisites and readiness passed")
