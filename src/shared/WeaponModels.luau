-- WeaponModels
-- Location: ReplicatedStorage > Shared > WeaponModels (ModuleScript)
-- Builds a detailed 3D model for each weapon out of small parts (no meshes needed).
-- Used for the Tools players hold AND the display guns on the gun store walls.
-- Every model points its barrel along -Z (forward) with +Y up, which is how Roblox
-- holds tools. The "Handle" part is the grip your hand closes around.
-- A "Muzzle" attachment marks the barrel tip (for tracers and muzzle flashes).

local WeaponModels = {}

local BLACK = Color3.fromRGB(28, 28, 32)
local GUNMETAL = Color3.fromRGB(58, 60, 66)
local STEEL = Color3.fromRGB(150, 152, 158)
local WOOD = Color3.fromRGB(120, 72, 40)
local LIGHT_WOOD = Color3.fromRGB(196, 150, 96)
local TAN = Color3.fromRGB(176, 152, 110)

local CYL = CFrame.Angles(0, math.rad(90), 0) -- turns a cylinder (axis X) to run along Z

-- Adds a part to the model, placed relative to the handle and welded to it
local function add(handle, parent, size, offset, color, material, shape)
	local part = Instance.new("Part")
	part.Name = "Detail"
	part.Size = size
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		part.Shape = shape
	end
	part.CFrame = handle.CFrame * offset
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = part
	weld.Parent = part
	part.Parent = parent
	return part
end

local function cylinder(handle, parent, diameter, length, offset, color, material)
	return add(handle, parent, Vector3.new(length, diameter, diameter), offset * CYL, color, material, Enum.PartType.Cylinder)
end

local function muzzle(handle, position)
	local attachment = Instance.new("Attachment")
	attachment.Name = "Muzzle"
	attachment.Position = position
	attachment.Parent = handle
end

local BUILDERS = {}

-- Wooden baseball bat: knob, taped handle, taper, thick barrel, rounded end cap and a brand stripe
BUILDERS.Bat = function(handle, parent)
	handle.Size = Vector3.new(0.3, 0.3, 1.3)
	handle.Transparency = 1 -- invisible grip block; the taped handle below is what you see
	cylinder(handle, parent, 0.32, 1.3, CFrame.new(0, 0, 0), Color3.fromRGB(30, 30, 34), Enum.Material.Fabric) -- grip tape
	cylinder(handle, parent, 0.46, 0.14, CFrame.new(0, 0, 0.72), LIGHT_WOOD, Enum.Material.Wood) -- knob
	cylinder(handle, parent, 0.34, 0.5, CFrame.new(0, 0, -0.85), LIGHT_WOOD, Enum.Material.Wood) -- upper handle
	cylinder(handle, parent, 0.42, 0.6, CFrame.new(0, 0, -1.35), LIGHT_WOOD, Enum.Material.Wood) -- taper
	cylinder(handle, parent, 0.5, 0.5, CFrame.new(0, 0, -1.85), LIGHT_WOOD, Enum.Material.Wood)
	cylinder(handle, parent, 0.56, 1.3, CFrame.new(0, 0, -2.7), LIGHT_WOOD, Enum.Material.Wood) -- barrel (the hitting part)
	cylinder(handle, parent, 0.57, 0.1, CFrame.new(0, 0, -2.3), Color3.fromRGB(180, 30, 35)) -- brand stripe
	add(handle, parent, Vector3.new(0.56, 0.56, 0.56), CFrame.new(0, 0, -3.35), LIGHT_WOOD, Enum.Material.Wood, Enum.PartType.Ball) -- rounded end
	return Vector3.new(0, 0, 0.1) -- grip position
end

