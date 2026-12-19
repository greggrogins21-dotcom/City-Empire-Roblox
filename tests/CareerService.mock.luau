local Progress = require("../src/server/Infrastructure/CareerProgress")

local vector = {}
local function vec(x, y, z)
	return setmetatable({ X = x, Y = y, Z = z }, vector)
end
function vector.__add(a, b)
	return vec(a.X + b.X, a.Y + b.Y, a.Z + b.Z)
end
function vector.__sub(a, b)
	return vec(a.X - b.X, a.Y - b.Y, a.Z - b.Z)
end
function vector.__index(v, key)
	assert(key == "Magnitude")
	return math.sqrt(v.X ^ 2 + v.Y ^ 2 + v.Z ^ 2)
end

local function folder()
	return { WaitForChild = function(_, name) return name end }
end
local modules = {
	Config = { Vehicles = { DealershipPosition = vec(38, 0, 40) }, Bank = { ATMPositions = { vec(0, 0, 0), vec(15, 0, 0) } } },
	NPCData = { NPCs = { Marco = { Position = vec(0, 0, 446) }, Dex = { Position = vec(444, 0, 0) }, Tia = { Position = vec(784, 0, 0) } } },
	TownData = { Mill = { Center = vec(-1700, 0, 1700) } },
	CareerProgress = Progress,
	Format = { Money = tostring },
}
local env = setmetatable({
	script = { Parent = folder() },
	require = function(name) return assert(modules[name], name) end,
	Vector3 = { new = vec, zero = vec(0, 0, 0) },
}, { __index = getfenv() })
local jobs = setfenv(loadCareerData, env)()
modules.CareerData = jobs
assert(#jobs.List == 6)
local seen = {}
for _, job in jobs.List do
	assert(not seen[job.Id] and job.Wage > 0 and job.Level > 0)
	seen[job.Id] = true
	assert((job.Route and #job.Route == 4) or job.ChoreEvent)
end

local data = { Job = "", Level = 1, Cash = 10, Careers = {} }
local heart = { Health = 100 }
local root = { Position = vec(0, 0, 0) }
local player = {
	Character = {
		FindFirstChildOfClass = function() return heart end,
		FindFirstChild = function() return root end,
	},
}
local now = 100
local creditAllowed = true
local action, event, leave
local tags = {}
local function site(eventId)
	local target = {
		Position = vec(0, 0, 0),
		IsDescendantOf = function() return true end,
		FindFirstChildOfClass = function() return { ActionText = "Mock task", ObjectText = "Mock site" } end,
	}
	tags[target] = "Career_" .. eventId
	return target
end
local feed, stalls = site("RanchChore"), site("RanchChore")
local services = {
	Players = { PlayerRemoving = { Connect = function(_, fn) leave = fn end } },
	ReplicatedStorage = { WaitForChild = function() return folder() end },
	CollectionService = {
		HasTag = function(_, target, tag) return tags[target] == tag end,
		GetTagged = function(_, tag)
			local result = {}
			for target, known in tags do
				if known == tag then
					table.insert(result, target)
				end
			end
			return result
		end,
	},
}
env.game = { GetService = function(_, name) return assert(services[name]) end }
env.script.Parent.Parent = { WaitForChild = function() return folder() end }
env.os = { clock = function() return now end, time = function() return now end }
env.task = { spawn = function() end }
modules.DataService = { GetData = function() return data end }
modules.EconomyService = {
	AddCash = function(_, _, amount)
		if not creditAllowed then
			return false
		end
		data.Cash += amount
		return true
	end,
}
modules.ProgressionService = { AddXP = function() end }
modules.GameEvents = {
	Connect = function(fn) event = fn end,
	Fire = function() end,
}
modules.RemoteService = {
	SetFunction = function(_, name, fn)
		assert(name == "CareerAction")
		action = fn
	end,
	OnClientReady = function() end,
	FireClient = function() end,
}
setfenv(loadCareerService, env)():Start()

assert(not action(player, "Apply", "Construction"))
assert(action(player, "Apply", "Logistics"))
assert(action(player, "Start"))
assert(not action(player, "Work"))
local logistics = jobs.Get("Logistics")
root.Position = logistics.Route[1].Position
assert(action(player, "Work"))
assert(not action(player, "Work"))
root.Position = logistics.Route[2].Position
assert(action(player, "Work"))
assert(not action(player, "CollectPay"))
now += 30
creditAllowed = false
assert(not action(player, "CollectPay") and data.Cash == 10)
creditAllowed = true
assert(action(player, "CollectPay") and data.Cash == 10 + logistics.Wage)
assert(not action(player, "CollectPay") and not action(player, "Start"))
assert(data.Careers.Logistics.XP == 30 and data.Careers.Logistics.Shifts == 1)
leave(player)
local success, board = action(player, "Board")
assert(success and board.Current == "Logistics" and not board.Shift)
assert(action(player, "Apply", "Agriculture"))
assert(action(player, "Start"))
event(player, "RanchChore", 1, feed)
event(player, "RanchChore", 1, feed)
success, board = action(player, "Board")
assert(success and board.Shift.Done == 1)
event(player, "RanchChore", 1, stalls)
now += 30
assert(action(player, "CollectPay"))
assert(data.Careers.Agriculture.Shifts == 1)
assert(action(player, "Resign") and data.Job == "")
print("CareerService mocked application, shift, payout, duplicate chore and reconnect passed")
