-- Trinity Motor Works: showroom, dealership license and event operations.
local Players = game:GetService("Players")
local Storage = game:GetService("ReplicatedStorage")
local Server = game:GetService("ServerScriptService")
local Services = Server:WaitForChild("Services")
local Data = require(Services:WaitForChild("DataService"))
local Money = require(Services:WaitForChild("EconomyService"))
local XP = require(Services:WaitForChild("ProgressionService"))
local Vehicles = require(Services:WaitForChild("VehicleService"))
local Events = require(Services:WaitForChild("GameEvents"))
local Shared = Storage:WaitForChild("Shared")
local Models = require(Shared:WaitForChild("CarModels"))
local Cars = require(Shared:WaitForChild("VehicleData"))
local Route = require(script.Parent:WaitForChild("Routes"))
local Finish = require(script.Parent:WaitForChild("VehicleFinish"))
local channel = Instance.new("RemoteEvent")
channel.Name = "MotorWorksUpdate"
channel.Parent = Storage

local root = Instance.new("Folder")
root.Name = "TrinityMotorWorks"
root.Parent = workspace
local V, C = Vector3.new, Color3.fromRGB
local started = os.clock()
local concrete, dark, steel = C(164,158,146), C(42,48,53), C(91,103,110)
local brick, glass, gold = C(135,73,54), C(104,151,165), C(225,174,81)
local function box(name, pos, size, color, material, collide)
    local p = Instance.new("Part")
    p.Name, p.Size, p.CFrame = name, size, CFrame.new(pos)
    p.Anchored, p.CanCollide, p.CanTouch = true, collide ~= false, false
    p.Color, p.Material = color, material or Enum.Material.SmoothPlastic
    p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
    p.Parent = root
    return p
end
local function sign(p, text, face)
    local gui = Instance.new("SurfaceGui")
    gui.Face = face or Enum.NormalId.Back
    gui.CanvasSize = Vector2.new(900,180)
    gui.LightInfluence = 0
    gui.Parent = p
    local label = Instance.new("TextLabel")
    label.Size = UDim2.fromScale(1,1)
    label.BackgroundTransparency = 1
    label.TextColor3 = C(250,232,193)
    label.Font, label.TextScaled, label.Text = Enum.Font.GothamBold, true, text
    label.Parent = gui
end
local function prompt(p, action, object, hold, callback)
    local q = Instance.new("ProximityPrompt")
    q.ActionText, q.ObjectText, q.HoldDuration = action, object, hold or 0
    q.MaxActivationDistance, q.RequiresLineOfSight = 10, false
    q.Parent = p
    q.Triggered:Connect(function(player)
        local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
        if hrp and (hrp.Position-p.Position).Magnitude <= 15 then callback(player) end
    end)
    return q
end
local function at(x, v, y) return Route.Exchange(x,v,y or 0) end
-- The lot meets the east service street at the 420 cross street.
box("East landscape", at(545,420,-2.1), V(190,4,400), C(110,137,77), Enum.Material.Grass)
box("Motor Works apron", at(460,420,0.08), V(230,0.42,190), concrete, Enum.Material.Concrete)
box("Street entrance", at(344,420,0.08), V(20,0.4,14), C(57,61,65), Enum.Material.Asphalt)
box("Showroom foundation", at(460,468,0.5), V(75,0.7,43), dark, Enum.Material.Concrete)
local center = at(460,468,0.85)
box("Rear masonry", center+V(0,7,-20), V(74,14,1), brick, Enum.Material.Brick)
for _, side in {-1,1} do
    box("Masonry end wall", center+V(side*36.5,7,0), V(1,14,40), brick, Enum.Material.Brick)
end
box("Roof slab", center+V(0,14.5,0), V(78,1,45), steel, Enum.Material.Metal)
box("Roof parapet", center+V(0,15.4,-21), V(78,1.4,1), brick, Enum.Material.Brick)
box("Roof service housing", center+V(18,16.5,-10), V(14,3,9), dark, Enum.Material.Metal)
for x = -30,30,10 do
    if math.abs(x) > 5 then
        local pane = box("Storefront glazing", center+V(x,6.2,20), V(9.2,11.5,0.25), glass, Enum.Material.Glass)
        pane.Transparency, pane.CanCollide = 0.38, false
    end
    box("Window mullion", center+V(x-4.8,6.4,20.2), V(0.28,12.8,0.4), steel, Enum.Material.Metal)
