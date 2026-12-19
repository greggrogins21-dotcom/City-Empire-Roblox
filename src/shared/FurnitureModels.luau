-- FurnitureModels
-- Location: ReplicatedStorage > Shared > FurnitureModels (ModuleScript)
-- Builds each piece of furniture out of parts. Every piece fits in a 9 x 9 stud spot,
-- stands on the floor at (0, 0, 0) and faces -Z (its "front").
-- FurnitureModels.Build(id, cframe, parent) returns the Model (anchored).

local FurnitureModels = {}

local WOOD = Color3.fromRGB(120, 78, 45)
local DARKWOOD = Color3.fromRGB(70, 45, 28)
local METAL = Color3.fromRGB(70, 70, 76)
local WHITE = Color3.fromRGB(240, 238, 232)
local GOLD = Color3.fromRGB(235, 190, 70)

local B = {}

-- Each builder gets add(size, x, y, z, color, material, extra) with positions relative to the floor
B.Couch = function(add)
	add(Vector3.new(8, 1.6, 3.4), 0, 1.2, 0.2, Color3.fromRGB(150, 40, 45), Enum.Material.Leather)
	add(Vector3.new(8, 2.6, 0.9), 0, 2.4, 1.6, Color3.fromRGB(130, 32, 38), Enum.Material.Leather)
	for _, x in { -4.2, 4.2 } do
		add(Vector3.new(0.8, 2.4, 3.6), x, 1.6, 0.2, Color3.fromRGB(130, 32, 38), Enum.Material.Leather)
	end
	for _, x in { -2, 2 } do
		add(Vector3.new(3.6, 0.5, 2.8), x, 2.2, 0, Color3.fromRGB(165, 50, 55), Enum.Material.Fabric)
	end
	add(Vector3.new(1.4, 1.4, 0.4), -2.6, 2.9, 1, Color3.fromRGB(240, 220, 160), Enum.Material.Fabric) -- pillow
	add(Vector3.new(1.4, 1.4, 0.4), 2.6, 2.9, 1, Color3.fromRGB(40, 70, 130), Enum.Material.Fabric)
end
B.CoffeeTable = function(add)
	add(Vector3.new(6, 0.4, 3.4), 0, 1.8, 0, DARKWOOD, Enum.Material.Wood)
	add(Vector3.new(5.6, 0.2, 3), 0, 2.05, 0, Color3.fromRGB(200, 225, 240), Enum.Material.Glass, { Transparency = 0.4 })
	for _, x in { -2.6, 2.6 } do
		for _, z in { -1.4, 1.4 } do
			add(Vector3.new(0.4, 1.6, 0.4), x, 0.8, z, DARKWOOD, Enum.Material.Wood)
		end
	end
	add(Vector3.new(1, 0.6, 1.4), 1.5, 2.3, 0, Color3.fromRGB(200, 40, 40)) -- magazine stack
end
B.TV = function(add)
	add(Vector3.new(7, 2.4, 2.4), 0, 1.2, 0.6, DARKWOOD, Enum.Material.Wood)
	add(Vector3.new(7.6, 4.4, 0.3), 0, 5, 0.9, Color3.fromRGB(20, 20, 24))
	local screen = add(Vector3.new(7.2, 4, 0.1), 0, 5, 0.73, Color3.fromRGB(40, 120, 200), Enum.Material.Neon)
	screen.Transparency = 0.1
	add(Vector3.new(1, 0.6, 0.6), -2.8, 2.7, 0.4, Color3.fromRGB(30, 30, 30)) -- console
	add(Vector3.new(0.6, 1.6, 0.6), 3.3, 3.2, 0.5, Color3.fromRGB(30, 30, 30)) -- speaker
end
B.Bed = function(add)
	add(Vector3.new(7, 1.2, 8.4), 0, 0.6, 0.2, DARKWOOD, Enum.Material.Wood)
	add(Vector3.new(6.8, 1, 8), 0, 1.7, 0.2, WHITE, Enum.Material.Fabric)
	add(Vector3.new(6.9, 0.4, 5), 0, 2.3, -1.3, Color3.fromRGB(40, 70, 130), Enum.Material.Fabric) -- blanket
	add(Vector3.new(7, 4.2, 0.6), 0, 2.1, 4.3, DARKWOOD, Enum.Material.Wood) -- headboard
	for _, x in { -1.7, 1.7 } do
		add(Vector3.new(2.6, 0.7, 1.6), x, 2.5, 3.2, WHITE, Enum.Material.Fabric)
	end
