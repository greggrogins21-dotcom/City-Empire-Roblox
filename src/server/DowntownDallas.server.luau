-- Downtown Dallas and Deep Ellum inspired demonstration district.
local Storage = game:GetService("ReplicatedStorage")
local Server = game:GetService("ServerScriptService")
local Run = game:GetService("RunService")
local Players = game:GetService("Players")
local Services = Server:WaitForChild("Services")
local Data = require(Services:WaitForChild("DataService"))
local Money = require(Services:WaitForChild("EconomyService"))
local XP = require(Services:WaitForChild("ProgressionService"))
local RemoteService = require(Services:WaitForChild("RemoteService"))
while not Storage:GetAttribute("ServerReady") do
	Storage:GetAttributeChangedSignal("ServerReady"):Wait()
end
if workspace:FindFirstChild("DallasDowntown") then
	warn("[DallasDowntown] Existing world content detected. Generation skipped.")
	return
end
local started = os.clock()
local V, C = Vector3.new, Color3.fromRGB
local function at(x,v,y) return V(85+x,y or 0,-3800-v) end
local root = Instance.new("Folder")
root.Name, root.Parent = "DallasDowntown", workspace
local function folder(name)
	local f = Instance.new("Folder")
	f.Name, f.Parent = name, root
	return f
end
local land, streets, architecture, public = folder("Land"),folder("Streets"),folder("Architecture"),folder("Public realm")
local asphalt, concrete, steel = C(53,58,63),C(165,156,140),C(63,75,81)
local glass, dark, brick = C(81,131,151),C(39,49,55),C(142,72,51)
local function box(parent,name,pos,size,color,mat,solid)
	local p = Instance.new("Part")
	p.Name,p.Size,p.CFrame = name,size,CFrame.new(pos)
	p.Anchored,p.CanCollide,p.CanTouch = true,solid ~= false,false
	p.CanQuery,p.CastShadow = solid ~= false,solid ~= false
	p.Color,p.Material = color,mat or Enum.Material.SmoothPlastic
	p.TopSurface,p.BottomSurface = Enum.SurfaceType.Smooth,Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end
local function sign(parent,pos,width,title,color)
	local p = box(parent,"Sign · "..title,pos,V(width,2.8,0.45),color or dark,Enum.Material.Metal,false)
	local g = Instance.new("SurfaceGui")
	g.Face,g.CanvasSize,g.LightInfluence = Enum.NormalId.Back,Vector2.new(640,120),0
	g.Parent = p
	local t = Instance.new("TextLabel")
	t.Size,t.BackgroundTransparency,t.Text = UDim2.fromScale(1,1),1,title
	t.Font,t.TextScaled,t.TextColor3 = Enum.Font.GothamBold,true,C(246,233,206)
	t.Parent = g
	return p
end
box(land,"Urban ground",at(-725,325,-2.05),V(550,4,650),C(116,128,92),Enum.Material.Grass)
-- Split at junctions to avoid stacked road surfaces.
local function road(x1,v1,x2,v2,width,mark)
	local a,b = at(x1,v1,0),at(x2,v2,0)
	local len = (b-a).Magnitude
	local cf = CFrame.lookAt((a+b)/2,b)
	local p = box(streets,"Asphalt", (a+b)/2,V(width,0.4,len),asphalt,Enum.Material.Asphalt)
	p.CFrame = cf
	if mark then
		for d=7,len-5,15 do
			local line = box(streets,"Lane dash",cf.Position,V(0.22,0.025,4),C(222,183,65),nil,false)
			line.CFrame = cf*CFrame.new(0,0.215,len/2-d)
		end
	end
end
road(-610,30,-610,161,18,true)
road(-610,179,-610,411,18,true)
road(-610,429,-610,620,18,true)
for _,v in {170,420} do
	road(-965,v,-619,v,18,true)
	road(-601,v,-330,v,18,true)
	for _,dx in {-8,-4,0,4,8} do
		box(streets,"Crosswalk",at(-610+dx,v-13,0.23),V(2,0.035,5),C(224,220,203),nil,false)
	end