end
box("Entry canopy", center+V(0,11.8,24), V(22,0.65,9), dark, Enum.Material.Metal)
for _, side in {-1,1} do
    box("Canopy column", center+V(side*9,5.7,27.5), V(0.55,11.4,0.55), steel, Enum.Material.Metal)
    box("Canopy footing", center+V(side*9,0.3,27.5), V(1.6,0.6,1.6), concrete, Enum.Material.Concrete)
end
box("Canopy light", center+V(0,11.42,25), V(17,0.12,4), C(226,207,168), Enum.Material.SmoothPlastic, false)
for _, x in {-24,0,24} do
    local fixture = box("Ceiling fixture", center+V(x,13.85,0), V(9,0.15,3), C(240,220,183), Enum.Material.SmoothPlastic, false)
    local light = Instance.new("SurfaceLight")
    light.Face, light.Brightness, light.Range, light.Shadows = Enum.NormalId.Bottom, 2, 20, false
    light.Color = C(255,231,194)
    light.Parent = fixture
end
for x = -35,35,10 do
    box("Brick pier", center+V(x,6.8,20.35), V(0.7,13.6,0.65), brick, Enum.Material.Brick)
end
for _, v in {342,372,465,496} do
    local tree = at(563,v,0.3)
    box("Planter", tree+V(0,0.35,0), V(8,0.7,8), brick, Enum.Material.Brick)
    box("Tree trunk", tree+V(0,2.8,0), V(0.9,5,0.9), C(107,78,49), Enum.Material.Wood)
    for _, offset in {V(0,7,0),V(2.1,6.2,0),V(-2,6.4,1)} do
        local crown = box("Oak canopy", tree+offset, V(5.5,4.5,5.5), C(79,118,60), Enum.Material.Grass, false)
        crown.Shape = Enum.PartType.Ball
        crown.CanQuery, crown.CastShadow = false, false
    end
end
local fascia = box("Motor Works sign", center+V(0,13.2,21), V(48,2.1,0.6), dark, Enum.Material.Metal)
sign(fascia, "TRINITY  /  MOTOR WORKS")
for x = -3,3,6 do
    box("Entrance frame", center+V(x,4,20.1), V(0.22,8,0.35), steel, Enum.Material.Metal)
end
box("Entry threshold", center+V(0,0.12,22), V(9,0.24,5), concrete, Enum.Material.Concrete)
for x = -30,30,10 do
    box("Parking line", at(460+x,392,0.32), V(0.22,0.035,23), C(229,221,193), nil, false)
end
-- Display the same original models used by the existing vehicle service.
local displayIds = {"Sedan", "Truck", "Coupe"}
local stations = {}
local update
for i, id in displayIds do
    local vehicle = Cars.Get(id)
    local pos = at(425+(i-1)*34,395,0.35)
    box("Display pad", pos+V(0,0.15,0), V(15,0.3,23), steel, Enum.Material.Concrete)
    local model = Instance.new("Model")
    model.Name = vehicle.Name .. " display"
    Models.Build(vehicle, model, nil, CFrame.new(pos+V(0,0.32,0)), false)
    Finish.Apply(model, CFrame.new(pos+V(0,0.32,0)), vehicle)
    model.Parent = root
    local plinth = box("Vehicle placard", pos+V(9,1.7,0), V(0.5,3,5), dark, Enum.Material.Metal)
    prompt(plinth, "Inspect", vehicle.Name, 2, function(player) stations.inspect(player, id) end)
    local sales = box("Sales console", pos+V(9,1.2,5), V(2,2.4,2), steel, Enum.Material.Metal)
    prompt(sales, "Buy $"..vehicle.Price, vehicle.Name.." · level "..vehicle.RequiredLevel, 1, function(player)
        local data = Data:GetData(player)
        if not data then return end
        if vehicle.RobuxOnly or Vehicles:OwnsVehicle(player,id) then
            update(player, "This vehicle is already owned or unavailable.")
            return
        end
        if data.Level < vehicle.RequiredLevel then update(player, "Your level is too low for this vehicle.") return end
        if not Money:RemoveCash(player, vehicle.Price, "Buy "..vehicle.Name) then
            update(player, "Insufficient cash.") return
        end
        if Vehicles:GiveVehicle(player,id) then
            XP:AddXP(player, math.clamp(math.floor(vehicle.Price/100),20,2000), "Buy "..vehicle.Name)
            Events.Fire(player,"BuyCar")
            update(player, "Vehicle purchased. Open your garage to drive it.")
        else
            Money:AddCash(player, vehicle.Price, "Vehicle purchase refund")
            update(player, "Purchase could not be completed. Cash refunded.")
        end
    end)
