local NPCData = require(script.Parent:WaitForChild("NPCData"))
local Config = require(script.Parent:WaitForChild("Config"))
local TownData = require(script.Parent:WaitForChild("TownData"))

local npc = NPCData.NPCs
local motors = Config.Vehicles.DealershipPosition
local gate = TownData.Mill.Center + Vector3.new(160, 1, 0)

local CareerData = {}
CareerData.Ranks = {
	{ Name = "Trainee", XP = 0, WageFactor = 1, Chores = 2 },
	{ Name = "Specialist", XP = 120, WageFactor = 1.5, Chores = 3 },
	{ Name = "Team Lead", XP = 330, WageFactor = 2.25, Chores = 4 },
}
CareerData.List = {
	{
		Id = "Logistics", Name = "Logistics and deliveries", Area = "Southside and Deep Ellum",
		Level = 1, Wage = 450,
		Route = {
			{ Task = "Pick up the freight manifest", Position = npc.Marco.Position },
			{ Task = "Deliver the freight to Dex", Position = npc.Dex.Position },
			{ Task = "Return the signed manifest", Position = npc.Marco.Position },
			{ Task = "Stage the next dispatch", Position = npc.Marco.Position + Vector3.new(15, 0, 0) },
		},
	},
	{
		Id = "Retail", Name = "Retail and hospitality", Area = "Deep Ellum and Fair Grounds",
		Level = 1, Wage = 350,
		Route = {
			{ Task = "Collect the event stall order", Position = npc.Dex.Position },
			{ Task = "Restock Tia's event counter", Position = npc.Tia.Position },
			{ Task = "Record the stock count", Position = npc.Tia.Position + Vector3.new(10, 0, 0) },
			{ Task = "Return the reorder sheet", Position = npc.Dex.Position },
		},
	},
	{
		Id = "Construction", Name = "Construction", Area = "Trinity Steel Works approach",
		Level = 2, Wage = 575,
		Route = {
			{ Task = "Check in at the mill gate", Position = gate },
			{ Task = "Survey the inbound access road", Position = gate + Vector3.new(55, 0, -55) },
			{ Task = "File the survey at the gate", Position = gate },
			{ Task = "Verify the boundary marker", Position = gate + Vector3.new(27, 0, -28) },
		},
	},
	{
		Id = "Agriculture", Name = "Agriculture and ranching", Area = "Countryside ranches",
		Level = 1, Wage = 450, ChoreEvent = "RanchChore",
	},
	{
		Id = "Automotive", Name = "Automotive services", Area = "Empire Motors and City Hall Plaza",
		Level = 2, Wage = 325,
		Route = {
			{ Task = "Pick up the vehicle inspection sheet", Position = motors },
			{ Task = "Inspect the City Plaza service stop", Position = Config.Bank.ATMPositions[2] },
			{ Task = "File the inspection at Empire Motors", Position = motors },
			{ Task = "Verify the service lane is clear", Position = motors + Vector3.new(12, 0, -12) },
		},
	},
	{
		Id = "Civic", Name = "Public and civic services", Area = "Civic Way town buildings",
		Level = 1, Wage = 425, ChoreEvent = "CivicChore",
	},
}

function CareerData.Get(id)
	for _, career in CareerData.List do
		if career.Id == id then
			return career
		end
	end
	return nil
end

return CareerData
