-- UIKit
-- Location: ReplicatedStorage > Shared > UIKit (ModuleScript)
-- Small helpers for building menus the same way everywhere (client only).
-- UIKit.SideButton(...)  -> a big button on the left side under the money panel
-- UIKit.Panel(...)       -> a centered window with a title, close button, list and status line
-- panel:AddRow(title, subtitle, buttonText, buttonColor, onClick)

local Players = game:GetService("Players")

local UIKit = {}

local DARK = Color3.fromRGB(22, 22, 28)
local ROW = Color3.fromRGB(38, 38, 48)
local WHITE = Color3.fromRGB(255, 255, 255)

local function corner(parent, radius)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function label(parent, text, size, position, font, color, alignLeft)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = size
	l.Position = position
	l.Font = font
	l.Text = text
	l.TextColor3 = color
	l.TextScaled = true
	if alignLeft then
		l.TextXAlignment = Enum.TextXAlignment.Left
	end
	l.Parent = parent
	return l
end

function UIKit.ScreenGui(name)
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return gui
end

-- slot = 0 for the first button under MY PLOT, 1 for the next, ...
function UIKit.SideButton(gui, text, color, slot)
	local button = Instance.new("TextButton")
	button.Position = UDim2.new(0, 12, 0.5, 98 + slot * 33)
	button.Size = UDim2.fromOffset(220, 30)
	button.BackgroundColor3 = color
	button.Text = text
	button.TextColor3 = WHITE
	button.Font = Enum.Font.GothamBlack
	button.TextScaled = true
	button.Parent = gui
	corner(button, 10)
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 6)
	padding.PaddingBottom = UDim.new(0, 6)
	padding.Parent = button
	return button
end

function UIKit.TopbarButton(guiName, text, color, slot)
	local gui = UIKit.ScreenGui(guiName)
	gui.ScreenInsets = Enum.ScreenInsets.TopbarSafeInsets
	local button = UIKit.SideButton(gui, text, color, slot)
	button.AnchorPoint = Vector2.new(0, 0.5)
	local function layout()
		local compact = gui.AbsoluteSize.X < 195
		local firstWidth = if compact then 54 else 76
		local width = if slot == 0 then firstWidth else (if compact then 79 else 106)
		button.Position = UDim2.new(0, if slot == 0 then 4 else firstWidth + 8, 0.5, 0)
		button.Size = UDim2.fromOffset(width, 32)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	layout()
	return button
end

function UIKit.Panel(gui, accent)
	local panel = {}

	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.new(0.9, 0, 0.75, 0)
	frame.BackgroundColor3 = DARK
	frame.BackgroundTransparency = 0.05
	frame.Visible = false
	frame.Parent = gui
	corner(frame, 14)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(460, 420)
	limit.Parent = frame

	local title = label(frame, "", UDim2.new(1, -70, 0, 34), UDim2.fromOffset(16, 10), Enum.Font.GothamBlack, accent, true)

	local close = Instance.new("TextButton")
	close.Size = UDim2.fromOffset(36, 36)
	close.Position = UDim2.new(1, -46, 0, 8)
	close.BackgroundColor3 = Color3.fromRGB(170, 50, 50)
	close.Text = "X"
	close.TextColor3 = WHITE
	close.Font = Enum.Font.GothamBlack
	close.TextScaled = true
	close.Parent = frame
	corner(close, 8)
	close.Activated:Connect(function()
		frame.Visible = false
	end)

	local list = Instance.new("ScrollingFrame")
	list.Position = UDim2.fromOffset(12, 52)
	list.Size = UDim2.new(1, -24, 1, -96)
	list.BackgroundTransparency = 1
	list.ScrollBarThickness = 6
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	list.Parent = frame
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list

	local status = label(frame, "", UDim2.new(1, -24, 0, 26), UDim2.new(0, 12, 1, -36), Enum.Font.GothamMedium, Color3.fromRGB(220, 220, 230), false)

	local rowCount = 0

	function panel:Open(titleText)
		title.Text = titleText
		status.Text = ""
		frame.Visible = true
	end

	function panel:Close()
		frame.Visible = false
	end

	function panel:IsOpen()
		return frame.Visible
	end

	function panel:SetStatus(text)
		status.Text = text or ""
	end

	function panel:Clear()
		for _, child in list:GetChildren() do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
		rowCount = 0
	end

	-- onClick may be nil (button is then just a grey label)
	function panel:AddRow(rowTitle, subtitle, buttonText, buttonColor, onClick)
		rowCount += 1
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -8, 0, 58)
		row.BackgroundColor3 = ROW
		row.LayoutOrder = rowCount
		row.Parent = list
		corner(row, 8)

		label(row, rowTitle, UDim2.new(0.65, -10, 0, 26), UDim2.fromOffset(10, 4), Enum.Font.GothamBold, WHITE, true)
		label(row, subtitle, UDim2.new(0.65, -10, 0, 20), UDim2.fromOffset(10, 32), Enum.Font.Gotham, Color3.fromRGB(190, 190, 200), true)

		local button = Instance.new("TextButton")
		button.AnchorPoint = Vector2.new(1, 0.5)
		button.Position = UDim2.new(1, -8, 0.5, 0)
		button.Size = UDim2.new(0.33, -8, 0, 40)
		button.BackgroundColor3 = if onClick then buttonColor else Color3.fromRGB(80, 80, 90)
		button.AutoButtonColor = onClick ~= nil
		button.Text = buttonText
		button.TextColor3 = WHITE
		button.Font = Enum.Font.GothamBlack
		button.TextScaled = true
		button.Parent = row
		corner(button, 8)
		local padding = Instance.new("UIPadding")
		padding.PaddingTop = UDim.new(0, 8)
		padding.PaddingBottom = UDim.new(0, 8)
		padding.Parent = button

		if onClick then
			local busy = false
			button.Activated:Connect(function()
				if busy then
					return
				end
				busy = true
				onClick()
				busy = false
			end)
		end
		return row
	end

	return panel
end

return UIKit