end
-- Apply the same finish to vehicles spawned by the existing garage.
task.spawn(function()
    local carsFolder = workspace:WaitForChild("Cars")
    local function finishCar(model)
        if not model:IsA("Model") then return end
        local id = model.Name:match("_(%w+)$")
        local vehicle = id and Cars.Get(id)
        local base = model:FindFirstChild("Base")
        if vehicle and base and base:IsA("BasePart") then
            Finish.Apply(model, base.CFrame*CFrame.new(0,-0.35,0), vehicle, base)
        end
    end
    carsFolder.ChildAdded:Connect(finishCar)
    for _, model in carsFolder:GetChildren() do finishCar(model) end
end)
local desk = box("Operations desk", center+V(-18,1.5,11), V(8,3,3), dark, Enum.Material.Wood)
sign(desk, "OPERATIONS")
local packageDesk = box("Planning desk", center+V(18,1.5,11), V(8,3,3), dark, Enum.Material.Wood)
sign(packageDesk, "PLANNING")
local board = box("Event board", center+V(0,2,7), V(7,4,0.7), dark, Enum.Material.Metal)
sign(board, "EVENT DESK")
local terminal = box("License terminal", center+V(-29,1.5,-7), V(3,3,3), steel, Enum.Material.Metal)
sign(terminal, "LICENSE")

local missions = {
    Launch = {name="Showroom Launch", minutes=18, cash=3900, xp=650,
        steps={"plan","Sedan","Truck","Coupe","Plano","finish"}},
    Fleet = {name="Fleet Supply Order", minutes=22, cash=5400, xp=900,
        steps={"plan","Truck","Sedan","Irving","Mesquite","finish"}},
    Meet = {name="Trinity Car Meet", minutes=25, cash=6800, xp=1100,
        steps={"plan","Coupe","Sedan","Arlington","Plano","finish"}},
}
local labels = {plan="Choose a service package", Sedan="Inspect the sedan display",
    Truck="Inspect the pickup display", Coupe="Inspect the sports coupe display",
    Plano="Confirm the Plano client", Irving="Collect the Irving order",
    Mesquite="Deliver the Mesquite order", Arlington="Confirm the Arlington venue",
    finish="Return to the operations desk"}
local targets = {
    plan=packageDesk.Position, finish=desk.Position,
    Sedan=at(425,395,1), Truck=at(459,395,1), Coupe=at(493,395,1),
    Plano=V(64,1,-1720), Irving=V(-1720,1,-64),
    Mesquite=V(1720,1,64), Arlington=V(-64,1,1720),
}
local function profile(player)
    local d = Data:GetData(player)
    if not d then return end
    d.MotorWorks = d.MotorWorks or {Owned=false, Staff=0, Marketing=0, Balance=0, Last=os.time(), Done={}}
    local s = d.MotorWorks
    s.Done = s.Done or {}
    return s, d
end
local function rates(s)
    local gross = 100 + 25*s.Staff + 35*s.Marketing
    local cost = 35 + 15*s.Staff + 10*s.Marketing
    return gross, cost
end
local function accrue(s)
    local now = os.time()
    if not s.Owned then s.Last = now return end
    local elapsed = math.clamp(now-(s.Last or now),0,7200)
    local minutes = math.floor(elapsed/60)
    if minutes > 0 then
        local gross, cost = rates(s)
        s.Balance = math.min(50000, (s.Balance or 0)+minutes*(gross-cost))
        s.Last = now - (elapsed%60)
    elseif (s.Last or now) > now then s.Last = now end
end
update = function(player, message, view)
    local s = profile(player)
    if not s then return end
    local a = s.Active
    local m = a and missions[a.Id]
    local step = m and m.steps[a.Step]
    local gross, cost = rates(s)
    channel:FireClient(player, {Message=message, Name=m and m.name, Step=a and a.Step,
        Total=m and #m.steps, Deadline=a and a.Deadline, Objective=step and labels[step],
        Target=step and targets[step], View=view,
        Owned=s.Owned, Balance=s.Balance, Gross=gross, Cost=cost, Staff=s.Staff, Marketing=s.Marketing})
end
local function advance(player, id)
    local s = profile(player)
    local a = s and s.Active
    local m = a and missions[a.Id]
    if not m then return end
    if os.time() >= a.Deadline then
        s.Active = nil
        update(player, "Event expired. Start again at the event board.")
        return
    end
    if m.steps[a.Step] ~= id then update(player, "Current task: "..(labels[m.steps[a.Step]] or "Return to board")) return end
    if id == "finish" then
        local reward = math.floor(m.cash*(a.Package == "Premium" and 1.25 or 1))
        s.Done[a.Id] = os.time()
        s.Active = nil
        Money:AddCash(player, reward, m.name)
        XP:AddXP(player, m.xp, m.name)
        update(player, "Event complete. Paid $"..reward..".")
    else
        a.Step += 1
        update(player, "Task complete.")
    end
