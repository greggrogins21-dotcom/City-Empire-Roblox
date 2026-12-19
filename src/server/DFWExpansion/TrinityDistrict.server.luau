-- Trinity Exchange extension. Runs alongside the existing city generator.
local Workspace = game:GetService("Workspace")
local Routes = require(script.Parent:WaitForChild("Routes"))
local storage = game:GetService("ReplicatedStorage")
while not storage:GetAttribute("ServerReady") do
    storage:GetAttributeChangedSignal("ServerReady"):Wait()
end
if Workspace:FindFirstChild("TrinityExchange") then
    warn("[TrinityExchange] Existing world content detected. Generation skipped.")
    return
end
local root = Instance.new("Folder")
root.Name = "TrinityExchange"
root.Parent = Workspace
local function group(name)
    local f = Instance.new("Folder")
    f.Name = name
    f.Parent = root
    return f
end
local ground, roads, buildings, details = group("Landscape"), group("Transport"), group("Buildings"), group("PublicSpace")
local V, C = Vector3.new, Color3.fromRGB
local p = Routes.Exchange
local asphalt, concrete = C(57, 61, 65), C(160, 154, 141)
local glass, steel = C(91, 143, 163), C(69, 76, 81)
local function part(parent, name, size, cf, color, material, solid)
    local a = Instance.new("Part")
    a.Name, a.Size, a.CFrame = name, size, cf
    a.Anchored = true
    a.CanCollide = solid ~= false
    a.CanTouch = false
    a.CanQuery = solid ~= false
    a.CastShadow = solid ~= false
    a.Color, a.Material = color, material or Enum.Material.SmoothPlastic
    a.Parent = parent
    return a
end
local function box(parent, name, pos, size, color, mat, solid)
    return part(parent, name, size, CFrame.new(pos), color, mat, solid)
end
local function beam(parent, name, a, b, width, color, solid)
    local delta = b - a
    if delta.Magnitude < 0.01 then return end
    return part(parent, name, V(width, width, delta.Magnitude),
        CFrame.lookAt((a+b)/2, b), color, Enum.Material.Metal, solid)
end
-- Land is split at the river so the water sits in a visible channel.
box(ground, "South bank", p(0, 380, -2), V(900, 4, 780), C(111, 137, 77), Enum.Material.Grass)
box(ground, "North bank", p(0, 1020, -2), V(900, 4, 300), C(111, 137, 77), Enum.Material.Grass)
box(ground, "River bed", p(0, 820, -4), V(900, 3, 120), C(124, 109, 83), Enum.Material.Sand)
local water = box(ground, "Trinity channel", p(0, 820, -0.45), V(900, 0.3, 115), C(72, 119, 127), Enum.Material.Glass, false)
water.Transparency = 0.23
for _, v in {760, 880} do
    box(ground, "Riverbank stone", p(0, v, -0.3), V(900, 0.8, 8), C(151, 137, 111), Enum.Material.Rock)
end
-- Four-lane roads with a continuous graded bridge approach.
local function road(a, b, width, stripes)
    local delta = b-a
    local len = delta.Magnitude
    local cf = CFrame.lookAt((a+b)/2, b)
    part(roads, "Asphalt", V(width, 0.4, len+0.15), cf, asphalt, Enum.Material.Asphalt)
    if stripes then
        for _, offset in {-width/2+1, width/2-1} do
            part(roads, "Edge line", V(0.22, 0.025, len), cf * CFrame.new(offset, 0.215, 0), C(224, 224, 210), nil, false)
        end
        part(roads, "Center line", V(0.26, 0.025, len), cf * CFrame.new(0, 0.22, 0), C(233, 187, 61), nil, false)
        for d = 8, len-5, 15 do
            for _, offset in {-width/4, width/4} do
                part(roads, "Lane dash", V(0.22, 0.025, 5), cf * CFrame.new(offset, 0.22, len/2-d), C(226, 224, 208), nil, false)
            end
        end
    end
end
-- Continue the existing Plano corridor northward.
road(V(85, 0, -2020), p(0, 0, 0), 30, true)
road(p(0, 0, 0), p(0, 650, 0), 30, true)
road(p(0, 650, 0), p(0, 745, 9), 30, true)
road(p(0, 745, 9), p(0, 895, 9), 30, true)
road(p(0, 895, 9), p(0, 1000, 0), 30, true)
road(p(0, 1000, 0), p(0, 1150, 0), 30, true)
-- Local streets connect to the spine at grade. Cross streets meet the spine.
for _, x in {-330, 330} do
    road(p(x, 0, 0), p(x, 650, 0), 18, false)
end
for _, v in {0, 170, 420, 650} do
    road(p(-330, v, -0.04), p(330, v, -0.04), 18, false)
end
for _, v in {170, 420, 650} do
    for _, x in {-12,-8,-4,0,4,8,12} do
        box(roads, "Crosswalk", p(x, v-12, 0.24), V(2, 0.035, 4), C(224, 222, 207), nil, false)
    end
end
for _, x in {-16,16} do
    beam(roads, "Bridge rail", p(x,745,10), p(x,895,10), 0.55, steel)
    for v = 750, 890, 20 do
        box(roads, "Rail post", p(x,v,9.6), V(0.5,1.8,0.5), steel, Enum.Material.Metal)
    end
