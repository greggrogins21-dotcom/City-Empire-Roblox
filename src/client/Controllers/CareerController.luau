local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local UIKit = require(Shared:WaitForChild("UIKit"))
local Format = require(Shared:WaitForChild("Format"))

local CareerController = {}
local ACCENT = Color3.fromRGB(43, 133, 110)
local INACTIVE = Color3.fromRGB(78, 85, 86)
local panel
local marker
local markerText

local function ask(action, id)
	local called, success, result = pcall(function()
		return Remotes.GetFunction("CareerAction"):InvokeServer(action, id)
	end)
	if not called then
		return false, "Couldn't reach the job board."
	end
	return success, result
end

local function showTarget(shift)
	if not shift or typeof(shift.Target) ~= "Vector3" then
		marker.Parent = nil
		return
	end
	marker.Position = shift.Target + Vector3.new(0, 4, 0)
	markerText.Text = shift.Task
	marker.Parent = workspace
end

local function render(state)
	showTarget(state.Shift)
	if not panel:IsOpen() then
		return
	end
	panel:Clear()
	local function act(action, id)
		local success, status = ask(action, id)
		if success then
			local refreshed, snapshot = ask("Board")
			if refreshed then
				render(snapshot)
			end
		end
		panel:SetStatus(status)
	end

	local shift = state.Shift
	if shift then
		local action = if shift.Finished then "CollectPay" elseif not shift.UsePrompt then "Work" else nil
		local label = if shift.Finished then "COLLECT" elseif shift.UsePrompt then "ON SITE" else "WORK"
		panel:AddRow(shift.Name .. " · " .. shift.Done .. "/" .. shift.Required, shift.Task, label, ACCENT,
			if action then function() act(action) end else nil)
		if not shift.Finished then
			panel:AddRow("End shift", "Unused tasks will reset.", "CANCEL", INACTIVE, function()
				act("Cancel")
			end)
		end
	end
	for _, job in state.Jobs do
		local employed = state.Current == job.Id
		local locked = state.Level < job.Level
		local subtitle = job.Area .. " · " .. job.Rank .. " · " .. Format.Money(job.Wage) .. "/shift"
		if job.NextXP then
			subtitle ..= " · " .. job.XP .. "/" .. job.NextXP .. " XP"
		end
		if locked then
			panel:AddRow(job.Name, subtitle, "LEVEL " .. job.Level, INACTIVE, nil)
		elseif shift then
			panel:AddRow(job.Name, subtitle, if employed then "EMPLOYED" else "JOB", INACTIVE, nil)
		else
			panel:AddRow(job.Name, subtitle, if employed then "START SHIFT" else "APPLY", ACCENT, function()
				act(if employed then "Start" else "Apply", if employed then nil else job.Id)
			end)
			if employed then
				panel:AddRow("Leave " .. job.Name, "Resume unemployment benefits.", "RESIGN", INACTIVE, function()
					act("Resign")
				end)
			end
		end
	end
end

function CareerController:Init()
	local gui = UIKit.ScreenGui("CareerGui")
	local boardButton = UIKit.SideButton(gui, "CAREERS", ACCENT, 0)
	boardButton.AnchorPoint = Vector2.new(1, 0)
	boardButton.Position = UDim2.new(1, -12, 0, 12)
	boardButton.Size = UDim2.fromOffset(115, 34)
	panel = UIKit.Panel(gui, ACCENT)

	marker = Instance.new("Part")
	marker.Name = "WorkDestination"
	marker.Anchored = true
	marker.CanCollide = false
	marker.CanQuery = false
	marker.CanTouch = false
	marker.Transparency = 1
	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(150, 42)
	billboard.MaxDistance = 5000
	billboard.AlwaysOnTop = true
	billboard.Parent = marker
	markerText = Instance.new("TextLabel")
	markerText.Size = UDim2.fromScale(1, 1)
	markerText.BackgroundColor3 = Color3.fromRGB(22, 46, 39)
	markerText.BackgroundTransparency = 0.2
	markerText.TextColor3 = Color3.fromRGB(232, 251, 239)
	markerText.TextWrapped = true
	markerText.TextSize = 14
	markerText.Font = Enum.Font.GothamBold
	markerText.Parent = billboard

	boardButton.Activated:Connect(function()
		if panel:IsOpen() then
			panel:Close()
			return
		end
		panel:Open("Careers")
		panel:SetStatus("Loading jobs...")
		local success, result = ask("Board")
		if success then
			render(result)
			panel:SetStatus("")
		else
			panel:SetStatus(result)
		end
	end)
end

function CareerController:Start()
	Remotes.GetEvent("CareerUpdated").OnClientEvent:Connect(render)
end

return CareerController
