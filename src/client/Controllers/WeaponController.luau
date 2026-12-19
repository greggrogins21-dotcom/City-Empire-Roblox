-- WeaponController
-- Location: StarterPlayer > StarterPlayerScripts > Controllers > WeaponController (ModuleScript)
-- Using weapons: click/tap to fire where you aim (hold for automatic weapons), R to reload,
-- an ammo counter, bullet tracers, and the Lone Star Outfitters shop menu.
-- The client only ASKS to fire; the server checks everything and deals the damage.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local Format = require(Shared:WaitForChild("Format"))
local UIKit = require(Shared:WaitForChild("UIKit"))
local WeaponData = require(Shared:WaitForChild("WeaponData"))

local player = Players.LocalPlayer
local mouse = player:GetMouse()

local WeaponController = {}

local RED = Color3.fromRGB(190, 60, 60)

local gui
local ammoLabel
local panel
local currentTool = nil
local firing = false

local function ask(action, weaponId)
	local ok, success, result = pcall(function()
		return Remotes.GetFunction("WeaponAction"):InvokeServer(action, weaponId)
	end)
	if not ok then
		return false, "Couldn't reach the server."
	end
	return success, result
end

local function refreshShop()
	local ok, info = ask("List")
	if not ok or typeof(info) ~= "table" then
		panel:SetStatus("Couldn't load the shop.")
		return
	end
	local owned = {}
	for _, id in info.Owned do
		owned[id] = true
	end
	panel:Clear()
	for _, weapon in WeaponData.List do
		local subtitle = if weapon.Melee
			then string.format("Melee  |  Damage %d  |  Level %d", weapon.Damage, weapon.RequiredLevel)
			else string.format("Damage %d%s  |  Mag %d  |  Level %d", weapon.Damage, if weapon.Pellets then " x" .. weapon.Pellets else "", weapon.MagSize, weapon.RequiredLevel)
		if owned[weapon.Id] then
			panel:AddRow(weapon.Name, subtitle, "OWNED", RED, nil)
		elseif info.Level < weapon.RequiredLevel then
			panel:AddRow(weapon.Name, subtitle, "LV " .. weapon.RequiredLevel, RED, nil)
		else
			panel:AddRow(weapon.Name, subtitle, Format.Money(weapon.Price), RED, function()
				local success, message = ask("Buy", weapon.Id)
				refreshShop()
				panel:SetStatus(message)
			end)
		end
	end
end

local function updateAmmo()
	local tool = currentTool
	local weapon = tool and WeaponData.Get(tool:GetAttribute("WeaponId"))
	if not weapon then
		ammoLabel.Visible = false
		return
	end
	ammoLabel.Visible = true
	if weapon.Melee then
		ammoLabel.Text = weapon.Name
	elseif tool:GetAttribute("Reloading") then
		ammoLabel.Text = weapon.Name .. "   RELOADING..."
	else
		ammoLabel.Text = string.format("%s   %d / %d", weapon.Name, tool:GetAttribute("Ammo") or 0, weapon.MagSize)
	end
end

local function shoot(tool)
	local weaponId = tool:GetAttribute("WeaponId")
	Remotes.GetEvent("FireWeapon"):FireServer(weaponId, mouse.Hit.Position)
end

local function onEquipped(tool)
	currentTool = tool
	updateAmmo()
	tool:GetAttributeChangedSignal("Ammo"):Connect(updateAmmo)
	tool:GetAttributeChangedSignal("Reloading"):Connect(updateAmmo)
end

