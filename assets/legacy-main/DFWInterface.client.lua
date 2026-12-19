local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local player = Players.LocalPlayer
local event = ReplicatedStorage:WaitForChild("DFWExpansion"):WaitForChild("ContractUpdate")
local gui = Instance.new("ScreenGui")
gui.Name = "DFWInterface"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")
local ink = Color3.fromRGB(22,33,39)
local accent = Color3.fromRGB(246,194,100)
local white = Color3.fromRGB(238,241,237)
local function frame(parent, size, pos, color)
    local f = Instance.new("Frame")
    f.Size, f.Position = size, pos
    f.BackgroundColor3 = color
    f.BorderSizePixel = 0
    f.Parent = parent
    return f
end
local function round(f)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0,10)
    c.Parent = f
end
local function label(parent, size, pos, value, color, font, textSize)
    local t = Instance.new("TextLabel")
    t.Size, t.Position = size, pos
    t.BackgroundTransparency = 1
    t.TextColor3, t.Font, t.TextSize = color, font or Enum.Font.Gotham, textSize or 14
    t.Text = value
    t.TextWrapped = true
    t.Parent = parent
    return t
end
local function button(parent, size, pos, value)
    local b = Instance.new("TextButton")
    b.Size, b.Position, b.Text = size, pos, value
    b.BackgroundColor3, b.TextColor3 = Color3.fromRGB(46,69,76), white
    b.Font, b.TextSize = Enum.Font.GothamBold, 14
    b.Parent = parent
    round(b)
    return b
end
local mapButton = button(gui, UDim2.fromOffset(110,36), UDim2.new(1,-122,1,-92), "DFW Map")
local overlay = frame(gui, UDim2.fromScale(0.92,0.78), UDim2.fromScale(0.04,0.11), ink)
round(overlay)
overlay.Visible = false
local limit = Instance.new("UISizeConstraint")
limit.MaxSize = Vector2.new(650,620)
limit.Parent = overlay
overlay.AnchorPoint = Vector2.new(0.5,0.5)
overlay.Position = UDim2.fromScale(0.5,0.5)
label(overlay, UDim2.new(1,-55,0,38), UDim2.fromOffset(8,4), "DFW  /  Regional map", accent, Enum.Font.GothamBold, 18)
local close = button(overlay, UDim2.fromOffset(34,30), UDim2.new(1,-40,0,8), "X")
local map = frame(overlay, UDim2.new(1,-24,1,-62), UDim2.fromOffset(12,48), Color3.fromRGB(73,98,79))
map.ClipsDescendants = true
round(map)
local function uv(x,z)
    return (x+2200)/4400, (z+5100)/7300
end
local destinations = {
    {0,0,"Dallas"}, {85,-1720,"Plano"}, {-1720,-85,"Irving"},
    {1720,85,"Mesquite"}, {-85,1720,"Arlington"}, {85,-4200,"Trinity Exchange"},
}
local function mapMark(x,z,name)
    local u,v = uv(x,z)
    local dot = frame(map, UDim2.fromOffset(7,7), UDim2.fromScale(u,v), accent)
    dot.AnchorPoint = Vector2.new(0.5,0.5)
    round(dot)
    local l = button(map, UDim2.fromOffset(92,24), UDim2.fromScale(u,v), name)
    l.AnchorPoint = Vector2.new(u > 0.7 and 1 or 0,1)
    l.TextStrokeTransparency = 0.4
    l.TextSize = 11
    return l
end
local dot = frame(map, UDim2.fromOffset(10,10), UDim2.fromScale(0.5,0.5), Color3.fromRGB(105,205,255))
dot.AnchorPoint = Vector2.new(0.5,0.5)
round(dot)
mapButton.Activated:Connect(function() overlay.Visible = not overlay.Visible end)
close.Activated:Connect(function() overlay.Visible = false end)

