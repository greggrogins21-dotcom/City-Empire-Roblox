-- Studio-only test navigation and server measurements. Never runs in live servers.
local Run = game:GetService("RunService")
if not Run:IsStudio() then return end
local Players = game:GetService("Players")
local Stats = game:GetService("Stats")
local places = {
    motor = Vector3.new(545, 5, -4240),
    board = Vector3.new(545, 5, -4257),
    plan = Vector3.new(563, 5, -4257),
    license = Vector3.new(516, 5, -4271),
    finish = Vector3.new(527, 5, -4257),
    sedan = Vector3.new(519, 5, -4195),
    truck = Vector3.new(553, 5, -4195),
    coupe = Vector3.new(587, 5, -4195),
    plano = Vector3.new(64, 5, -1720),
    irving = Vector3.new(-1720, 5, -64),
    mesquite = Vector3.new(1720, 5, 64),
    arlington = Vector3.new(-64, 5, 1720),
}
local function hook(player)
    player.Chatted:Connect(function(message)
        if message:lower() == "/motorcheck instant" then
            local root = workspace:FindFirstChild("TrinityMotorWorks")
            if root then
                for _, item in root:GetDescendants() do
                    if item:IsA("ProximityPrompt") then item.HoldDuration = 0 end
                end
                print("[MotorWorks test] Instant prompts enabled for this Studio session")
            end
            return
        end
        local destination = message:lower():match("^/motorcheck%s+(%w+)$")
        local point = destination and places[destination]
        if point and player.Character then
            player.Character:PivotTo(CFrame.new(point))
            print("[MotorWorks test] Moved test player to "..destination)
        end
    end)
end
Players.PlayerAdded:Connect(hook)
for _, p in Players:GetPlayers() do hook(p) end
task.delay(15, function()
    local root = workspace:FindFirstChild("TrinityMotorWorks")
    local count = root and #root:GetDescendants() or 0
    local ok, memory = pcall(function() return Stats:GetTotalMemoryUsageMb() end)
    print(string.format("[MotorWorks test] Showroom descendants %d; server memory %s MB",
        count, ok and string.format("%.1f",memory) or "unavailable"))
end)