end
B.Bookshelf = function(add)
	add(Vector3.new(6, 8, 2), 0, 4, 1.5, WOOD, Enum.Material.Wood)
	local colors = { Color3.fromRGB(180, 40, 40), Color3.fromRGB(40, 90, 160), Color3.fromRGB(50, 130, 70), Color3.fromRGB(220, 180, 60), Color3.fromRGB(110, 60, 140) }
	for row = 0, 3 do
		add(Vector3.new(5.6, 0.2, 1.6), 0, 1 + row * 1.9, 1.1, DARKWOOD, Enum.Material.Wood)
		for i = 0, 6 do
			add(Vector3.new(0.6, 1.3 + (i % 3) * 0.15, 1.2), -2.4 + i * 0.8, 1.8 + row * 1.9, 1, colors[(i + row) % #colors + 1], Enum.Material.SmoothPlastic)
		end
	end
end
B.Lamp = function(add)
	add(Vector3.new(1.6, 0.3, 1.6), 0, 0.15, 0, METAL, Enum.Material.Metal)
	add(Vector3.new(0.3, 6, 0.3), 0, 3.2, 0, METAL, Enum.Material.Metal)
	local shade = add(Vector3.new(2.2, 1.6, 2.2), 0, 6.6, 0, Color3.fromRGB(250, 235, 200), Enum.Material.Fabric)
	local glow = add(Vector3.new(0.8, 0.8, 0.8), 0, 6.3, 0, Color3.fromRGB(255, 220, 160), Enum.Material.Neon)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 215, 160)
	light.Range = 16
	light.Brightness = 1.2
	light.Parent = glow
	local _ = shade
end
B.Cactus = function(add)
	add(Vector3.new(2.4, 2, 2.4), 0, 1, 0, Color3.fromRGB(190, 100, 60), Enum.Material.Brick)
	add(Vector3.new(1.2, 4.6, 1.2), 0, 4.3, 0, Color3.fromRGB(60, 140, 70), Enum.Material.Grass)
	add(Vector3.new(0.8, 0.8, 1.6), 0, 4.2, -1, Color3.fromRGB(60, 140, 70), Enum.Material.Grass)
	add(Vector3.new(0.8, 1.8, 0.8), 0, 5, -1.6, Color3.fromRGB(60, 140, 70), Enum.Material.Grass)
	add(Vector3.new(0.5, 0.5, 0.5), 0, 6.8, 0, Color3.fromRGB(240, 120, 180), Enum.Material.SmoothPlastic) -- flower
end
B.Rug = function(add)
	add(Vector3.new(8.4, 0.1, 6.4), 0, 0.05, 0, Color3.fromRGB(0, 40, 104), Enum.Material.Fabric)
	add(Vector3.new(8, 0.12, 6), 0, 0.06, 0, Color3.fromRGB(191, 10, 48), Enum.Material.Fabric)
	for n = 0, 4 do
		local part = add(Vector3.new(0.9, 0.14, 3), 0, 0.07, 0, WHITE, Enum.Material.Fabric)
		part.CFrame = part.CFrame * CFrame.Angles(0, n / 5 * math.pi * 2, 0) * CFrame.new(0, 0, -1.2)
	end
end
B.Dining = function(add)
	add(Vector3.new(7, 0.4, 4), 0, 3, 0, WOOD, Enum.Material.Wood)
	for _, x in { -3, 3 } do
		for _, z in { -1.6, 1.6 } do
			add(Vector3.new(0.4, 3, 0.4), x, 1.5, z, WOOD, Enum.Material.Wood)
		end
	end
	for _, x in { -2, 2 } do
		for _, z in { -3, 3 } do
			add(Vector3.new(1.8, 0.3, 1.8), x, 1.8, z, DARKWOOD, Enum.Material.Wood)
			add(Vector3.new(1.8, 2.2, 0.3), x, 3, z + (if z > 0 then 0.8 else -0.8), DARKWOOD, Enum.Material.Wood)
			add(Vector3.new(0.3, 1.8, 0.3), x, 0.9, z, DARKWOOD, Enum.Material.Wood)
		end
	end
	add(Vector3.new(1.2, 0.2, 1.2), -1.5, 3.3, 0, WHITE) -- plates
	add(Vector3.new(1.2, 0.2, 1.2), 1.5, 3.3, 0, WHITE)
	add(Vector3.new(0.5, 1.2, 0.5), 0, 3.8, 0, GOLD, Enum.Material.Metal) -- candle holder
end
B.Kitchen = function(add)
	add(Vector3.new(8, 3.4, 3), 0, 1.7, 1, WHITE, Enum.Material.Wood)
	add(Vector3.new(8.2, 0.3, 3.2), 0, 3.55, 1, Color3.fromRGB(40, 40, 44), Enum.Material.Granite)
	add(Vector3.new(2, 0.2, 1.6), -2, 3.75, 1, Color3.fromRGB(190, 190, 195), Enum.Material.Metal) -- sink
	add(Vector3.new(0.2, 1, 0.2), -2, 4.3, 1.7, Color3.fromRGB(190, 190, 195), Enum.Material.Metal)
	for _, x in { 1.6, 2.8 } do
		add(Vector3.new(0.9, 0.08, 0.9), x, 3.75, 1, Color3.fromRGB(30, 30, 30)) -- burners
	end
	add(Vector3.new(8, 3, 1.4), 0, 7, 1.8, WHITE, Enum.Material.Wood) -- upper cabinets
	for i = -3, 3, 2 do
		add(Vector3.new(0.15, 0.6, 0.15), i, 2.6, -0.55, Color3.fromRGB(190, 190, 195), Enum.Material.Metal) -- handles
	end
end
B.Fridge = function(add)
	add(Vector3.new(4, 8, 3), 0, 4, 1, Color3.fromRGB(200, 202, 208), Enum.Material.Metal)
	add(Vector3.new(0.08, 7.8, 0.1), 0, 4, -0.52, Color3.fromRGB(80, 80, 85))
	for _, x in { -0.4, 0.4 } do
		add(Vector3.new(0.15, 2.4, 0.2), x, 4.6, -0.6, Color3.fromRGB(150, 150, 155), Enum.Material.Metal)
	end
	add(Vector3.new(1, 1, 0.1), -1.2, 5.6, -0.52, Color3.fromRGB(60, 200, 255), Enum.Material.Neon) -- ice display
end
B.Neon = function(add)
	add(Vector3.new(7, 3.4, 0.3), 0, 6, 2, Color3.fromRGB(20, 20, 24))
	local letters = { { -2.4, Color3.fromRGB(255, 60, 160) }, { -1.2, Color3.fromRGB(255, 60, 160) }, { 0.4, Color3.fromRGB(60, 220, 255) } }
	for _, l in letters do
		add(Vector3.new(0.3, 2.2, 0.2), l[1], 6, 1.8, l[2], Enum.Material.Neon)
	end
	add(Vector3.new(1.6, 0.3, 0.2), 1.4, 7, 1.8, Color3.fromRGB(60, 220, 255), Enum.Material.Neon)
	add(Vector3.new(1.6, 0.3, 0.2), 1.4, 5, 1.8, Color3.fromRGB(60, 220, 255), Enum.Material.Neon)
	add(Vector3.new(0.3, 2.2, 0.2), 2.2, 6, 1.8, Color3.fromRGB(60, 220, 255), Enum.Material.Neon)
	add(Vector3.new(0.4, 4.3, 0.4), 0, 2.15, 2, METAL, Enum.Material.Metal)
end
B.Gym = function(add)
	add(Vector3.new(2.2, 1, 6), -1.5, 1.6, 0, Color3.fromRGB(30, 30, 34), Enum.Material.Leather) -- bench
	add(Vector3.new(0.6, 1, 0.6), -1.5, 0.5, -2, METAL, Enum.Material.Metal)
	add(Vector3.new(0.6, 1, 0.6), -1.5, 0.5, 2, METAL, Enum.Material.Metal)
	for _, z in { -1.5, 1.5 } do
		add(Vector3.new(0.3, 4, 0.3), -3.2, 2, z, METAL, Enum.Material.Metal)
	end
	add(Vector3.new(0.2, 0.2, 5), -3.2, 4.2, 0, Color3.fromRGB(190, 190, 195), Enum.Material.Metal) -- barbell
	for _, z in { -2.6, 2.6 } do
		add(Vector3.new(1.6, 1.6, 0.4), -3.2, 4.2, z, Color3.fromRGB(20, 20, 20))
	end
	add(Vector3.new(2.4, 1.2, 5), 2.6, 0.6, 0, Color3.fromRGB(40, 40, 44), Enum.Material.Rubber) -- treadmill
	add(Vector3.new(2.2, 3, 0.3), 2.6, 2.6, -2.4, METAL, Enum.Material.Metal)
	add(Vector3.new(1.4, 0.6, 0.2), 2.6, 4, -2.5, Color3.fromRGB(60, 220, 120), Enum.Material.Neon)
end
B.Arcade = function(add)
	add(Vector3.new(3.4, 7, 3), 0, 3.5, 0.5, Color3.fromRGB(30, 20, 60))
	add(Vector3.new(2.8, 2.2, 0.2), 0, 5, -1, Color3.fromRGB(80, 255, 120), Enum.Material.Neon)
	add(Vector3.new(3.4, 0.8, 1.6), 0, 3.4, -1.3, Color3.fromRGB(240, 60, 90))
	add(Vector3.new(0.3, 0.6, 0.3), -0.8, 4, -1.6, Color3.fromRGB(20, 20, 20))
	add(Vector3.new(0.4, 0.2, 0.4), 0.6, 3.85, -1.6, Color3.fromRGB(255, 220, 40), Enum.Material.Neon)
	add(Vector3.new(3.4, 1, 3.2), 0, 7.2, 0.4, Color3.fromRGB(255, 200, 40), Enum.Material.Neon)
end
B.PoolTable = function(add)
	add(Vector3.new(5, 0.8, 8.4), 0, 2.6, 0, DARKWOOD, Enum.Material.Wood)
	add(Vector3.new(4.2, 0.2, 7.6), 0, 3.05, 0, Color3.fromRGB(30, 120, 70), Enum.Material.Fabric)
	for _, x in { -2.1, 2.1 } do
		for _, z in { -3.8, 3.8 } do
			add(Vector3.new(0.7, 2.4, 0.7), x, 1.2, z, DARKWOOD, Enum.Material.Wood)
		end
	end
	local colors = { Color3.fromRGB(255, 220, 40), Color3.fromRGB(40, 60, 200), Color3.fromRGB(220, 30, 30), Color3.fromRGB(20, 20, 20), Color3.fromRGB(240, 240, 240) }
	for i, color in colors do
		local ball = add(Vector3.new(0.4, 0.4, 0.4), -1 + (i % 3) * 0.5, 3.35, -1 + math.floor(i / 3) * 0.5, color)
		ball.Shape = Enum.PartType.Ball
	end
	add(Vector3.new(0.12, 0.12, 6), 1.4, 3.3, 1, Color3.fromRGB(200, 170, 120), Enum.Material.Wood) -- cue
end
B.Jukebox = function(add)
	add(Vector3.new(4, 6, 2.6), 0, 3, 0.6, Color3.fromRGB(150, 60, 40), Enum.Material.Wood)
	add(Vector3.new(4, 2, 2.6), 0, 7, 0.6, Color3.fromRGB(255, 120, 200), Enum.Material.Neon)
	add(Vector3.new(3, 2, 0.2), 0, 3.6, -0.75, Color3.fromRGB(255, 200, 80), Enum.Material.Neon)
	add(Vector3.new(3.4, 1.4, 0.2), 0, 1.4, -0.75, Color3.fromRGB(60, 40, 30), Enum.Material.Fabric)
end
B.Fireplace = function(add)
	add(Vector3.new(8, 7, 2.6), 0, 3.5, 2.6, Color3.fromRGB(150, 140, 130), Enum.Material.Cobblestone)
	add(Vector3.new(4, 3, 0.4), 0, 2, 1.2, Color3.fromRGB(20, 15, 12))
	local fire = add(Vector3.new(2.6, 1.2, 0.6), 0, 1.1, 1.6, Color3.fromRGB(255, 120, 30), Enum.Material.Neon)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 140, 60)
	light.Range = 18
	light.Brightness = 1.5
	light.Parent = fire
	add(Vector3.new(9, 0.6, 3.2), 0, 7.2, 2.3, DARKWOOD, Enum.Material.Wood) -- mantel
	add(Vector3.new(0.8, 1.2, 0.8), -3, 8.1, 2.3, GOLD, Enum.Material.Metal)