local panel = frame(gui, UDim2.fromOffset(245,104), UDim2.new(0.5,-122,0,12), ink)
round(panel)
panel.Visible = false
local title = label(panel, UDim2.new(1,-10,0,22), UDim2.fromOffset(5,3), "", accent, Enum.Font.GothamBold, 14)
local objective = label(panel, UDim2.new(1,-10,0,24), UDim2.fromOffset(5,25), "", white, nil, 13)
local clock = label(panel, UDim2.new(1,-10,0,20), UDim2.fromOffset(5,48), "", white, nil, 12)
local cancel = button(panel, UDim2.fromOffset(86,25), UDim2.new(0.5,-43,0,73), "Cancel")
cancel.Activated:Connect(function() event:FireServer("Cancel") end)
local toast = label(gui, UDim2.fromOffset(310,38), UDim2.new(0.5,-155,0,125), "", white, Enum.Font.GothamBold, 14)
toast.BackgroundColor3 = ink
round(toast)
toast.Visible = false
local current, toastVersion = nil, 0
local marker = Instance.new("Part")
marker.Name = "DFWWaypoint"
marker.Anchored, marker.CanCollide, marker.CanQuery, marker.CanTouch = true, false, false, false
marker.Transparency = 1
marker.Size = Vector3.new(1,1,1)
marker.Parent = workspace
local beacon = Instance.new("BillboardGui")
beacon.Size = UDim2.fromOffset(140,45)
beacon.StudsOffset = Vector3.new(0,7,0)
beacon.AlwaysOnTop = true
beacon.Enabled = false
beacon.Parent = marker
local beaconText = label(beacon, UDim2.fromScale(1,1), UDim2.fromScale(0,0), "", accent, Enum.Font.GothamBold, 15)
beaconText.TextStrokeTransparency = 0.25
local selected = nil
local clear = button(overlay, UDim2.fromOffset(80,28), UDim2.new(1,-126,0,9), "Clear GPS")
clear.Activated:Connect(function()
    selected = nil
    if not current then beacon.Enabled = false end
end)
for _, destination in destinations do
    local x,z,name = table.unpack(destination)
    local mark = mapMark(x,z,name)
    mark.Activated:Connect(function()
        selected = {Position = Vector3.new(x,0.6,z), Name = name}
        if not current then
            marker.Position = selected.Position
            beaconText.Text = selected.Name
            beacon.Enabled = true
        end
        overlay.Visible = false
    end)
end
event.OnClientEvent:Connect(function(data)
    current = data.Target and data or nil
    panel.Visible = current ~= nil
    beacon.Enabled = current ~= nil or selected ~= nil
    if current then
        title.Text = current.Name
        objective.Text = current.Step .. "/" .. current.Total .. "  ·  " .. current.Stop
        marker.Position = current.Target
        beaconText.Text = current.Stop
    elseif selected then
        marker.Position = selected.Position
        beaconText.Text = selected.Name
    end
    if data.Message then
        toastVersion += 1
        local version = toastVersion
        toast.Text, toast.Visible = data.Message, true
        task.delay(4, function() if version == toastVersion then toast.Visible = false end end)
    end
end)
local speed = label(gui, UDim2.fromOffset(100,32), UDim2.new(1,-112,1,-48), "", accent, Enum.Font.GothamBold, 16)
speed.BackgroundColor3 = ink
round(speed)
speed.Visible = false
local elapsed = 0
RunService.Heartbeat:Connect(function(dt)
    elapsed += dt
    if elapsed < 0.25 then return end
    elapsed = 0
    local character = player.Character
    local root = character and character:FindFirstChild("HumanoidRootPart")
    local hum = character and character:FindFirstChildOfClass("Humanoid")
    local seat = hum and hum.SeatPart
    speed.Visible = seat ~= nil and seat:IsA("VehicleSeat")
    if speed.Visible then
        local vel = seat.AssemblyLinearVelocity
        speed.Text = math.floor(Vector3.new(vel.X,0,vel.Z).Magnitude*0.626+0.5) .. " mph"
    end
    if root then
        local u,v = uv(root.Position.X,root.Position.Z)
        dot.Position = UDim2.fromScale(math.clamp(u,0,1),math.clamp(v,0,1))
    end
    if current then
        local left = math.max(0,current.Deadline-os.time())
        local dist = root and math.floor((root.Position-current.Target).Magnitude) or 0
        clock.Text = string.format("%02d:%02d remaining  ·  %d studs", math.floor(left/60),left%60,dist)
    end
end)
event:FireServer("Sync")