end
-- A sculptural arch and cables identify the river crossing.
local prev
for i = 0, 24 do
    local t = i/24
    local point = p(21, 742+156*t, 9 + 54*4*t*(1-t))
    if prev then beam(roads, "Arch rib", prev, point, 2.1, C(223,222,211)) end
    if i > 0 and i < 24 and i%3 == 0 then
        beam(roads, "Bridge hanger", point, p(16,742+156*t,9.3), 0.28, C(187,190,185), false)
    end
    prev = point
end
for _, v in {754, 885} do
    for _, x in {-11,11} do
        box(roads, "Bridge pier", p(x,v,3.8), V(3, 9, 4), concrete, Enum.Material.Concrete)
    end
end
local function sign(parent, pos, text, tint, width)
    local board = box(parent, "District sign", pos, V(width or 14, 3.4, 0.45), tint, Enum.Material.Metal)
    local gui = Instance.new("SurfaceGui")
    gui.Face = Enum.NormalId.Back
    gui.CanvasSize = Vector2.new(500,120)
    gui.Parent = board
    local label = Instance.new("TextLabel")
    label.Size = UDim2.fromScale(1,1)
    label.BackgroundTransparency = 1
    label.TextColor3 = C(245,243,225)
    label.Font = Enum.Font.GothamBold
    label.TextScaled = true
    label.Text = text
    label.Parent = gui
end
local function tower(x, v, w, d, h, wall, title, style)
    local pos = p(x,v,0.3)
    box(buildings, "Paved lot", pos, V(w+15,0.6,d+15), concrete, Enum.Material.Concrete)
    box(buildings, title, pos+V(0,h/2+0.6,0), V(w,h,d), wall,
        style == "Brick" and Enum.Material.Brick or Enum.Material.Concrete)
    local step = style == "Brick" and 8 or 7
    for y = 6, h-2, step do
        local col = style == "Brick" and C(90,117,125) or glass
        box(buildings, "Window band", pos+V(0,y,-d/2-0.08), V(w-3,2.8,0.16), col, Enum.Material.Glass, false)
        box(buildings, "Window band", pos+V(0,y,d/2+0.08), V(w-3,2.8,0.16), col, Enum.Material.Glass, false)
        box(buildings, "Window band", pos+V(-w/2-0.08,y,0), V(0.16,2.8,d-3), col, Enum.Material.Glass, false)
        box(buildings, "Window band", pos+V(w/2+0.08,y,0), V(0.16,2.8,d-3), col, Enum.Material.Glass, false)
    end
    box(buildings, "Roof cap", pos+V(0,h+0.9,0), V(w+1,1.2,d+1), steel, Enum.Material.Metal)
    box(buildings, "Roof plant", pos+V(0,h+3,0), V(w*0.45,4,d*0.4), steel, Enum.Material.Metal)
    sign(buildings, pos+V(0,3,d/2+0.5), title, C(43,64,69), math.min(w-2,20))
end
tower(-160,75,64,60,120,C(112,125,132),"Trinity Offices","Modern")
tower(155,75,68,60,88,C(134,144,148),"Exchange House","Modern")
tower(-155,290,75,70,64,C(145,77,57),"Market Hall","Brick")
tower(155,290,70,75,100,C(106,122,132),"River Apartments","Modern")
tower(-155,535,78,70,46,C(142,88,65),"Foundry Shops","Brick")
tower(155,535,72,68,72,C(120,129,135),"Waterfront Hotel","Modern")
tower(-220,1040,100,75,23,C(135,130,118),"Logistics Depot","Modern")
tower(220,1040,100,75,28,C(135,130,118),"Air Cargo Hall","Modern")
-- Observation structure on the west promenade.
local base = p(-245,350,0)
box(details, "Observation plaza", base+V(0,0.25,0), V(34,0.5,34), concrete, Enum.Material.Concrete)
beam(details, "Observation shaft", base, base+V(0,83,0), 5, concrete)
local orb = part(details, "Observation room", V(22,22,22), CFrame.new(base+V(0,83,0)), glass, Enum.Material.Glass)
orb.Shape = Enum.PartType.Ball
for i = 0, 11 do
    local a, b = i*math.pi/6, (i+1)*math.pi/6
    for _, dy in {-5,5} do
        local r = math.sqrt(121-dy*dy)+0.2
        beam(details, "Observation trim", base+V(math.cos(a)*r,83+dy,math.sin(a)*r),
            base+V(math.cos(b)*r,83+dy,math.sin(b)*r), 0.55, concrete, false)
    end
end
-- Street trees and lights are spaced outside the travel lanes.
for _, x in {-26,26} do
    for v = 40, 620, 48 do
        local at = p(x,v,0)
        box(details, "Tree trunk", at+V(0,2.2,0), V(0.9,4.4,0.9), C(106,79,51), Enum.Material.Wood)
        local crown = part(details, "Oak canopy", V(8,6,8), CFrame.new(at+V(0,6,0)), C(79,118,60), Enum.Material.Grass, false)
        crown.Shape = Enum.PartType.Ball
    end
end
for _, x in {-20,20} do
    for v = 20, 630, 65 do
        local at = p(x,v,0)
        box(details, "Lamp post", at+V(0,5,0), V(0.45,10,0.45), steel, Enum.Material.Metal)
        box(details, "Lamp head", at+V(0,10,0), V(2,0.4,1), C(236,215,165), Enum.Material.Neon, false)
    end
end
root:SetAttribute("Ready", true)