end
B.GunSafe = function(add)
	add(Vector3.new(4, 7, 3), 0, 3.5, 1, Color3.fromRGB(40, 45, 40), Enum.Material.DiamondPlate)
	local wheel = add(Vector3.new(0.3, 1.6, 1.6), 0.8, 4, -0.55, Color3.fromRGB(200, 200, 205), Enum.Material.Metal)
	wheel.Shape = Enum.PartType.Cylinder
	wheel.CFrame = wheel.CFrame * CFrame.Angles(0, math.rad(90), 0)
	add(Vector3.new(0.2, 0.4, 0.2), -1.2, 4, -0.6, GOLD, Enum.Material.Metal)
end
B.Aquarium = function(add)
	add(Vector3.new(8, 2.4, 3), 0, 1.2, 0.5, DARKWOOD, Enum.Material.Wood)
	add(Vector3.new(7.6, 4, 2.6), 0, 4.4, 0.5, Color3.fromRGB(60, 150, 220), Enum.Material.Glass, { Transparency = 0.45 })
	add(Vector3.new(7.4, 0.4, 2.4), 0, 2.6, 0.5, Color3.fromRGB(230, 210, 160), Enum.Material.Sand)
	local fishColors = { Color3.fromRGB(255, 140, 40), Color3.fromRGB(255, 220, 40), Color3.fromRGB(240, 60, 120) }
	for i = 0, 4 do
		add(Vector3.new(0.6, 0.35, 0.2), -2.8 + i * 1.4, 3.6 + (i % 3) * 0.8, 0.3, fishColors[i % 3 + 1], Enum.Material.Neon)
	end
	add(Vector3.new(0.5, 2, 0.5), 2.6, 3.6, 0.8, Color3.fromRGB(60, 160, 80), Enum.Material.Grass)
