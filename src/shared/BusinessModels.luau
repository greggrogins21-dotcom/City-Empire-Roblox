-- BusinessModels
-- Location: ReplicatedStorage > Shared > BusinessModels (ModuleScript)
-- Detailed, part-built models for every tycoon business on a player's plot.
-- Each business grows as you upgrade it, in three stages:
--   Stage 1 = levels 1-3, Stage 2 = levels 4-6, Stage 3 = levels 7-10
-- Everything is built in "plot space": +Z always points toward the road.
--
-- BusinessModels.Build(id, level, frame, parent) returns:
--   model    the Model (PrimaryPart = an invisible "Body" box used for the label/upgrade prompt)
--   counter  the part where the Serve Customers prompt goes
--   queue    a list of CFrames where waiting customers stand (facing the counter)
-- BusinessModels.Person(parent, cframe, look) builds a simple block person (staff and customers).

local BusinessModels = {}

local WHITE = Color3.fromRGB(245, 245, 240)
local DARK = Color3.fromRGB(35, 35, 40)
local WOOD = Color3.fromRGB(150, 105, 65)
local DARKWOOD = Color3.fromRGB(95, 62, 38)
local GLASS = Color3.fromRGB(160, 205, 230)
local CHROME = Color3.fromRGB(200, 205, 210)
local GOLD = Color3.fromRGB(240, 195, 70)
local SKINS = {
	Color3.fromRGB(255, 205, 160), Color3.fromRGB(224, 172, 105), Color3.fromRGB(198, 134, 86),
	Color3.fromRGB(141, 85, 36), Color3.fromRGB(92, 60, 40),
}
local SHIRTS = {
	Color3.fromRGB(200, 50, 50), Color3.fromRGB(50, 100, 200), Color3.fromRGB(60, 160, 80),
	Color3.fromRGB(240, 200, 60), Color3.fromRGB(150, 70, 180), Color3.fromRGB(240, 240, 240),
	Color3.fromRGB(240, 130, 40), Color3.fromRGB(40, 40, 45),
}
local PANTS = {
	Color3.fromRGB(40, 60, 110), Color3.fromRGB(30, 30, 35), Color3.fromRGB(110, 90, 70), Color3.fromRGB(80, 80, 85),
}

function BusinessModels.Stage(level)
	if level >= 7 then
		return 3
	elseif level >= 4 then
		return 2
	end
	return 1
end

----------------------------------------------------------------------
-- Builder helpers (everything relative to one frame, in plot space)
----------------------------------------------------------------------
local function newBuilder(model, frame)
	local B = { Model = model, Frame = frame }

	local function toCFrame(pos)
		if typeof(pos) == "CFrame" then
			return frame * pos
		end
		return frame * CFrame.new(pos)
	end

	function B.p(name, size, pos, color, material, props)
		local part = Instance.new("Part")
		part.Name = name
		part.Anchored = true
		part.Size = size
		part.CFrame = toCFrame(pos)
		part.Color = color
		part.Material = material or Enum.Material.SmoothPlastic
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		if props then
			for key, value in props do
				part[key] = value
			end
		end
		part.Parent = model
		return part
	end

	-- Cylinder whose length runs along "X", "Y" or "Z"
	function B.cyl(name, length, diameter, pos, axis, color, material, props)
		local base = if typeof(pos) == "CFrame" then pos else CFrame.new(pos)
		local turn = CFrame.new()
		if axis == "Y" then
			turn = CFrame.Angles(0, 0, math.rad(90))
		elseif axis == "Z" then
			turn = CFrame.Angles(0, math.rad(90), 0)
		end
		local merged = { Shape = Enum.PartType.Cylinder }
		if props then
			for key, value in props do
				merged[key] = value
			end
		end
		return B.p(name, Vector3.new(length, diameter, diameter), base * turn, color, material, merged)
	end

	function B.ball(name, diameter, pos, color, material, props)
		local merged = { Shape = Enum.PartType.Ball }
		if props then
			for key, value in props do
				merged[key] = value
			end
		end
		return B.p(name, Vector3.new(diameter, diameter, diameter), pos, color, material, merged)
	end

	function B.text(part, face, text, color, font, background)
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 30
		gui.LightInfluence = 0
		gui.Parent = part
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = if background then 0 else 1
		label.BackgroundColor3 = background or Color3.new(0, 0, 0)
		label.Text = text
		label.TextColor3 = color
		label.Font = font or Enum.Font.GothamBlack
		label.TextScaled = true
		label.Parent = gui
		return label
	end

	function B.light(part, color, range, brightness)
		local light = Instance.new("PointLight")
		light.Color = color
		light.Range = range or 12
		light.Brightness = brightness or 1
		light.Parent = part
		return light
	end

	-- Striped awning: alternating colored slats, tilted down toward the front
	function B.awning(width, depth, y, frontZ, centerX, colorA, colorB, slats)
		slats = slats or 6
		local slatWidth = width / slats
		for k = 0, slats - 1 do
			local x = centerX - width / 2 + slatWidth * (k + 0.5)
			B.p("Awning", Vector3.new(slatWidth, 0.2, depth), CFrame.new(x, y, frontZ - depth / 2) * CFrame.Angles(math.rad(18), 0, 0), if k % 2 == 0 then colorA else colorB, Enum.Material.Fabric)
		end
		for k = 0, slats - 1 do
			local x = centerX - width / 2 + slatWidth * (k + 0.5)
			B.p("AwningFlap", Vector3.new(slatWidth, 0.8, 0.15), Vector3.new(x, y - depth * 0.155 - 0.4, frontZ + 0.05), if k % 2 == 0 then colorA else colorB, Enum.Material.Fabric)
		end
	end

	function B.tableSet(pos, topColor, chairColor, umbrellaColor)
		B.cyl("TableLeg", 2.6, 0.3, pos + Vector3.new(0, 1.3, 0), "Y", CHROME, Enum.Material.Metal)
		B.cyl("TableTop", 0.2, 3.2, pos + Vector3.new(0, 2.7, 0), "Y", topColor, Enum.Material.SmoothPlastic)
		for _, side in { -1, 1 } do
			local chair = pos + Vector3.new(side * 2.4, 0, 0)
			B.p("ChairSeat", Vector3.new(1.4, 0.25, 1.4), chair + Vector3.new(0, 1.5, 0), chairColor, Enum.Material.SmoothPlastic)
			B.p("ChairBack", Vector3.new(0.2, 1.5, 1.4), chair + Vector3.new(side * 0.6, 2.3, 0), chairColor, Enum.Material.SmoothPlastic)
			for _, dz in { -0.55, 0.55 } do
				B.p("ChairLeg", Vector3.new(0.15, 1.45, 0.15), chair + Vector3.new(0, 0.72, dz), CHROME, Enum.Material.Metal)
			end
		end
		if umbrellaColor then
			B.cyl("UmbrellaPole", 6, 0.2, pos + Vector3.new(0, 4, 0), "Y", WHITE, Enum.Material.Metal)
			for k = 0, 5 do
				local angle = k / 6 * math.pi * 2
				B.p("UmbrellaPanel", Vector3.new(2.3, 0.15, 3.4), CFrame.new(pos + Vector3.new(0, 6.6, 0)) * CFrame.Angles(0, angle, 0) * CFrame.new(0, 0, 1.6) * CFrame.Angles(math.rad(20), 0, 0), if k % 2 == 0 then umbrellaColor else WHITE, Enum.Material.Fabric)
			end
		end
	end

	function B.planter(pos, leafColor)
		B.p("Planter", Vector3.new(2.2, 1.6, 2.2), pos + Vector3.new(0, 0.8, 0), Color3.fromRGB(190, 180, 165), Enum.Material.Concrete)
		B.ball("Bush", 2.6, pos + Vector3.new(0, 2.3, 0), leafColor or Color3.fromRGB(70, 140, 60), Enum.Material.Grass)
	end

	-- A row of little glowing bulbs between two points
	function B.stringLights(from, to, count, color)
		B.p("LightWire", Vector3.new(0.06, 0.06, (to - from).Magnitude), CFrame.lookAt((from + to) / 2, to), DARK, Enum.Material.SmoothPlastic, { CanCollide = false })
		for k = 1, count do
			local t = k / (count + 1)
			local sag = math.sin(t * math.pi) * 0.6
			B.ball("Bulb", 0.35, from:Lerp(to, t) - Vector3.new(0, sag, 0), color or Color3.fromRGB(255, 225, 150), Enum.Material.Neon, { CanCollide = false })
		end
	end

	return B