end
stations.inspect = function(player, id) advance(player,id) end
local function near(player, part)
    local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
    return hrp and (hrp.Position-part.Position).Magnitude <= 15
end
local function startEvent(player, id)
    local s = profile(player)
    local m = missions[id]
    if not s or not m or not near(player,board) then return end
    if s.Active and os.time() >= s.Active.Deadline then s.Active = nil end
    if s.Active then update(player, "Finish or cancel your current event first.") return end
    if os.time()-(s.Done[id] or 0) < 600 then update(player, "This event has a 10 minute cooldown.") return end
    s.Active = {Id=id, Step=1, Deadline=os.time()+m.minutes*60}
    update(player, "Event started. Visit the planning desk.")
end
local function choosePackage(player, package)
    if not near(player,packageDesk) then return end
    local s = profile(player)
    local a = s and s.Active
    local m = a and missions[a.Id]
    if not m or m.steps[a.Step] ~= "plan" then update(player, "Start an event first.") return end
    if os.time() >= a.Deadline then advance(player,"plan") return end
    local price = if package == "Premium" then 500 else 150
    if not Money:RemoveCash(player, price, package.." event package") then update(player, "Insufficient cash.") return end
    a.Package = package
    advance(player,"plan")
end
prompt(packageDesk, "Choose package", "Event planning", 0.5, function(player) update(player,nil,"Plan") end)
prompt(desk, "Close event", "Operations", 1, function(player) advance(player,"finish") end)
prompt(terminal, "Business ledger", "Motor Works license", 0.5, function(player)
    local s = profile(player)
    if not s then return end
    if not s.Owned then
        if not Money:RemoveCash(player, 4500, "Motor Works license") then update(player, "License costs $4,500.") return end
        s.Owned, s.Last = true, os.time()
        XP:AddXP(player, 100, "Motor Works license")
        update(player, "License purchased. Collect here and upgrade at the desks.")
    else
        accrue(s)
        if s.Balance > 0 and Money:AddCash(player, s.Balance, "Motor Works profit") then
            s.Balance = 0
            update(player, "Net profit collected.")
        else update(player, "No profit ready yet.") end
    end
end)
for _, kind in {"Staff","Marketing"} do
    local p = box(kind.." office", center+V(kind == "Staff" and -28 or -20,1.5,-10), V(4,3,4), steel, Enum.Material.Metal)
    sign(p, kind:upper())
    prompt(p, "Upgrade $1,800", kind.." · max 3", 1, function(player)
        local s = profile(player)
        if not s then return end
        if not s.Owned then update(player, "Buy the license at the terminal first.") return end
        if s[kind] >= 3 then update(player, "Upgrade is already at level 3.") return end
        accrue(s)
        if not Money:RemoveCash(player, 1800, kind.." upgrade") then update(player, "Insufficient cash.") return end
        s[kind] += 1
        update(player, kind.." upgraded. New rates apply from now.")
    end)
end
local remoteStops = {Plano=V(64,0,-1720), Irving=V(-1720,0,-64),
    Mesquite=V(1720,0,64), Arlington=V(-64,0,1720)}
for name, pos in remoteStops do
    local stand = box(name.." client desk", pos+V(0,1.5,0), V(4,3,3), dark, Enum.Material.Metal)
    sign(stand, name:upper())
    prompt(stand, "Confirm order", name.." event desk", 3, function(player) advance(player,name) end)
end
prompt(board, "Review events", "Motor Works", 0, function(player) update(player,nil,"Board") end)
channel.OnServerEvent:Connect(function(player, action)
    if action == "Sync" then update(player)
    elseif action == "StartLaunch" then startEvent(player,"Launch")
    elseif action == "StartFleet" then startEvent(player,"Fleet")
    elseif action == "StartMeet" then startEvent(player,"Meet")
    elseif action == "Standard" or action == "Premium" then choosePackage(player,action)
    elseif action == "Cancel" then
        local s = profile(player)
        if s and s.Active then s.Active = nil update(player, "Event cancelled. Package costs are not refunded.") end
    end
end)
Data:OnPlayerLoaded(function(player)
    local s = profile(player)
    if s then accrue(s) update(player) end
end)
print(string.format("[MotorWorks] Built %d descendants in %.2fs", #root:GetDescendants(), os.clock()-started))
