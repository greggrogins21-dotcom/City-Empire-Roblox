-- PropertyService
-- Location: ServerScriptService > Services > PropertyService (ModuleScript)
-- City properties: buy real stores in every neighborhood (PropertyData). Each store gets a
-- "FOR SALE" sign by its front door. Owned stores fill their own till over time (even while
-- you're offline, up to PropertyData.TillHours), and you collect in person at the sign.
-- Everything is checked here: distance to the sign, level, price and cash.
-- Saved in data.Properties = { [propertyId] = { Level = n, Last = os.time() of last collect } }

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Format = require(Shared:WaitForChild("Format"))
local PropertyData = require(Shared:WaitForChild("PropertyData"))
local RemoteService = require(script.Parent:WaitForChild("RemoteService"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local EconomyService = require(script.Parent:WaitForChild("EconomyService"))
local ProgressionService = require(script.Parent:WaitForChild("ProgressionService"))
local GameEvents = require(script.Parent:WaitForChild("GameEvents"))

local PropertyService = {}

local USE_DISTANCE = 18
local signs = {} -- [propertyId] = sign part
local lastAction = {} -- [player] = os.clock()

local function notify(player, message)
	RemoteService:FireClient(player, "Notify", message)
end

local function propertiesOf(player)
	local data = DataService:GetData(player)
	if not data then
		return nil
	end
	data.Properties = data.Properties or {}
	return data.Properties, data
end

local function tillOf(property, entry)
	local seconds = math.clamp(os.time() - (entry.Last or os.time()), 0, PropertyData.TillHours * 3600)
	return math.floor(PropertyData.IncomeAt(property, entry.Level or 1) * seconds)
end

local function isNear(player, id)
	local sign = signs[id]
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return sign ~= nil and root ~= nil and (root.Position - sign.Position).Magnitude <= USE_DISTANCE
end

----------------------------------------------------------------------
-- Signs next to each store's front door
----------------------------------------------------------------------
local function buildSign(folder, property, door)
	local out = Vector3.new(door:GetAttribute("OutX") or 0, 0, door:GetAttribute("OutZ") or 1)
	if out.Magnitude < 0.5 then
		out = Vector3.new(0, 0, 1)
	end
	out = out.Unit
	local side = Vector3.new(-out.Z, 0, out.X)
	local ground = Vector3.new(door.Position.X, door.Position.Y - door.Size.Y / 2, door.Position.Z)
	local base = ground + out * 7.5 + side * 3.5
	local look = CFrame.lookAt(base, base + out)

	local function part(name, size, cframe, color, material)
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.Size = size
		p.CFrame = cframe
		p.Color = color
		p.Material = material or Enum.Material.SmoothPlastic
		p.Parent = folder
		return p
	end
	part("SignPost", Vector3.new(0.4, 6, 0.4), look * CFrame.new(-1.8, 3, 0), Color3.fromRGB(240, 240, 240), Enum.Material.Wood)
	part("SignPost", Vector3.new(0.4, 6, 0.4), look * CFrame.new(1.8, 3, 0), Color3.fromRGB(240, 240, 240), Enum.Material.Wood)
	local board = part("PropertySign", Vector3.new(4.6, 2.8, 0.3), look * CFrame.new(0, 4.6, 0), Color3.fromRGB(200, 40, 40))
	board:SetAttribute("PropertyId", property.Id)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "SignText"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.Parent = board
	local text = Instance.new("TextLabel")
	text.Name = "Text"
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Text = "FOR SALE\n" .. Format.Money(property.Price)
	text.TextColor3 = Color3.fromRGB(255, 255, 255)
	text.Font = Enum.Font.GothamBlack
	text.TextScaled = true
	text.Parent = gui
	-- The back of the sign faces the street too, so make it readable both ways
	local back = gui:Clone()
	back.Face = Enum.NormalId.Back
	back.Parent = board

	local tag = Instance.new("BillboardGui")
	tag.Name = "PropertyTag"
	tag.Size = UDim2.fromOffset(240, 46)
	tag.StudsOffset = Vector3.new(0, 3.4, 0)
	tag.MaxDistance = 90
	tag.Parent = board
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextStrokeTransparency = 0.3
	label.TextColor3 = Color3.fromRGB(255, 220, 120)
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.Text = string.format("%s\nearns %s/sec", property.ShownAs or property.Store, Format.Rate(property.Income))
	label.Parent = tag

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "View Property"
	prompt.ObjectText = property.ShownAs or property.Store
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.R
	prompt.Parent = board
	prompt.Triggered:Connect(function(player)
		RemoteService:FireClient(player, "OpenProperty", property.Id)
	end)
	signs[property.Id] = board
end

local function findDoors()
	local doors = {}
	for _, name in { "Map", "Landmarks" } do
		local root = workspace:FindFirstChild(name)
		if root then
			for _, part in root:GetDescendants() do
				if part:IsA("BasePart") and part.Name == "Door" then
					local storeName = part:GetAttribute("StoreName")
					if storeName and not doors[storeName] then
						doors[storeName] = part
					end
				end
			end
		end
	end
	return doors
end

----------------------------------------------------------------------
-- Actions
----------------------------------------------------------------------
local function listFor(player)
	local owned, data = propertiesOf(player)
	if not owned then
		return nil
	end
	local result = { Level = data.Level, Owned = {}, OnMap = {}, Names = {} }
	for _, property in PropertyData.List do
		local entry = owned[property.Id]
		if entry then
			result.Owned[property.Id] = { Level = entry.Level or 1, Till = tillOf(property, entry) }
		end
		result.OnMap[property.Id] = signs[property.Id] ~= nil
		result.Names[property.Id] = property.ShownAs or property.Store
	end
	return result
end

local function handle(player, action, id)
	local owned, data = propertiesOf(player)
	if not owned then
		return false, "Your save is still loading."
	end
	if action == "List" then
		return true, listFor(player)
	end
	if action == "Locations" then
		local locations = {}
		for _, property in PropertyData.List do
			local sign = signs[property.Id]
			if sign and sign.Parent then
				table.insert(locations, {
					Name = property.ShownAs or property.Store,
					Position = sign.Position,
					Owned = owned[property.Id] ~= nil,
				})
			end
		end
		return true, locations
	end
	local now = os.clock()
	if lastAction[player] and now - lastAction[player] < 0.5 then
		return false, "Slow down a little."
	end
	lastAction[player] = now
	local property = PropertyData.Get(id)
	if not property then
		return false, "Unknown property."
	end
	local storeName = property.ShownAs or property.Store
	if not isNear(player, property.Id) then
		return false, "Go to the " .. storeName .. " sign (" .. property.District .. ") to do that."
	end
	local entry = owned[property.Id]
	if action == "Buy" then
		if entry then
			return false, "You already own this."
		end
		if data.Level < property.RequiredLevel then
			return false, string.format("%s needs level %d.", storeName, property.RequiredLevel)
		end
		if not EconomyService:RemoveCash(player, property.Price, "Property: " .. storeName) then
			return false, "You need " .. Format.Money(property.Price) .. " cash. (The bank won't front you this one.)"
		end
		owned[property.Id] = { Level = 1, Last = os.time() }
		ProgressionService:AddXP(player, math.clamp(math.floor(property.Price / 100), 50, 3000), "Bought " .. storeName)
		GameEvents.Fire(player, "BuyProperty")
		GameEvents.Fire(player, "BuyProperty_" .. (string.gsub(property.District, " ", "")))
		return true, "You own " .. storeName .. "! It earns " .. Format.Money(property.Income) .. "/sec. Come back to collect."
	elseif action == "Collect" then
		if not entry then
			return false, "You don't own this."
		end
		local amount = tillOf(property, entry)
		if amount <= 0 then
			return false, "The till is empty. Give it some time."
		end
		if EconomyService:AddCash(player, amount, "Property income") then
			entry.Last = os.time()
			GameEvents.Fire(player, "CollectProperty", amount)
			GameEvents.Fire(player, "Collect", amount)
			return true, "Collected " .. Format.Money(amount) .. " from " .. storeName .. "!"
		end
		return false, "Couldn't collect right now."
	elseif action == "Upgrade" then
		if not entry then
			return false, "You don't own this."
		end
		local level = entry.Level or 1
		if level >= PropertyData.MaxLevel then
			return false, "Already max level."
		end
		local cost = PropertyData.UpgradeCost(property, level)
		local amount = tillOf(property, entry)
		local paid, reason = EconomyService:ExchangeCash(player, cost, amount, "Upgrade " .. storeName, "property_upgrade")
		if not paid then
			if reason == "balance_limit" then
				return false, "Make room in your wallet for the property income before upgrading."
			end
			return false, "You need " .. Format.Money(cost) .. "."
		end
		entry.Last = os.time()
		entry.Level = level + 1
		ProgressionService:AddXP(player, math.clamp(math.floor(cost / 120), 30, 2500), "Upgraded " .. storeName)
		GameEvents.Fire(player, "UpgradeProperty")
		return true, string.format("%s upgraded to level %d (%s/sec)!", storeName, level + 1, Format.Money(PropertyData.IncomeAt(property, level + 1)))
	end
	return false, "Unknown action."
end

----------------------------------------------------------------------
function PropertyService:Init() end

function PropertyService:Start()
	local folder = Instance.new("Folder")
	folder.Name = "PropertySigns"
	folder.Parent = workspace
	local doors = findDoors()
	local placed, missing = 0, {}
	local used = {}
	for _, property in PropertyData.List do
		used[property.Store] = true
	end
	for _, property in PropertyData.List do
		local door = doors[property.Store]
		if not door then
			-- Backup stores in the same neighborhood when the city didn't build this one today
			for _, alt in property.Alt or {} do
				if doors[alt] and not used[alt] then
					door = doors[alt]
					used[alt] = true
					property.ShownAs = alt
					break
				end
			end
		end
		if door then
			buildSign(folder, property, door)
			placed += 1
		else
			table.insert(missing, property.Store)
		end
	end
	RemoteService:SetFunction("PropertyAction", handle)
	Players.PlayerRemoving:Connect(function(player)
		lastAction[player] = nil
	end)
	print(string.format("[PropertyService] Ready: %d properties for sale around the city%s", placed, if #missing > 0 then " (not on map: " .. table.concat(missing, ", ") .. ")" else ""))
end

-- Total income per second of a player's properties (for other systems)
function PropertyService:GetIncome(player)
	local owned = propertiesOf(player)
	local total = 0
	for id, entry in owned or {} do
		local property = PropertyData.Get(id)
		if property then
			total += PropertyData.IncomeAt(property, entry.Level or 1)
		end
	end
	return total
end

return PropertyService
