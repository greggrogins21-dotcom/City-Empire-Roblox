local Players = game:GetService("Players")
local Storage = game:GetService("ReplicatedStorage")
local player = Players.LocalPlayer
local Remotes = require(Storage:WaitForChild("Shared"):WaitForChild("Remotes"))
local event = Remotes.GetEvent("MotorWorksUpdate")
local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn = "MotorWorksInterface", false
gui.Parent = player:WaitForChild("PlayerGui")
local ink, gold = Color3.fromRGB(26,37,42), Color3.fromRGB(244,195,111)
local white, muted = Color3.fromRGB(239,241,237), Color3.fromRGB(54,75,80)
local function round(p)
    local r = Instance.new("UICorner")
    r.CornerRadius = UDim.new(0,9)
    r.Parent = p
end
local function text(parent, size, pos, value, color, bold)
    local p = Instance.new("TextLabel")
    p.Size, p.Position, p.Text = size, pos, value
    p.BackgroundTransparency = 1
    p.TextColor3, p.TextSize = color or white, 14
    p.Font = bold and Enum.Font.GothamBold or Enum.Font.Gotham
    p.TextWrapped, p.TextXAlignment = true, Enum.TextXAlignment.Left
    p.Parent = parent
    return p
end
local function button(parent, size, pos, value)
    local p = Instance.new("TextButton")
    p.Size, p.Position, p.Text = size, pos, value
    p.BackgroundColor3, p.TextColor3 = muted, white
    p.Font, p.TextSize = Enum.Font.GothamBold, 14
    p.Parent = parent
    round(p)
    return p
end
local toggle = button(gui, UDim2.fromOffset(116,36), UDim2.new(1,-128,1,-136), "Motor Works")
local panel = Instance.new("Frame")
panel.Size = UDim2.new(0.84,0,0,200)
panel.AnchorPoint = Vector2.new(0.5,0.5)
panel.Position = UDim2.fromScale(0.5,0.5)
panel.BackgroundColor3, panel.Visible = ink, false
panel.Parent = gui
round(panel)
local limit = Instance.new("UISizeConstraint")
limit.MaxSize = Vector2.new(360,220)
limit.Parent = panel
text(panel, UDim2.new(1,-48,0,28), UDim2.fromOffset(14,8), "TRINITY  /  MOTOR WORKS", gold, true)
local close = button(panel, UDim2.fromOffset(32,28), UDim2.new(1,-40,0,8), "×")
local ledger = text(panel, UDim2.new(1,-28,0,62), UDim2.fromOffset(14,39), "", white)
local objective = text(panel, UDim2.new(1,-28,0,48), UDim2.fromOffset(14,103), "", gold, true)
local cancel = button(panel, UDim2.fromOffset(95,30), UDim2.fromOffset(14,160), "Cancel event")
local gps = button(panel, UDim2.fromOffset(95,30), UDim2.fromOffset(116,160), "GPS")
local menu = Instance.new("Frame")
menu.Size = UDim2.new(0.84,0,0,240)
menu.AnchorPoint, menu.Position = Vector2.new(0.5,0.5), UDim2.fromScale(0.5,0.5)
menu.BackgroundColor3, menu.Visible = ink, false
menu.Parent = gui
round(menu)
local menuLimit = Instance.new("UISizeConstraint")
menuLimit.MaxSize = Vector2.new(360,240)
menuLimit.Parent = menu
local menuTitle = text(menu, UDim2.new(1,-52,0,32), UDim2.fromOffset(14,8), "", gold, true)
local menuClose = button(menu, UDim2.fromOffset(32,28), UDim2.new(1,-40,0,8), "×")
local menuButtons = {}
for i = 1,3 do
    menuButtons[i] = button(menu, UDim2.new(1,-28,0,42), UDim2.fromOffset(14,48+(i-1)*50), "")
