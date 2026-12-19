-- Paste into the Studio command bar during a test session.
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
assert(RunService:IsStudio() and RunService:IsRunning(), "Start a Studio test first")

local function snapshot()
	local descendants = workspace:GetDescendants()
	local parts = 0
	for _, instance in descendants do
		if instance:IsA("BasePart") then
			parts += 1
		end
	end
	return #descendants, parts, Stats:GetTotalMemoryUsageMb()
end

local function report(samples, firstCount, firstParts, firstMemory)
	table.sort(samples)
	local count, parts, memory = snapshot()
	print(string.format(
		"[Benchmark] context=%s startup_seconds=%.3f samples=%d interval_p50_ms=%.1f interval_p95_ms=%.1f "
			.. "instances=%d->%d parts=%d->%d memory_mb=%.1f->%.1f",
		if RunService:IsClient() then "client" else "server",
		ReplicatedStorage:GetAttribute("ServerStartupSeconds") or -1,
		#samples, samples[math.ceil(#samples * 0.5)] * 1000, samples[math.ceil(#samples * 0.95)] * 1000,
		firstCount, count, firstParts, parts, firstMemory, memory
	))
end

local function sample()
	local firstCount, firstParts, firstMemory = snapshot()
	local deltas = {}
	local signal = if RunService:IsClient() then RunService.PreRender else RunService.Heartbeat
	local connection = signal:Connect(function(delta)
		table.insert(deltas, delta)
	end)
	task.delay(60, function()
		connection:Disconnect()
		if #deltas > 0 then
			report(deltas, firstCount, firstParts, firstMemory)
		end
	end)
end

task.spawn(sample)
