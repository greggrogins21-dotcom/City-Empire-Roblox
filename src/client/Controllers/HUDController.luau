-- HUDController
-- Location: StarterPlayer > StarterPlayerScripts > Controllers > HUDController (ModuleScript)
-- Shows Cash, Bank, Level and an XP bar on the left side of the screen
-- (kept away from the chat window, top-left, and phone joystick, bottom-left).
-- It only DISPLAYS what the server sends; it never decides money or XP.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local Format = require(Shared:WaitForChild("Format"))

local player = Players.LocalPlayer

local HUDController = {}

local CASH_COLOR = Color3.fromRGB(120, 255, 140)
local GAIN_COLOR = Color3.fromRGB(255, 255, 255)
local LOSS_COLOR = Color3.fromRGB(255, 110, 110)
local XP_COLOR = Color3.fromRGB(110, 170, 255)

local cashLabel
local bankLabel
local levelLabel
local xpFill
local currentCash = nil

local function makeLabel(name, parent, position, size, color)
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Position = position
	label.Size = size
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = color
	label.TextScaled = true
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Text = ""
	label.Parent = parent
	return label
end

function HUDController:Init()
	local gui = Instance.new("ScreenGui")
	gui.Name = "HUD"
	gui.ResetOnSpawn = false
	gui.Parent = player:WaitForChild("PlayerGui")

	local panel = Instance.new("Frame")
	panel.Name = "MoneyPanel"
	panel.AnchorPoint = Vector2.new(0, 0.5)
	panel.Position = UDim2.new(0, 12, 0.5, 0)
	panel.Size = UDim2.fromOffset(220, 100)
	panel.BackgroundColor3 = Color3.fromRGB(20, 20, 25)
	panel.BackgroundTransparency = 0.25
	panel.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = panel

	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 12)
	padding.PaddingRight = UDim.new(0, 12)
	padding.PaddingTop = UDim.new(0, 6)
	padding.PaddingBottom = UDim.new(0, 8)
	padding.Parent = panel

	cashLabel = makeLabel("Cash", panel, UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.38), CASH_COLOR)
	bankLabel = makeLabel("Bank", panel, UDim2.fromScale(0, 0.4), UDim2.fromScale(1, 0.22), Color3.fromRGB(200, 205, 215))
	levelLabel = makeLabel("Level", panel, UDim2.fromScale(0, 0.64), UDim2.fromScale(1, 0.2), XP_COLOR)

	local xpBar = Instance.new("Frame")
	xpBar.Name = "XPBar"
	xpBar.Position = UDim2.fromScale(0, 0.88)
	xpBar.Size = UDim2.fromScale(1, 0.12)
	xpBar.BackgroundColor3 = Color3.fromRGB(50, 55, 70)
	xpBar.Parent = panel
	local barCorner = Instance.new("UICorner")
	barCorner.CornerRadius = UDim.new(1, 0)
	barCorner.Parent = xpBar

	xpFill = Instance.new("Frame")
	xpFill.Name = "Fill"
	xpFill.Size = UDim2.fromScale(0, 1)
	xpFill.BackgroundColor3 = XP_COLOR
	xpFill.Parent = xpBar
	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(1, 0)
	fillCorner.Parent = xpFill

	cashLabel.Text = "$..."
	bankLabel.Text = "Bank: $..."
	levelLabel.Text = "Level ..."
end

-- Updates the money display. Briefly flashes white (gain) or red (loss).
function HUDController:SetMoney(cash, bank)
	if typeof(cash) ~= "number" or typeof(bank) ~= "number" then
		return
	end

	if currentCash and cash ~= currentCash then
		cashLabel.TextColor3 = if cash > currentCash then GAIN_COLOR else LOSS_COLOR
		TweenService:Create(cashLabel, TweenInfo.new(0.6), { TextColor3 = CASH_COLOR }):Play()
	end
	currentCash = cash

	cashLabel.Text = Format.Money(cash)
	bankLabel.Text = "Bank: " .. Format.Money(bank)
end

-- Updates the level text and XP bar
function HUDController:SetProgress(level, xp, needed)
	if typeof(level) ~= "number" or typeof(xp) ~= "number" or typeof(needed) ~= "number" or needed <= 0 then
		return
	end
	levelLabel.Text = string.format("Level %d   %d / %d XP", level, xp, needed)
	local fraction = math.clamp(xp / needed, 0, 1)
	TweenService:Create(xpFill, TweenInfo.new(0.4), { Size = UDim2.fromScale(fraction, 1) }):Play()
end

function HUDController:Start()
	Remotes.GetEvent("MoneyChanged").OnClientEvent:Connect(function(cash, bank)
		self:SetMoney(cash, bank)
	end)
	Remotes.GetEvent("ProgressChanged").OnClientEvent:Connect(function(level, xp, needed)
		self:SetProgress(level, xp, needed)
	end)
end

return HUDController
