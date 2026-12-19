-- WeaponService
-- Location: ServerScriptService > Services > WeaponService (ModuleScript)
-- Weapons: the Lone Star Outfitters gun shop, giving players their weapons as Tools,
-- and checking every shot on the SERVER (fire rate, ammo, range, aim). The client only
-- says "I pulled the trigger, aiming here"; the server does the raycast and the damage.
-- Weapons only damage NPC fighters (models with a "Faction" attribute), never players.
-- Saved in data.Unlocks.Weapons = { [weaponId] = true }

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Format = require(Shared:WaitForChild("Format"))
local WeaponData = require(Shared:WaitForChild("WeaponData"))
local WeaponModels = require(Shared:WaitForChild("WeaponModels"))
local RemoteService = require(script.Parent:WaitForChild("RemoteService"))
local GameEvents = require(script.Parent:WaitForChild("GameEvents"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local EconomyService = require(script.Parent:WaitForChild("EconomyService"))
local ProgressionService = require(script.Parent:WaitForChild("ProgressionService"))
local CombatUtil = require(script.Parent:WaitForChild("CombatUtil"))

local WeaponService = {}


local state = {} -- [player] = { [weaponId] = { Ammo, LastShot, ReloadingUntil } }
local hitCallbacks = {}
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function notify(player, message)
	RemoteService:FireClient(player, "Notify", message)
end

local function getOwned(player)
	local data = DataService:GetData(player)
	if not data then
		return nil
	end
	data.Unlocks.Weapons = data.Unlocks.Weapons or {}
	return data.Unlocks.Weapons, data
end

----------------------------------------------------------------------
-- Tools
----------------------------------------------------------------------
local function buildTool(weapon)
	local tool = Instance.new("Tool")
	tool.Name = weapon.Name
	tool.ToolTip = weapon.Name
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool:SetAttribute("WeaponId", weapon.Id)
	tool:SetAttribute("Ammo", weapon.MagSize or 0)
	tool:SetAttribute("MagSize", weapon.MagSize or 0)
	local _, grip = WeaponModels.Build(weapon.Id, tool) -- detailed model (see Shared/WeaponModels)
	tool.GripPos = grip
	return tool
end

-- Puts every owned weapon in the player's backpack (called on spawn and after buying)
local function giveTools(player)
	local owned = getOwned(player)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not owned or not backpack then
		return
	end
	local has = {}
	for _, container in { backpack, player.Character } do
		if container then
			for _, item in container:GetChildren() do
				if item:IsA("Tool") and item:GetAttribute("WeaponId") then
					has[item:GetAttribute("WeaponId")] = true
				end
			end
		end
	end
	for _, weapon in WeaponData.List do
		if owned[weapon.Id] and not has[weapon.Id] then
			buildTool(weapon).Parent = backpack
		end
	end
end

local function equippedTool(player, weaponId)
	local character = player.Character
	local tool = character and character:FindFirstChildOfClass("Tool")
	if tool and tool:GetAttribute("WeaponId") == weaponId then
		return tool
	end
	return nil
end

----------------------------------------------------------------------
-- Shooting
----------------------------------------------------------------------
local function weaponState(player, weapon)
	state[player] = state[player] or {}
	local s = state[player][weapon.Id]
	if not s then
		s = { Ammo = weapon.MagSize or 0, LastShot = 0, ReloadingUntil = 0 }
		state[player][weapon.Id] = s
	end
	return s
end

local function damageTarget(player, part, damage)
	local model = part and part:FindFirstAncestorOfClass("Model")
	if not model or not model:GetAttribute("Faction") then
		return false -- only NPC fighters can be hurt
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return false
	end
	model:SetAttribute("LastAttacker", player.UserId)
	humanoid:TakeDamage(damage)
	for _, callback in hitCallbacks do
		task.spawn(callback, player, model, humanoid.Health <= 0)
	end
	return true
end

local function startReload(player, weapon, tool)
	local s = weaponState(player, weapon)
	if not weapon.MagSize or s.ReloadingUntil > os.clock() or s.Ammo == weapon.MagSize then
		return
	end
	s.ReloadingUntil = os.clock() + weapon.ReloadTime
	tool:SetAttribute("Reloading", true)
	task.delay(weapon.ReloadTime, function()
		s.Ammo = weapon.MagSize
		s.ReloadingUntil = 0
		if tool.Parent then
			tool:SetAttribute("Ammo", s.Ammo)
			tool:SetAttribute("Reloading", false)
		end
	end)
end

local function fire(player, weaponId, aimPosition)
	local weapon = typeof(weaponId) == "string" and WeaponData.Get(weaponId)
	if not weapon or typeof(aimPosition) ~= "Vector3" then
		return
	end
	local tool = equippedTool(player, weaponId)
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not tool or not head or not humanoid or humanoid.Health <= 0 then
		return
	end

	local s = weaponState(player, weapon)
	local now = os.clock()
	if now - s.LastShot < weapon.FireRate * 0.85 or s.ReloadingUntil > now then
		return -- too fast (or reloading): ignore
	end
	s.LastShot = now

	if weapon.Melee then
		-- Play the built-in "slash" swing animation (Roblox's Animate script watches for this)
		local anim = Instance.new("StringValue")
		anim.Name = "toolanim"
		anim.Value = "Slash"
		anim.Parent = tool
		game:GetService("Debris"):AddItem(anim, 1)
		-- Swing: hit the closest fighter in front of us
		local root = character:FindFirstChild("HumanoidRootPart")
		local best, bestDistance = nil, weapon.Range
		for _, model in CombatUtil.FightersFolder():GetChildren() do
			if model:IsA("Model") and model:GetAttribute("Faction") then
				local targetRoot = model:FindFirstChild("HumanoidRootPart")
				if targetRoot then
					local offset = targetRoot.Position - root.Position
					if offset.Magnitude < bestDistance and root.CFrame.LookVector:Dot(offset.Unit) > 0.3 then
						best, bestDistance = targetRoot, offset.Magnitude
					end
				end
			end
		end
		if best then
			damageTarget(player, best, weapon.Damage)
		end
		return
	end

	if s.Ammo <= 0 then
		startReload(player, weapon, tool)
		return
	end
	s.Ammo -= 1
	tool:SetAttribute("Ammo", s.Ammo)

	local origin = head.Position
	local baseDirection = (aimPosition - origin)
	if baseDirection.Magnitude < 0.1 then
		return
	end
	baseDirection = baseDirection.Unit
	rayParams.FilterDescendantsInstances = { character }
	for _ = 1, weapon.Pellets or 1 do
		local spread = math.rad(weapon.Spread or 0)
		local direction = (CFrame.lookAt(Vector3.zero, baseDirection)
			* CFrame.Angles((math.random() - 0.5) * 2 * spread, (math.random() - 0.5) * 2 * spread, 0)).LookVector
		local result = workspace:Raycast(origin, direction * weapon.Range, rayParams)
		local hitPosition = if result then result.Position else origin + direction * weapon.Range
		if result then
			damageTarget(player, result.Instance, weapon.Damage)
		end
		local muzzleAttachment = tool:FindFirstChild("Handle") and tool.Handle:FindFirstChild("Muzzle")
		local visualOrigin = if muzzleAttachment then muzzleAttachment.WorldPosition else origin
		CombatUtil.Tracer(visualOrigin, hitPosition, Color3.fromRGB(255, 230, 140))
	end
	player:SetAttribute("LastShotTime", now) -- the wanted system notices gunfire
	if s.Ammo <= 0 then
		startReload(player, weapon, tool)
	end
end

----------------------------------------------------------------------
-- Gun shop
----------------------------------------------------------------------
local function handleAction(player, action, weaponId)
	local owned, data = getOwned(player)
	if not owned then
		return false, "Your save is still loading."
	end
	if action == "List" then
		local list = {}
		for id in owned do
			table.insert(list, id)
		end
		return true, { Owned = list, Level = data.Level }
	end
	if action == "Buy" then
		local weapon = typeof(weaponId) == "string" and WeaponData.Get(weaponId)
		if not weapon then
			return false, "Unknown weapon."
		end
		if owned[weapon.Id] then
			return false, "You already own this."
		end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not root or player:GetAttribute("Interior") ~= "GunStore" then
			return false, "Visit Lone Star Outfitters in Southside Flats."
		end
		if data.Level < weapon.RequiredLevel then
			return false, string.format("%s unlocks at level %d.", weapon.Name, weapon.RequiredLevel)
		end
		if not EconomyService:RemoveCash(player, weapon.Price, "Buy weapon " .. weapon.Name) then
			return false, "You need " .. Format.Money(weapon.Price) .. " cash."
		end
		owned[weapon.Id] = true
		giveTools(player)
		ProgressionService:AddXP(player, math.clamp(math.floor(weapon.Price / 100), 10, 1500), "Buy " .. weapon.Name)
		GameEvents.Fire(player, "BuyWeapon")
		return true, "You bought the " .. weapon.Name .. "! It's in your hotbar."
	end
	return false, "Unknown action."
end

----------------------------------------------------------------------
-- Lifecycle
----------------------------------------------------------------------
function WeaponService:Init() end

function WeaponService:Start()
	-- The shop counter now lives inside the Lone Star Outfitters interior (InteriorService)
	RemoteService:SetFunction("WeaponAction", handleAction)
	RemoteService:Connect("FireWeapon", fire)
	RemoteService:Connect("ReloadWeapon", function(player, weaponId)
		local weapon = typeof(weaponId) == "string" and WeaponData.Get(weaponId)
		local tool = weapon and equippedTool(player, weaponId)
		if tool then
			startReload(player, weapon, tool)
		end
	end)

	local function onPlayer(player)
		player.CharacterAdded:Connect(function()
			state[player] = nil -- fresh magazines after respawning
			task.wait(0.5)
			giveTools(player)
		end)
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
	DataService:OnPlayerLoaded(function(player)
		giveTools(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		state[player] = nil
	end)
	print(string.format("[WeaponService] Ready: %d weapons", #WeaponData.List))
end

-- callback(attackerPlayer, targetModel, knockedOut) runs whenever a player hits an NPC fighter
-- Studio testing only (DevService): hands over a weapon for this session without saving it
function WeaponService:GiveTemporary(player, weaponId)
	local weapon = WeaponData.Get(weaponId)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if weapon and backpack then
		buildTool(weapon).Parent = backpack
		return true
	end
	return false
end

function WeaponService:OnHit(callback)
	table.insert(hitCallbacks, callback)
end

return WeaponService
