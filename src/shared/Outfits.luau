-- Outfits
-- Location: ReplicatedStorage > Shared > Outfits (ModuleScript)
-- Gives R15 characters a unique look with simple part-made accessories
-- (cowboy hats, caps, beanies, hair, sunglasses, chains, backpacks...).
-- Used by NPCService (story bosses) and PedestrianService (people on the street).
--
-- Outfits.Apply(model, outfit)
--   outfit = { Hat = "Cowboy" | "Cap" | "Beanie" | "Fedora" | nil, HatColor = Color3,
--              Hair = Color3 | nil, Glasses = true, Chain = true, Backpack = Color3 | nil,
--              Beard = Color3 | nil }
-- Outfits.Random(random) -> a random everyday outfit

local Outfits = {}

local HAT_COLORS = {
	Color3.fromRGB(120, 80, 45), Color3.fromRGB(30, 30, 35), Color3.fromRGB(230, 225, 210),
	Color3.fromRGB(170, 40, 40), Color3.fromRGB(40, 70, 140), Color3.fromRGB(60, 110, 60),
	Color3.fromRGB(240, 170, 40), Color3.fromRGB(150, 150, 155),
}
local HAIR_COLORS = {
	Color3.fromRGB(25, 20, 18), Color3.fromRGB(70, 45, 25), Color3.fromRGB(120, 80, 40),
	Color3.fromRGB(200, 160, 90), Color3.fromRGB(160, 60, 30), Color3.fromRGB(180, 180, 185),
}
local HATS = { "Cowboy", "Cap", "Beanie", "Fedora" }

local function part(model, name, size, color, material, shape)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.Parent = model
	return p
end

-- Places 'p' at offset (in the attach part's space) and welds it there
local function attach(p, to, offset)
	p.CFrame = to.CFrame * offset
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = to
	weld.Part1 = p
	weld.Parent = p
end

local function cylinderUp(height, diameter)
	-- Cylinders point along X; this rotation stands them up
	return Vector3.new(height, diameter, diameter), CFrame.Angles(0, 0, math.rad(90))
end

function Outfits.Apply(model, outfit)
	local head = model:FindFirstChild("Head")
	local torso = model:FindFirstChild("UpperTorso")
	if not head or not outfit then
		return
	end
	local headTop = head.Size.Y / 2
	local folder = Instance.new("Folder")
	folder.Name = "Outfit"
	folder.Parent = model

	if outfit.Hair then
		local hair = part(folder, "Hair", Vector3.new(1.3, 0.9, 1.3), outfit.Hair, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		attach(hair, head, CFrame.new(0, headTop - 0.15, 0.12))
	end

	local hatColor = outfit.HatColor or HAT_COLORS[1]
	if outfit.Hat == "Cowboy" then
		local size, turn = cylinderUp(0.12, 2.3)
		attach(part(folder, "HatBrim", size, hatColor, Enum.Material.Fabric, Enum.PartType.Cylinder), head, CFrame.new(0, headTop + 0.05, 0) * turn)
		attach(part(folder, "HatCrown", Vector3.new(1.15, 0.6, 1.25), hatColor, Enum.Material.Fabric), head, CFrame.new(0, headTop + 0.35, 0))
		attach(part(folder, "HatBand", Vector3.new(1.18, 0.12, 1.28), Color3.fromRGB(30, 25, 20), Enum.Material.Fabric), head, CFrame.new(0, headTop + 0.12, 0))
	elseif outfit.Hat == "Cap" then
		attach(part(folder, "CapTop", Vector3.new(1.25, 0.55, 1.3), hatColor, Enum.Material.Fabric, Enum.PartType.Ball), head, CFrame.new(0, headTop - 0.02, 0))
		attach(part(folder, "CapBill", Vector3.new(1, 0.08, 0.6), hatColor, Enum.Material.Fabric), head, CFrame.new(0, headTop - 0.08, -0.75))
	elseif outfit.Hat == "Beanie" then
		attach(part(folder, "Beanie", Vector3.new(1.25, 0.75, 1.25), hatColor, Enum.Material.Fabric, Enum.PartType.Ball), head, CFrame.new(0, headTop + 0.02, 0))
	elseif outfit.Hat == "Fedora" then
		local size, turn = cylinderUp(0.1, 1.7)
		attach(part(folder, "HatBrim", size, hatColor, Enum.Material.Fabric, Enum.PartType.Cylinder), head, CFrame.new(0, headTop + 0.02, 0) * turn)
		local crownSize, crownTurn = cylinderUp(0.55, 1.15)
		attach(part(folder, "HatCrown", crownSize, hatColor, Enum.Material.Fabric, Enum.PartType.Cylinder), head, CFrame.new(0, headTop + 0.3, 0) * crownTurn)
	end

	if outfit.Glasses then
		attach(part(folder, "Sunglasses", Vector3.new(1, 0.22, 0.12), Color3.fromRGB(15, 15, 18), Enum.Material.Glass), head, CFrame.new(0, 0.12, -head.Size.Z / 2 - 0.02))
	end
	if outfit.Beard then
		attach(part(folder, "Beard", Vector3.new(0.9, 0.45, 0.3), outfit.Beard), head, CFrame.new(0, -0.35, -head.Size.Z / 2 + 0.05))
	end
	if torso and outfit.Chain then
		attach(part(folder, "Chain", Vector3.new(0.9, 0.1, 0.1), Color3.fromRGB(245, 200, 60), Enum.Material.Metal), torso, CFrame.new(0, 0.35, -torso.Size.Z / 2 - 0.03))
		attach(part(folder, "Pendant", Vector3.new(0.25, 0.25, 0.08), Color3.fromRGB(245, 200, 60), Enum.Material.Metal), torso, CFrame.new(0, 0.15, -torso.Size.Z / 2 - 0.05))
	end
	if torso and outfit.Backpack then
		attach(part(folder, "Backpack", Vector3.new(1.3, 1.4, 0.55), outfit.Backpack, Enum.Material.Fabric), torso, CFrame.new(0, 0, torso.Size.Z / 2 + 0.28))
	end
	if torso and outfit.Vest then
		attach(part(folder, "Vest", Vector3.new(torso.Size.X + 0.06, torso.Size.Y * 0.9, torso.Size.Z + 0.06), outfit.Vest, Enum.Material.Fabric), torso, CFrame.new(0, 0, 0))
	end
end

-- A random everyday outfit for people on the street
function Outfits.Random(random)
	local function pick(list)
		return list[random:NextInteger(1, #list)]
	end
	local outfit = {}
	if random:NextNumber() < 0.55 then
		outfit.Hat = pick(HATS)
		outfit.HatColor = pick(HAT_COLORS)
	end
	if not outfit.Hat or outfit.Hat == "Cap" then
		outfit.Hair = pick(HAIR_COLORS)
	end
	outfit.Glasses = random:NextNumber() < 0.25
	outfit.Chain = random:NextNumber() < 0.12
	if random:NextNumber() < 0.2 then
		outfit.Backpack = pick(HAT_COLORS)
	end
	if random:NextNumber() < 0.15 then
		outfit.Beard = pick(HAIR_COLORS)
	end
	return outfit
end

return Outfits
