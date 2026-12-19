-- Exterior trim shared by the showroom and player-owned cars.
local Finish = {}
local V, C = Vector3.new, Color3.fromRGB
local graphite, alloy = C(35,40,45), C(174,183,188)
local warm, red = C(245,234,194), C(211,48,39)
function Finish.Apply(model, origin, vehicle, base)
    if model:GetAttribute("ExteriorFinished") then return end
    model:SetAttribute("ExteriorFinished", true)
    local w, h, l = vehicle.Size.X*1.2, vehicle.Size.Y*1.2, vehicle.Size.Z*1.2
    local style = vehicle.Style
    local big = style == "Truck" or style == "Ranch" or style == "Rover" or style == "SUV" or style == "Bus"
    local radius = if big then 1.95 else 1.45
    local bottom = if style == "Lowrider" then radius*0.48 else radius*0.7
    local bodyH = math.max(h*0.5, 1.55)
    local y = bottom + bodyH*0.62
    local function trim(name, size, cf, color, material)
        local p = Instance.new("Part")
        p.Name, p.Size, p.CFrame = name, size, origin*cf
        p.Color, p.Material = color, material or Enum.Material.SmoothPlastic
        p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
        p.Massless = true
        p.Anchored = base == nil
        p.Parent = model
        if base then
            local weld = Instance.new("WeldConstraint")
            weld.Part0, weld.Part1, weld.Parent = base, p, p
        end
    end
    -- Front running lights, grille slats and lower lip.
    trim("Lower valance", V(w*0.74,0.18,0.35), CFrame.new(0,bottom+0.14,-l/2-0.08), graphite)
    for i = 0, 2 do
        trim("Grille slat", V(w*0.35,0.09,0.12), CFrame.new(0,y-0.25+i*0.19,-l/2-0.11), alloy, Enum.Material.Metal)
    end
    for _, side in {-1,1} do
        trim("Daylight strip", V(w*0.22,0.12,0.14),
            CFrame.new(side*w*0.32,y+0.32,-l/2-0.12)*CFrame.Angles(0,0,side*0.08), warm, Enum.Material.Neon)
        trim("Tail light edge", V(w*0.25,0.14,0.14),
            CFrame.new(side*w*0.31,y+0.25,l/2+0.11), red, Enum.Material.Neon)
        trim("Door pull", V(0.17,0.19,0.95), CFrame.new(side*(w/2+0.07),y+0.25,l*0.12), alloy, Enum.Material.Metal)
        trim("Rocker trim", V(0.11,0.2,l*0.43), CFrame.new(side*(w/2+0.04),bottom+0.2,0), graphite)
    end
    if style == "Coupe" or style == "Racer" or style == "Hyper" then
        for _, side in {-1,1} do
            for i = 0, 2 do
                trim("Quarter vent", V(0.1,0.13,0.62),
                    CFrame.new(side*(w/2+0.08),y-0.1,l*0.25+i*0.7)*CFrame.Angles(0.22,0,0), graphite)
            end
        end
    end
end
return Finish
