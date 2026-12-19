-- PedestrianService
-- Location: ServerScriptService > Services > PedestrianService (ModuleScript)
-- Prepares a set of different-looking people (skin tones, outfits, heights) and puts them in
-- ReplicatedStorage > PedestrianRigs. Each player's PedestrianController copies them and
-- walks them around the sidewalks near that player. The server never moves them, which keeps
-- the server fast no matter how many players there are.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Outfits = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Outfits"))

local PedestrianService = {}

local SKIN_TONES = {
	Color3.fromRGB(255, 224, 189),
	Color3.fromRGB(241, 194, 125),
	Color3.fromRGB(224, 172, 105),
	Color3.fromRGB(198, 134, 66),
	Color3.fromRGB(141, 85, 36),
	Color3.fromRGB(92, 60, 40),
	Color3.fromRGB(255, 205, 148),
}
local SHIRT_COLORS = {
	Color3.fromRGB(200, 60, 60),
	Color3.fromRGB(60, 110, 200),
	Color3.fromRGB(240, 240, 240),
	Color3.fromRGB(40, 40, 45),
	Color3.fromRGB(70, 160, 90),
	Color3.fromRGB(230, 180, 40),
	Color3.fromRGB(150, 80, 180),
	Color3.fromRGB(240, 130, 60),
	Color3.fromRGB(90, 200, 210),
	Color3.fromRGB(70, 100, 150), -- denim
	Color3.fromRGB(160, 50, 40), -- western red
	Color3.fromRGB(0, 50, 110), -- football navy
	Color3.fromRGB(200, 200, 205), -- silver
	Color3.fromRGB(110, 75, 50), -- leather brown
}
local PANTS_COLORS = {
	Color3.fromRGB(40, 45, 60),
	Color3.fromRGB(70, 70, 75),
	Color3.fromRGB(110, 85, 60),
	Color3.fromRGB(30, 30, 35),
	Color3.fromRGB(60, 90, 140),
	Color3.fromRGB(200, 195, 180),
}

function PedestrianService:Init() end

function PedestrianService:Start()
	local folder = ReplicatedStorage:FindFirstChild("PedestrianRigs")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "PedestrianRigs"
		folder.Parent = ReplicatedStorage
	end

	local random = Random.new()
	local function pick(list)
		return list[random:NextInteger(1, #list)]
	end

	task.spawn(function()
		local made = 0
		for index = 1, Config.Pedestrians.TemplateCount do
			local description = Instance.new("HumanoidDescription")
			local skin = pick(SKIN_TONES)
			local pants = pick(PANTS_COLORS)
			description.HeadColor = skin
			description.LeftArmColor = skin
			description.RightArmColor = skin
			description.TorsoColor = pick(SHIRT_COLORS)
			description.LeftLegColor = pants
			description.RightLegColor = pants
			description.HeightScale = random:NextNumber(0.92, 1.06)
			description.WidthScale = random:NextNumber(0.9, 1.05)

			local ok, model = pcall(function()
				return Players:CreateHumanoidModelFromDescription(description, Enum.HumanoidRigType.R15)
			end)
			if ok and model then
				model.Name = "Pedestrian" .. index
				Outfits.Apply(model, Outfits.Random(random))
				local humanoid = model:FindFirstChildOfClass("Humanoid")
				if humanoid then
					humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
				end
				model.Parent = folder
				made += 1
			else
				warn("[PedestrianService] Could not make pedestrian " .. index .. ": " .. tostring(model))
			end
		end
		print("[PedestrianService] Prepared " .. made .. " pedestrian looks")
	end)
end

return PedestrianService
