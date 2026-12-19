-- PlotService
-- Location: ServerScriptService > Services > PlotService (ModuleScript)
-- Builds the player plots in the north of the city (one plot per player per server).
-- Every player automatically gets a free plot when their save loads; it's released when they leave.
-- BusinessService builds the player's businesses on it (OnClaimed / OnReleased below).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local CityLayout = require(Shared:WaitForChild("CityLayout"))
local RemoteService = require(script.Parent:WaitForChild("RemoteService"))
local DataService = require(script.Parent:WaitForChild("DataService"))

local PlotService = {}

local FREE_COLOR = Color3.fromRGB(110, 170, 85)
local OWNED_COLOR = Color3.fromRGB(95, 150, 190)
local CLAIM_DISTANCE = 15 -- server-side check: how close the player must be to the sign
local TELEPORT_COOLDOWN = 5 -- seconds between "My Plot" teleports

local plots = {} -- [id] = { Id, Model, Base, Sign, Label, Prompt, Owner, Position, RoadSide }
local plotByPlayer = {} -- [player] = plot
local claimedCallbacks = {}
local releasedCallbacks = {}
local lastTeleport = {} -- [player] = time

-- Updates the sign, color and prompt to match who owns the plot
local function refreshPlot(plot)
	if plot.Owner then
		plot.Label.Text = plot.Owner.DisplayName .. "'s Empire"
		plot.Base.Color = OWNED_COLOR
		plot.Prompt.Enabled = false
	else
		plot.Label.Text = "Plot #" .. plot.Id .. " - FREE"
		plot.Base.Color = FREE_COLOR
		plot.Prompt.Enabled = true
	end
end

-- Builds one plot (grass base + sign with a "Claim Plot" prompt)
local function buildPlot(slot, parent)
	local size = Config.Plots.Size

	local model = Instance.new("Model")
	model.Name = "Plot" .. slot.Id

	local base = Instance.new("Part")
	base.Name = "Base"
	base.Anchored = true
	base.Size = Vector3.new(size, 0.4, size)
	base.Position = slot.Position + Vector3.new(0, 0.2, 0)
	base.Material = Enum.Material.Grass
	base.Color = FREE_COLOR
	base.TopSurface = Enum.SurfaceType.Smooth
	base.Parent = model

	-- Sign stands at the edge of the plot that faces the road
	local sign = Instance.new("Part")
	sign.Name = "Sign"
	sign.Anchored = true
	sign.Size = Vector3.new(8, 5, 0.6)
	sign.Position = slot.Position + Vector3.new(0, 0.4 + 2.5, slot.RoadSide * (size / 2 - 2))
	sign.Material = Enum.Material.WoodPlanks
	sign.Color = Color3.fromRGB(140, 100, 60)
	sign.Parent = model

	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(220, 50)
	billboard.StudsOffset = Vector3.new(0, 4.5, 0)
	billboard.MaxDistance = 60 -- only show nearby signs so the names don't overlap
	billboard.Parent = sign

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextColor3 = Color3.fromRGB(255, 255, 255)
	label.TextStrokeTransparency = 0.3
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.Parent = billboard

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Claim Plot"
	prompt.ObjectText = "Plot #" .. slot.Id
	prompt.HoldDuration = 0.5
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = sign

	model.PrimaryPart = base
	model.Parent = parent

	return {
		Id = slot.Id,
		Model = model,
		Base = base,
		Sign = sign,
		Label = label,
		Prompt = prompt,
		Owner = nil,
		Position = slot.Position + Vector3.new(0, 0.4, 0), -- center of the plot's top surface
		RoadSide = slot.RoadSide,
	}
end

local function notify(player, message)
	RemoteService:FireClient(player, "Notify", message)
end

-- Gives 'plot' to 'player' (all checks already done by the caller)
local function assign(player, plot)
	plot.Owner = player
	plotByPlayer[player] = plot
	player:SetAttribute("PlotId", plot.Id) -- lets client scripts know which plot is theirs
	refreshPlot(plot)
	print(string.format("[PlotService] %s got Plot #%d", player.Name, plot.Id))
	for _, callback in claimedCallbacks do
		task.spawn(callback, player, plot)
	end