-- Peacemaker Pistol: slide with serrations and sights, frame, trigger guard, textured grip, magazine base
BUILDERS.Pistol = function(handle, parent)
	handle.Size = Vector3.new(0.3, 0.85, 0.42)
	handle.Color = Color3.fromRGB(70, 50, 36)
	handle.Material = Enum.Material.Wood
	add(handle, parent, Vector3.new(0.32, 0.3, 1.45), CFrame.new(0, 0.58, -0.42), BLACK, Enum.Material.Metal) -- slide
	for i = 0, 3 do
		add(handle, parent, Vector3.new(0.33, 0.22, 0.04), CFrame.new(0, 0.6, 0.12 - i * 0.08), GUNMETAL, Enum.Material.Metal) -- serrations
	end
	add(handle, parent, Vector3.new(0.29, 0.2, 1.15), CFrame.new(0, 0.34, -0.36), GUNMETAL, Enum.Material.Metal) -- frame
	cylinder(handle, parent, 0.16, 0.22, CFrame.new(0, 0.58, -1.2), BLACK, Enum.Material.Metal) -- barrel tip
	add(handle, parent, Vector3.new(0.06, 0.09, 0.06), CFrame.new(0, 0.77, -1.05), STEEL) -- front sight
	add(handle, parent, Vector3.new(0.2, 0.08, 0.06), CFrame.new(0, 0.77, 0.22), STEEL) -- rear sight
	add(handle, parent, Vector3.new(0.08, 0.06, 0.42), CFrame.new(0, 0.07, -0.42), GUNMETAL, Enum.Material.Metal) -- guard bottom
	add(handle, parent, Vector3.new(0.08, 0.26, 0.06), CFrame.new(0, 0.18, -0.62), GUNMETAL, Enum.Material.Metal) -- guard front
	add(handle, parent, Vector3.new(0.05, 0.18, 0.06), CFrame.new(0, 0.2, -0.36), STEEL) -- trigger
	add(handle, parent, Vector3.new(0.33, 0.08, 0.46), CFrame.new(0, -0.45, 0.02), BLACK, Enum.Material.Metal) -- mag base
	add(handle, parent, Vector3.new(0.31, 0.55, 0.2), CFrame.new(0, 0, 0.13), Color3.fromRGB(55, 38, 26), Enum.Material.Wood) -- grip panel
	muzzle(handle, Vector3.new(0, 0.58, -1.32))
	return Vector3.new(0, -0.05, 0)
end

-- Ranger SMG: receiver, short barrel with shroud, long magazine, fold-out wire stock, front grip
BUILDERS.SMG = function(handle, parent)
	handle.Size = Vector3.new(0.28, 0.75, 0.36)
	handle.Color = BLACK
	add(handle, parent, Vector3.new(0.36, 0.42, 1.7), CFrame.new(0, 0.48, -0.35), GUNMETAL, Enum.Material.Metal) -- receiver
	add(handle, parent, Vector3.new(0.3, 0.1, 1.2), CFrame.new(0, 0.73, -0.45), BLACK, Enum.Material.Metal) -- top rail
	cylinder(handle, parent, 0.28, 0.5, CFrame.new(0, 0.5, -1.45), BLACK, Enum.Material.Metal) -- barrel shroud
	cylinder(handle, parent, 0.14, 0.3, CFrame.new(0, 0.5, -1.85), STEEL, Enum.Material.Metal) -- barrel
	add(handle, parent, Vector3.new(0.2, 1.0, 0.28), CFrame.new(0, -0.15, -0.72) * CFrame.Angles(math.rad(8), 0, 0), BLACK, Enum.Material.Metal) -- magazine
	add(handle, parent, Vector3.new(0.24, 0.55, 0.22), CFrame.new(0, 0.05, -1.15), BLACK) -- front grip
	add(handle, parent, Vector3.new(0.06, 0.06, 0.85), CFrame.new(0.12, 0.55, 0.85), STEEL, Enum.Material.Metal) -- stock rail L
	add(handle, parent, Vector3.new(0.06, 0.06, 0.85), CFrame.new(-0.12, 0.55, 0.85), STEEL, Enum.Material.Metal) -- stock rail R
	add(handle, parent, Vector3.new(0.3, 0.5, 0.08), CFrame.new(0, 0.42, 1.28), BLACK, Enum.Material.Metal) -- butt plate
	add(handle, parent, Vector3.new(0.06, 0.14, 0.06), CFrame.new(0, 0.82, -1.0), STEEL) -- sight
	muzzle(handle, Vector3.new(0, 0.5, -2.02))
	return Vector3.new(0, -0.05, 0)