end
B.TrophyCase = function(add)
	add(Vector3.new(7, 7, 2.4), 0, 3.5, 1.3, DARKWOOD, Enum.Material.Wood)
	add(Vector3.new(6.6, 6.4, 0.2), 0, 3.6, 0.05, Color3.fromRGB(200, 225, 240), Enum.Material.Glass, { Transparency = 0.6 })
	for row = 0, 1 do
		for i = -1, 1 do
			add(Vector3.new(0.5, 1.4, 0.5), i * 2, 2.2 + row * 3, 1, GOLD, Enum.Material.Metal)
			add(Vector3.new(1, 0.6, 0.6), i * 2, 3.1 + row * 3, 1, GOLD, Enum.Material.Metal)
		end
	end
end
B.HomeBar = function(add)
	add(Vector3.new(8, 3.6, 2.4), 0, 1.8, -0.5, Color3.fromRGB(50, 30, 20), Enum.Material.Wood)
	add(Vector3.new(8.2, 0.3, 2.6), 0, 3.75, -0.5, Color3.fromRGB(25, 25, 28), Enum.Material.Granite)
	add(Vector3.new(8, 0.2, 0.2), 0, 3.4, -1.75, Color3.fromRGB(255, 180, 80), Enum.Material.Neon)
	add(Vector3.new(8, 0.3, 1.4), 0, 6, 3, DARKWOOD, Enum.Material.Wood)
	for i = 0, 7 do
		local bottle = add(Vector3.new(1.2, 0.45, 0.45), -3.5 + i, 6.8, 3, ({ Color3.fromRGB(120, 60, 20), Color3.fromRGB(40, 120, 60), Color3.fromRGB(200, 200, 220) })[i % 3 + 1], Enum.Material.Glass)
		bottle.Shape = Enum.PartType.Cylinder
		bottle.CFrame = bottle.CFrame * CFrame.Angles(0, 0, math.rad(90))
	end
