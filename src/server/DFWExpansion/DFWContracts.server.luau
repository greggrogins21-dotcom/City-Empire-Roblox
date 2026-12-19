local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Routes = require(script.Parent:WaitForChild("Routes"))
local services = ServerScriptService:WaitForChild("Services")
local Data = require(services:WaitForChild("DataService"))
local Economy = require(services:WaitForChild("EconomyService"))
local Progression = require(services:WaitForChild("ProgressionService"))
local RemoteService = require(services:WaitForChild("RemoteService"))
while not ReplicatedStorage:GetAttribute("ServerReady") do
    ReplicatedStorage:GetAttributeChangedSignal("ServerReady"):Wait()
end
local byId = {}
for _, route in Routes.List do byId[route.Id] = route end
local dwell = {}

local function records(player)
    local data = Data:GetData(player)
    if not data then return nil end
    data.DFWContracts = data.DFWContracts or { Completed = {} }
    data.DFWContracts.Completed = data.DFWContracts.Completed or {}
    return data.DFWContracts
end
local function send(player, message)
    local record = records(player)
    if not record then return end
    local active = record.Active
    local route = active and byId[active.Id]
    if route and route.Stops[active.Step] then
        local stop = route.Stops[active.Step]
        RemoteService:FireClient(player, "DFWCircuit", {
            Name = route.Name, Stop = stop[1], Target = stop[2],
            Step = active.Step, Total = #route.Stops, Deadline = active.Deadline,
            Message = message,
        })
    else
        RemoteService:FireClient(player, "DFWCircuit", { Message = message })
    end
end
local function start(player, route)
    local record = records(player)
    if not record then return end
    if record.Active then send(player, "Finish or cancel your current circuit first.") return end
    local last = record.Completed[route.Id] or 0
    if os.time()-last < 600 then send(player, "This circuit is resting. Try another route.") return end
    record.Active = { Id = route.Id, Step = 1, Deadline = os.time()+route.Minutes*60 }
    dwell[player] = nil
    send(player, "Circuit started. Follow the waypoint.")
end
local function board(pos, route)
    local part = Instance.new("Part")
    part.Name = route.Name
    part.Size = Vector3.new(3,4,0.6)
    part.Position = pos + Vector3.new(0,2,0)
    part.Anchored = true
    part.Color = Color3.fromRGB(37,67,73)
    part.Material = Enum.Material.Metal
    part.Parent = workspace:FindFirstChild("DFWContractBoards") or workspace
    local label = Instance.new("BillboardGui")
    label.Size = UDim2.fromOffset(175,42)
    label.StudsOffset = Vector3.new(0,3.5,0)
    label.MaxDistance = 65
    label.Parent = part
    local text = Instance.new("TextLabel")
    text.Size = UDim2.fromScale(1,1)
    text.BackgroundColor3 = Color3.fromRGB(24,43,48)
    text.BackgroundTransparency = 0.12
    text.TextColor3 = Color3.fromRGB(245,224,173)
    text.Font = Enum.Font.GothamBold
    text.TextScaled = true
    text.Text = route.Name
    text.Parent = label
    local prompt = Instance.new("ProximityPrompt")
    prompt.ActionText = "Start circuit"
    prompt.ObjectText = route.Name .. " · " .. route.Minutes .. " min"
    prompt.HoldDuration = 0.5
    prompt.MaxActivationDistance = 10
    prompt.Parent = part
    prompt.Triggered:Connect(function(player)
        local char = player.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        if hrp and (hrp.Position-part.Position).Magnitude <= 14 then start(player, route) end
    end)
end
local folder = Instance.new("Folder")
folder.Name = "DFWContractBoards"
folder.Parent = workspace
for i, route in Routes.List do
    board(Vector3.new(-47+(i-1)*9,0.6,47), route)
    board(Routes.Exchange(-47+(i-1)*9, 32), route)
end
RemoteService:Connect("DFWCircuit", function(player, action)
    if action == "Sync" then send(player)
    elseif action == "Cancel" then
        local record = records(player)
        if record and record.Active then
            record.Active = nil
            dwell[player] = nil
            send(player, "Circuit cancelled.")
        end
    end
end)
Data:OnPlayerLoaded(function(player) send(player) end)
RemoteService:OnClientReady(send)
Players.PlayerRemoving:Connect(function(player) dwell[player] = nil end)
task.spawn(function()
    while true do
        task.wait(1)
        for _, player in Players:GetPlayers() do
            local record = records(player)
            local active = record and record.Active
            if active then
                local route = byId[active.Id]
                local stop = route and route.Stops[active.Step]
                if active.PendingReward and route then
                    if Economy:AddCash(player, route.Cash, route.Name) then
                        record.Active = nil
                        record.Completed[route.Id] = os.time()
                        Progression:AddXP(player, route.XP, route.Name)
                        send(player, "Circuit complete! Rewards added to your account.")
                    end
                elseif not stop or os.time() >= (active.Deadline or 0) then
                    record.Active = nil
                    dwell[player] = nil
                    send(player, "Circuit expired. Start again at a contract board.")
                else
                    local character = player.Character
                    local root = character and character:FindFirstChild("HumanoidRootPart")
                    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
                    if root and humanoid and humanoid.Health > 0 and not player:GetAttribute("Indoors")
                        and (root.Position-stop[2]).Magnitude <= 24
                    then
                        dwell[player] = (dwell[player] or 0)+1
                        if dwell[player] >= 2 then
                            dwell[player] = nil
                            if active.Step == #route.Stops then
                                active.PendingReward = true
                                if not Economy:AddCash(player, route.Cash, route.Name) then
                                    send(player, "Make room in your wallet to collect your circuit reward.")
                                else
                                    record.Active = nil
                                    record.Completed[route.Id] = os.time()
                                    Progression:AddXP(player, route.XP, route.Name)
                                    send(player, "Circuit complete! Rewards added to your account.")
                                end
                            else
                                active.Step += 1
                                send(player, "Stop completed. Continue to the next waypoint.")
                            end
                        end
                    else
                        dwell[player] = nil
                    end
                end
            end
        end
    end
end)