end

-- Longhorn Shotgun: long barrel over a magazine tube, wooden pump and stock, brass bead sight
BUILDERS.Shotgun = function(handle, parent)
	handle.Size = Vector3.new(0.28, 0.7, 0.38)
	handle.Color = WOOD
	handle.Material = Enum.Material.Wood
	add(handle, parent, Vector3.new(0.34, 0.42, 1.0), CFrame.new(0, 0.42, -0.25), BLACK, Enum.Material.Metal) -- receiver
	cylinder(handle, parent, 0.22, 2.6, CFrame.new(0, 0.55, -2.05), GUNMETAL, Enum.Material.Metal) -- barrel
	cylinder(handle, parent, 0.2, 2.0, CFrame.new(0, 0.3, -1.75), BLACK, Enum.Material.Metal) -- magazine tube
	add(handle, parent, Vector3.new(0.34, 0.32, 0.8), CFrame.new(0, 0.32, -1.6), WOOD, Enum.Material.Wood) -- pump
	for i = 0, 3 do
		add(handle, parent, Vector3.new(0.35, 0.33, 0.05), CFrame.new(0, 0.32, -1.32 - i * 0.18), Color3.fromRGB(90, 52, 28), Enum.Material.Wood) -- pump grooves
	end
	add(handle, parent, Vector3.new(0.3, 0.5, 1.3), CFrame.new(0, 0.25, 1.0) * CFrame.Angles(math.rad(-6), 0, 0), WOOD, Enum.Material.Wood) -- stock
	add(handle, parent, Vector3.new(0.32, 0.56, 0.1), CFrame.new(0, 0.18, 1.68) * CFrame.Angles(math.rad(-6), 0, 0), BLACK) -- recoil pad
	add(handle, parent, Vector3.new(0.08, 0.06, 0.4), CFrame.new(0, 0.12, -0.3), BLACK, Enum.Material.Metal) -- trigger guard
	local bead = add(handle, parent, Vector3.new(0.08, 0.08, 0.08), CFrame.new(0, 0.7, -3.25), Color3.fromRGB(220, 180, 70), Enum.Material.Metal, Enum.PartType.Ball)
	bead.Name = "Bead"
	muzzle(handle, Vector3.new(0, 0.55, -3.38))
	return Vector3.new(0, -0.05, 0)
end

-- Lone Star Rifle: receiver, ribbed handguard, curved magazine, carry handle sight, stock and muzzle brake
BUILDERS.Rifle = function(handle, parent)
	handle.Size = Vector3.new(0.28, 0.72, 0.36)
	handle.Color = BLACK
	add(handle, parent, Vector3.new(0.34, 0.5, 1.5), CFrame.new(0, 0.48, -0.4), TAN, Enum.Material.Metal) -- receiver
	add(handle, parent, Vector3.new(0.38, 0.4, 1.1), CFrame.new(0, 0.5, -1.65), BLACK) -- handguard
	for i = 0, 4 do
		add(handle, parent, Vector3.new(0.39, 0.06, 0.1), CFrame.new(0, 0.62, -1.25 - i * 0.2), GUNMETAL) -- vents
	end
	cylinder(handle, parent, 0.14, 0.9, CFrame.new(0, 0.52, -2.6), BLACK, Enum.Material.Metal) -- barrel
	cylinder(handle, parent, 0.22, 0.25, CFrame.new(0, 0.52, -3.1), GUNMETAL, Enum.Material.Metal) -- muzzle brake
	add(handle, parent, Vector3.new(0.22, 0.75, 0.32), CFrame.new(0, -0.08, -0.75) * CFrame.Angles(math.rad(14), 0, 0), BLACK, Enum.Material.Metal) -- magazine
	add(handle, parent, Vector3.new(0.2, 0.5, 0.3), CFrame.new(0, -0.48, -0.9) * CFrame.Angles(math.rad(28), 0, 0), BLACK, Enum.Material.Metal) -- magazine curve
	add(handle, parent, Vector3.new(0.12, 0.22, 0.9), CFrame.new(0, 0.82, -0.45), BLACK, Enum.Material.Metal) -- carry handle
	add(handle, parent, Vector3.new(0.06, 0.24, 0.06), CFrame.new(0, 0.82, -2.0), BLACK) -- front sight post
	add(handle, parent, Vector3.new(0.3, 0.52, 1.1), CFrame.new(0, 0.38, 0.95), TAN) -- stock
	add(handle, parent, Vector3.new(0.32, 0.58, 0.1), CFrame.new(0, 0.36, 1.5), BLACK) -- butt pad
	muzzle(handle, Vector3.new(0, 0.52, -3.25))
	return Vector3.new(0, -0.05, 0)
