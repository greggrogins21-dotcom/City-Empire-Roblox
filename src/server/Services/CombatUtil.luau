-- CombatUtil
-- Location: ServerScriptService > Services > CombatUtil (ModuleScript, a helper, NOT a service)
-- Shared fighting code for the server: building NPC fighters, line-of-sight checks,
-- NPCs shooting at players, and showing bullet tracers to everyone.
-- Used by WeaponService, CrewService and WantedService.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Outfits = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Outfits"))
local RemoteService = require(script.Parent:WaitForChild("RemoteService"))

local CombatUtil = {}

local fightersFolder

-- Every NPC fighter (crew, police) lives in workspace.Fighters
function CombatUtil.FightersFolder()
	if not fightersFolder then
		fightersFolder = workspace:FindFirstChild("Fighters") or Instance.new("Folder")
		fightersFolder.Name = "Fighters"
		fightersFolder.Parent = workspace
	end
	return fightersFolder
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

-- Builds an R15 fighter. look = { Skin, Shirt, Pants, Outfit }. Returns model, humanoid, root (or nil).
function CombatUtil.MakeFighter(name, look, health)
	local description = Instance.new("HumanoidDescription")
	description.HeadColor = look.Skin
	description.LeftArmColor = look.Skin
	description.RightArmColor = look.Skin
	description.TorsoColor = look.Shirt
	description.LeftLegColor = look.Pants
	description.RightLegColor = look.Pants
	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescription(description, Enum.HumanoidRigType.R15)
	end)
	if not ok or not model then
		return nil
	end
	model.Name = name
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	humanoid.MaxHealth = health
	humanoid.Health = health
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
	humanoid.HealthDisplayDistance = 40
	humanoid.NameDisplayDistance = 40
	humanoid.BreakJointsOnDeath = false -- no falling apart: they just get knocked out
	Outfits.Apply(model, look.Outfit)
	return model, humanoid, root
end

-- Is there a clear line from 'from' to 'to'? (ignores the listed models)
function CombatUtil.HasLineOfSight(from, to, ignore)
	rayParams.FilterDescendantsInstances = ignore
	local result = workspace:Raycast(from, to - from, rayParams)
	return result == nil
end

-- Tell every player to draw a bullet tracer
function CombatUtil.Tracer(origin, hitPosition, color)
	RemoteService:FireAllClients("ShotFx", origin, hitPosition, color)
end

-- An NPC shoots at a player's character. accuracy 0..1 = chance to hit.
function CombatUtil.NpcShoot(shooterModel, targetCharacter, damage, accuracy, color)
	local head = shooterModel:FindFirstChild("Head")
	local targetRoot = targetCharacter:FindFirstChild("HumanoidRootPart")
	local targetHumanoid = targetCharacter:FindFirstChildOfClass("Humanoid")
	if not head or not targetRoot or not targetHumanoid or targetHumanoid.Health <= 0 then
		return
	end
	local origin = head.Position
	local aim = targetRoot.Position
	local hit = math.random() < accuracy
	if not hit then
		aim += Vector3.new(math.random(-6, 6), math.random(-2, 3), math.random(-6, 6))
	end
	rayParams.FilterDescendantsInstances = { shooterModel }
	local direction = (aim - origin).Unit * ((aim - origin).Magnitude + 5)
	local result = workspace:Raycast(origin, direction, rayParams)
	local hitPosition = if result then result.Position else origin + direction
	if result and result.Instance:IsDescendantOf(targetCharacter) then
		targetHumanoid:TakeDamage(damage)
	end
	CombatUtil.Tracer(origin, hitPosition, color)
end

-- The player character a part belongs to (or nil)
function CombatUtil.PlayerFromPart(part)
	local model = part and part:FindFirstAncestorOfClass("Model")
	return model and Players:GetPlayerFromCharacter(model)
end

return CombatUtil