end
B.Piano = function(add)
	add(Vector3.new(6, 2.6, 7), 0, 3.6, 0.6, Color3.fromRGB(15, 15, 18), Enum.Material.SmoothPlastic, { Reflectance = 0.25 })
	local lid = add(Vector3.new(5.8, 0.2, 6), 0, 6.2, 1.4, Color3.fromRGB(15, 15, 18), Enum.Material.SmoothPlastic, { Reflectance = 0.25 })
	lid.CFrame = lid.CFrame * CFrame.Angles(math.rad(-30), 0, 0)
	add(Vector3.new(5, 0.3, 1.2), 0, 3.2, -3.2, WHITE) -- keys
	for i = -4, 4 do
		add(Vector3.new(0.2, 0.35, 0.7), i * 0.55, 3.45, -3, Color3.fromRGB(15, 15, 18))
	end
	for _, x in { -2.6, 2.6 } do
		add(Vector3.new(0.6, 2.3, 0.6), x, 1.15, -2.4, Color3.fromRGB(15, 15, 18))
	end
	add(Vector3.new(0.6, 2.3, 0.6), 0, 1.15, 3.6, Color3.fromRGB(15, 15, 18))
	add(Vector3.new(3, 1.6, 1.4), 0, 0.8, -5, Color3.fromRGB(15, 15, 18), Enum.Material.Leather) -- bench