end

-- Marshal Marksman Rifle: long wooden stock, heavy barrel, scope with glass and mounts, folded bipod
BUILDERS.Marksman = function(handle, parent)
	handle.Size = Vector3.new(0.28, 0.72, 0.36)
	handle.Color = WOOD
	handle.Material = Enum.Material.Wood
	add(handle, parent, Vector3.new(0.34, 0.4, 2.1), CFrame.new(0, 0.38, -0.9), WOOD, Enum.Material.Wood) -- fore-stock
	add(handle, parent, Vector3.new(0.3, 0.32, 1.1), CFrame.new(0, 0.62, -0.4), GUNMETAL, Enum.Material.Metal) -- action
	cylinder(handle, parent, 0.16, 2.6, CFrame.new(0, 0.6, -2.6), BLACK, Enum.Material.Metal) -- heavy barrel
	cylinder(handle, parent, 0.24, 0.3, CFrame.new(0, 0.6, -3.95), GUNMETAL, Enum.Material.Metal) -- suppressor tip
	cylinder(handle, parent, 0.3, 1.5, CFrame.new(0, 1.02, -0.5), BLACK, Enum.Material.Metal) -- scope tube
	cylinder(handle, parent, 0.42, 0.3, CFrame.new(0, 1.02, -1.3), BLACK, Enum.Material.Metal) -- front bell
	cylinder(handle, parent, 0.38, 0.25, CFrame.new(0, 1.02, 0.3), BLACK, Enum.Material.Metal) -- eyepiece
	cylinder(handle, parent, 0.36, 0.02, CFrame.new(0, 1.02, -1.46), Color3.fromRGB(90, 170, 255), Enum.Material.Glass) -- lens
	add(handle, parent, Vector3.new(0.12, 0.25, 0.12), CFrame.new(0, 0.83, -0.95), GUNMETAL) -- mount front
	add(handle, parent, Vector3.new(0.12, 0.25, 0.12), CFrame.new(0, 0.83, -0.05), GUNMETAL) -- mount back
	add(handle, parent, Vector3.new(0.04, 0.04, 0.25), CFrame.new(0.2, 0.62, -0.1), STEEL, Enum.Material.Metal) -- bolt handle
	add(handle, parent, Vector3.new(0.3, 0.6, 1.4), CFrame.new(0, 0.3, 1.0), WOOD, Enum.Material.Wood) -- butt stock
	add(handle, parent, Vector3.new(0.32, 0.25, 0.6), CFrame.new(0, 0.66, 0.9), WOOD, Enum.Material.Wood) -- cheek rest
	add(handle, parent, Vector3.new(0.05, 0.05, 0.8), CFrame.new(0.1, 0.22, -2.2), BLACK, Enum.Material.Metal) -- bipod leg
	add(handle, parent, Vector3.new(0.05, 0.05, 0.8), CFrame.new(-0.1, 0.22, -2.2), BLACK, Enum.Material.Metal) -- bipod leg
	muzzle(handle, Vector3.new(0, 0.6, -4.1))
	return Vector3.new(0, -0.05, 0)
end