end
local lots = {
	{-515,95,66,44,24,"Trinity Market","brick"},
	{-710,95,76,45,48,"Commerce Hall","brick"},
	{-865,95,82,46,112,"Elm Tower","glass"},
	{-515,285,65,52,28,"Deep Ellum Press","brick"},
	{-710,285,77,54,70,"Commerce Exchange","brick"},
	{-865,285,84,56,160,"Dallas Center","glass"},
	{-515,535,65,54,32,"Rail Yard Kitchen","brick"},
	{-710,535,78,54,54,"Foundry Lofts","brick"},
	{-865,535,84,60,124,"Civic Tower","glass"},
}
for _,lot in lots do
	local x,v,w,d,h,name,style = table.unpack(lot)
	local base = at(x,v,0.3)
	box(architecture,"Sidewalk · "..name,base,V(w+16,0.6,d+18),concrete,Enum.Material.Concrete)
	local wall = style == "brick" and brick or C(103,117,124)
	box(architecture,name,base+V(0,h/2+0.6,0),V(w,h,d),wall,style=="brick" and Enum.Material.Brick or Enum.Material.Concrete)
	local floors = math.floor((h-5)/7)
	for floor=1,floors do
		local y = 5+floor*7
		local tint = style=="brick" and C(84,110,119) or glass
		for _,side in {-1,1} do
			box(architecture,"Glazing band",base+V(0,y,side*(d/2+0.08)),V(w-3,3.1,0.16),tint,Enum.Material.Glass,false)
			box(architecture,"Glazing band",base+V(side*(w/2+0.08),y,0),V(0.16,3.1,d-3),tint,Enum.Material.Glass,false)
		end
	end
	-- Vertical piers break up the glazing and give each facade a human scale.
	local pierColor = style=="brick" and wall or steel
	for dx=-w/2+8,w/2-5,9 do
		for _,side in {-1,1} do
			box(architecture,"Facade pier",base+V(dx,h/2+0.6,side*(d/2+0.23)),V(1.15,h,0.5),pierColor,
				style=="brick" and Enum.Material.Brick or Enum.Material.Metal,false)
		end
	end
	for dz=-d/2+8,d/2-5,9 do
		for _,side in {-1,1} do
			box(architecture,"Facade pier",base+V(side*(w/2+0.23),h/2+0.6,dz),V(0.5,h,1.15),pierColor,
				style=="brick" and Enum.Material.Brick or Enum.Material.Metal,false)
		end
	end
	box(architecture,"Roof cornice",base+V(0,h+0.8,0),V(w+1.5,1.4,d+1.5),steel,Enum.Material.Metal)
	box(architecture,"Roof plant",base+V(0,h+3,0),V(w*0.42,3.5,d*0.4),dark,Enum.Material.Metal)
	if style=="glass" then
		box(architecture,"Crown setback",base+V(0,h+6,0),V(w*0.64,9,d*0.68),glass,Enum.Material.Glass)
		box(architecture,"Crown cap",base+V(0,h+11,0),V(w*0.66,1.3,d*0.7),steel,Enum.Material.Metal)
	else
		for j=-2,2 do
			local pane = box(architecture,"Shop window",base+V(j*w/5,3.1,d/2+0.12),V(w/5-1.2,4.3,0.25),glass,Enum.Material.Glass,false)
		end
		box(architecture,"Shop awning",base+V(0,5.6,d/2+2),V(w-3,0.6,4),C(47,83,83),Enum.Material.Metal)
		sign(architecture,base+V(0,7,d/2+0.5),math.min(w-4,28),name,C(49,72,72))
	end
end
-- Original geometric mural on the side of the print shop.
local mural = at(-478,285,0)
box(public,"Mural backing",mural+V(0,8,0),V(0.35,13,30),C(39,77,87),nil,false)
for i=0,5 do
	local p = box(public,"Mural tile",mural+V(0.25,5+(i%3)*2, -12+i*4),V(0.18,5,3.5),
		({C(221,125,65),C(239,184,75),C(86,161,153)})[i%3+1],nil,false)
end
for _,x in {-594,-626} do
	for v=48,604,54 do
		if math.abs(v-170)>22 and math.abs(v-420)>22 then
			local pos=at(x,v,0.2)
			box(public,"Lamp post",pos+V(0,4.5,0),V(0.45,9,0.45),steel,Enum.Material.Metal)
			box(public,"Lamp head",pos+V(0,9,0),V(2,0.35,0.8),C(238,218,173),nil,false)
		end
	end
end
for _,x in {-552,-674,-824} do
	for _,v in {135,328,580} do
		local pos=at(x,v,0.2)
		box(public,"Tree bed",pos,V(5,0.55,5),brick,Enum.Material.Brick)
		box(public,"Oak trunk",pos+V(0,2.6,0),V(0.8,5,0.8),C(106,76,49),Enum.Material.Wood)
		local crown=box(public,"Oak canopy",pos+V(0,6.4,0),V(8,5.5,8),C(82,117,62),Enum.Material.Grass,false)
		crown.Shape=Enum.PartType.Ball
	end
end
local definitions={
	PrintRun={Name="Deep Ellum Print Run",Minutes=8,Cash=2400,XP=450,
		Steps={"Print","Mural","Kitchen","Return"}},
	MarketSurvey={Name="Downtown Market Survey",Minutes=10,Cash=3000,XP=550,
		Steps={"Market","Exchange","Lofts","Return"}},
}
local points={
	Print=at(-515,254,2), Mural=at(-476,285,2), Kitchen=at(-515,501,2),
	Market=at(-515,66,2), Exchange=at(-710,250,2), Lofts=at(-710,501,2),
	Return=at(-588,64,2)
}
local function state(player)
	local d=Data:GetData(player)
	if not d then return nil end
	d.Downtown = d.Downtown or {Done={}}
	d.Downtown.Done = d.Downtown.Done or {}
	return d.Downtown
