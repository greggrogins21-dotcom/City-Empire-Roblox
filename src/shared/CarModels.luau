-- CarModels
-- Location: ReplicatedStorage > Shared > CarModels (ModuleScript)
-- Builds a detailed car body out of parts: shaped body, hood and trunk lines, glass cabin with
-- pillars and a slanted windshield, real wheels (tire + rim + hub), bumpers, grille, head and
-- tail lights, mirrors, license plates, door lines and exhaust, plus style extras
-- (racing stripes, spoilers, truck bed, light bar, roof rack, chrome, underglow...).
-- The car faces -Z: the front is at -length/2. Used by VehicleService for every car.

local CarModels = {}

local DARK = Color3.fromRGB(28, 28, 32)
local TRIM = Color3.fromRGB(45, 45, 50)
local CHROME = Color3.fromRGB(205, 208, 215)
local GLASS = Color3.fromRGB(35, 45, 58)

-- Cabin = fraction of the length the glass cabin takes, CabinZ = where it sits (+ = toward the back),
-- CabinH = cabin height as a fraction of the car height
local STYLES = {
	Hatch = { Cabin = 0.55, CabinZ = 0.12, CabinH = 0.62, Hatch2 = true, Rims = Color3.fromRGB(120, 120, 125) },
	Sedan = { Cabin = 0.45, CabinZ = 0.05, CabinH = 0.56, Rims = CHROME },
	Muscle = { Cabin = 0.38, CabinZ = 0.12, CabinH = 0.5, Stripes = true, Scoop = true, Rims = CHROME, Exhaust = 2 },
	Racer = { Cabin = 0.36, CabinZ = 0.1, CabinH = 0.48, Stripes = true, Spoiler = true, Rims = Color3.fromRGB(30, 30, 30), Exhaust = 2 },
	Truck = { Cabin = 0.3, CabinZ = -0.14, CabinH = 0.62, Bed = true, LightBar = true, BigWheels = true, Rims = Color3.fromRGB(60, 60, 64) },
	SUV = { Cabin = 0.62, CabinZ = 0.1, CabinH = 0.68, RoofRack = true, Rims = CHROME },
	Coupe = { Cabin = 0.34, CabinZ = 0.08, CabinH = 0.46, Spoiler = true, Rims = CHROME, Exhaust = 2 },
	Limo = { Cabin = 0.7, CabinZ = 0.04, CabinH = 0.5, Chrome = true, Rims = CHROME },
	Convertible = { Cabin = 0.3, CabinZ = 0.05, CabinH = 0.3, Roofless = true, Chrome = true, Fins = true, Rims = CHROME },
	Police = { Cabin = 0.45, CabinZ = 0.05, CabinH = 0.56, Rims = Color3.fromRGB(60, 60, 64), Police = true, PushBar = true },
	Taxi = { Cabin = 0.45, CabinZ = 0.05, CabinH = 0.56, Rims = CHROME, Taxi = true },
	Bus = { Cabin = 0.9, CabinZ = 0.02, CabinH = 0.8, BigWheels = true, Rims = Color3.fromRGB(120, 120, 125), Bus = true },
	-- New this update
	Lowrider = { Cabin = 0.3, CabinZ = 0.08, CabinH = 0.3, Roofless = true, Chrome = true, Lowered = true, WhiteWall = true, Underglow = true, Pinstripe = true, Rims = Color3.fromRGB(235, 190, 70) },
	Ranch = { Cabin = 0.34, CabinZ = -0.12, CabinH = 0.62, Bed = true, BigWheels = true, Chrome = true, ToolBox = true, TowHitch = true, TwoTone = true, Rims = CHROME },
	Rover = { Cabin = 0.5, CabinZ = 0.06, CabinH = 0.66, BigWheels = true, SpareTire = true, Snorkel = true, RoofRack = true, LightPod = true, Rims = Color3.fromRGB(40, 40, 44) },
	Wagon = { Cabin = 0.62, CabinZ = 0.08, CabinH = 0.58, RoofRack = true, WoodPanel = true, Chrome = true, WhiteWall = true, Rims = CHROME },
	Rally = { Cabin = 0.5, CabinZ = 0.1, CabinH = 0.6, Hatch2 = true, Rally = true, Spoiler = true, LightPod = true, Rims = Color3.fromRGB(245, 245, 245), Exhaust = 1 },
	Hyper = { Cabin = 0.32, CabinZ = 0.02, CabinH = 0.42, Wing = true, Underglow = true, Rims = Color3.fromRGB(25, 25, 28), Exhaust = 4 },
}

local CYL = CFrame.Angles(0, 0, 0) -- wheels: cylinder axis is X already (sideways)

function CarModels.Style(name)
	return STYLES[name] or STYLES.Sedan
end

-- Every car is built this much bigger than the Size in its data, so Roblox avatars fit inside
CarModels.Scale = 1.2
-- How much room a seated avatar needs from the top of the seat to the top of its head
local HEAD_ROOM = 3.7

-- The real size of a car in the world (width, height, length) after scaling
function CarModels.RealSize(vehicle)
	return vehicle.Size * CarModels.Scale
end