-- Builds the model into 'parent' (a Tool or a Model). Returns the Handle and the grip position.
-- Steel crowbar: a long red-painted bar with a curved claw at the end
BUILDERS.Crowbar = function(handle, parent)
	handle.Size = Vector3.new(0.22, 0.22, 1.2)
	handle.Color = Color3.fromRGB(30, 30, 34)
	handle.Material = Enum.Material.Rubber
	cylinder(handle, parent, 0.2, 2.4, CFrame.new(0, 0, -1.7), Color3.fromRGB(180, 40, 40), Enum.Material.Metal) -- painted shaft
	add(handle, parent, Vector3.new(0.18, 0.18, 0.6), CFrame.new(0, 0.18, -2.95) * CFrame.Angles(math.rad(-40), 0, 0), Color3.fromRGB(180, 40, 40), Enum.Material.Metal) -- bend
	add(handle, parent, Vector3.new(0.16, 0.5, 0.14), CFrame.new(0, 0.5, -3.2), STEEL, Enum.Material.Metal) -- claw
	add(handle, parent, Vector3.new(0.2, 0.08, 0.2), CFrame.new(0, 0.75, -3.2), STEEL, Enum.Material.Metal) -- claw split
	add(handle, parent, Vector3.new(0.16, 0.16, 0.35), CFrame.new(0, -0.08, 0.7) * CFrame.Angles(math.rad(20), 0, 0), STEEL, Enum.Material.Metal) -- flat end
	return Vector3.new(0, 0, 0.1)
end

-- Six-shooter revolver: long barrel, round cylinder, hammer, wooden grip
BUILDERS.Revolver = function(handle, parent)
	handle.Size = Vector3.new(0.28, 0.8, 0.4)
	handle.Color = WOOD
	handle.Material = Enum.Material.Wood
	add(handle, parent, Vector3.new(0.3, 0.3, 0.7), CFrame.new(0, 0.55, -0.2), STEEL, Enum.Material.Metal) -- frame
	cylinder(handle, parent, 0.42, 0.5, CFrame.new(0, 0.55, -0.4), GUNMETAL, Enum.Material.Metal) -- the cylinder
	for i = 0, 5 do
		local a = i / 6 * math.pi * 2
		add(handle, parent, Vector3.new(0.06, 0.06, 0.52), CFrame.new(math.cos(a) * 0.2, 0.55 + math.sin(a) * 0.2, -0.4), BLACK, Enum.Material.Metal) -- flutes
	end
	cylinder(handle, parent, 0.16, 1.3, CFrame.new(0, 0.62, -1.25), STEEL, Enum.Material.Metal) -- barrel
	add(handle, parent, Vector3.new(0.1, 0.14, 1.2), CFrame.new(0, 0.48, -1.2), STEEL, Enum.Material.Metal) -- ejector rod housing
	add(handle, parent, Vector3.new(0.05, 0.1, 0.06), CFrame.new(0, 0.74, -1.85), STEEL) -- front sight
	add(handle, parent, Vector3.new(0.1, 0.22, 0.12), CFrame.new(0, 0.78, 0.15) * CFrame.Angles(math.rad(-30), 0, 0), BLACK, Enum.Material.Metal) -- hammer
	add(handle, parent, Vector3.new(0.08, 0.05, 0.36), CFrame.new(0, 0.22, -0.2), STEEL, Enum.Material.Metal) -- trigger guard
	add(handle, parent, Vector3.new(0.05, 0.16, 0.05), CFrame.new(0, 0.3, -0.15), STEEL) -- trigger
	muzzle(handle, Vector3.new(0, 0.62, -1.92))
	return Vector3.new(0, -0.05, 0)
end