local function hookTool(tool)
	if not tool:IsA("Tool") or not tool:GetAttribute("WeaponId") or tool:GetAttribute("Hooked") then
		return
	end
	tool:SetAttribute("Hooked", true)
	local weapon = WeaponData.Get(tool:GetAttribute("WeaponId"))
	tool.Equipped:Connect(function()
		onEquipped(tool)
	end)
	tool.Unequipped:Connect(function()
		firing = false
		if currentTool == tool then
			currentTool = nil
			updateAmmo()
		end
	end)
	tool.Activated:Connect(function()
		if not weapon.Auto then
			shoot(tool)
			return
		end
		firing = true
		task.spawn(function()
			while firing and currentTool == tool do
				shoot(tool)
				task.wait(weapon.FireRate)
			end
		end)
	end)
	tool.Deactivated:Connect(function()
		firing = false
	end)
end

-- A quick glowing line from the gun to where the bullet landed
local function drawTracer(origin, hitPosition, color)
	local length = (hitPosition - origin).Magnitude
	if length < 0.5 or length > 800 then
		return
	end
	local beam = Instance.new("Part")
	beam.Anchored = true
	beam.CanCollide = false
	beam.CanQuery = false
	beam.CanTouch = false
	beam.Material = Enum.Material.Neon
	beam.Color = color or Color3.fromRGB(255, 230, 140)
	beam.Size = Vector3.new(0.12, 0.12, length)
	beam.CFrame = CFrame.lookAt((origin + hitPosition) / 2, hitPosition)
	beam.Transparency = 0.2
	beam.Parent = workspace
	Debris:AddItem(beam, 0.06)

	-- Muzzle flash (a quick glowing ball + light) and a spark where the bullet lands
	local function burst(position, size, flashColor, withLight)
		local ball = Instance.new("Part")
		ball.Shape = Enum.PartType.Ball
		ball.Anchored = true
		ball.CanCollide = false
		ball.CanQuery = false
		ball.CanTouch = false
		ball.Material = Enum.Material.Neon
		ball.Color = flashColor
		ball.Size = Vector3.new(size, size, size)
		ball.Position = position
		ball.Transparency = 0.15
		if withLight then
			local light = Instance.new("PointLight")
			light.Color = flashColor
			light.Range = 10
			light.Brightness = 3
			light.Parent = ball
		end
		ball.Parent = workspace
		Debris:AddItem(ball, 0.05)
	end
	burst(origin, 0.55, Color3.fromRGB(255, 200, 90), true)
	burst(hitPosition, 0.35, Color3.fromRGB(255, 240, 200), false)
end

function WeaponController:Init()
	gui = UIKit.ScreenGui("WeaponGui")
	ammoLabel = Instance.new("TextLabel")
	ammoLabel.AnchorPoint = Vector2.new(0.5, 1)
	ammoLabel.Position = UDim2.new(0.5, 0, 1, -90)
	ammoLabel.Size = UDim2.fromOffset(320, 30)
	ammoLabel.BackgroundColor3 = Color3.fromRGB(20, 20, 26)
	ammoLabel.BackgroundTransparency = 0.3
	ammoLabel.TextColor3 = Color3.fromRGB(255, 230, 150)
	ammoLabel.Font = Enum.Font.GothamBold
	ammoLabel.TextScaled = true
	ammoLabel.Visible = false
	ammoLabel.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = ammoLabel
	panel = UIKit.Panel(gui, Color3.fromRGB(255, 140, 110))
end

function WeaponController:Start()
	local function watch(container)
		for _, item in container:GetChildren() do
			hookTool(item)
		end
		container.ChildAdded:Connect(hookTool)
	end
	watch(player:WaitForChild("Backpack"))
	player.CharacterAdded:Connect(function(character)
		watch(player:WaitForChild("Backpack"))
		watch(character)
	end)
	if player.Character then
		watch(player.Character)
	end

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.R and currentTool then
			Remotes.GetEvent("ReloadWeapon"):FireServer(currentTool:GetAttribute("WeaponId"))
		end
	end)

	Remotes.GetEvent("ShotFx").OnClientEvent:Connect(drawTracer)
	Remotes.GetEvent("OpenGunShop").OnClientEvent:Connect(function()
		panel:Open("LONE STAR OUTFITTERS")
		refreshShop()
	end)
end

return WeaponController