-- Builds the body into 'model', welded to 'weldTo' (or anchored when weldTo is nil).
-- origin = CFrame on the road surface. Returns the seat position (local CFrame).
-- lite = true skips small details (wheel spokes, brake calipers) for background traffic and parked cars
function CarModels.Build(vehicle, model, weldTo, origin, lite)
	local style = CarModels.Style(vehicle.Style)
	local real = CarModels.RealSize(vehicle)
	local W, H, L = real.X, real.Y, real.Z
	local color = vehicle.Color
	local r = if style.BigWheels or vehicle.Size.Y >= 3 then 1.95 else 1.45
	local bodyBottom = if style.Lowered then r * 0.48 else r * 0.7
	-- The body (doors) comes up to a seated avatar's chest; low sports cars a bit lower
	local bodyH = math.max(H * 0.5, if style.Wing or style.Spoiler or style.Stripes then 1.55 else 1.8)
	local bodyTop = bodyBottom + bodyH
	local bodyY = bodyBottom + bodyH / 2
	-- The driver sits low, down inside the body, like a real car
	local seatTop = bodyBottom + 0.75

	local function add(name, size, localCFrame, partColor, material, shape, props)
		local part = Instance.new("Part")
		part.Name = name
		part.Size = size
		part.CFrame = origin * localCFrame
		part.Color = partColor
		part.Material = material or Enum.Material.SmoothPlastic
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
		part.CastShadow = name ~= "Glass"
		if shape then
			part.Shape = shape
		end
		if props then
			for key, value in props do
				part[key] = value
			end
		end
		part.Parent = model
		if weldTo then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = weldTo
			weld.Part1 = part
			weld.Parent = part
		else
			part.Anchored = true
		end
		return part
	end

	-- WedgeParts make the slopes: a wedge is tall at its back (+Z) and drops to nothing at its front (-Z)
	local function wedge(name, size, localCFrame, partColor, material, props)
		local part = Instance.new("WedgePart")
		part.Name = name
		part.Size = size
		part.CFrame = origin * localCFrame
		part.Color = partColor
		part.Material = material or Enum.Material.SmoothPlastic
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
		if props then
			for key, value in props do
				part[key] = value
			end
		end
		part.Parent = model
		if weldTo then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = weldTo
			weld.Part1 = part
			weld.Parent = part
		else
			part.Anchored = true
		end
		return part
	end
	local function beam(name, a, b, thickness, partColor, material)
		return add(name, Vector3.new(thickness, thickness, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), partColor, material)
	end
	local shine = { Reflectance = 0.12 }

	-- Chassis
	add("Chassis", Vector3.new(W - 0.5, 0.5, L - 0.8), CFrame.new(0, bodyBottom - 0.15, 0), DARK)

	-- Main body with ROUNDED corners and ROUNDED top edges:
	--   a lower block, a narrower top slab, cylinders along the top edges (shoulders),
	--   end blocks, and upright cylinders on the four corners
	local R = math.min(0.9, W * 0.13)
	local d = math.min(0.9, bodyH * 0.55) -- size of the rounded top edge
	local lowerH = bodyH - d / 2
	local lowerY = bodyBottom + lowerH / 2
	local bodyLength = if style.Bed then L * 0.55 else L
	local bodyZ = if style.Bed then -L * 0.225 else 0
	local midLength = bodyLength - R * 2
	add("Body", Vector3.new(W, lowerH, midLength), CFrame.new(0, lowerY, bodyZ), color, Enum.Material.SmoothPlastic, nil, shine)
	add("BodyTop", Vector3.new(W - d, d / 2, midLength), CFrame.new(0, bodyTop - d / 4, bodyZ), color, Enum.Material.SmoothPlastic, nil, shine)
	for _, sx in { -1, 1 } do
		add("Shoulder", Vector3.new(midLength, d, d), CFrame.new(sx * (W / 2 - d / 2), bodyTop - d / 2, bodyZ) * CFrame.Angles(0, math.rad(90), 0), color, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, shine)
	end
	for _, e in { -1, 1 } do
		local endZ = bodyZ + e * (bodyLength / 2 - R)
		if not (style.Bed and e == 1) then
			add("BodyEnd", Vector3.new(W - R * 2, lowerH, R * 2), CFrame.new(0, lowerY, endZ), color, Enum.Material.SmoothPlastic, nil, shine)
			add("BodyEndTop", Vector3.new(W - R * 2, d / 2, R * 2 - d / 2), CFrame.new(0, bodyTop - d / 4, endZ - e * d / 4), color, Enum.Material.SmoothPlastic, nil, shine)
			-- Rounded nose / tail edge across the front and back
			add("EdgeRound", Vector3.new(W - R * 2, d, d), CFrame.new(0, bodyTop - d / 2, bodyZ + e * (bodyLength / 2 - d / 2)), color, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, shine)
			for _, sx in { -1, 1 } do
				local cx, cz = sx * (W / 2 - R), endZ
				add("Corner", Vector3.new(lowerH, R * 2, R * 2), CFrame.new(cx, lowerY, cz) * CFrame.Angles(0, 0, math.rad(90)), color, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, shine)
				add("CornerTop", Vector3.new(d / 2, R * 2 - d, R * 2 - d), CFrame.new(cx, bodyTop - d / 4, cz) * CFrame.Angles(0, 0, math.rad(90)), color, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, shine)
				add("CornerBall", Vector3.new(d, d, d), CFrame.new(cx + sx * (R - d / 2), bodyTop - d / 2, cz + e * (R - d / 2)), color, Enum.Material.SmoothPlastic, Enum.PartType.Ball, shine)
			end
		else
			add("BodyEnd", Vector3.new(W, lowerH, R * 2), CFrame.new(0, lowerY, endZ), color, Enum.Material.SmoothPlastic, nil, shine)
			add("BodyEndTop", Vector3.new(W - d, d / 2, R * 2), CFrame.new(0, bodyTop - d / 4, endZ), color, Enum.Material.SmoothPlastic, nil, shine)
			for _, sx in { -1, 1 } do
				add("Shoulder", Vector3.new(R * 2, d, d), CFrame.new(sx * (W / 2 - d / 2), bodyTop - d / 2, endZ) * CFrame.Angles(0, math.rad(90), 0), color, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, shine)
			end
		end
	end
	-- Lower skirt and a shoulder crease line down each side
	add("Skirt", Vector3.new(W + 0.08, 0.35, L - 2.6), CFrame.new(0, bodyBottom + 0.18, 0), TRIM)
	for _, sx in { -1, 1 } do
		add("Crease", Vector3.new(0.06, 0.1, bodyLength - 2.4), CFrame.new(sx * (W / 2 + 0.02), bodyTop - bodyH * 0.25, bodyZ), color:Lerp(Color3.new(0, 0, 0), 0.35))
	end

	-- Cabin measurements
	local cabinLength = L * style.Cabin
	-- Tall enough that a seated avatar's head clears the roof
	local cabinH = math.max(H * style.CabinH, seatTop + HEAD_ROOM - bodyTop)
	local cabinZ = L * style.CabinZ
	local cabinY = bodyTop + cabinH / 2
	local cabinFront = cabinZ - cabinLength / 2
	local cabinBack = cabinZ + cabinLength / 2
	local windshieldLength = if style.Bus then 0.8 else math.min(cabinH * 1.25, L * 0.2)
	local fastback = not (style.Bed or style.Bus or style.Hatch2 or style.RoofRack) and style.Cabin < 0.6

	-- Sloped hood: rises from the nose up to the base of the windshield
	local hoodRise = 0.45
	local hoodLength = (cabinFront - windshieldLength) - (-L / 2 + 0.3)
	if hoodLength > 0.6 and not style.Bus then
		wedge("Hood", Vector3.new(W - d * 0.9, hoodRise, hoodLength), CFrame.new(0, bodyTop + hoodRise / 2, -L / 2 + 0.3 + hoodLength / 2), color, Enum.Material.SmoothPlastic, shine)
		add("HoodLine", Vector3.new(0.08, 0.1, hoodLength * 0.8), CFrame.new(0, bodyTop + 0.06, -L / 2 + 0.3 + hoodLength / 2), color:Lerp(Color3.new(0, 0, 0), 0.3))
	end
	if style.Scoop then
		add("HoodScoop", Vector3.new(1.6, 0.45, 1.8), CFrame.new(0, bodyTop + hoodRise + 0.1, -L * 0.25), DARK)
	end
	-- Sloped trunk lid on cars with a trunk
	if fastback and not style.Wing then
		local trunkLength = (L / 2 - 0.3) - (cabinBack + windshieldLength * 0.8)
		if trunkLength > 0.6 then
			wedge("Trunk", Vector3.new(W - d * 0.9, 0.3, trunkLength), CFrame.new(0, bodyTop + 0.15, L / 2 - 0.3 - trunkLength / 2) * CFrame.Angles(0, math.pi, 0), color, Enum.Material.SmoothPlastic, shine)
		end
	end

	-- Cabin: glass sides, roof, slanted windshield, slanted (or upright) rear glass, pillars
	if style.Roofless then
		wedge("Glass", Vector3.new(W - 0.8, cabinH * 1.3, windshieldLength * 0.7), CFrame.new(0, bodyTop + cabinH * 0.65, cabinFront - windshieldLength * 0.35), GLASS, Enum.Material.Glass, { Transparency = 0.5 })
		add("WindshieldFrame", Vector3.new(W - 0.6, 0.18, 0.2), CFrame.new(0, bodyTop + cabinH * 1.3, cabinFront), CHROME, Enum.Material.Metal)
		for _, side in { -1, 1 } do
			local convertibleSeatZ = cabinZ - cabinLength * 0.05 + 0.4
			add("SeatBack", Vector3.new(2.2, 2.6, 0.45), CFrame.new(side * (W / 4), seatTop + 1.2, convertibleSeatZ + 1.15), Color3.fromRGB(150, 110, 80), Enum.Material.Leather)
			add("SeatCushion", Vector3.new(2.2, 0.45, 2), CFrame.new(side * (W / 4), seatTop - 0.3, convertibleSeatZ), Color3.fromRGB(150, 110, 80), Enum.Material.Leather)
			add("Headrest", Vector3.new(1.3, 0.7, 0.4), CFrame.new(side * (W / 4), seatTop + 2.75, convertibleSeatZ + 1.3), Color3.fromRGB(150, 110, 80), Enum.Material.Leather)
		end
	else
		-- Side windows are thin tinted panes, so the cabin is open inside and people fit in it
		local roofColor = if style.Wing or style.Spoiler or style.Stripes then Color3.fromRGB(22, 22, 26) else color
		for _, sx in { -1, 1 } do
			add("Glass", Vector3.new(0.12, cabinH, cabinLength), CFrame.new(sx * (W / 2 - 0.5), cabinY, cabinZ), GLASS, Enum.Material.Glass, nil, { Transparency = 0.6, Reflectance = 0.1 })
			-- Black rubber frame around the side glass
			add("WindowFrame", Vector3.new(0.16, 0.12, cabinLength), CFrame.new(sx * (W / 2 - 0.5), bodyTop + 0.06, cabinZ), DARK)
		end
		add("Roof", Vector3.new(W - 0.75, 0.3, cabinLength + 0.3), CFrame.new(0, bodyTop + cabinH + 0.12, cabinZ), roofColor, Enum.Material.SmoothPlastic, nil, shine)
		add("Headliner", Vector3.new(W - 1.2, 0.08, cabinLength), CFrame.new(0, bodyTop + cabinH - 0.06, cabinZ), Color3.fromRGB(70, 68, 66), Enum.Material.Fabric)
		for _, sx in { -1, 1 } do
			add("RoofEdge", Vector3.new(0.35, 0.35, cabinLength + 0.3), CFrame.new(sx * (W / 2 - 0.55), bodyTop + cabinH, cabinZ) * CFrame.Angles(0, 0, math.rad(90)), roofColor, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, shine)
		end
		-- Windshield
		wedge("Windshield", Vector3.new(W - 0.9, cabinH, windshieldLength), CFrame.new(0, cabinY, cabinFront - windshieldLength / 2), GLASS, Enum.Material.Glass, { Transparency = 0.55, Reflectance = 0.1 })
		-- Rear glass: sloped on sedans/coupes, upright on hatchbacks, SUVs, trucks and buses
		local rearLength = if fastback then windshieldLength * 0.8 else 0
		if fastback then
			wedge("RearGlass", Vector3.new(W - 0.9, cabinH, rearLength), CFrame.new(0, cabinY, cabinBack + rearLength / 2) * CFrame.Angles(0, math.pi, 0), GLASS, Enum.Material.Glass, { Transparency = 0.55, Reflectance = 0.1 })
		else
			-- Upright back window (hatchbacks, SUVs, trucks, buses)
			add("RearGlass", Vector3.new(W - 1, cabinH - 0.2, 0.12), CFrame.new(0, cabinY, cabinBack - 0.05), GLASS, Enum.Material.Glass, nil, { Transparency = 0.55, Reflectance = 0.1 })
		end
		-- Pillars follow the glass: A (windshield), B (middle), C (rear)
		local pillarColor = if style.Police or style.Taxi then color else color:Lerp(Color3.new(0, 0, 0), 0.1)
		for _, sx in { -1, 1 } do
			local x = sx * (W / 2 - 0.5)
			beam("APillar", Vector3.new(x, bodyTop, cabinFront - windshieldLength), Vector3.new(x, bodyTop + cabinH, cabinFront), 0.32, pillarColor)
			add("BPillar", Vector3.new(0.3, cabinH, 0.35), CFrame.new(x, cabinY, cabinZ), DARK)
			if fastback then
				beam("CPillar", Vector3.new(x, bodyTop, cabinBack + rearLength), Vector3.new(x, bodyTop + cabinH, cabinBack), 0.34, pillarColor)
			else
				add("CPillar", Vector3.new(0.35, cabinH, 0.4), CFrame.new(x, cabinY, cabinBack - 0.2), pillarColor)
			end
		end
	end
	-- Dashboard and steering wheel (visible through the glass)
	add("Dash", Vector3.new(W - 1.2, 0.5, 0.8), CFrame.new(0, bodyTop + 0.25, cabinZ - cabinLength / 2 + 0.6), DARK)
	-- The driver sits a little behind the middle of the cabin; the wheel is right in front of them
	local seatZ = cabinZ - cabinLength * 0.05 + 0.4
	add("SteeringColumn", Vector3.new(0.25, 0.25, 1.2), CFrame.new(-W / 4, seatTop + 1.35, seatZ - 2.1) * CFrame.Angles(math.rad(25), 0, 0), DARK)
	add("SteeringWheel", Vector3.new(0.15, 1.1, 1.1), CFrame.new(-W / 4, seatTop + 1.6, seatZ - 1.55) * CFrame.Angles(0, math.rad(90), math.rad(-25)), DARK, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	add("Gauges", Vector3.new(1.1, 0.4, 0.1), CFrame.new(-W / 4, bodyTop + 0.45, cabinFront + 0.2), Color3.fromRGB(80, 200, 255), Enum.Material.Neon, nil, { Transparency = 0.3 })

	-- Wheels: tire, rim, hub cap; dark wheel-arch flares above them
	for _, side in { -1, 1 } do
		for _, ends in { -1, 1 } do
			local z = ends * (L / 2 - (if style.Bed then 2.6 else 2.3))
			local x = side * (W / 2 - 0.25)
			add("Tire", Vector3.new(1.0, r * 2, r * 2), CFrame.new(x, r, z) * CYL, DARK, Enum.Material.Rubber, Enum.PartType.Cylinder)
			add("Sidewall", Vector3.new(1.03, r * 1.7, r * 1.7), CFrame.new(x, r, z) * CYL, Color3.fromRGB(48, 48, 52), Enum.Material.Rubber, Enum.PartType.Cylinder)
			if style.WhiteWall then
				add("WhiteWall", Vector3.new(1.045, r * 1.55, r * 1.55), CFrame.new(x, r, z) * CYL, Color3.fromRGB(245, 245, 240), Enum.Material.Rubber, Enum.PartType.Cylinder)
			end
			add("Rim", Vector3.new(1.06, r * 1.25, r * 1.25), CFrame.new(x, r, z) * CYL, style.Rims, Enum.Material.Metal, Enum.PartType.Cylinder, { Reflectance = 0.2 })
			add("Hub", Vector3.new(1.12, r * 0.4, r * 0.4), CFrame.new(x, r, z) * CYL, TRIM, Enum.Material.Metal, Enum.PartType.Cylinder)
			if not lite then
				-- Five-spoke rims and a brake caliper peeking through
				for k = 0, 4 do
					add("Spoke", Vector3.new(0.14, r * 1.18, 0.24), CFrame.new(x + side * 0.5, r, z) * CFrame.Angles(k / 5 * math.pi, 0, 0), style.Rims:Lerp(Color3.new(1, 1, 1), 0.15), Enum.Material.Metal)
				end
				for k = 0, 4 do
					local angle = k / 5 * math.pi * 2
					add("LugNut", Vector3.new(0.12, 0.14, 0.14), CFrame.new(x + side * 0.58, r + math.cos(angle) * r * 0.2, z + math.sin(angle) * r * 0.2), CHROME, Enum.Material.Metal)
				end
				add("Caliper", Vector3.new(0.3, r * 0.55, r * 0.45), CFrame.new(x - side * 0.05, r + r * 0.32, z + r * 0.25), if style.Spoiler or style.Wing then Color3.fromRGB(220, 30, 30) else Color3.fromRGB(70, 70, 75), Enum.Material.Metal)
			end
			-- Dark wheel well ring around the tire, and a body-colored fender lip over it
			add("WheelWell", Vector3.new(0.3, r * 2.5, r * 2.5), CFrame.new(side * (W / 2 + 0.01), r, z), Color3.fromRGB(18, 18, 20), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
			add("FenderLip", Vector3.new(0.35, 0.3, r * 2.7), CFrame.new(side * (W / 2 + 0.05), bodyBottom + r * 1.05, z), color, Enum.Material.SmoothPlastic, nil, shine)
		end
	end

	-- Front: bumper, grille with chrome bars, headlights with housings, plate
	local front = -L / 2
	local back = if style.Bed then L / 2 else L / 2
	add("FrontBumper", Vector3.new(W + 0.1, 0.55, 0.5), CFrame.new(0, bodyBottom + 0.25, front - 0.1), if style.Chrome then CHROME else TRIM, if style.Chrome then Enum.Material.Metal else Enum.Material.SmoothPlastic)
	add("Grille", Vector3.new(W * 0.45, bodyH * 0.45, 0.15), CFrame.new(0, bodyY, front - 0.05), DARK)
	for i = -1, 1 do
		add("GrilleBar", Vector3.new(W * 0.45, 0.07, 0.18), CFrame.new(0, bodyY + i * bodyH * 0.13, front - 0.08), CHROME, Enum.Material.Metal)
	end
	for _, side in { -1, 1 } do
		add("HeadlightHousing", Vector3.new(1.3, 0.6, 0.18), CFrame.new(side * (W / 2 - 0.95), bodyY + bodyH * 0.12, front - 0.04), DARK)
		add("Headlight", Vector3.new(1.05, 0.42, 0.2), CFrame.new(side * (W / 2 - 0.95), bodyY + bodyH * 0.12, front - 0.07), Color3.fromRGB(255, 250, 225), Enum.Material.Neon)
		add("Projector", Vector3.new(0.34, 0.34, 0.34), CFrame.new(side * (W / 2 - 0.75), bodyY + bodyH * 0.12, front - 0.14), CHROME, Enum.Material.Glass, Enum.PartType.Ball, { Reflectance = 0.4 })
		add("Mirror", Vector3.new(0.5, 0.35, 0.35), CFrame.new(side * (W / 2 + 0.2), bodyTop + 0.35, cabinZ - cabinLength / 2 + 0.3), color)
		-- Door lines
		add("DoorLine", Vector3.new(0.05, bodyH * 0.8, 0.07), CFrame.new(side * (W / 2 + 0.01), bodyY, cabinZ - cabinLength * 0.15), color:Lerp(Color3.new(0, 0, 0), 0.4))
		add("DoorHandle", Vector3.new(0.08, 0.12, 0.45), CFrame.new(side * (W / 2 + 0.03), bodyY + bodyH * 0.2, cabinZ), CHROME, Enum.Material.Metal)
	end
	local function plate(z, face)
		local p = add("Plate", Vector3.new(1.6, 0.55, 0.08), CFrame.new(0, bodyBottom + 0.65, z), Color3.fromRGB(245, 245, 240))
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 50
		gui.Parent = p
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Text = "TX " .. string.upper(string.sub(vehicle.Id, 1, 4))
		label.TextColor3 = Color3.fromRGB(20, 40, 110)
		label.Font = Enum.Font.GothamBlack
		label.TextScaled = true
		label.Parent = gui
	end
	plate(front - 0.38, Enum.NormalId.Front)

	-- Back: bumper, taillights, exhaust, plate
	add("RearBumper", Vector3.new(W + 0.1, 0.55, 0.5), CFrame.new(0, bodyBottom + 0.25, back + 0.1), if style.Chrome then CHROME else TRIM, if style.Chrome then Enum.Material.Metal else Enum.Material.SmoothPlastic)
	if style.Wing or style.Spoiler then
		add("Taillight", Vector3.new(W - 1, 0.25, 0.15), CFrame.new(0, bodyY + bodyH * 0.2, back + 0.05), Color3.fromRGB(230, 20, 30), Enum.Material.Neon) -- light bar
	end
	for _, side in { -1, 1 } do
		add("Taillight", Vector3.new(1.2, 0.5, 0.18), CFrame.new(side * (W / 2 - 0.9), bodyY + bodyH * 0.1, back + 0.06), Color3.fromRGB(220, 25, 30), Enum.Material.Neon)
	end
	for i = 1, style.Exhaust or 1 do
		local offset = (i - ((style.Exhaust or 1) + 1) / 2) * 0.55 + (if (style.Exhaust or 1) == 1 then W / 2 - 1.4 else 0)
		add("Exhaust", Vector3.new(0.6, 0.32, 0.32), CFrame.new(offset, bodyBottom + 0.05, back + 0.25) * CFrame.Angles(0, math.rad(90), 0), CHROME, Enum.Material.Metal, Enum.PartType.Cylinder)
	end
	plate(back + 0.38, Enum.NormalId.Back)

	-- Fine details on player-owned and display cars (skipped for background traffic)
	if not lite then
		-- Window trim: chrome beltline under the side glass and a dark seal along the top
		if not style.Roofless and not style.Bus then
			for _, sx in { -1, 1 } do
				add("Beltline", Vector3.new(0.09, 0.09, cabinLength), CFrame.new(sx * (W / 2 - 0.4), bodyTop + 0.05, cabinZ), CHROME, Enum.Material.Metal)
				add("WindowSeal", Vector3.new(0.08, 0.14, cabinLength), CFrame.new(sx * (W / 2 - 0.4), bodyTop + cabinH - 0.1, cabinZ), DARK)
				if style.Cabin >= 0.4 then
					add("RearDoorLine", Vector3.new(0.05, bodyH * 0.8, 0.07), CFrame.new(sx * (W / 2 + 0.01), bodyY, cabinZ + cabinLength * 0.28), color:Lerp(Color3.new(0, 0, 0), 0.4))
					add("RearDoorHandle", Vector3.new(0.08, 0.12, 0.45), CFrame.new(sx * (W / 2 + 0.03), bodyY + bodyH * 0.2, cabinZ + cabinLength * 0.42), CHROME, Enum.Material.Metal)
				end
				-- Mirror arm and glass
				add("MirrorArm", Vector3.new(0.4, 0.12, 0.2), CFrame.new(sx * (W / 2 + 0.02), bodyTop + 0.3, cabinZ - cabinLength / 2 + 0.3), DARK)
				add("MirrorGlass", Vector3.new(0.4, 0.26, 0.05), CFrame.new(sx * (W / 2 + 0.2), bodyTop + 0.35, cabinZ - cabinLength / 2 + 0.49), Color3.fromRGB(190, 205, 220), Enum.Material.Glass, nil, { Reflectance = 0.5 })
			end
			-- Sunroof on luxury and sports cars
			if style.Chrome or style.Wing or style.Underglow then
				add("Sunroof", Vector3.new(W * 0.42, 0.06, cabinLength * 0.38), CFrame.new(0, bodyTop + cabinH + 0.3, cabinZ - cabinLength * 0.08), Color3.fromRGB(20, 24, 30), Enum.Material.Glass, nil, { Reflectance = 0.3 })
			end
		end
		-- Air intakes in the front bumper
		for _, sx in { -1, 1 } do
			add("Intake", Vector3.new(W * 0.2, 0.32, 0.1), CFrame.new(sx * W * 0.3, bodyBottom + 0.55, front - 0.36), DARK)
		end
		-- Rear diffuser on sporty cars
		if style.Wing or style.Spoiler or style.Exhaust and style.Exhaust >= 2 then
			for k = -2, 2 do
				add("DiffuserFin", Vector3.new(0.08, 0.35, 0.5), CFrame.new(k * 0.6, bodyBottom - 0.05, back + 0.2), DARK)
			end
		end
		local trimColor = if style.Chrome then CHROME else Color3.fromRGB(200, 200, 205)
		local interior = if style.Wing or style.Chrome then Color3.fromRGB(150, 110, 80) else Color3.fromRGB(45, 42, 40)
		-- Seats inside the cabin (visible through the glass)
		if not style.Roofless and not style.Bus then
			for _, sx in { -1, 1 } do
				add("FrontSeat", Vector3.new(2.2, 0.45, 2), CFrame.new(sx * (W / 4), seatTop - 0.3, seatZ), interior, Enum.Material.Leather)
				add("FrontSeatBack", Vector3.new(2.2, 2.6, 0.4), CFrame.new(sx * (W / 4), seatTop + 1.2, seatZ + 1.15) * CFrame.Angles(math.rad(-8), 0, 0), interior, Enum.Material.Leather)
				add("FrontHeadrest", Vector3.new(1.3, 0.7, 0.35), CFrame.new(sx * (W / 4), seatTop + 2.75, seatZ + 1.3), interior, Enum.Material.Leather)
			end
			if style.Cabin >= 0.4 then
				add("RearBench", Vector3.new(W - 1.4, 0.45, 1.6), CFrame.new(0, seatTop - 0.3, cabinBack - 1.3), interior, Enum.Material.Leather)
				add("RearBenchBack", Vector3.new(W - 1.4, 2.4, 0.35), CFrame.new(0, seatTop + 1.1, cabinBack - 0.3), interior, Enum.Material.Leather)
			end
			-- Third brake light at the top of the back window
			add("BrakeLight3", Vector3.new(1.4, 0.12, 0.1), CFrame.new(0, bodyTop + cabinH - 0.08, cabinBack + 0.05), Color3.fromRGB(230, 20, 30), Enum.Material.Neon)
		end
		-- Wipers at the base of the windshield
		for _, sx in { -1, 1 } do
			add("Wiper", Vector3.new(W * 0.32, 0.06, 0.08), CFrame.new(sx * W * 0.17, bodyTop + 0.12, cabinFront - windshieldLength + 0.25) * CFrame.Angles(0, 0, math.rad(sx * 6)), DARK)
		end
		-- Daytime running lights and fog lights
		for _, side in { -1, 1 } do
			add("DRL", Vector3.new(1.05, 0.08, 0.1), CFrame.new(side * (W / 2 - 0.95), bodyY + bodyH * 0.12 - 0.32, front - 0.09), Color3.fromRGB(235, 245, 255), Enum.Material.Neon)
			add("FogLight", Vector3.new(0.45, 0.3, 0.12), CFrame.new(side * (W / 2 - 1.1), bodyBottom + 0.3, front - 0.38), Color3.fromRGB(255, 235, 170), Enum.Material.Neon)
		end
		-- Badges front and back
		add("Emblem", Vector3.new(0.12, 0.55, 0.55), CFrame.new(0, bodyY + bodyH * 0.05, front - 0.16) * CFrame.Angles(0, math.rad(90), 0), trimColor, Enum.Material.Metal, Enum.PartType.Cylinder)
		add("RearEmblem", Vector3.new(0.12, 0.45, 0.45), CFrame.new(0, bodyY + bodyH * 0.3, back + 0.1) * CFrame.Angles(0, math.rad(90), 0), trimColor, Enum.Material.Metal, Enum.PartType.Cylinder)
		local badge = add("Badge", Vector3.new(1.8, 0.3, 0.05), CFrame.new(W / 2 - 1.6, bodyY + bodyH * 0.3, back + 0.06), DARK)
		local badgeGui = Instance.new("SurfaceGui")
		badgeGui.Face = Enum.NormalId.Back
		badgeGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		badgeGui.PixelsPerStud = 60
		badgeGui.Parent = badge
		local badgeText = Instance.new("TextLabel")
		badgeText.Size = UDim2.fromScale(1, 1)
		badgeText.BackgroundTransparency = 1
		badgeText.Text = string.upper(vehicle.Name or vehicle.Id)
		badgeText.TextColor3 = trimColor
		badgeText.Font = Enum.Font.Michroma
		badgeText.TextScaled = true
		badgeText.Parent = badgeGui
		badge.Transparency = 1
		-- Radio antenna and fuel cap
		if not style.Wing and not style.Roofless then
			add("Antenna", Vector3.new(0.06, 1.6, 0.06), CFrame.new(W / 4, bodyTop + cabinH + 0.9, cabinBack - 0.4) * CFrame.Angles(math.rad(-15), 0, 0), DARK)
		end
		add("FuelCap", Vector3.new(0.06, 0.42, 0.42), CFrame.new(W / 2 + 0.03, bodyY + bodyH * 0.15, L * 0.3), color:Lerp(Color3.new(0, 0, 0), 0.25))
		-- Mud flaps on trucks
		if style.Bed then
			for _, sx in { -1, 1 } do
				add("MudFlap", Vector3.new(0.9, r * 1.1, 0.08), CFrame.new(sx * (W / 2 - 0.25), r * 0.6, L / 2 - 2.6 + r + 0.3), DARK, Enum.Material.Rubber)
			end
		end
	end

	-- Style extras
	if style.Stripes then
		for _, side in { -1, 1 } do
			add("Stripe", Vector3.new(0.45, 0.04, L * 0.95), CFrame.new(side * 0.45, bodyTop + 0.13, 0), Color3.fromRGB(245, 245, 245))
		end
	end
	if style.Spoiler then
		for _, side in { -1, 1 } do
			add("SpoilerPost", Vector3.new(0.2, 0.6, 0.3), CFrame.new(side * (W / 2 - 1.2), bodyTop + 0.3, back - 0.6), DARK)
		end
		add("Spoiler", Vector3.new(W - 0.6, 0.15, 1), CFrame.new(0, bodyTop + 0.65, back - 0.6), color)
	end
	if style.Wing then
		for _, side in { -1, 1 } do
			add("WingPost", Vector3.new(0.18, 1.1, 0.4), CFrame.new(side * (W / 2 - 1.4), bodyTop + 0.55, back - 0.8), DARK)
			add("WingEnd", Vector3.new(0.1, 0.7, 1.3), CFrame.new(side * (W / 2 - 0.3), bodyTop + 1.1, back - 0.8), DARK)
		end
		add("Wing", Vector3.new(W - 0.4, 0.15, 1.3), CFrame.new(0, bodyTop + 1.15, back - 0.8), DARK)
		add("Splitter", Vector3.new(W, 0.1, 0.8), CFrame.new(0, bodyBottom - 0.05, front - 0.3), DARK)
	end
	if style.Underglow then
		add("Underglow", Vector3.new(W - 1, 0.1, L - 2), CFrame.new(0, bodyBottom - 0.45, 0), Color3.fromRGB(0, 220, 255), Enum.Material.Neon, nil, { Transparency = 0.2 })
	end
	if style.Bed then
		local bedLength = L * 0.42
		local bedZ = L / 2 - bedLength / 2
		add("BedFloor", Vector3.new(W, 0.3, bedLength), CFrame.new(0, bodyBottom + 0.3, bedZ), DARK)
		for _, side in { -1, 1 } do
			add("BedWall", Vector3.new(0.3, bodyH, bedLength), CFrame.new(side * (W / 2 - 0.15), bodyY, bedZ), color, Enum.Material.SmoothPlastic, nil, { Reflectance = 0.1 })
		end
		add("Tailgate", Vector3.new(W, bodyH, 0.3), CFrame.new(0, bodyY, L / 2 - 0.15), color)
		add("BedRail", Vector3.new(W - 0.2, 0.15, bedLength), CFrame.new(0, bodyTop + 0.08, bedZ), DARK, Enum.Material.Metal, nil, { Transparency = 0.9 })
		for _, side in { -1, 1 } do
			add("StepBar", Vector3.new(0.4, 0.25, L * 0.5), CFrame.new(side * (W / 2 + 0.25), bodyBottom - 0.1, -L * 0.1), CHROME, Enum.Material.Metal)
		end
	end
	if style.LightBar then
		add("LightBar", Vector3.new(W - 1.4, 0.35, 0.5), CFrame.new(0, bodyTop + cabinH + 0.45, cabinZ - cabinLength * 0.3), DARK)
		for i = -2, 2 do
			add("LightBarLamp", Vector3.new(0.6, 0.25, 0.1), CFrame.new(i * 0.9, bodyTop + cabinH + 0.45, cabinZ - cabinLength * 0.3 - 0.27), Color3.fromRGB(255, 250, 220), Enum.Material.Neon)
		end
	end
	if style.RoofRack then
		for _, side in { -1, 1 } do
			add("RoofRail", Vector3.new(0.18, 0.25, cabinLength * 0.8), CFrame.new(side * (W / 2 - 0.9), bodyTop + cabinH + 0.38, cabinZ), CHROME, Enum.Material.Metal)
		end
	end
	if style.Chrome then
		for _, side in { -1, 1 } do
			add("ChromeTrim", Vector3.new(0.06, 0.14, L - 1.5), CFrame.new(side * (W / 2 + 0.02), bodyTop - 0.15, 0), CHROME, Enum.Material.Metal)
		end
	end
	if style.Fins then
		for _, side in { -1, 1 } do
			add("TailFin", Vector3.new(0.3, 0.9, 2.6), CFrame.new(side * (W / 2 - 0.25), bodyTop + 0.35, back - 1.5) * CFrame.Angles(math.rad(8), 0, 0), color)
		end
	end

	-- Side lettering (police doors, taxi, DART bus)
	local function sideText(text, textColor, panelColor, height, length, y)
		for _, side in { -1, 1 } do
			local panel = add("SideText", Vector3.new(0.05, height, length), CFrame.new(side * (W / 2 + 0.03), y, cabinZ), panelColor)
			local gui = Instance.new("SurfaceGui")
			gui.Face = if side < 0 then Enum.NormalId.Left else Enum.NormalId.Right
			gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			gui.PixelsPerStud = 30
			gui.Parent = panel
			local label = Instance.new("TextLabel")
			label.Size = UDim2.fromScale(1, 1)
			label.BackgroundTransparency = 1
			label.Text = text
			label.TextColor3 = textColor
			label.Font = Enum.Font.GothamBlack
			label.TextScaled = true
			label.Parent = gui
		end
	end
	if style.Police then
		sideText("DALLAS POLICE", Color3.fromRGB(20, 30, 60), Color3.fromRGB(245, 245, 245), bodyH * 0.8, cabinLength * 1.1, bodyY)
		add("LightBarBase", Vector3.new(W - 1.6, 0.25, 0.9), CFrame.new(0, bodyTop + cabinH + 0.4, cabinZ), DARK)
		add("PoliceLightRed", Vector3.new((W - 1.8) / 2, 0.35, 0.7), CFrame.new(-(W - 1.8) / 4, bodyTop + cabinH + 0.65, cabinZ), Color3.fromRGB(255, 30, 40), Enum.Material.Neon)
		add("PoliceLightBlue", Vector3.new((W - 1.8) / 2, 0.35, 0.7), CFrame.new((W - 1.8) / 4, bodyTop + cabinH + 0.65, cabinZ), Color3.fromRGB(30, 80, 255), Enum.Material.Neon)
		add("Antenna", Vector3.new(0.08, 2, 0.08), CFrame.new(W / 2 - 0.8, bodyTop + cabinH + 1, cabinZ + cabinLength / 2), DARK)
	end
	if style.PushBar then
		add("PushBar", Vector3.new(W - 1.5, 1.4, 0.3), CFrame.new(0, bodyBottom + 0.9, -L / 2 - 0.55), DARK, Enum.Material.Metal)
	end
	if style.Taxi then
		local sign = add("TaxiSign", Vector3.new(2.4, 0.7, 0.9), CFrame.new(0, bodyTop + cabinH + 0.5, cabinZ), Color3.fromRGB(255, 240, 120), Enum.Material.Neon)
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Front
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		gui.Parent = sign
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Text = "TAXI"
		label.TextColor3 = Color3.fromRGB(20, 20, 20)
		label.Font = Enum.Font.GothamBlack
		label.TextScaled = true
		label.Parent = gui
		add("Checker", Vector3.new(W + 0.06, 0.3, L * 0.6), CFrame.new(0, bodyTop - 0.2, 0), Color3.fromRGB(20, 20, 20))
	end
	if style.Bus then
		sideText("DART  -  Dallas Area Rapid Transit", Color3.fromRGB(255, 255, 255), Color3.fromRGB(0, 110, 190), bodyH * 0.5, L * 0.7, bodyBottom + bodyH * 0.35)
		local sign = add("RouteSign", Vector3.new(W - 2, 0.8, 0.1), CFrame.new(0, bodyTop + cabinH - 0.6, -L / 2 - 0.02), Color3.fromRGB(20, 20, 20))
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Front
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		gui.Parent = sign
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Text = "21 DOWNTOWN"
		label.TextColor3 = Color3.fromRGB(255, 170, 40)
		label.Font = Enum.Font.Arcade
		label.TextScaled = true
		label.Parent = gui
	end

	-- Extra details for the newer styles
	if style.Pinstripe then
		for _, side in { -1, 1 } do
			add("Pinstripe", Vector3.new(0.05, 0.12, L * 0.8), CFrame.new(side * (W / 2 + 0.03), bodyTop - 0.35, 0), Color3.fromRGB(240, 200, 80), Enum.Material.Neon)
			add("Pinstripe", Vector3.new(0.05, 0.12, L * 0.5), CFrame.new(side * (W / 2 + 0.03), bodyTop - 0.6, -L * 0.1), Color3.fromRGB(200, 60, 200), Enum.Material.Neon)
		end
		add("HoodOrnament", Vector3.new(0.25, 0.5, 0.6), CFrame.new(0, bodyTop + 0.25, -L / 2 + 1), Color3.fromRGB(235, 190, 70), Enum.Material.Metal, nil, { Reflectance = 0.3 })
	end
	if style.TwoTone then
		for _, side in { -1, 1 } do
			add("TwoTone", Vector3.new(0.06, bodyH * 0.38, L - 1.2), CFrame.new(side * (W / 2 + 0.03), bodyBottom + bodyH * 0.2, 0), Color3.fromRGB(205, 200, 190), Enum.Material.SmoothPlastic, nil, shine)
		end
	end
	if style.ToolBox then
		add("ToolBox", Vector3.new(W - 0.8, 0.9, 1.2), CFrame.new(0, bodyTop + 0.45, L * 0.1), CHROME, Enum.Material.DiamondPlate)
	end
	if style.TowHitch then
		add("TowHitch", Vector3.new(0.4, 0.4, 1.2), CFrame.new(0, bodyBottom + 0.1, L / 2 + 0.6), DARK, Enum.Material.Metal)
		add("HitchBall", Vector3.new(0.55, 0.55, 0.55), CFrame.new(0, bodyBottom + 0.45, L / 2 + 1.1), CHROME, Enum.Material.Metal, Enum.PartType.Ball)
	end
	if style.SpareTire then
		add("SpareTire", Vector3.new(0.9, r * 1.9, r * 1.9), CFrame.new(0, bodyY + 0.6, L / 2 + 0.55) * CFrame.Angles(0, math.pi / 2, 0), DARK, Enum.Material.Rubber, Enum.PartType.Cylinder)
		add("SpareRim", Vector3.new(0.95, r * 1.1, r * 1.1), CFrame.new(0, bodyY + 0.6, L / 2 + 0.58) * CFrame.Angles(0, math.pi / 2, 0), style.Rims, Enum.Material.Metal, Enum.PartType.Cylinder)
	end
	if style.Snorkel then
		add("Snorkel", Vector3.new(0.45, cabinH + 1.2, 0.45), CFrame.new(W / 2 + 0.1, bodyTop + (cabinH + 1.2) / 2 - 0.6, cabinZ - cabinLength / 2 + 0.4), DARK)
		add("SnorkelCap", Vector3.new(0.6, 0.45, 0.9), CFrame.new(W / 2 + 0.1, bodyTop + cabinH + 0.6, cabinZ - cabinLength / 2 + 0.2), DARK)
	end
	if style.LightPod then
		add("LightPodBar", Vector3.new(W - 1.6, 0.25, 0.3), CFrame.new(0, bodyTop + cabinH + 0.35, cabinZ - cabinLength / 2 + 0.4), DARK, Enum.Material.Metal)
		for k = -1, 1 do
			add("LightPod", Vector3.new(0.9, 0.9, 0.4), CFrame.new(k * (W / 2 - 1.4) * 0.7, bodyTop + cabinH + 0.75, cabinZ - cabinLength / 2 + 0.3), Color3.fromRGB(255, 250, 220), Enum.Material.Neon)
		end
	end
	if style.WoodPanel then
		for _, side in { -1, 1 } do
			add("WoodPanel", Vector3.new(0.06, bodyH * 0.55, L * 0.75), CFrame.new(side * (W / 2 + 0.03), bodyY, L * 0.02), Color3.fromRGB(120, 75, 40), Enum.Material.Wood)
			add("WoodTrim", Vector3.new(0.08, 0.15, L * 0.75), CFrame.new(side * (W / 2 + 0.05), bodyY + bodyH * 0.28, L * 0.02), Color3.fromRGB(225, 205, 160), Enum.Material.Wood)
		end
	end
	if style.Rally then
		for _, side in { -1, 1 } do
			local disc = add("RallyDisc", Vector3.new(0.06, bodyH * 0.8, bodyH * 0.8), CFrame.new(side * (W / 2 + 0.04), bodyY, 0) * CYL, Color3.fromRGB(245, 245, 245), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
			local gui = Instance.new("SurfaceGui")
			gui.Face = if side > 0 then Enum.NormalId.Right else Enum.NormalId.Left
			gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			gui.PixelsPerStud = 40
			gui.Parent = disc
			local label = Instance.new("TextLabel")
			label.Size = UDim2.fromScale(1, 1)
			label.BackgroundTransparency = 1
			label.Text = "27"
			label.TextColor3 = Color3.fromRGB(20, 20, 20)
			label.Font = Enum.Font.GothamBlack
			label.TextScaled = true
			label.Parent = gui
			add("RallyStripe", Vector3.new(0.05, 0.35, L * 0.9), CFrame.new(side * (W / 2 + 0.03), bodyBottom + 0.35, 0), Color3.fromRGB(30, 90, 200))
			add("MudFlap", Vector3.new(0.9, 1.1, 0.1), CFrame.new(side * (W / 2 - 0.5), bodyBottom - 0.1, L / 2 - 0.9), Color3.fromRGB(200, 30, 30))
		end
		add("RoofScoop", Vector3.new(1.2, 0.35, 1), CFrame.new(0, bodyTop + cabinH + 0.17, cabinZ), DARK)
	end

	-- Where people sit: the driver (front left), then passengers (front right, then the back)
	local seatY = seatTop - 0.3 -- seats are 0.6 tall
	local passengers = { CFrame.new(W / 4, seatY, seatZ) }
	if not style.Roofless and not style.Bus and style.Cabin >= 0.4 then
		table.insert(passengers, CFrame.new(-W / 4, seatY, cabinBack - 1.3))
		table.insert(passengers, CFrame.new(W / 4, seatY, cabinBack - 1.3))
	end
	return CFrame.new(-W / 4, seatY, seatZ), passengers
end

return CarModels
