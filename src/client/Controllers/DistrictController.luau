-- DistrictController
-- Location: StarterPlayer > StarterPlayerScripts > Controllers > DistrictController (ModuleScript)
-- Shows the name of the district you walk or drive into, GTA-style, near the bottom of the screen.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local CityLayout = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CityLayout"))

local player = Players.LocalPlayer

local DistrictController = {}

local SHOW_SECONDS = 2.5

local label
local currentDistrict = nil
local showCount = 0

function DistrictController:Init()
	local gui = Instance.new("ScreenGui")
	gui.Name = "DistrictGui"
	gui.ResetOnSpawn = false
	gui.Parent = player:WaitForChild("PlayerGui")

	label = Instance.new("TextLabel")
	label.Name = "DistrictName"
	label.AnchorPoint = Vector2.new(0.5, 1)
	label.Position = UDim2.fromScale(0.5, 0.88)
	label.Size = UDim2.fromScale(0.6, 0.1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.TextColor3 = Color3.fromRGB(255, 255, 255)
	label.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
	label.TextScaled = true
	label.TextTransparency = 1
	label.TextStrokeTransparency = 1
	label.Parent = gui

	local textLimit = Instance.new("UITextSizeConstraint")
	textLimit.MaxTextSize = 36
	textLimit.Parent = label
end

function DistrictController:Show(text)
	label.Text = text
	label.TextTransparency = 0
	label.TextStrokeTransparency = 0.4

	showCount += 1
	local thisShow = showCount
	task.delay(SHOW_SECONDS, function()
		if showCount == thisShow then
			TweenService:Create(label, TweenInfo.new(1), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	end)
end

function DistrictController:Start()
	task.spawn(function()
		while true do
			task.wait(0.5)
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if root then
				local district = if player:GetAttribute("Indoors") then nil else CityLayout.GetDistrictAt(root.Position)
				if district == nil then
					currentDistrict = nil -- indoors (or off the map): no banner
				elseif district ~= currentDistrict then
					currentDistrict = district
					self:Show((CityLayout.DisplayNames[district] or district) .. if CityLayout.Taglines and CityLayout.Taglines[district] then "\n" .. CityLayout.Taglines[district] else "")
				end
			end
		end
	end)
end

return DistrictController
