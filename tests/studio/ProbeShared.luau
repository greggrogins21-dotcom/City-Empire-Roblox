local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local Storage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Probe = {}

function Probe.waitFor(predicate, seconds)
	local deadline = os.clock() + seconds
	repeat
		local result = predicate()
		if result then
			return result
		end
		task.wait(0.2)
	until os.clock() >= deadline
	return nil
end

function Probe.check(id, expected, condition)
	print(string.format("[DallasAcceptance] id=%s result=%s context=%s expected=%s",
		id, if condition then "pass" else "fail", if RunService:IsClient() then "client" else "server", expected))
end

function Probe.measure()
	local parts = 0
	local instances = workspace:GetDescendants()
	for _, object in instances do
		if object:IsA("BasePart") then
			parts += 1
		end
	end
	local instanceCount = #instances
	instances = nil
	local memoryBefore = Stats:GetTotalMemoryUsageMb()
	local samples = {}
	local connection = (if RunService:IsClient() then RunService.PreRender else RunService.Heartbeat):Connect(function(delta)
		table.insert(samples, delta * 1000)
	end)
	task.wait(60)
	connection:Disconnect()
	if #samples == 0 then
		return
	end
	table.sort(samples)
	print(string.format(
		"[DallasPerformance] context=%s players=%d samples=%d startup_seconds=%.3f p50_ms=%.2f p95_ms=%.2f instances=%d parts=%d memory_mb=%.1f->%.1f",
		if RunService:IsClient() then "client" else "server", #Players:GetPlayers(), #samples,
		Storage:GetAttribute("ServerStartupSeconds") or -1, samples[math.ceil(#samples * 0.5)],
		samples[math.ceil(#samples * 0.95)], instanceCount, parts, memoryBefore, Stats:GetTotalMemoryUsageMb()
	))
end

return Probe