end
local function send(player,msg,menu)
	local s=state(player)
	local a=s and s.Active
	local m=a and definitions[a.Id]
	local step=m and m.Steps[a.Step]
	RemoteService:FireClient(player,"DowntownUpdate",{Message=msg,Menu=menu,Name=m and m.Name,Step=a and a.Step,
		Total=m and #m.Steps,Deadline=a and a.Deadline,Target=step and points[step],Objective=step})
end
local function near(player,p)
	local character=player.Character
	local r=character and character:FindFirstChild("HumanoidRootPart")
	local humanoid=character and character:FindFirstChildOfClass("Humanoid")
	return r and humanoid and humanoid.Health>0 and not player:GetAttribute("Indoors")
		and (r.Position-p).Magnitude <= 15
end
local function prompt(pos,name,action,callback)
	local p=box(public,name,pos,V(2.2,3,2.2),steel,Enum.Material.Metal)
	local q=Instance.new("ProximityPrompt")
	q.ActionText,q.ObjectText,q.HoldDuration=action,name,0
	q.RequiresLineOfSight,q.MaxActivationDistance=false,10
	q.Parent=p
	q.Triggered:Connect(function(player)
		if near(player,p.Position) then callback(player) end
	end)
end
box(public,"Desk plaza",at(-575,61,0.22),V(45,0.45,28),concrete,Enum.Material.Concrete)
box(public,"Market walkway",at(-558,66,0.22),V(24,0.45,8),concrete,Enum.Material.Concrete)
local board=at(-565,64,2)
sign(public,board+V(0,2,1.3),8,"DOWNTOWN DESK")
prompt(board,"Downtown desk","View contracts",function(player) send(player,nil,true) end)
for id,pos in points do
	local label=id
	prompt(pos,label.." station","Complete task",function(player)
		local s=state(player)
		local a=s and s.Active
		local m=a and definitions[a.Id]
		if not m then send(player,"Start a contract at the downtown desk.") return end
		if not a.PayoutPending and os.time() >= a.Deadline then s.Active=nil send(player,"Contract expired.") return end
		if m.Steps[a.Step] ~= label then send(player,"Follow the current objective first.") return end
		if label=="Return" then
			a.PayoutPending=true
			if not Money:AddCash(player,m.Cash,m.Name) then
				send(player,"Make room in your wallet and return for your reward.")
				return
			end
			s.Done[a.Id]=os.time()
			s.Active=nil
			XP:AddXP(player,m.XP,m.Name)
			send(player,"Contract complete. Paid $"..m.Cash..".")
		else
			a.Step+=1
			send(player,"Task complete.")
		end
	end)
end
RemoteService:Connect("DowntownUpdate", function(player,action)
	if action=="Sync" then send(player) return end
	local s=state(player)
	if not s then return end
	if action=="Cancel" then
		if s.Active and s.Active.PayoutPending then return end
		s.Active=nil
		send(player,"Contract cancelled.")
		return
	end
	local m=definitions[action]
	if not m or not near(player,board) then return end
	if s.Active and not s.Active.PayoutPending and os.time() >= s.Active.Deadline then s.Active=nil end
	if s.Active then send(player,"Finish or cancel your current contract.") return end
	if os.time()-(s.Done[action] or 0)<600 then send(player,"This contract has a 10 minute cooldown.") return end
	s.Active={Id=action,Step=1,Deadline=os.time()+m.Minutes*60}
	send(player,"Contract started. Follow the waypoint.")
end)
Data:OnPlayerLoaded(function(player) state(player) send(player) end)
RemoteService:OnClientReady(send)
if Run:IsStudio() and Data:GetEnvironment()=="Development" then
	local function hook(player)
		player.Chatted:Connect(function(message)
			local key=message:lower():match("^/dallascheck%s+(%w+)$")
			if key=="desk" and player.Character then player.Character:PivotTo(CFrame.new(board+V(0,4,4))) end
			if key=="mural" and player.Character then player.Character:PivotTo(CFrame.new(points.Mural+V(4,4,0))) end
			local names={print="Print",kitchen="Kitchen",market="Market",exchange="Exchange",lofts="Lofts",finish="Return"}
			local destination=key and names[key] and points[names[key]]
			if destination and player.Character then player.Character:PivotTo(CFrame.new(destination+V(0,4,4))) end
		end)
	end
	Players.PlayerAdded:Connect(hook)
	for _,player in Players:GetPlayers() do hook(player) end
end
print(string.format("[DallasDowntown] %d descendants built in %.2fs",#root:GetDescendants(),os.clock()-started))
