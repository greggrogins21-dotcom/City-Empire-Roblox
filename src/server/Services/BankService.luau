-- BankService
-- Location: ServerScriptService > Services > BankService (ModuleScript)
-- Builds the ATMs in the world and handles deposit / withdraw requests.
-- The server checks the player is really standing at an ATM before doing anything.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local RemoteService = require(script.Parent:WaitForChild("RemoteService"))
local EconomyService = require(script.Parent:WaitForChild("EconomyService"))
local GameEvents = require(script.Parent:WaitForChild("GameEvents"))

local BankService = {}

local ATM_TAG = "ATM"

-- Builds one ATM model standing on the ground at 'position'
local function buildATM(position)
	local atm = Instance.new("Model")
	atm.Name = "ATM"

	local body = Instance.new("Part")
	body.Name = "Body"
	body.Size = Vector3.new(4, 7, 2)
	body.Anchored = true
	body.Color = Color3.fromRGB(35, 55, 90)
	body.Material = Enum.Material.Metal
	body.CFrame = CFrame.new(position + Vector3.new(0, 3.5, 0))
	body.Parent = atm

	local screen = Instance.new("Part")
	screen.Name = "Screen"
	screen.Size = Vector3.new(3, 2, 0.2)
	screen.Anchored = true
	screen.CanCollide = false
	screen.Color = Color3.fromRGB(80, 200, 255)
	screen.Material = Enum.Material.Neon
	screen.CFrame = body.CFrame * CFrame.new(0, 1.3, -1.05)
	screen.Parent = atm

	local sign = Instance.new("BillboardGui")
	sign.Size = UDim2.fromOffset(120, 40)
	sign.StudsOffset = Vector3.new(0, 5, 0)
	sign.MaxDistance = 80
	sign.Parent = body

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = "ATM"
	label.TextColor3 = Color3.fromRGB(120, 255, 140)
	label.TextStrokeTransparency = 0.3
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.Parent = sign

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Use ATM"
	prompt.ObjectText = "City Bank"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.Parent = body

	atm.PrimaryPart = body
	CollectionService:AddTag(atm, ATM_TAG)
	return atm, prompt
end

-- Server-side check: is this player's character actually standing near an ATM?
local function canBank(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 or humanoid.SeatPart then
		return false
	end
	if player:GetAttribute("Interior") == "Bank" then
		for _, teller in CollectionService:GetTagged(Config.Bank.TellerTag) do
			if teller:IsA("BasePart") and teller:IsDescendantOf(workspace)
				and (teller.Position - root.Position).Magnitude <= Config.Bank.TellerUseDistance
			then
				return true
			end
		end
		return false
	end
	for _, atm in CollectionService:GetTagged(ATM_TAG) do
		if atm:IsA("Model") and atm.PrimaryPart then
			local distance = (atm.PrimaryPart.Position - root.Position).Magnitude
			if distance <= Config.Bank.ATMUseDistance then
				return true
			end
		end
	end
	return false
end

----------------------------------------------------------------------
-- Lifecycle (called by ServerMain)
----------------------------------------------------------------------
function BankService:Init() end

function BankService:Start()
	local folder = workspace:FindFirstChild("ATMs")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "ATMs"
		folder.Parent = workspace
	end

	for _, position in Config.Bank.ATMPositions do
		local atm, prompt = buildATM(position)
		atm.Parent = folder
		prompt.Triggered:Connect(function(player)
			RemoteService:FireClient(player, "OpenATM")
		end)
	end

	-- Client asks to deposit or withdraw. Everything is checked here on the server.
	RemoteService:SetFunction("BankTransaction", function(player, action, amount)
		-- At an ATM, or at a teller window inside the bank
		if not canBank(player) then
			return false, "You need to be standing at an ATM or a bank teller."
		end
		if action == "Deposit" then
			local ok, result = EconomyService:Deposit(player, amount)
			if ok then
				GameEvents.Fire(player, "Deposit")
			end
			return ok, result
		elseif action == "Withdraw" then
			return EconomyService:Withdraw(player, amount)
		end
		return false, "Unknown action."
	end)

	print("[BankService] Ready: " .. #Config.Bank.ATMPositions .. " ATM(s) built")
end

return BankService
