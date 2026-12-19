-- PedestrianController
-- Location: StarterPlayer > StarterPlayerScripts > Controllers > PedestrianController (ModuleScript)
-- Makes the city feel alive: people walk laps around the sidewalks near you.
-- They only exist on YOUR screen (each player sees their own), they don't collide with
-- anything, and walkers far away are recycled near you, so it stays fast on phones.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local CityLayout = require(Shared:WaitForChild("CityLayout"))

local player = Players.LocalPlayer

local PedestrianController = {}

local WALK_ANIMATION_ID = "rbxassetid://507777826" -- Roblox's built-in R15 walk animation
local PATH_HALF = Config.Map.BlockSize / 2 - Config.Map.SidewalkWidth / 2 -- middle of the sidewalk
local MAX_SPAWNS_PER_TICK = 3

local rigFolder
local walkerFolder
local walkAnimation
local walkers = {}
local maxCount = Config.Pedestrians.MaxCount
local random = Random.new()

-- Position (relative to the block center) and walking direction at distance t around the block
local function pathPoint(halfSize, t)
	local lap = 8 * halfSize
	t = t % lap
	local side = math.floor(t / (2 * halfSize))
	local s = t - side * 2 * halfSize
	if side == 0 then
		return Vector3.new(-halfSize + s, 0, -halfSize), Vector3.new(1, 0, 0)
	elseif side == 1 then
		return Vector3.new(halfSize, 0, -halfSize + s), Vector3.new(0, 0, 1)
	elseif side == 2 then
		return Vector3.new(halfSize - s, 0, halfSize), Vector3.new(-1, 0, 0)
	end
	return Vector3.new(-halfSize, 0, halfSize - s), Vector3.new(0, 0, -1)
end

local function removeWalker(index)
	local walker = walkers[index]
	walker.Model:Destroy()
	table.remove(walkers, index)
end

-- Creates one walker on a random block near 'nearPosition'
local function spawnWalker(nearPosition)
	local templates = rigFolder:GetChildren()
	if #templates == 0 then
		return
	end

	local radius = Config.Map.GridRadius
	local centerI, centerJ = CityLayout.GetBlockAt(nearPosition)
	local i = math.clamp(centerI + random:NextInteger(-1, 1), -radius, radius)
	local j = math.clamp(centerJ + random:NextInteger(-1, 1), -radius, radius)
	if not CityLayout.IsWalkable(i, j) then
		return -- nobody walks on the river
	end

	local model = templates[random:NextInteger(1, #templates)]:Clone()
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.CanCollide = false
			descendant.CanQuery = false
			descendant.CanTouch = false
			descendant.Massless = true
		end
	end

	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root then
		model:Destroy()
		return
	end
	root.Anchored = true
	humanoid.EvaluateStateMachine = false -- we move them ourselves; saves work every frame
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff

	local halfSize = PATH_HALF + random:NextNumber(-1.2, 1.2)
	local walker = {
		Model = model,
		Root = root,
		Center = CityLayout.GetBlockCenter(i, j),
		HalfSize = halfSize,
		T = random:NextNumber(0, 8 * halfSize),
		Direction = if random:NextInteger(0, 1) == 0 then -1 else 1,
		Speed = random:NextNumber(4.5, 7),
		Height = CityLayout.GroundTop + humanoid.HipHeight + root.Size.Y / 2,
	}
	model.Parent = walkerFolder

	local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animator.Parent = humanoid
	local ok, track = pcall(function()
		return animator:LoadAnimation(walkAnimation)
	end)
	if ok and track then
		track.Looped = true
		track:Play()
		track:AdjustSpeed(walker.Speed / 9)
	end

	table.insert(walkers, walker)
end

function PedestrianController:Init()
	walkerFolder = Instance.new("Folder")
	walkerFolder.Name = "MyPedestrians"
	walkerFolder.Parent = workspace

	walkAnimation = Instance.new("Animation")
	walkAnimation.AnimationId = WALK_ANIMATION_ID

	-- Fewer walkers on phones and tablets
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		maxCount = Config.Pedestrians.MobileMaxCount
	end
end

function PedestrianController:Start()
	-- Move every walker a little each frame
	RunService.Heartbeat:Connect(function(deltaTime)
		for _, walker in walkers do
			walker.T += walker.Direction * walker.Speed * deltaTime
			local offset, forward = pathPoint(walker.HalfSize, walker.T)
			if walker.Direction < 0 then
				forward = -forward
			end
			local position = walker.Center + offset + Vector3.new(0, walker.Height, 0)
			walker.Root.CFrame = CFrame.lookAt(position, position + forward)
		end
	end)

	-- Every so often: remove far-away walkers and add new ones near the player
	task.spawn(function()
		rigFolder = ReplicatedStorage:WaitForChild("PedestrianRigs")
		while true do
			task.wait(1)
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if root then
				for index = #walkers, 1, -1 do
					local walker = walkers[index]
					if (walker.Root.Position - root.Position).Magnitude > Config.Pedestrians.DespawnDistance then
						removeWalker(index)
					end
				end
				local spawned = 0
				while #walkers < maxCount and spawned < MAX_SPAWNS_PER_TICK do
					local before = #walkers
					spawnWalker(root.Position)
					if #walkers == before then
						break -- no looks ready yet
					end
					spawned += 1
				end
			end
		end
	end)
end

return PedestrianController