end

-- A player asks to claim a plot with the sign's prompt. Everything is checked here on the server.
local function claimPlot(player, plot)
	if not DataService:IsLoaded(player) then
		notify(player, "Your save is still loading. Try again in a moment.")
		return
	end

	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or (root.Position - plot.Sign.Position).Magnitude > CLAIM_DISTANCE then
		return
	end

	if plot.Owner then
		notify(player, "This plot is already taken.")
		return
	end
	if plotByPlayer[player] then
		notify(player, "You already own Plot #" .. plotByPlayer[player].Id .. ".")
		return
	end

	assign(player, plot)
	notify(player, "You claimed Plot #" .. plot.Id .. "! Buy businesses on it to earn money.")
end

local function releasePlot(player)
	lastTeleport[player] = nil
	local plot = plotByPlayer[player]
	if not plot then
		return
	end
	for _, callback in releasedCallbacks do
		task.spawn(callback, player, plot)
	end
	plot.Owner = nil
	plotByPlayer[player] = nil
	player:SetAttribute("PlotId", nil)
	refreshPlot(plot)
	print(string.format("[PlotService] Plot #%d is free again (%s left)", plot.Id, player.Name))
end

-- Gives the player the first free plot (if they don't have one). Returns the plot or nil.
local function autoClaim(player)
	if plotByPlayer[player] then
		return plotByPlayer[player]
	end
	for id = 1, #plots do
		local plot = plots[id]
		if not plot.Owner then
			assign(player, plot)
			notify(player, "Your empire starts on Plot #" .. plot.Id .. "! Tap MY PLOT to go there.")
			return plot
		end
	end
	notify(player, "All plots are taken on this server. One frees up when someone leaves.")
	return nil
end

-- "My Plot" button: moves the player to their plot (server decides where)
local function teleportToPlot(player)
	local plot = plotByPlayer[player]
	if not plot then
		notify(player, "You don't have a plot yet.")
		return
	end
	local now = os.clock()
	if lastTeleport[player] and now - lastTeleport[player] < TELEPORT_COOLDOWN then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	lastTeleport[player] = now
	-- Stand on the road side of the plot, looking at it
	local standAt = plot.Position + Vector3.new(0, 3, plot.RoadSide * (Config.Plots.Size / 2 + 4))
	character:PivotTo(CFrame.lookAt(standAt, Vector3.new(plot.Position.X, standAt.Y, plot.Position.Z)))
end

----------------------------------------------------------------------
-- Lifecycle (called by ServerMain)
----------------------------------------------------------------------
function PlotService:Init() end

function PlotService:Start()
	local folder = workspace:FindFirstChild("Plots")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Plots"
		folder.Parent = workspace
	end

	for _, slot in CityLayout.GetPlotSlots() do
		local plot = buildPlot(slot, folder)
		plots[plot.Id] = plot
		refreshPlot(plot)
		plot.Prompt.Triggered:Connect(function(player)
			claimPlot(player, plot)
		end)
	end

	Players.PlayerRemoving:Connect(releasePlot)
	DataService:OnPlayerLoaded(function(player)
		autoClaim(player)
	end)
	RemoteService:Connect("GoToPlot", teleportToPlot)

	print("[PlotService] Ready: " .. #plots .. " plots")
end

----------------------------------------------------------------------
-- Public API for other services
----------------------------------------------------------------------
-- Returns the plot table a player owns, or nil
function PlotService:GetPlot(player)
	return plotByPlayer[player]
end

-- Returns the plot table with this id, or nil
function PlotService:GetPlotById(id)
	return plots[id]
end

-- callback(player, plot) runs whenever a player gets a plot
function PlotService:OnClaimed(callback)
	table.insert(claimedCallbacks, callback)
end

-- callback(player, plot) runs when a player's plot is about to be released
function PlotService:OnReleased(callback)
	table.insert(releasedCallbacks, callback)
end

return PlotService
