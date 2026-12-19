-- Downtown contract tracker and local waypoint.
local Players=game:GetService("Players")
local Storage=game:GetService("ReplicatedStorage")
local player=Players.LocalPlayer
local Remotes=require(Storage:WaitForChild("Shared"):WaitForChild("Remotes"))
local event=Remotes.GetEvent("DowntownUpdate")
local gui=Instance.new("ScreenGui")
gui.DisplayOrder=20
gui.Name,gui.ResetOnSpawn,gui.Parent="DowntownInterface",false,player:WaitForChild("PlayerGui")
local C=Color3.fromRGB
local ink,accent,white=C(28,40,45),C(242,190,111),C(240,241,234)
local function round(p)
	local r=Instance.new("UICorner")
	r.CornerRadius=UDim.new(0,9)
	r.Parent=p
end
local function label(parent,pos,size,text,color)
	local t=Instance.new("TextLabel")
	t.Position,t.Size,t.Text=pos,size,text
	t.BackgroundTransparency,t.TextColor3=1,color or white
	t.Font,t.TextSize,t.TextWrapped=Enum.Font.GothamMedium,14,true
	t.TextXAlignment=Enum.TextXAlignment.Left
	t.Parent=parent
	return t
end
local function button(parent,pos,size,text)
	local b=Instance.new("TextButton")
	b.Position,b.Size,b.Text=pos,size,text
	b.BackgroundColor3,b.TextColor3=C(53,75,80),white
	b.Font,b.TextSize,b.Selectable=Enum.Font.GothamBold,14,true
	b.Parent=parent
	round(b)
	return b
end
local function panel(size,pos)
	local f=Instance.new("Frame")
	f.Size,f.Position=size,pos
	f.BackgroundColor3=ink
	f.Parent=gui
	round(f)
	return f
end
local toggle=button(gui,UDim2.new(1,-128,1,-180),UDim2.fromOffset(116,36),"Downtown")
local tracker=panel(UDim2.new(0,255,0,106),UDim2.new(0.5,-127,1,-150))
tracker.Visible=false
local title=label(tracker,UDim2.fromOffset(12,7),UDim2.new(1,-24,0,26),"",accent)
local objective=label(tracker,UDim2.fromOffset(12,32),UDim2.new(1,-24,0,30),"")
local gps=button(tracker,UDim2.fromOffset(12,68),UDim2.fromOffset(98,28),"GPS on")
local cancel=button(tracker,UDim2.fromOffset(120,68),UDim2.fromOffset(115,28),"Cancel task")
local menu=panel(UDim2.new(0.86,0,0,180),UDim2.fromScale(0.5,0.5))
menu.AnchorPoint=Vector2.new(0.5,0.5)
local limit=Instance.new("UISizeConstraint")
limit.MaxSize=Vector2.new(350,180)
limit.Parent=menu
menu.Visible=false
label(menu,UDim2.fromOffset(14,8),UDim2.new(1,-56,0,30),"DOWNTOWN CONTRACTS",accent)
local close=button(menu,UDim2.new(1,-40,0,8),UDim2.fromOffset(30,28),"×")
local a=button(menu,UDim2.fromOffset(14,48),UDim2.new(1,-28,0,48),"Deep Ellum Print Run · 8 min")
local b=button(menu,UDim2.fromOffset(14,108),UDim2.new(1,-28,0,48),"Downtown Market Survey · 10 min")
local toast=panel(UDim2.new(0.8,0,0,48),UDim2.fromScale(0.5,0.12))
toast.AnchorPoint=Vector2.new(0.5,0)
local notice=label(toast,UDim2.fromOffset(12,4),UDim2.new(1,-24,1,-8),"",accent)
notice.TextXAlignment=Enum.TextXAlignment.Center
local tl=Instance.new("UISizeConstraint")
tl.MaxSize=Vector2.new(390,48)
tl.Parent=toast
toast.Visible=false
local marker=Instance.new("Part")
marker.Name="Downtown local waypoint"
marker.Size=Vector3.new(0.1,0.1,0.1)
marker.Anchored,marker.CanCollide,marker.CanQuery,marker.CanTouch,marker.Transparency=true,false,false,false,1
marker.Parent=workspace
local billboard=Instance.new("BillboardGui")
billboard.Size,billboard.StudsOffsetWorldSpace=UDim2.fromOffset(150,42),Vector3.new(0,5,0)
billboard.AlwaysOnTop,billboard.MaxDistance=true,5000
billboard.Parent=marker
local tag=label(billboard,UDim2.fromScale(0,0),UDim2.fromScale(1,1),"",accent)
tag.BackgroundTransparency=0.15
tag.BackgroundColor3=ink
tag.TextXAlignment=Enum.TextXAlignment.Center
round(tag)
billboard.Enabled=false
local enabled,target=true,nil
local messageId=0
local function notify(msg)
	if not msg then return end
	messageId+=1
	local id=messageId
	notice.Text,toast.Visible=msg,true
	task.delay(4,function() if id==messageId then toast.Visible=false end end)
end
local function refreshMarker()
	billboard.Enabled=enabled and target~=nil
	gps.Text=enabled and "GPS on" or "GPS off"
	if target then marker.Position=target end
end
local active=false
local deadline,missionTitle=nil,nil
task.spawn(function()
	while gui.Parent do
		if active and deadline and missionTitle then
			local left=math.max(0,deadline-math.floor(workspace:GetServerTimeNow()))
			title.Text=string.format("%s · %d:%02d",missionTitle,math.floor(left/60),left%60)
		end
		task.wait(1)
	end
end)
toggle.Activated:Connect(function()
	if tracker.Visible then tracker.Visible=false return end
	if not active then
		title.Text="Downtown guide"
		objective.Text="Visit the Downtown Desk to start a contract."
		target=Vector3.new(-480,2,-3864)
		tag.Text="Downtown Desk"
		cancel.Visible=false
		refreshMarker()
	end
	tracker.Visible=true
end)
close.Activated:Connect(function() menu.Visible=false end)
a.Activated:Connect(function() event:FireServer("PrintRun") end)
b.Activated:Connect(function() event:FireServer("MarketSurvey") end)
cancel.Activated:Connect(function() event:FireServer("Cancel") end)
gps.Activated:Connect(function() enabled=not enabled refreshMarker() end)
event.OnClientEvent:Connect(function(data)
	if data.Menu then menu.Visible=true end
	if data.Name then
		active=true
		deadline,missionTitle=data.Deadline,data.Name
		cancel.Visible=true
		title.Text=data.Name
		objective.Text=string.format("%d/%d · %s",data.Step,data.Total,data.Objective)
		target=data.Target
		tag.Text=data.Objective or "Objective"
		tracker.Visible=true
		if not data.Menu then menu.Visible=false end
	else
		active=false
		deadline,missionTitle=nil,nil
		target=nil
		tracker.Visible=false
	end
	refreshMarker()
	notify(data.Message)
end)
event:FireServer("Sync")