end

----------------------------------------------------------------------
-- People (staff and customers)
----------------------------------------------------------------------
-- look = { Skin, Shirt, Pants, Hat = Color3 or nil, Apron = Color3 or nil }
function BusinessModels.Person(parent, cframe, look)
	local rng = Random.new()
	look = look or {}
	local skin = look.Skin or SKINS[rng:NextInteger(1, #SKINS)]
	local shirt = look.Shirt or SHIRTS[rng:NextInteger(1, #SHIRTS)]
	local pants = look.Pants or PANTS[rng:NextInteger(1, #PANTS)]
	local model = Instance.new("Model")
	model.Name = look.Name or "Person"
	local function part(name, size, offset, color, shape)
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.Size = size
		p.CFrame = cframe * CFrame.new(offset)
		p.Color = color
		p.Material = Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		if shape then
			p.Shape = shape
		end
		p.Parent = model
		return p
	end
	part("LeftLeg", Vector3.new(0.9, 2, 0.9), Vector3.new(-0.48, 1, 0), pants)
	part("RightLeg", Vector3.new(0.9, 2, 0.9), Vector3.new(0.48, 1, 0), pants)
	part("Torso", Vector3.new(2, 2, 1), Vector3.new(0, 3, 0), shirt)
	part("LeftArm", Vector3.new(0.9, 2, 0.9), Vector3.new(-1.45, 3, 0), shirt:Lerp(skin, 0.35))
	part("RightArm", Vector3.new(0.9, 2, 0.9), Vector3.new(1.45, 3, 0), shirt:Lerp(skin, 0.35))
	local head = part("Head", Vector3.new(1.15, 1.15, 1.15), Vector3.new(0, 4.6, 0), skin)
	local face = Instance.new("Decal")
	face.Texture = "rbxasset://textures/face.png"
	face.Face = Enum.NormalId.Front
	face.Parent = head
	if look.Apron then
		part("Apron", Vector3.new(1.8, 2.4, 0.1), Vector3.new(0, 2.6, -0.55), look.Apron)
	end
	if look.Hat then
		part("Cap", Vector3.new(1.25, 0.45, 1.25), Vector3.new(0, 5.35, 0), look.Hat)
		part("CapBrim", Vector3.new(1.1, 0.12, 0.7), Vector3.new(0, 5.15, -0.85), look.Hat)
	else
		part("Hair", Vector3.new(1.2, 0.35, 1.2), Vector3.new(0, 5.3, 0.05), look.Hair or Color3.fromRGB(40, 30, 25))
	end
	if look.Item then
		part("HeldItem", Vector3.new(0.5, 0.8, 0.5), Vector3.new(1.45, 2.3, -0.5), look.Item, Enum.PartType.Cylinder)
	end
	model.PrimaryPart = model:FindFirstChild("Torso")
	model.Parent = parent
	return model
end

-- Customers line up from 'first' going in direction 'step' (plot space), facing the counter
local function queueFrom(frame, first, step, facing, count)
	local list = {}
	for k = 0, count - 1 do
		local pos = first + step * k
		list[k + 1] = frame * CFrame.lookAt(pos, pos + facing)
	end
	return list
end

----------------------------------------------------------------------
-- 1. LEMONADE STAND
----------------------------------------------------------------------
local function buildLemonade(B, stage)
	local yellow = Color3.fromRGB(255, 225, 70)
	local lemon = Color3.fromRGB(250, 220, 40)
	-- Wooden deck (stage 2+) or a gravel spot
	if stage >= 2 then
		B.p("Deck", Vector3.new(12, 0.4, 11), Vector3.new(0, 0.2, 0.5), Color3.fromRGB(170, 125, 80), Enum.Material.WoodPlanks)
	else
		B.p("Ground", Vector3.new(9, 0.2, 7), Vector3.new(0, 0.1, 0), Color3.fromRGB(190, 175, 150), Enum.Material.Pebble)
	end
	-- Counter box with a painted front
	B.p("Counter", Vector3.new(6.5, 3.4, 2.4), Vector3.new(0, 1.9, 1.2), yellow, Enum.Material.WoodPlanks)
	local front = B.p("CounterFront", Vector3.new(6, 2, 0.15), Vector3.new(0, 2.1, 2.45), WHITE, Enum.Material.SmoothPlastic)
	B.text(front, Enum.NormalId.Back, "LEMONADE", Color3.fromRGB(230, 170, 20), Enum.Font.LuckiestGuy)
	local top = B.p("CounterTop", Vector3.new(7, 0.3, 2.8), Vector3.new(0, 3.75, 1.2), WOOD, Enum.Material.Wood)
	-- Posts and a striped roof
	for _, x in { -3.1, 3.1 } do
		B.p("Post", Vector3.new(0.4, 5, 0.4), Vector3.new(x, 6.4, 0.2), WOOD, Enum.Material.Wood)
	end
	B.awning(7.4, 3.2, 8.9, 2.4, 0, yellow, WHITE, 6)
	local sign = B.p("TopSign", Vector3.new(6.4, 1.4, 0.3), Vector3.new(0, 9.9, 0.4), WOOD, Enum.Material.Wood)
	B.text(sign, Enum.NormalId.Back, "FRESH SQUEEZED", Color3.fromRGB(255, 240, 180), Enum.Font.GothamBlack)
	-- Pitchers, cups and a crate of lemons on the counter
	for _, x in { -2.1, 1.9 } do
		B.cyl("Pitcher", 1.3, 0.9, Vector3.new(x, 4.6, 1.1), "Y", Color3.fromRGB(255, 240, 120), Enum.Material.Glass, { Transparency = 0.3 })
		B.cyl("PitcherLid", 0.15, 0.95, Vector3.new(x, 5.3, 1.1), "Y", WHITE)
	end
	for k = 0, 3 do
		B.cyl("Cup", 0.6, 0.45, Vector3.new(-0.6 + k * 0.45, 4.2, 1.8), "Y", Color3.fromRGB(255, 250, 230))
	end
	B.p("Crate", Vector3.new(1.6, 0.9, 1.1), Vector3.new(0.4, 4.35, 0.6), DARKWOOD, Enum.Material.WoodPlanks)
	for k = 0, 4 do
		B.ball("Lemon", 0.55, Vector3.new(-0.1 + (k % 3) * 0.5, 4.95, 0.4 + math.floor(k / 3) * 0.45), lemon)
	end
	-- Price chalkboard on an easel
	local board = B.p("Chalkboard", Vector3.new(2.6, 3, 0.2), CFrame.new(4.6, 1.8, 3.4) * CFrame.Angles(math.rad(-10), math.rad(-15), 0), Color3.fromRGB(30, 40, 35), Enum.Material.Slate)
	B.text(board, Enum.NormalId.Back, "ICE COLD\n$1", WHITE, Enum.Font.PermanentMarker)
	-- Worker behind the counter
	BusinessModels.Person(B.Model, B.Frame * CFrame.lookAt(Vector3.new(0, 0, -0.8), Vector3.new(0, 0, 3)), { Shirt = yellow, Apron = WHITE, Hat = Color3.fromRGB(240, 200, 40), Name = "Staff" })
	B.p("Cooler", Vector3.new(2.2, 1.6, 1.4), Vector3.new(-4.2, 0.8, -0.4), Color3.fromRGB(60, 130, 210), Enum.Material.SmoothPlastic)
	B.p("CoolerLid", Vector3.new(2.3, 0.3, 1.5), Vector3.new(-4.2, 1.75, -0.4), WHITE)

	if stage >= 2 then
		B.tableSet(Vector3.new(-3.2, 0.4, 4.6), WHITE, yellow, yellow)
		-- Lemon tree in a big pot
		B.p("TreePot", Vector3.new(2.4, 2, 2.4), Vector3.new(4.4, 1.4, -3.2), Color3.fromRGB(180, 100, 60), Enum.Material.Concrete)
		B.cyl("TreeTrunk", 4, 0.5, Vector3.new(4.4, 4.2, -3.2), "Y", DARKWOOD, Enum.Material.Wood)
		B.ball("TreeLeaves", 4.6, Vector3.new(4.4, 7, -3.2), Color3.fromRGB(70, 150, 60), Enum.Material.Grass)
		for k = 0, 5 do
			local angle = k / 6 * math.pi * 2
			B.ball("TreeLemon", 0.6, Vector3.new(4.4 + math.cos(angle) * 2, 6.6 + (k % 2) * 0.9, -3.2 + math.sin(angle) * 2), lemon)
		end
		-- Bunting flags between the posts and the tree
		B.stringLights(Vector3.new(-3.1, 8.6, 0.2), Vector3.new(-5.5, 6, 5.5), 6, Color3.fromRGB(255, 230, 120))
		local menu = B.p("MenuBoard", Vector3.new(5, 2.2, 0.2), Vector3.new(0, 7.2, -0.2), Color3.fromRGB(30, 40, 35), Enum.Material.Slate)
		B.text(menu, Enum.NormalId.Back, "CLASSIC $1  PINK $2  FROZEN $3", WHITE, Enum.Font.PermanentMarker)
	end
	if stage >= 3 then
		-- Giant glowing lemon on a pole, juice press, second table and fairy lights
		B.cyl("LemonPole", 9, 0.5, Vector3.new(-5, 4.9, -3.6), "Y", CHROME, Enum.Material.Metal)
		local giant = B.ball("GiantLemon", 3.4, Vector3.new(-5, 10.6, -3.6), lemon, Enum.Material.Neon)
		B.light(giant, Color3.fromRGB(255, 230, 120), 18, 1.2)
		B.ball("GiantLemonTip", 0.9, Vector3.new(-5, 10.6, -1.9), lemon, Enum.Material.Neon)
		B.p("JuicePress", Vector3.new(1.4, 1.8, 1.2), Vector3.new(-2.2, 4.8, 0.3), CHROME, Enum.Material.Metal)
		B.cyl("PressHandle", 1.6, 0.2, Vector3.new(-2.2, 6.1, 0.3), "X", DARK)
		B.tableSet(Vector3.new(3, 0.4, 4.8), WHITE, Color3.fromRGB(110, 200, 90), Color3.fromRGB(110, 200, 90))
		B.stringLights(Vector3.new(3.1, 8.6, 0.2), Vector3.new(5.8, 6, 5.5), 6, Color3.fromRGB(255, 210, 120))
		BusinessModels.Person(B.Model, B.Frame * CFrame.lookAt(Vector3.new(-2.2, 0, -0.9), Vector3.new(-2.2, 0, 3)), { Shirt = Color3.fromRGB(110, 200, 90), Apron = WHITE, Name = "Staff" })
	end
	return top, queueFrom(B.Frame, Vector3.new(0, 0, 3.8), Vector3.new(0.4, 0, 2.2), Vector3.new(0, 0, -1), 4)
end

----------------------------------------------------------------------
-- 2. HOT DOG CART -> FOOD TRUCK
----------------------------------------------------------------------
local function buildHotDog(B, stage)
	local red = Color3.fromRGB(215, 50, 45)
	local mustard = Color3.fromRGB(245, 200, 40)
	local bun = Color3.fromRGB(225, 170, 100)
	local sausage = Color3.fromRGB(170, 70, 50)
	local counter
	if stage < 3 then
		-- Street cart with wheels, a grill and a big umbrella
		B.p("Ground", Vector3.new(10, 0.2, 8), Vector3.new(0, 0.1, 0), Color3.fromRGB(170, 170, 165), Enum.Material.Concrete)
		B.p("CartBody", Vector3.new(6, 2.6, 3), Vector3.new(0, 2.5, 0.8), CHROME, Enum.Material.DiamondPlate)
		B.p("CartStripe", Vector3.new(6.05, 0.6, 3.05), Vector3.new(0, 2.2, 0.8), red, Enum.Material.SmoothPlastic)
		local panel = B.p("CartPanel", Vector3.new(5, 1.2, 0.12), Vector3.new(0, 3.1, 2.35), red, Enum.Material.SmoothPlastic)
		B.text(panel, Enum.NormalId.Back, "BIG D DOGS", mustard, Enum.Font.Bangers)
		for _, x in { -2.2, 2.2 } do
			B.cyl("Wheel", 0.5, 1.8, Vector3.new(x, 0.9, 2.45), "Z", DARK, Enum.Material.Rubber)
			B.cyl("Hubcap", 0.55, 0.7, Vector3.new(x, 0.9, 2.45), "Z", CHROME, Enum.Material.Metal)
		end
		counter = B.p("Grill", Vector3.new(3.4, 0.3, 1.8), Vector3.new(-0.8, 3.95, 0.8), Color3.fromRGB(40, 40, 40), Enum.Material.DiamondPlate)
		for k = 0, 3 do
			B.cyl("Sausage", 1.4, 0.35, Vector3.new(-2 + k * 0.8, 4.25, 0.8), "Z", sausage)
		end
		B.cyl("Ketchup", 0.9, 0.4, Vector3.new(1.6, 4.5, 1.6), "Y", red)
		B.cyl("Mustard", 0.9, 0.4, Vector3.new(2.2, 4.5, 1.6), "Y", mustard)
		B.p("BunBox", Vector3.new(1.4, 0.7, 1.2), Vector3.new(1.9, 4.4, 0.4), bun, Enum.Material.Wood)
		B.cyl("UmbrellaPole", 6.5, 0.25, Vector3.new(2.6, 6.8, 0), "Y", WHITE, Enum.Material.Metal)
		for k = 0, 7 do
			local angle = k / 8 * math.pi * 2
			B.p("UmbrellaPanel", Vector3.new(2.5, 0.15, 4.2), CFrame.new(1, 10, 0.6) * CFrame.Angles(0, angle, 0) * CFrame.new(0, 0, 2) * CFrame.Angles(math.rad(18), 0, 0), if k % 2 == 0 then red else mustard, Enum.Material.Fabric)
		end
		BusinessModels.Person(B.Model, B.Frame * CFrame.lookAt(Vector3.new(-0.8, 0, -1.4), Vector3.new(-0.8, 0, 3)), { Shirt = red, Apron = WHITE, Hat = mustard, Name = "Staff" })
		if stage >= 2 then
			-- Picnic tables and a sandwich-board menu
			for _, x in { -4, 4 } do
				B.p("PicnicTop", Vector3.new(2.4, 0.3, 4), Vector3.new(x, 2.6, -2.6), red, Enum.Material.WoodPlanks)
				for _, side in { -1, 1 } do
					B.p("PicnicBench", Vector3.new(0.9, 0.25, 4), Vector3.new(x + side * 1.8, 1.5, -2.6), WOOD, Enum.Material.WoodPlanks)
					B.p("PicnicLeg", Vector3.new(0.25, 2.5, 3.6), Vector3.new(x + side * 0.9, 1.3, -2.6), WOOD, Enum.Material.Wood)
				end
			end
			local menu = B.p("SandwichBoard", Vector3.new(2.4, 3, 0.2), CFrame.new(-4.2, 1.5, 3) * CFrame.Angles(math.rad(-12), 0, 0), Color3.fromRGB(30, 40, 35), Enum.Material.Slate)
			B.text(menu, Enum.NormalId.Back, "DOGS $3\nCHILI $4\nSODA $1", WHITE, Enum.Font.PermanentMarker)
			B.p("Trash", Vector3.new(1.4, 2.4, 1.4), Vector3.new(4.4, 1.3, 2.4), Color3.fromRGB(70, 110, 70), Enum.Material.Metal)
		end
	else
		-- Stage 3: a full food truck with a giant hot dog on the roof
		B.p("Pad", Vector3.new(12, 0.2, 10), Vector3.new(0, 0.1, -0.5), Color3.fromRGB(80, 80, 85), Enum.Material.Asphalt)
		B.p("TruckBox", Vector3.new(11, 6.5, 5.6), Vector3.new(0, 4.6, -1.6), WHITE, Enum.Material.SmoothPlastic)
		B.p("TruckStripe", Vector3.new(11.05, 1, 5.65), Vector3.new(0, 2.4, -1.6), red, Enum.Material.SmoothPlastic)
		B.p("TruckCab", Vector3.new(3.4, 4.6, 5.4), Vector3.new(6.9, 3.6, -1.6), red, Enum.Material.SmoothPlastic)
		B.p("CabWindow", Vector3.new(0.2, 1.8, 4.6), Vector3.new(8.6, 4.6, -1.6), GLASS, Enum.Material.Glass, { Transparency = 0.3 })
		B.p("SideWindow", Vector3.new(2.4, 1.6, 0.2), Vector3.new(6.9, 4.7, 1.25), GLASS, Enum.Material.Glass, { Transparency = 0.3 })
		for _, x in { -3.6, 3.6, 7 } do
			B.cyl("Wheel", 1.2, 2.6, Vector3.new(x, 1.3, 1.25), "Z", DARK, Enum.Material.Rubber)
			B.cyl("Hubcap", 1.25, 1, Vector3.new(x, 1.3, 1.25), "Z", CHROME, Enum.Material.Metal)
		end
		-- Serving window with an awning and a counter shelf
		B.p("ServeWindowHole", Vector3.new(6, 2.6, 0.1), Vector3.new(-0.8, 5.4, 1.25), Color3.fromRGB(20, 20, 22), Enum.Material.SmoothPlastic)
		counter = B.p("Shelf", Vector3.new(6.4, 0.3, 1.2), Vector3.new(-0.8, 4, 1.8), CHROME, Enum.Material.Metal)
		B.awning(6.8, 2.2, 7.4, 2.9, -0.8, red, mustard, 6)
		local side = B.p("TruckSign", Vector3.new(9.6, 1.4, 0.12), Vector3.new(-0.3, 2.4, 1.32), red, Enum.Material.SmoothPlastic)
		B.text(side, Enum.NormalId.Back, "BIG D DOGS  -  SINCE TODAY", mustard, Enum.Font.Bangers)
		-- Giant hot dog
		B.cyl("GiantBun", 7, 1.8, Vector3.new(-0.5, 8.6, -1.6), "X", bun, Enum.Material.SmoothPlastic)
		B.cyl("GiantSausage", 8.4, 1.3, Vector3.new(-0.5, 9.2, -1.6), "X", sausage, Enum.Material.SmoothPlastic)
		B.p("MustardSquiggle", Vector3.new(6.6, 0.25, 0.4), CFrame.new(-0.5, 9.9, -1.6) * CFrame.Angles(0, math.rad(8), 0), mustard, Enum.Material.Neon)
		for _, x in { -3, 2 } do
			B.p("RoofStand", Vector3.new(0.4, 1, 0.4), Vector3.new(x, 8.1, -1.6), CHROME, Enum.Material.Metal)
		end
		BusinessModels.Person(B.Model, B.Frame * CFrame.lookAt(Vector3.new(-2.2, 2, -0.2), Vector3.new(-2.2, 2, 3)), { Shirt = red, Apron = WHITE, Hat = mustard, Name = "Staff" })
		BusinessModels.Person(B.Model, B.Frame * CFrame.lookAt(Vector3.new(0.8, 2, -0.4), Vector3.new(0.8, 2, 3)), { Shirt = mustard, Apron = WHITE, Hat = red, Name = "Staff" })
		for _, x in { -4.3, 3.5 } do
			B.tableSet(Vector3.new(x, 0.2, 5.4), red, mustard, nil)
		end
		B.stringLights(Vector3.new(-5.5, 7.8, 1.3), Vector3.new(-5.5, 5, 6.5), 5)
	end
	return counter, queueFrom(B.Frame, Vector3.new(-0.8, 0, 3.6), Vector3.new(-0.3, 0, 2.2), Vector3.new(0, 0, -1), 4)
end

----------------------------------------------------------------------
-- 3. COFFEE KIOSK -> CAFE -> TWO-STORY CAFE
----------------------------------------------------------------------
local function buildCoffee(B, stage)
	local green = Color3.fromRGB(40, 120, 80)
	local brown = Color3.fromRGB(110, 70, 45)
	local cream = Color3.fromRGB(240, 228, 205)
	local counter
	if stage == 1 then
		-- Little drive-up kiosk booth
		B.p("Ground", Vector3.new(10, 0.2, 9), Vector3.new(0, 0.1, 0), Color3.fromRGB(175, 170, 160), Enum.Material.Concrete)
		B.p("Booth", Vector3.new(7, 7, 5), Vector3.new(0, 3.7, -1.2), brown, Enum.Material.WoodPlanks)
		B.p("BoothRoof", Vector3.new(8, 0.6, 6.4), Vector3.new(0, 7.5, -0.8), green, Enum.Material.Metal)
		B.p("WindowHole", Vector3.new(4.6, 2.6, 0.1), Vector3.new(0, 4.4, 1.32), Color3.fromRGB(25, 20, 18))
		counter = B.p("Ledge", Vector3.new(5.4, 0.3, 1.2), Vector3.new(0, 3.1, 1.9), WOOD, Enum.Material.Wood)
		B.awning(6.4, 2, 6.6, 2.6, 0, green, cream, 6)
		local sign = B.p("Sign", Vector3.new(6.4, 1.4, 0.3), Vector3.new(0, 8.6, 1.3), green)
		B.text(sign, Enum.NormalId.Back, "BIG D COFFEE", cream, Enum.Font.GothamBlack)
		B.p("Espresso", Vector3.new(1.6, 1.4, 1), Vector3.new(-1.2, 3.9, 0.4), CHROME, Enum.Material.Metal)
		B.cyl("CupStack", 1.2, 0.5, Vector3.new(1.6, 3.9, 1.8), "Y", WHITE)
		BusinessModels.Person(B.Model, B.Frame * CFrame.lookAt(Vector3.new(0.5, 0.3, -0.6), Vector3.new(0.5, 0.3, 3)), { Shirt = green, Apron = brown, Name = "Staff" })
		B.tableSet(Vector3.new(-3.6, 0.2, 4.2), cream, green, green)
		return counter, queueFrom(B.Frame, Vector3.new(0, 0, 3.4), Vector3.new(0.6, 0, 2.2), Vector3.new(0, 0, -1), 4)
	end

	-- Stage 2+: a real cafe you can walk into
	local W, D, H = 12, 11, 8.5
	local z0 = -1.5 -- center of the building
	B.p("Floor", Vector3.new(W, 0.3, D), Vector3.new(0, 0.15, z0), Color3.fromRGB(150, 110, 75), Enum.Material.WoodPlanks)
	B.p("BackWall", Vector3.new(W, H, 0.6), Vector3.new(0, H / 2, z0 - D / 2), cream, Enum.Material.Brick)
	for _, sx in { -1, 1 } do
		B.p("SideWall", Vector3.new(0.6, H, D), Vector3.new(sx * W / 2, H / 2, z0), cream, Enum.Material.Brick)
		-- Glass front on both sides of the door
		B.p("FrontGlass", Vector3.new(W / 2 - 2, H - 2.4, 0.2), Vector3.new(sx * (W / 4 + 1), 1 + (H - 2.4) / 2 + 0.3, z0 + D / 2), GLASS, Enum.Material.Glass, { Transparency = 0.45 })
		B.p("FrontSill", Vector3.new(W / 2 - 2, 1, 0.6), Vector3.new(sx * (W / 4 + 1), 0.5, z0 + D / 2), green)
		B.p("Mullion", Vector3.new(0.3, H - 1, 0.4), Vector3.new(sx * 2, (H - 1) / 2, z0 + D / 2), green, Enum.Material.Metal)
	end
	B.p("FrontHeader", Vector3.new(W, 1.4, 0.6), Vector3.new(0, H - 0.7, z0 + D / 2), green)
	B.p("Roof", Vector3.new(W + 1, 0.6, D + 1), Vector3.new(0, H + 0.3, z0), DARK, Enum.Material.Slate)
	B.awning(W, 2.4, H - 1.6, z0 + D / 2 + 2.4, 0, green, cream, 8)
	local sign = B.p("Sign", Vector3.new(W - 1, 1.8, 0.3), Vector3.new(0, H + 1.5, z0 + D / 2 - 0.2), green)
	B.text(sign, Enum.NormalId.Back, "BIG D COFFEE CO.", cream, Enum.Font.GothamBlack)
	-- Inside: counter, espresso machines, pastry case, menu
	counter = B.p("Counter", Vector3.new(8, 3.4, 1.6), Vector3.new(0, 1.9, z0 - 2.2), brown, Enum.Material.Wood)
	B.p("CounterTop", Vector3.new(8.4, 0.25, 1.9), Vector3.new(0, 3.7, z0 - 2.2), Color3.fromRGB(230, 230, 225), Enum.Material.Marble)
	B.p("PastryCase", Vector3.new(2.6, 1.2, 1.4), Vector3.new(2.4, 4.4, z0 - 2.2), GLASS, Enum.Material.Glass, { Transparency = 0.35 })
	for k = 0, 2 do
		B.ball("Donut", 0.5, Vector3.new(1.6 + k * 0.8, 4.1, z0 - 2.2), Color3.fromRGB(230, 140, 180))
	end
	B.p("BackCounter", Vector3.new(W - 1.4, 3.4, 1.2), Vector3.new(0, 1.9, z0 - D / 2 + 0.9), brown, Enum.Material.Wood)
	for _, x in { -3, -1.2 } do
		B.p("Espresso", Vector3.new(1.4, 1.6, 0.9), Vector3.new(x, 4.4, z0 - D / 2 + 0.9), CHROME, Enum.Material.Metal)
	end
	for k = 0, 2 do
		B.cyl("CoffeeBag", 1, 0.8, Vector3.new(2 + k * 1.1, 4.1, z0 - D / 2 + 0.9), "Y", Color3.fromRGB(120, 80, 50), Enum.Material.Fabric)
	end
	local menu = B.p("MenuBoard", Vector3.new(7, 2.4, 0.2), Vector3.new(0, 6.6, z0 - D / 2 + 0.4), Color3.fromRGB(30, 35, 32), Enum.Material.Slate)
	B.text(menu, Enum.NormalId.Back, "LATTE 4  |  COLD BREW 5  |  TEXAS PECAN MOCHA 6", WHITE, Enum.Font.PermanentMarker)
	BusinessModels.Person(B.Model, B.Frame * CFrame.lookAt(Vector3.new(-1.5, 0.3, z0 - 3.4), Vector3.new(-1.5, 0.3, 5)), { Shirt = green, Apron = brown, Name = "Staff" })
	B.tableSet(Vector3.new(-3.8, 0.3, z0 + 2.4), cream, brown, nil)
	local hang = B.p("HangingLamp", Vector3.new(1, 0.6, 1), Vector3.new(0, H - 1.2, z0), GOLD, Enum.Material.Neon)
	B.light(hang, Color3.fromRGB(255, 220, 170), 14, 1)
	B.planter(Vector3.new(W / 2 + 1.3, 0, z0 + D / 2 - 1), nil)
	if stage >= 3 then
		-- Rooftop patio with a giant steaming coffee cup
		for _, sx in { -1, 1 } do
			B.p("RoofRail", Vector3.new(0.2, 2.4, D), Vector3.new(sx * (W / 2), H + 1.8, z0), GLASS, Enum.Material.Glass, { Transparency = 0.5 })
		end
		B.p("RoofRailFront", Vector3.new(W, 2.4, 0.2), Vector3.new(0, H + 1.8, z0 + D / 2 - 0.4), GLASS, Enum.Material.Glass, { Transparency = 0.5 })
		B.cyl("GiantCup", 4, 3.6, Vector3.new(3, H + 2.6, z0 - 2.4), "Y", WHITE)
		B.cyl("CupSleeve", 1.6, 3.7, Vector3.new(3, H + 2.4, z0 - 2.4), "Y", brown, Enum.Material.Cardboard)
		B.cyl("CupLid", 0.5, 3.9, Vector3.new(3, H + 4.8, z0 - 2.4), "Y", DARK)
		for k = 0, 2 do
			B.ball("Steam", 1.2 - k * 0.2, Vector3.new(3 + (k % 2) * 0.5, H + 6 + k * 1.2, z0 - 2.4), WHITE, Enum.Material.Neon, { Transparency = 0.45, CanCollide = false })
		end
		B.tableSet(Vector3.new(-3, H + 0.6, z0 + 1), cream, green, green)
		B.stringLights(Vector3.new(-W / 2, H + 3, z0 + D / 2 - 0.4), Vector3.new(W / 2, H + 3, z0 + D / 2 - 0.4), 10)
		BusinessModels.Person(B.Model, B.Frame * CFrame.lookAt(Vector3.new(1, 0.3, z0 - 3.4), Vector3.new(1, 0.3, 5)), { Shirt = cream, Apron = green, Name = "Staff" })
	end
	return counter, queueFrom(B.Frame, Vector3.new(0, 0.3, z0 - 0.4), Vector3.new(0, 0, 1.9), Vector3.new(0, 0, -1), 4)
end

----------------------------------------------------------------------
-- 4. BURGER JOINT (walk-in diner, back row)
----------------------------------------------------------------------
local function buildBurger(B, stage)
	local red = Color3.fromRGB(200, 40, 40)
	local cream = Color3.fromRGB(250, 240, 220)
	local W, D, H = 14, 14, 9
	B.p("Floor", Vector3.new(W, 0.3, D), Vector3.new(0, 0.15, 0), WHITE, Enum.Material.SmoothPlastic)
	-- Checkerboard strip down the middle of the floor
	for k = -3, 3 do
		B.p("FloorTile", Vector3.new(1.4, 0.05, 1.4), Vector3.new(k * 1.4, 0.33, 2), if k % 2 == 0 then DARK else WHITE)
	end
	B.p("BackWall", Vector3.new(W, H, 0.6), Vector3.new(0, H / 2, -D / 2), cream, Enum.Material.SmoothPlastic)
	for _, sx in { -1, 1 } do
		B.p("SideWall", Vector3.new(0.6, H, D), Vector3.new(sx * W / 2, H / 2, 0), cream, Enum.Material.SmoothPlastic)
		B.p("SideStripe", Vector3.new(0.7, 1, D), Vector3.new(sx * W / 2, 3, 0), red)
		B.p("SideWindow", Vector3.new(0.7, 2.6, D - 5), Vector3.new(sx * W / 2, 5.6, 0), GLASS, Enum.Material.Glass, { Transparency = 0.35 })
		B.p("FrontWall", Vector3.new(W / 2 - 2.5, H, 0.6), Vector3.new(sx * (W / 4 + 1.25), H / 2, D / 2), cream)
		B.p("FrontWindow", Vector3.new(W / 2 - 3.5, 3, 0.7), Vector3.new(sx * (W / 4 + 1.25), 5, D / 2), GLASS, Enum.Material.Glass, { Transparency = 0.35 })
		B.p("FrontStripe", Vector3.new(W / 2 - 2.5, 1, 0.7), Vector3.new(sx * (W / 4 + 1.25), 2.5, D / 2), red)
	end
	B.p("DoorHeader", Vector3.new(5, H - 7, 0.6), Vector3.new(0, 7 + (H - 7) / 2, D / 2), cream)
	B.p("Roof", Vector3.new(W + 1.2, 0.8, D + 1.2), Vector3.new(0, H + 0.4, 0), red, Enum.Material.SmoothPlastic)
	B.p("RoofTrim", Vector3.new(W + 1.4, 0.3, D + 1.4), Vector3.new(0, H, 0), CHROME, Enum.Material.Metal)
	-- Giant burger on the roof
	local bx, by = 0, H + 0.8
	B.cyl("BunBottom", 1, 6, Vector3.new(bx, by + 0.5, -2), "Y", Color3.fromRGB(220, 160, 80))
	B.cyl("Patty", 0.9, 6.4, Vector3.new(bx, by + 1.4, -2), "Y", Color3.fromRGB(100, 55, 35))
	B.p("Cheese", Vector3.new(6, 0.25, 6), CFrame.new(bx, by + 1.95, -2) * CFrame.Angles(0, math.rad(45), 0), Color3.fromRGB(250, 200, 40))
	B.cyl("Lettuce", 0.35, 6.6, Vector3.new(bx, by + 2.2, -2), "Y", Color3.fromRGB(90, 180, 70))
	B.cyl("Tomato", 0.4, 5.6, Vector3.new(bx, by + 2.55, -2), "Y", red)
	local bunTop = B.p("BunTop", Vector3.new(6.2, 3, 6.2), Vector3.new(bx, by + 3.2, -2), Color3.fromRGB(225, 165, 85))
	local dome = Instance.new("SpecialMesh")
	dome.MeshType = Enum.MeshType.Sphere
	dome.Parent = bunTop
	for k = 0, 5 do
		local angle = k / 6 * math.pi * 2
		B.ball("Sesame", 0.3, Vector3.new(bx + math.cos(angle) * 1.6, by + 4.55, -2 + math.sin(angle) * 1.6), Color3.fromRGB(255, 245, 210))
	end
	local sign = B.p("Sign", Vector3.new(W - 2, 1.8, 0.4), Vector3.new(0, H + 1.4, D / 2), red)
	B.text(sign, Enum.NormalId.Back, "TEXAS BURGER", WHITE, Enum.Font.Bangers)
	-- Counter along the back with a kitchen behind it
	local counter = B.p("Counter", Vector3.new(10, 3.4, 1.6), Vector3.new(0, 1.9, -3.4), red, Enum.Material.SmoothPlastic)
	B.p("CounterTop", Vector3.new(10.4, 0.25, 1.9), Vector3.new(0, 3.7, -3.4), CHROME, Enum.Material.Metal)
	B.p("Register", Vector3.new(1.2, 0.9, 1), Vector3.new(3, 4.3, -3.4), DARK)
	B.p("Grill", Vector3.new(5, 3.4, 1.6), Vector3.new(-2, 1.7, -6), CHROME, Enum.Material.DiamondPlate)
	B.p("GrillTop", Vector3.new(5, 0.2, 1.6), Vector3.new(-2, 3.5, -6), Color3.fromRGB(30, 30, 30))
	for k = 0, 2 do
		B.cyl("Patty", 0.25, 1, Vector3.new(-3.4 + k * 1.4, 3.7, -6), "Y", Color3.fromRGB(100, 55, 35))
	end
	B.p("Fryer", Vector3.new(2.4, 3.4, 1.6), Vector3.new(3, 1.7, -6), CHROME, Enum.Material.Metal)
	local menu = B.p("Menu", Vector3.new(10, 2.2, 0.2), Vector3.new(0, 6.6, -6.6), DARK)
	B.text(menu, Enum.NormalId.Back, "BURGER 5  |  DOUBLE 7  |  FRIES 2  |  SHAKE 3", Color3.fromRGB(255, 230, 120), Enum.Font.GothamBold)
	BusinessModels.Person(B.Model, B.Frame * CFrame.lookAt(Vector3.new(1.5, 0.3, -4.8), Vector3.new(1.5, 0.3, 3)), { Shirt = red, Apron = WHITE, Hat = WHITE, Name = "Staff" })
	BusinessModels.Person(B.Model, B.Frame * CFrame.lookAt(Vector3.new(-2, 0.3, -4.8), Vector3.new(-2, 0.3, -9)), { Shirt = red, Apron = WHITE, Hat = WHITE, Name = "Staff" })
	-- Booths along the side walls
	local function booth(x, z)
		for _, dz in { -1.6, 1.6 } do
			B.p("BoothSeat", Vector3.new(2.4, 1.6, 1.3), Vector3.new(x, 0.95, z + dz), red, Enum.Material.Leather)
			B.p("BoothBack", Vector3.new(2.4, 2.4, 0.4), Vector3.new(x, 2.2, z + dz + (if dz > 0 then 0.6 else -0.6)), red, Enum.Material.Leather)
		end
		B.p("BoothTable", Vector3.new(2.2, 0.25, 1.8), Vector3.new(x, 2.7, z), WHITE, Enum.Material.Marble)
		B.cyl("BoothTableLeg", 2.5, 0.3, Vector3.new(x, 1.4, z), "Y", CHROME, Enum.Material.Metal)
	end
	booth(-W / 2 + 1.8, 2.2)
	if stage >= 2 then
		booth(W / 2 - 1.8, 2.2)
		-- Drive-thru menu and pickup window on the side
		B.cyl("DriveThruPole", 4, 0.3, Vector3.new(W / 2 + 1.6, 2, 4), "Y", CHROME, Enum.Material.Metal)
		local board = B.p("DriveThruMenu", Vector3.new(0.3, 2.4, 3.4), Vector3.new(W / 2 + 1.6, 4.6, 4), DARK)
		B.text(board, Enum.NormalId.Right, "ORDER HERE", Color3.fromRGB(255, 220, 90), Enum.Font.Bangers)
		local open = B.p("OpenSign", Vector3.new(2.6, 1, 0.1), Vector3.new(-3.6, 5.4, D / 2 + 0.4), red, Enum.Material.Neon)
		B.text(open, Enum.NormalId.Back, "OPEN", WHITE, Enum.Font.GothamBlack)
	end
	if stage >= 3 then
		-- Retro diner: neon outline, jukebox, milkshake machine, bar stools
		for _, sx in { -1, 1 } do
			B.p("NeonEdge", Vector3.new(0.25, 0.25, D + 1.2), Vector3.new(sx * (W / 2 + 0.65), H + 0.85, 0), Color3.fromRGB(255, 60, 90), Enum.Material.Neon)
		end
		B.p("NeonEdgeFront", Vector3.new(W + 1.3, 0.25, 0.25), Vector3.new(0, H + 0.85, D / 2 + 0.65), Color3.fromRGB(255, 60, 90), Enum.Material.Neon)
		B.p("Jukebox", Vector3.new(2, 4, 1.2), Vector3.new(W / 2 - 1.4, 2.3, -1), DARKWOOD, Enum.Material.Wood)
		B.p("JukeboxGlow", Vector3.new(1.6, 1.6, 0.2), Vector3.new(W / 2 - 1.4, 3, -0.35), Color3.fromRGB(255, 140, 60), Enum.Material.Neon)
		B.p("ShakeMachine", Vector3.new(1.2, 1.6, 1), Vector3.new(-4, 4.5, -3.4), Color3.fromRGB(255, 170, 200), Enum.Material.SmoothPlastic)
		for _, x in { -2.6, -4.4 } do
			B.cyl("Stool", 2.4, 0.3, Vector3.new(x, 1.2, -1.7), "Y", CHROME, Enum.Material.Metal)
			B.cyl("StoolSeat", 0.4, 1.3, Vector3.new(x, 2.5, -1.7), "Y", red, Enum.Material.Leather)
		end
		BusinessModels.Person(B.Model, B.Frame * CFrame.lookAt(Vector3.new(-4, 0.3, -4.8), Vector3.new(-4, 0.3, 3)), { Shirt = Color3.fromRGB(255, 170, 200), Apron = WHITE, Name = "Staff" })
	end
	-- Customers line up inside, from the counter toward the door
	return counter, queueFrom(B.Frame, Vector3.new(0.5, 0.3, -1.6), Vector3.new(0, 0, 1.8), Vector3.new(0, 0, -1), 4)
end

----------------------------------------------------------------------
-- 5. ARCADE (walk-in, back row)
----------------------------------------------------------------------
local function buildArcade(B, stage)
	local purple = Color3.fromRGB(50, 30, 90)
	local cyan = Color3.fromRGB(0, 225, 255)
	local pink = Color3.fromRGB(255, 60, 200)
	local W, D, H = 15, 15, 11
	B.p("Floor", Vector3.new(W, 0.3, D), Vector3.new(0, 0.15, 0), Color3.fromRGB(25, 20, 45), Enum.Material.Carpet)
	for k = -2, 2 do
		B.p("FloorNeon", Vector3.new(0.2, 0.05, D - 2), Vector3.new(k * 2.8, 0.33, 0), if k % 2 == 0 then cyan else pink, Enum.Material.Neon)
	end
	B.p("BackWall", Vector3.new(W, H, 0.6), Vector3.new(0, H / 2, -D / 2), purple)
	for _, sx in { -1, 1 } do
		B.p("SideWall", Vector3.new(0.6, H, D), Vector3.new(sx * W / 2, H / 2, 0), purple)
		B.p("FrontWall", Vector3.new(W / 2 - 2.5, H, 0.6), Vector3.new(sx * (W / 4 + 1.25), H / 2, D / 2), purple)
		B.p("FrontNeonStripe", Vector3.new(W / 2 - 2.5, 0.3, 0.7), Vector3.new(sx * (W / 4 + 1.25), 3, D / 2), if sx > 0 then cyan else pink, Enum.Material.Neon)
	end
	B.p("DoorHeader", Vector3.new(5, H - 7.5, 0.6), Vector3.new(0, 7.5 + (H - 7.5) / 2, D / 2), purple)
	B.p("Roof", Vector3.new(W + 1, 0.6, D + 1), Vector3.new(0, H + 0.3, 0), DARK, Enum.Material.Metal)
	local marquee = B.p("Marquee", Vector3.new(W - 1, 2.6, 0.5), Vector3.new(0, H - 1.5, D / 2 + 0.4), DARK)
	B.text(marquee, Enum.NormalId.Back, "GAME ZONE", cyan, Enum.Font.Arcade)
	for k = 0, 9 do
		B.ball("MarqueeBulb", 0.4, Vector3.new(-6.5 + k * 1.45, H - 0.1, D / 2 + 0.7), if k % 2 == 0 then pink else Color3.fromRGB(255, 230, 120), Enum.Material.Neon)
	end
	-- Arcade cabinets along the walls
	local screenColors = { cyan, pink, Color3.fromRGB(120, 255, 120), Color3.fromRGB(255, 200, 60) }
	local function cabinet(x, z, facing, index)
		local cf = CFrame.lookAt(Vector3.new(x, 0, z), Vector3.new(x, 0, z) + facing)
		B.p("Cabinet", Vector3.new(2, 5.4, 1.8), cf * CFrame.new(0, 2.9, 0), Color3.fromRGB(30, 30, 40))
		B.p("CabinetScreen", Vector3.new(1.6, 1.4, 0.1), cf * CFrame.new(0, 4.1, -0.92) * CFrame.Angles(math.rad(-10), 0, 0), screenColors[(index % #screenColors) + 1], Enum.Material.Neon)
		B.p("CabinetPanel", Vector3.new(2, 0.3, 0.9), cf * CFrame.new(0, 3, -1.2) * CFrame.Angles(math.rad(15), 0, 0), Color3.fromRGB(60, 60, 70))
		B.ball("Joystick", 0.35, cf * CFrame.new(-0.4, 3.4, -1.3), Color3.fromRGB(220, 40, 40))
		B.p("CabinetTop", Vector3.new(2, 0.7, 1.8), cf * CFrame.new(0, 5.9, 0), screenColors[((index + 1) % #screenColors) + 1], Enum.Material.Neon)
	end
	local count = stage + 2
	for k = 0, count - 1 do
		cabinet(-W / 2 + 1.4, -D / 2 + 2.2 + k * 2.3, Vector3.new(1, 0, 0), k)
	end
	for k = 0, math.min(count, 4) - 1 do
		cabinet(W / 2 - 1.4, -D / 2 + 2.2 + k * 2.3, Vector3.new(-1, 0, 0), k + 2)
	end
	-- Prize / ticket counter at the back
	local counter = B.p("PrizeCounter", Vector3.new(7, 3.4, 1.6), Vector3.new(0, 1.9, -4.4), pink, Enum.Material.SmoothPlastic)
	B.p("CounterGlass", Vector3.new(7, 1.2, 1.4), Vector3.new(0, 4.2, -4.4), GLASS, Enum.Material.Glass, { Transparency = 0.4 })
	for k = 0, 5 do
		B.ball("Prize", 0.8, Vector3.new(-2.5 + k, 6.2 + (k % 2) * 0.6, -D / 2 + 0.7), screenColors[(k % #screenColors) + 1])
	end
	local prizeSign = B.p("PrizeSign", Vector3.new(6, 1.2, 0.2), Vector3.new(0, 8.2, -D / 2 + 0.4), DARK)
	B.text(prizeSign, Enum.NormalId.Back, "PRIZES", Color3.fromRGB(255, 230, 120), Enum.Font.Arcade)
	BusinessModels.Person(B.Model, B.Frame * CFrame.lookAt(Vector3.new(1, 0.3, -6), Vector3.new(1, 0.3, 3)), { Shirt = pink, Hat = cyan, Name = "Staff" })
	local glow = B.p("CeilingGlow", Vector3.new(W - 2, 0.2, D - 2), Vector3.new(0, H - 0.2, 0), Color3.fromRGB(80, 60, 150), Enum.Material.Neon, { Transparency = 0.6 })
	B.light(glow, Color3.fromRGB(150, 110, 255), 18, 1.2)
	if stage >= 2 then
		-- Claw machine
		B.p("ClawBase", Vector3.new(2.6, 2.6, 2.6), Vector3.new(-2.8, 1.6, 2.4), pink)
		B.p("ClawGlass", Vector3.new(2.6, 3, 2.6), Vector3.new(-2.8, 4.4, 2.4), GLASS, Enum.Material.Glass, { Transparency = 0.6 })
		B.p("ClawTop", Vector3.new(2.8, 0.6, 2.8), Vector3.new(-2.8, 6.2, 2.4), cyan, Enum.Material.Neon)
		for k = 0, 3 do
			B.ball("ClawPrize", 0.7, Vector3.new(-3.4 + (k % 2) * 1.1, 3.3, 2 + math.floor(k / 2) * 0.9), screenColors[k + 1])
		end
	end
	if stage >= 3 then
		-- Dance machine with glowing arrow pads and a rooftop joystick sign
		B.p("DancePad", Vector3.new(3.4, 0.4, 3.4), Vector3.new(3, 0.5, 2.6), Color3.fromRGB(40, 40, 50))
		for k, offset in { Vector3.new(0, 0, -1.1), Vector3.new(0, 0, 1.1), Vector3.new(-1.1, 0, 0), Vector3.new(1.1, 0, 0) } do
			B.p("DanceArrow", Vector3.new(0.9, 0.1, 0.9), Vector3.new(3, 0.75, 2.6) + offset, screenColors[k], Enum.Material.Neon)
		end
		B.p("DanceScreen", Vector3.new(3, 2.4, 0.4), Vector3.new(3, 4.6, 0.7), DARK)
		B.p("DanceScreenGlow", Vector3.new(2.6, 2, 0.1), Vector3.new(3, 4.6, 0.95), pink, Enum.Material.Neon)
		B.cyl("RoofStick", 4, 0.6, Vector3.new(4, H + 2.6, -2), "Y", DARK, Enum.Material.Metal)
		B.ball("RoofStickBall", 2.2, Vector3.new(4, H + 5, -2), Color3.fromRGB(230, 30, 30), Enum.Material.Neon)
		B.p("RoofStickBase", Vector3.new(5, 1, 4), Vector3.new(4, H + 1, -2), DARK, Enum.Material.Metal)
		BusinessModels.Person(B.Model, B.Frame * CFrame.lookAt(Vector3.new(3, 0.9, 2.6), Vector3.new(3, 0.9, 0)), { Name = "Player" })
	end
	return counter, queueFrom(B.Frame, Vector3.new(0, 0.3, -2.6), Vector3.new(0, 0, 1.9), Vector3.new(0, 0, -1), 4)
end

----------------------------------------------------------------------
-- 6. NIGHTCLUB (walk-in, back row)
----------------------------------------------------------------------
local function buildNightclub(B, stage)
	local pink = Color3.fromRGB(255, 50, 190)
	local blue = Color3.fromRGB(60, 120, 255)
	local W, D, H = 15, 15, 13
	B.p("Floor", Vector3.new(W, 0.3, D), Vector3.new(0, 0.15, 0), Color3.fromRGB(20, 20, 24), Enum.Material.SmoothPlastic)
	B.p("BackWall", Vector3.new(W, H, 0.6), Vector3.new(0, H / 2, -D / 2), Color3.fromRGB(25, 25, 30), Enum.Material.Concrete)
	for _, sx in { -1, 1 } do
		B.p("SideWall", Vector3.new(0.6, H, D), Vector3.new(sx * W / 2, H / 2, 0), Color3.fromRGB(25, 25, 30), Enum.Material.Concrete)
		B.p("FrontWall", Vector3.new(W / 2 - 2.5, H, 0.6), Vector3.new(sx * (W / 4 + 1.25), H / 2, D / 2), Color3.fromRGB(25, 25, 30), Enum.Material.Concrete)
		-- Vertical neon strips on the facade
		for k = 1, 2 do
			B.p("FacadeNeon", Vector3.new(0.25, H - 2, 0.2), Vector3.new(sx * (2.5 + k * 1.6), H / 2, D / 2 + 0.35), if k == 1 then pink else blue, Enum.Material.Neon)
		end
	end
	B.p("DoorHeader", Vector3.new(5, H - 7.5, 0.6), Vector3.new(0, 7.5 + (H - 7.5) / 2, D / 2), Color3.fromRGB(25, 25, 30))
	B.p("Roof", Vector3.new(W + 1, 0.6, D + 1), Vector3.new(0, H + 0.3, 0), DARK)
	local sign = B.p("Sign", Vector3.new(W - 2, 2.4, 0.3), Vector3.new(0, H - 2.4, D / 2 + 0.5), DARK)
	B.text(sign, Enum.NormalId.Back, "CLUB LONE STAR", pink, Enum.Font.Michroma)
	-- Red carpet, velvet rope and a bouncer
	B.p("RedCarpet", Vector3.new(4, 0.1, 6), Vector3.new(0, 0.05, D / 2 + 3), Color3.fromRGB(170, 20, 30), Enum.Material.Carpet)
	for _, sx in { -1, 1 } do
		for k = 0, 1 do
			local post = Vector3.new(sx * 2.6, 0, D / 2 + 1.5 + k * 3)
			B.cyl("Stanchion", 3, 0.3, post + Vector3.new(0, 1.5, 0), "Y", GOLD, Enum.Material.Metal)
			B.ball("StanchionTop", 0.5, post + Vector3.new(0, 3.1, 0), GOLD, Enum.Material.Metal)
		end
		B.p("VelvetRope", Vector3.new(0.2, 0.2, 3), Vector3.new(sx * 2.6, 2.4, D / 2 + 3), Color3.fromRGB(150, 20, 40), Enum.Material.Fabric)
	end
	BusinessModels.Person(B.Model, B.Frame * CFrame.lookAt(Vector3.new(3.6, 0, D / 2 + 1.2), Vector3.new(3.6, 0, D / 2 + 6)), { Shirt = DARK, Pants = DARK, Name = "Bouncer" })
	-- Inside: glowing dance floor, DJ booth, bar
	local tileColors = { pink, blue, Color3.fromRGB(130, 60, 255), Color3.fromRGB(0, 220, 200) }
	for x = -2, 2 do
		for z = -1, 2 do
			B.p("DanceTile", Vector3.new(1.9, 0.1, 1.9), Vector3.new(x * 2, 0.35, z * 2 + 1), tileColors[((x + z) % #tileColors) + 1], Enum.Material.Neon, { Transparency = 0.15 })
		end
	end
	B.p("DJBooth", Vector3.new(6, 3.4, 2), Vector3.new(0, 1.9, -5.6), DARK, Enum.Material.Metal)
	B.p("DJFront", Vector3.new(6.05, 0.4, 2.05), Vector3.new(0, 2.6, -5.6), pink, Enum.Material.Neon)
	for _, x in { -1.6, 1.6 } do
		B.cyl("Turntable", 0.2, 1.4, Vector3.new(x, 3.75, -5.6), "Y", Color3.fromRGB(40, 40, 45))
	end
	BusinessModels.Person(B.Model, B.Frame * CFrame.lookAt(Vector3.new(0, 0.3, -6.9), Vector3.new(0, 0.3, 3)), { Shirt = Color3.fromRGB(240, 240, 240), Hat = DARK, Name = "DJ" })
	for _, x in { -4.4, 4.4 } do
		B.p("Speaker", Vector3.new(2, 5, 1.6), Vector3.new(x, 2.8, -6.2), DARK)
		B.cyl("SpeakerCone", 0.2, 1.4, Vector3.new(x, 3.6, -5.35), "Z", Color3.fromRGB(70, 70, 75))
	end
	-- The bar is the counter you serve from
	local counter = B.p("Bar", Vector3.new(1.6, 3.4, 8), Vector3.new(-W / 2 + 2.2, 1.9, 1), Color3.fromRGB(60, 30, 50), Enum.Material.Wood)
	B.p("BarTop", Vector3.new(1.9, 0.25, 8.4), Vector3.new(-W / 2 + 2.2, 3.7, 1), Color3.fromRGB(20, 20, 20), Enum.Material.Marble)
	B.p("BarGlow", Vector3.new(0.1, 0.3, 8), Vector3.new(-W / 2 + 3.05, 3.2, 1), blue, Enum.Material.Neon)
	for k = 0, 5 do
		B.cyl("Bottle", 1, 0.35, Vector3.new(-W / 2 + 0.7, 5.2, -1.5 + k), "Y", tileColors[(k % #tileColors) + 1], Enum.Material.Glass)
	end
	B.p("BottleShelf", Vector3.new(0.6, 0.2, 7), Vector3.new(-W / 2 + 0.7, 4.6, 1), GOLD, Enum.Material.Metal)
	BusinessModels.Person(B.Model, B.Frame * CFrame.lookAt(Vector3.new(-W / 2 + 1, 0.3, 1), Vector3.new(5, 0.3, 1)), { Shirt = DARK, Apron = Color3.fromRGB(60, 30, 50), Name = "Staff" })
	local disco = B.ball("DiscoBall", 1.6, Vector3.new(0, H - 2.4, 1), CHROME, Enum.Material.Foil, { Reflectance = 0.6 })
	B.light(disco, pink, 22, 1.4)
	if stage >= 2 then
		-- Spotlights and a VIP booth
		for _, x in { -5, 5 } do
			local spot = B.p("Spotlight", Vector3.new(0.8, 0.8, 1.2), CFrame.new(x, H - 1, -4) * CFrame.Angles(math.rad(-50), 0, 0), DARK, Enum.Material.Metal)
			local light = Instance.new("SpotLight")
			light.Color = if x < 0 then pink else blue
			light.Range = 24
			light.Brightness = 3
			light.Face = Enum.NormalId.Front
			light.Parent = spot
		end
		B.p("VIPCouch", Vector3.new(1.6, 1.6, 6), Vector3.new(W / 2 - 1.3, 0.95, 2), Color3.fromRGB(120, 20, 60), Enum.Material.Leather)
		B.p("VIPCouchBack", Vector3.new(0.5, 2.6, 6), Vector3.new(W / 2 - 0.6, 2, 2), Color3.fromRGB(120, 20, 60), Enum.Material.Leather)
		local vip = B.p("VIPSign", Vector3.new(0.2, 1, 3), Vector3.new(W / 2 - 0.4, 5.6, 2), GOLD, Enum.Material.Neon)
		B.text(vip, Enum.NormalId.Left, "VIP", DARK, Enum.Font.Michroma)
		for k = 0, 2 do
			BusinessModels.Person(B.Model, B.Frame * CFrame.lookAt(Vector3.new(-2 + k * 2, 0.4, 1 + (k % 2) * 2), Vector3.new(0, 0.4, -5)), { Name = "Dancer" })
		end
	end
	if stage >= 3 then
		-- Rooftop VIP terrace and two searchlight beams into the sky
		for _, sx in { -1, 1 } do
			B.p("TerraceRail", Vector3.new(0.2, 2.4, D), Vector3.new(sx * W / 2, H + 1.8, 0), GLASS, Enum.Material.Glass, { Transparency = 0.5 })
			local tilt = math.rad(14)
			local beamCenter = Vector3.new(sx * 5 + sx * math.sin(tilt) * 30, H + 1.5 + math.cos(tilt) * 30, -5)
			B.p("SearchBeam", Vector3.new(1.4, 60, 1.4), CFrame.new(beamCenter) * CFrame.Angles(0, 0, -sx * tilt), Color3.fromRGB(200, 220, 255), Enum.Material.Neon, { Transparency = 0.82, CanCollide = false, CastShadow = false })
			B.cyl("Searchlight", 1.6, 2, Vector3.new(sx * 5, H + 1.2, -5), "Y", CHROME, Enum.Material.Metal)
		end
		B.p("TerraceRailFront", Vector3.new(W, 2.4, 0.2), Vector3.new(0, H + 1.8, D / 2), GLASS, Enum.Material.Glass, { Transparency = 0.5 })
		B.tableSet(Vector3.new(-2, H + 0.6, 2), Color3.fromRGB(20, 20, 20), pink, nil)
		B.stringLights(Vector3.new(-W / 2, H + 3, D / 2), Vector3.new(W / 2, H + 3, D / 2), 10, pink)
		local crown = B.p("CrownSign", Vector3.new(4, 2.4, 0.3), Vector3.new(4, H + 2, D / 2 - 0.5), GOLD, Enum.Material.Neon)
		B.text(crown, Enum.NormalId.Back, "VIP ROOF", DARK, Enum.Font.Michroma)
	end
	-- Customers line up along the bar
	return counter, queueFrom(B.Frame, Vector3.new(-W / 2 + 4.3, 0.3, -2.2), Vector3.new(0, 0, 1.9), Vector3.new(-1, 0, 0), 4)
end

local BUILDERS = {
	Lemonade = buildLemonade,
	HotDog = buildHotDog,
	Coffee = buildCoffee,
	Burger = buildBurger,
	Arcade = buildArcade,
	Nightclub = buildNightclub,
}

function BusinessModels.Build(id, level, frame, parent)
	local stage = BusinessModels.Stage(level)
	local model = Instance.new("Model")
	model.Name = id
	local B = newBuilder(model, frame)
	-- Invisible anchor box: holds the name label and the upgrade prompt
	local body = B.p("Body", Vector3.new(6, 6, 6), Vector3.new(0, 3, 0), WHITE, Enum.Material.SmoothPlastic, { Transparency = 1, CanCollide = false, CanQuery = false })
	local builder = BUILDERS[id]
	local counter, queue
	if builder then
		counter, queue = builder(B, stage)
	end
	counter = counter or body
	model.PrimaryPart = body
	model.Parent = parent
	return model, counter, queue or {}
end

return BusinessModels
