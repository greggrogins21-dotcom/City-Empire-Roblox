-- ATMController
-- Location: StarterPlayer > StarterPlayerScripts > Controllers > ATMController (ModuleScript)
-- The ATM screen. Opens when the server says so (player used an ATM prompt).
-- It only ASKS the server to deposit/withdraw; the server checks and decides.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local Format = require(Shared:WaitForChild("Format"))

local player = Players.LocalPlayer

local ATMController = {}

local AUTO_CLOSE_DISTANCE = 15 -- close the screen if the player walks away

local gui
local balanceLabel
local amountBox
local statusLabel
local busy = false
local openedAt = nil -- position where the ATM screen was opened
local latestCash, latestBank = 0, 0

local function makeButton(name, text, color, position, size, parent)
	local button = Instance.new("TextButton")
	button.Name = name
	button.Text = text
	button.Position = position
	button.Size = size
	button.BackgroundColor3 = color
	button.TextColor3 = Color3.fromRGB(255, 255, 255)
	button.Font = Enum.Font.GothamBold
	button.TextScaled = true
	button.AutoButtonColor = true
	button.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = button

	local textLimit = Instance.new("UITextSizeConstraint")
	textLimit.MaxTextSize = 22
	textLimit.Parent = button
	return button
end

local function makeText(name, text, position, size, parent)
	local label = Instance.new("TextLabel")
	label.Name = name
	label.Text = text
	label.Position = position
	label.Size = size
	label.BackgroundTransparency = 1
	label.TextColor3 = Color3.fromRGB(255, 255, 255)
	label.Font = Enum.Font.Gotham
	label.TextScaled = true
	label.Parent = parent

	local textLimit = Instance.new("UITextSizeConstraint")
	textLimit.MaxTextSize = 22
	textLimit.Parent = label
	return label
end

local function refreshBalance()
	if balanceLabel then
		balanceLabel.Text = "Cash: " .. Format.Money(latestCash) .. "   |   Bank: " .. Format.Money(latestBank)
	end
end

local function setStatus(text, isError)
	statusLabel.Text = text
	statusLabel.TextColor3 = if isError then Color3.fromRGB(255, 120, 120) else Color3.fromRGB(120, 255, 140)
end

function ATMController:Close()
	gui.Enabled = false
	openedAt = nil
end

function ATMController:Open()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	openedAt = if root then root.Position else nil
	amountBox.Text = ""
	setStatus("", false)
	refreshBalance()
	gui.Enabled = true
end

-- Sends a Deposit or Withdraw request to the server
function ATMController:Request(action)
	if busy then
		return
	end
	local cleaned = amountBox.Text:gsub("[%$,%s]", "")
	local amount = tonumber(cleaned)
	if not amount or amount <= 0 then
		setStatus("Type an amount first.", true)
		return
	end

	busy = true
	setStatus("Processing...", false)
	local ok, success, message = pcall(function()
		return Remotes.GetFunction("BankTransaction"):InvokeServer(action, math.floor(amount))
	end)
	busy = false

	if not ok then
		setStatus("The bank is busy. Try again.", true)
	elseif success then
		setStatus(message or "Done!", false)
		amountBox.Text = ""
	else
		setStatus(message or "Transaction failed.", true)
	end
end

function ATMController:Init()
	gui = Instance.new("ScreenGui")
	gui.Name = "ATMGui"
	gui.ResetOnSpawn = false
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")

	local window = Instance.new("Frame")
	window.Name = "Window"
	window.AnchorPoint = Vector2.new(0.5, 0.5)
	window.Position = UDim2.fromScale(0.5, 0.5)
	window.Size = UDim2.fromOffset(360, 250)
	window.BackgroundColor3 = Color3.fromRGB(25, 30, 40)
	window.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = window

	-- Shrinks the window on small (phone) screens
	local sizeLimit = Instance.new("UISizeConstraint")
	sizeLimit.MaxSize = Vector2.new(360, 250)
	sizeLimit.Parent = window

	local title = makeText("Title", "City Bank ATM", UDim2.fromOffset(16, 10), UDim2.new(1, -60, 0, 30), window)
	title.Font = Enum.Font.GothamBold
	title.TextXAlignment = Enum.TextXAlignment.Left

	local closeButton = makeButton("Close", "X", Color3.fromRGB(170, 50, 50), UDim2.new(1, -44, 0, 10), UDim2.fromOffset(32, 32), window)

	balanceLabel = makeText("Balance", "", UDim2.fromOffset(16, 48), UDim2.new(1, -32, 0, 24), window)
	balanceLabel.TextColor3 = Color3.fromRGB(200, 205, 215)

	amountBox = Instance.new("TextBox")
	amountBox.Name = "Amount"
	amountBox.PlaceholderText = "Amount (e.g. 100)"
	amountBox.Text = ""
	amountBox.ClearTextOnFocus = false
	amountBox.Position = UDim2.fromOffset(16, 84)
	amountBox.Size = UDim2.new(1, -32, 0, 44)
	amountBox.BackgroundColor3 = Color3.fromRGB(45, 52, 66)
	amountBox.TextColor3 = Color3.fromRGB(255, 255, 255)
	amountBox.PlaceholderColor3 = Color3.fromRGB(140, 145, 155)
	amountBox.Font = Enum.Font.Gotham
	amountBox.TextScaled = true
	amountBox.Parent = window
	local boxCorner = Instance.new("UICorner")
	boxCorner.CornerRadius = UDim.new(0, 8)
	boxCorner.Parent = amountBox
	local boxPadding = Instance.new("UIPadding")
	boxPadding.PaddingLeft = UDim.new(0, 10)
	boxPadding.PaddingTop = UDim.new(0, 8)
	boxPadding.PaddingBottom = UDim.new(0, 8)
	boxPadding.Parent = amountBox

	local depositButton = makeButton("Deposit", "Deposit", Color3.fromRGB(40, 140, 80), UDim2.fromOffset(16, 140), UDim2.new(0.5, -22, 0, 46), window)
	local withdrawButton = makeButton("Withdraw", "Withdraw", Color3.fromRGB(50, 100, 180), UDim2.new(0.5, 6, 0, 140), UDim2.new(0.5, -22, 0, 46), window)

	statusLabel = makeText("Status", "", UDim2.fromOffset(16, 198), UDim2.new(1, -32, 0, 30), window)

	closeButton.Activated:Connect(function()
		self:Close()
	end)
	depositButton.Activated:Connect(function()
		self:Request("Deposit")
	end)
	withdrawButton.Activated:Connect(function()
		self:Request("Withdraw")
	end)
end

function ATMController:Start()
	Remotes.GetEvent("OpenATM").OnClientEvent:Connect(function()
		self:Open()
	end)

	Remotes.GetEvent("MoneyChanged").OnClientEvent:Connect(function(cash, bank)
		if typeof(cash) == "number" and typeof(bank) == "number" then
			latestCash, latestBank = cash, bank
			refreshBalance()
		end
	end)

	-- Auto-close the ATM screen if the player walks away
	task.spawn(function()
		while true do
			task.wait(0.5)
			if gui.Enabled and openedAt then
				local character = player.Character
				local root = character and character:FindFirstChild("HumanoidRootPart")
				if not root or (root.Position - openedAt).Magnitude > AUTO_CLOSE_DISTANCE then
					self:Close()
				end
			end
		end
	end)
end

return ATMController