end
local menuActions = {}
local function openMenu(view)
    menuTitle.Text = if view == "Board" then "SELECT AN EVENT" else "SERVICE PACKAGE"
    local entries = if view == "Board" then {
        {"Showroom Launch · 18 min", "StartLaunch"},
        {"Fleet Supply Order · 22 min", "StartFleet"},
        {"Trinity Car Meet · 25 min", "StartMeet"},
    } else {
        {"Standard · $150", "Standard"},
        {"Premium · $500 · 25% bonus", "Premium"},
    }
    for i, b in menuButtons do
        b.Visible = entries[i] ~= nil
        if entries[i] then b.Text, menuActions[i] = entries[i][1], entries[i][2] end
    end
    menu.Visible, panel.Visible = true, false
end
for i, b in menuButtons do
    b.Activated:Connect(function()
        menu.Visible = false
        if menuActions[i] then event:FireServer(menuActions[i]) end
    end)
end
menuClose.Activated:Connect(function() menu.Visible = false end)
local toast = text(gui, UDim2.new(0.8,0,0,42), UDim2.new(0.1,0,0,160), "", white, true)
toast.BackgroundColor3, toast.Visible = ink, false
toast.TextXAlignment = Enum.TextXAlignment.Center
round(toast)
local marker = Instance.new("Part")
marker.Name = "MotorWorksWaypoint"
marker.Anchored, marker.CanCollide, marker.CanQuery, marker.CanTouch = true,false,false,false
marker.Transparency, marker.Size = 1, Vector3.one
marker.Parent = workspace
local beacon = Instance.new("BillboardGui")
beacon.Size, beacon.StudsOffset = UDim2.fromOffset(160,38), Vector3.new(0,7,0)
beacon.AlwaysOnTop, beacon.Enabled = true, false
beacon.Parent = marker
local beaconText = text(beacon, UDim2.fromScale(1,1), UDim2.new(), "Motor Works", gold, true)
beaconText.TextXAlignment, beaconText.TextStrokeTransparency = Enum.TextXAlignment.Center, 0.3
local state, showGPS, version = {}, false, 0
local function refresh()
    ledger.Text = if state.Owned then string.format(
        "License active · Uncollected $%d\nGross $%d/min · Costs $%d/min\nNet $%d/min · Staff %d/3 · Marketing %d/3",
        state.Balance,state.Gross,state.Cost,state.Gross-state.Cost,state.Staff,state.Marketing)
        else "License $4,500 at the showroom terminal.\nStaff and marketing upgrades increase net profit."
    cancel.Visible, gps.Visible = state.Name ~= nil, true
    if state.Name then
        local seconds = math.max(0, math.ceil((state.Deadline or 0)-workspace:GetServerTimeNow()))
        objective.Text = string.format("%s · %d/%d · %d:%02d\n%s",state.Name,state.Step,state.Total,
            math.floor(seconds/60),seconds%60,state.Objective or "")
    else objective.Text = "Choose an event at the showroom board." end
    beacon.Enabled = showGPS
    if beacon.Enabled then
        marker.Position = state.Target or Vector3.new(545,1,-4261)
        beaconText.Text = state.Objective or "Trinity Motor Works"
    end
end
toggle.Activated:Connect(function()
    panel.Visible = not panel.Visible
    if panel.Visible then event:FireServer("Sync") end
end)
close.Activated:Connect(function() panel.Visible = false end)
gps.Activated:Connect(function() showGPS = not showGPS refresh() end)
cancel.Activated:Connect(function() event:FireServer("Cancel") end)
event.OnClientEvent:Connect(function(data)
    state = data
    if data.View then openMenu(data.View) end
    if not state.Name then showGPS = false end
    refresh()
    if data.Message then
        version += 1
        local current = version
        toast.Text, toast.Visible = data.Message, true
        task.delay(4, function() if version == current then toast.Visible = false end end)
    end
end)
event:FireServer("Sync")
task.spawn(function()
    while gui.Parent do
        task.wait(1)
        if panel.Visible and state.Name then refresh() end
    end
end)