-- Texas coach gun: short double barrel side by side, wood stock and forend, two hammers
BUILDERS.CoachGun = function(handle, parent)
	handle.Size = Vector3.new(0.28, 0.6, 0.5)
	handle.Color = WOOD
	handle.Material = Enum.Material.Wood
	add(handle, parent, Vector3.new(0.3, 0.45, 1.4), CFrame.new(0, 0.05, 0.9), WOOD, Enum.Material.Wood) -- stock
	add(handle, parent, Vector3.new(0.32, 0.5, 0.15), CFrame.new(0, 0.05, 1.65), BLACK, Enum.Material.Rubber) -- butt pad
	add(handle, parent, Vector3.new(0.36, 0.3, 0.6), CFrame.new(0, 0.38, -0.1), GUNMETAL, Enum.Material.Metal) -- action
	for _, x in { -0.1, 0.1 } do
		cylinder(handle, parent, 0.18, 2.4, CFrame.new(x, 0.45, -1.6), BLACK, Enum.Material.Metal) -- barrels
		add(handle, parent, Vector3.new(0.06, 0.18, 0.1), CFrame.new(x, 0.62, 0.15) * CFrame.Angles(math.rad(-25), 0, 0), STEEL, Enum.Material.Metal) -- hammers
	end
	add(handle, parent, Vector3.new(0.34, 0.2, 0.9), CFrame.new(0, 0.26, -0.95), LIGHT_WOOD, Enum.Material.Wood) -- forend
	muzzle(handle, Vector3.new(0, 0.45, -2.82))
	return Vector3.new(0, -0.1, 0)
end

-- Ranch hand lever rifle: long octagon-ish barrel, tube magazine, brass receiver, lever loop
BUILDERS.LeverRifle = function(handle, parent)
	handle.Size = Vector3.new(0.26, 0.55, 0.45)
	handle.Color = WOOD
	handle.Material = Enum.Material.Wood
	add(handle, parent, Vector3.new(0.28, 0.42, 1.5), CFrame.new(0, 0.1, 1), WOOD, Enum.Material.Wood) -- stock
	add(handle, parent, Vector3.new(0.3, 0.34, 0.8), CFrame.new(0, 0.42, -0.3), Color3.fromRGB(200, 160, 70), Enum.Material.Metal) -- brass receiver
	cylinder(handle, parent, 0.15, 3, CFrame.new(0, 0.52, -2.2), BLACK, Enum.Material.Metal) -- barrel
	cylinder(handle, parent, 0.11, 2.6, CFrame.new(0, 0.36, -2), GUNMETAL, Enum.Material.Metal) -- tube magazine
	add(handle, parent, Vector3.new(0.26, 0.22, 1), CFrame.new(0, 0.38, -1.1), LIGHT_WOOD, Enum.Material.Wood) -- forend
	add(handle, parent, Vector3.new(0.06, 0.06, 0.5), CFrame.new(0, 0.05, -0.2), STEEL, Enum.Material.Metal) -- lever bottom
	add(handle, parent, Vector3.new(0.06, 0.3, 0.06), CFrame.new(0, 0.18, 0.05), STEEL, Enum.Material.Metal) -- lever back
	add(handle, parent, Vector3.new(0.05, 0.1, 0.06), CFrame.new(0, 0.66, -3.6), STEEL) -- front sight
	muzzle(handle, Vector3.new(0, 0.52, -3.72))
	return Vector3.new(0, -0.05, 0)
end

function WeaponModels.Build(weaponId, parent)
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.CanCollide = false
	handle.Massless = true
	handle.Material = Enum.Material.SmoothPlastic
	handle.TopSurface = Enum.SurfaceType.Smooth
	handle.BottomSurface = Enum.SurfaceType.Smooth
	handle.CFrame = CFrame.new()
	local builder = BUILDERS[weaponId] or BUILDERS.Pistol
	local grip = builder(handle, parent)
	handle.Parent = parent
	return handle, grip
end

-- A frozen display copy (for store walls). 'cframe' places the model.
function WeaponModels.Display(weaponId, cframe, parent)
	local model = Instance.new("Model")
	model.Name = "Display_" .. weaponId
	local handle = WeaponModels.Build(weaponId, model)
	model.PrimaryPart = handle
	model:PivotTo(cframe)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
		end
	end
	model.Parent = parent
	return model
end

return WeaponModels