end
B.HotTub = function(add)
	add(Vector3.new(8.6, 2.6, 8.6), 0, 1.3, 0, Color3.fromRGB(110, 80, 60), Enum.Material.WoodPlanks)
	add(Vector3.new(7.4, 0.3, 7.4), 0, 2.4, 0, Color3.fromRGB(80, 200, 240), Enum.Material.Glass, { Transparency = 0.25 })
	local glow = add(Vector3.new(7, 0.2, 7), 0, 1.6, 0, Color3.fromRGB(60, 200, 255), Enum.Material.Neon)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(80, 200, 255)
	light.Range = 14
	light.Parent = glow
	for _, x in { -3.2, 3.2 } do
		add(Vector3.new(0.6, 1, 0.6), x, 3, 4.1, Color3.fromRGB(200, 200, 205), Enum.Material.Metal)
	end
end
B.Longhorn = function(add)
	add(Vector3.new(4, 2, 4), 0, 1, 0, Color3.fromRGB(30, 30, 34), Enum.Material.Marble)
	add(Vector3.new(2.4, 2.6, 4), 0, 3.6, 0, GOLD, Enum.Material.Metal) -- body
	add(Vector3.new(1.6, 1.8, 1.6), 0, 5.2, -2.4, GOLD, Enum.Material.Metal) -- head
	for _, s in { -1, 1 } do
		local horn = add(Vector3.new(4, 0.4, 0.4), s * 2.6, 6, -2.4, GOLD, Enum.Material.Metal)
		horn.CFrame = horn.CFrame * CFrame.Angles(0, 0, math.rad(s * 15))
		add(Vector3.new(0.5, 1.6, 0.5), s * 0.8, 2.6 + 0.4, -1.4, GOLD, Enum.Material.Metal)
		add(Vector3.new(0.5, 1.6, 0.5), s * 0.8, 2.6 + 0.4, 1.4, GOLD, Enum.Material.Metal)
	end
	local spot = add(Vector3.new(0.6, 0.6, 0.6), 0, 7.6, 0, Color3.fromRGB(255, 240, 200), Enum.Material.Neon)
	local light = Instance.new("SpotLight")
	light.Face = Enum.NormalId.Bottom
	light.Range = 12
	light.Brightness = 2
	light.Parent = spot
end
B.Vault = function(add)
	add(Vector3.new(8, 8, 3), 0, 4, 2.4, Color3.fromRGB(110, 115, 120), Enum.Material.DiamondPlate)
	local door = add(Vector3.new(0.8, 6.4, 6.4), 0, 4, 0.7, Color3.fromRGB(170, 175, 182), Enum.Material.Metal)
	door.Shape = Enum.PartType.Cylinder
	door.CFrame = door.CFrame * CFrame.Angles(0, math.rad(90), 0)
	for a = 0, 2 do
		local spoke = add(Vector3.new(4, 0.3, 0.3), 0, 4, 0.2, GOLD, Enum.Material.Metal)
		spoke.CFrame = spoke.CFrame * CFrame.Angles(0, 0, a * math.pi / 3)
	end
	for i = 0, 3 do
		add(Vector3.new(1.6, 0.6, 1), -3 + i * 2, 0.3, -1.5, Color3.fromRGB(80, 170, 80)) -- cash stacks
		add(Vector3.new(1, 0.5, 0.6), -2.6 + i * 2, 0.85, -1.5, GOLD, Enum.Material.Metal) -- gold bars
	end
end

function FurnitureModels.Build(id, cframe, parent)
	local model = Instance.new("Model")
	model.Name = id
	local base = Instance.new("Part")
	base.Name = "Base"
	base.Anchored = true
	base.CanCollide = false
	base.Transparency = 1
	base.Size = Vector3.new(8.6, 0.2, 8.6)
	base.CFrame = cframe * CFrame.new(0, 0.1, 0)
	base.Parent = model
	model.PrimaryPart = base
	local function add(size, x, y, z, color, material, extra)
		local part = Instance.new("Part")
		part.Anchored = true
		part.Size = size
		part.CFrame = cframe * CFrame.new(x, y, z)
		part.Color = color
		part.Material = material or Enum.Material.SmoothPlastic
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		if extra then
			for key, value in extra do
				part[key] = value
			end
		end
		part.Parent = model
		return part
	end
	local builder = B[id]
	if builder then
		builder(add)
	end
	model.Parent = parent
	return model
end

return FurnitureModels
