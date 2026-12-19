-- SideQuestData
-- Location: ReplicatedStorage > Shared > SideQuestData (ModuleScript)
-- Small side quests: people around Dallas with a quick favor to ask. Walk up to anyone with a
-- yellow "!" over their head and press E. Each quest is a few stops on the sidewalks of the
-- city: pick things up, drop things off, then come back for your reward.
-- Step types:  Go   = walk to each target (deliveries, sightseeing)
--              Find = pick up the item at each target (lost pets, dropped gear)
--              Back = return to the person who gave you the quest

local CityLayout = require(script.Parent:WaitForChild("CityLayout"))
local TownData = require(script.Parent:WaitForChild("TownData"))

local SideQuestData = {}

SideQuestData.Cooldown = 150 -- seconds before the same person has another favor

-- A spot on the sidewalk of block (i, j): side = which edge of the block ("N", "S", "E", "W"),
-- along = how far along that edge (stay away from +-30 where the trees are)
local NORMALS = { N = Vector3.new(0, 0, -1), S = Vector3.new(0, 0, 1), E = Vector3.new(1, 0, 0), W = Vector3.new(-1, 0, 0) }
local function S(i, j, side, along)
	local center = CityLayout.GetBlockCenter(i, j)
	local normal = NORMALS[side]
	local alongDir = Vector3.new(-normal.Z, 0, normal.X)
	return Vector3.new(center.X, CityLayout.GroundTop, center.Z) + normal * 63.5 + alongDir * along, normal
end
SideQuestData.Spot = S

SideQuestData.Quests = {
	LostCat = {
		Title = "Where's Mr. Whiskers?",
		Giver = { Name = "Ms. Pearl", Block = { -4, 0, "E", 10 }, Shirt = Color3.fromRGB(200, 150, 200), Hair = Color3.fromRGB(220, 220, 220) },
		Ask = "Oh, sugar, my cat Mr. Whiskers got out again! He likes the yards to the south. Would you bring him home?",
		Thanks = "Mr. Whiskers! You naughty thing. Bless you, here's a little something.",
		Steps = {
			{ Type = "Find", Text = "Find Mr. Whiskers in the yards to the south (Oak Hollow)", Item = "cat", Targets = { { -5, 2, "N", -20 } } },
			{ Type = "Back", Text = "Bring Mr. Whiskers back to Ms. Pearl" },
		},
		Reward = { Cash = 700, XP = 150 },
	},
	PizzaRun = {
		Title = "Pizza Rush",
		Giver = { Name = "Sal", Block = { 3, 0, "W", 15 }, Shirt = Color3.fromRGB(200, 40, 40), Apron = Color3.fromRGB(245, 245, 240) },
		Ask = "My delivery guy quit, AGAIN. Three hot pies, three addresses. You in? Don't let 'em get cold!",
		Thanks = "Three for three! You're hired. Kidding. Unless...?",
		Steps = {
			{ Type = "Go", Text = "Deliver pizza #1 in Deep Ellum", Item = "pizza", Targets = { { 4, -2, "S", 20 } } },
			{ Type = "Go", Text = "Deliver pizza #2 (east side of Deep Ellum)", Item = "pizza", Targets = { { 3, 1, "E", -40 } } },
			{ Type = "Go", Text = "Deliver pizza #3 Downtown", Item = "pizza", Targets = { { -2, -1, "N", 10 } } },
			{ Type = "Back", Text = "Head back to Sal's" },
		},
		Reward = { Cash = 1400, XP = 250 },
	},
	Groceries = {
		Title = "Granny's Groceries",
		Giver = { Name = "Granny June", Block = { 0, 2, "N", -10 }, Shirt = Color3.fromRGB(120, 160, 220), Hair = Color3.fromRGB(230, 230, 230) },
		Ask = "These bags weigh more than I do, baby. Could you carry them to my apartment down the way?",
		Thanks = "You were raised right. Take this, and don't you argue with me.",
		Steps = {
			{ Type = "Go", Text = "Carry Granny June's groceries to her apartment (Southside)", Item = "bag", Targets = { { -1, 4, "E", 8 } } },
		},
		Reward = { Cash = 450, XP = 100 },
	},
	ArtTour = {
		Title = "Big D Art Walk",
		Giver = { Name = "Kenji the Painter", Block = { 4, -1, "W", -20 }, Shirt = Color3.fromRGB(40, 40, 46), Hat = Color3.fromRGB(230, 60, 90) },
		Ask = "Street art is the soul of this city, man. Go see four of my favorite spots and tell me how they make you feel.",
		Thanks = "You FELT it, right? This city's one big canvas. Here, for your trouble.",
		Steps = {
			{ Type = "Go", Text = "Art stop 1: north end of Deep Ellum", Item = "paint", Targets = { { 3, -2, "S", 0 } } },
			{ Type = "Go", Text = "Art stop 2: Downtown, east of the plaza", Item = "paint", Targets = { { 1, 0, "W", 8 } } },
			{ Type = "Go", Text = "Art stop 3: Southside", Item = "paint", Targets = { { 0, 3, "N", 42 } } },
			{ Type = "Go", Text = "Art stop 4: south end of Deep Ellum", Item = "paint", Targets = { { 4, 1, "N", -8 } } },
			{ Type = "Back", Text = "Tell Kenji what you thought" },
		},
		Reward = { Cash = 1600, XP = 350 },
	},
	LostDog = {
		Title = "Biscuit Ran Off",
		Giver = { Name = "Little Timmy", Block = { -5, -1, "E", -10 }, Shirt = Color3.fromRGB(240, 200, 40), Hat = Color3.fromRGB(40, 90, 180) },
		Ask = "My dog Biscuit chased a squirrel and now he's GONE! He's brown and fluffy. Please find him!",
		Thanks = "BISCUIT! Good boy! Thank you thank you! You can have my allowance!",
		Steps = {
			{ Type = "Find", Text = "Find Biscuit the dog (up north in Oak Hollow)", Item = "dog", Targets = { { -4, -3, "S", 18 } } },
			{ Type = "Back", Text = "Bring Biscuit back to Timmy" },
		},
		Reward = { Cash = 550, XP = 120 },
	},
	BuskerGear = {
		Title = "The Show Must Go On",
		Giver = { Name = "Ray the Busker", Block = { 0, 1, "N", 20 }, Shirt = Color3.fromRGB(150, 90, 40), Hat = Color3.fromRGB(30, 30, 30) },
		Ask = "Some punks scattered my gear all over Downtown. Guitar, mic, amp. I can't play without 'em, friend.",
		Thanks = "Now THAT'S a comeback. This one's for you. *strums* ...and so is this cash.",
		Steps = {
			{ Type = "Find", Text = "Find Ray's guitar, mic and amp around Downtown", Item = "guitar", Targets = { { 1, 1, "N", -18 }, { -1, 0, "E", 8 }, { 0, 1, "W", -42 } } },
			{ Type = "Back", Text = "Bring the gear back to Ray" },
		},
		Reward = { Cash = 900, XP = 200 },
	},
	FoodTruck = {
		Title = "Supply Run",
		Giver = { Name = "Chef Lupe", Block = { 1, 3, "W", 0 }, Shirt = Color3.fromRGB(245, 245, 240), Hat = Color3.fromRGB(245, 245, 240) },
		Ask = "My supplier dropped my crates all over the Design District! Four crates, mijo. My lunch rush depends on you.",
		Thanks = "Mira, every crate! Tacos on me forever. Well, and this.",
		Steps = {
			{ Type = "Find", Text = "Collect 4 supply crates in the Design District (east)", Item = "crate", Targets = { { 3, 3, "N", -18 }, { 4, 3, "W", 8 }, { 3, 4, "N", 18 }, { 5, 2, "W", -8 } } },
			{ Type = "Back", Text = "Bring the crates back to Chef Lupe" },
		},
		Reward = { Cash = 2000, XP = 400 },
	},
	PaperRoute = {
		Title = "Paper Route",
		Giver = { Name = "Paperboy Eli", Block = { -1, -2, "S", 10 }, Shirt = Color3.fromRGB(60, 150, 90), Hat = Color3.fromRGB(200, 40, 40) },
		Ask = "I sprained my ankle and I've got five papers left. Oak Hollow folks get grumpy without their news!",
		Thanks = "All five? You're faster than me with two good ankles! Here's my pay.",
		Steps = {
			{ Type = "Go", Text = "Deliver newspapers to 5 houses in Oak Hollow (west)", Item = "paper", Targets = { { -4, -2, "E", 20 }, { -4, -1, "E", -18 }, { -5, 0, "E", 8 }, { -4, 1, "E", 42 }, { -4, 2, "E", -8 } } },
		},
		Reward = { Cash = 1100, XP = 260 },
	},

	------------------------------------------------------------------
	-- TOWN QUESTS (givers stand in each town's square)
	-- Town targets are { Town = id, x, z } in town-local coordinates (TownData)
	------------------------------------------------------------------
	MallRat = {
		Title = "Mall Rat",
		Giver = { Name = "Brittany", Town = "Plano", At = { 30, 118 }, Shirt = Color3.fromRGB(240, 130, 190), Hair = Color3.fromRGB(240, 210, 120) },
		Ask = "Oh my gosh, I left my shopping bags ALL over Willow Creek Mall. Like, three of them. Could you grab them? Please?",
		Thanks = "You found them! You're literally a lifesaver. Here, take this.",
		Steps = {
			{ Type = "Find", Text = "Find Brittany's 3 shopping bags inside Willow Creek Mall", Item = "bag", Targets = { { Town = "Plano", -88, 230 }, { Town = "Plano", -128, 140 }, { Town = "Plano", -148, 190 } } },
			{ Type = "Back", Text = "Bring the bags back to Brittany" },
		},
		Reward = { Cash = 2500, XP = 450 },
	},
	HOALetters = {
		Title = "Neighborhood Watch",
		Giver = { Name = "Mrs. Henderson", Town = "Plano", At = { 30, 162 }, Shirt = Color3.fromRGB(150, 170, 200), Hair = Color3.fromRGB(200, 170, 110) },
		Ask = "The HOA has standards, dear. Deliver these notices to the houses with untrimmed hedges. Quickly now.",
		Thanks = "Wonderful. Plano stays beautiful thanks to people like us. A little something for you.",
		Steps = {
			{ Type = "Go", Text = "Deliver HOA notices to 4 Plano homes", Item = "paper", Targets = { { Town = "Plano", 70, -131 }, { Town = "Plano", -118, -131 }, { Town = "Plano", 166, -169 }, { Town = "Plano", -118, 41 } } },
		},
		Reward = { Cash = 2200, XP = 400 },
	},
	TowerCourier = {
		Title = "Corporate Courier",
		Giver = { Name = "Mr. Okafor", Town = "Irving", At = { 30, 118 }, Shirt = Color3.fromRGB(40, 50, 70), Hair = Color3.fromRGB(30, 25, 20) },
		Ask = "My courier didn't show and these contracts must be signed today. Las Colinas towers, all three lobbies. Can you run them?",
		Thanks = "Signed, sealed, delivered. You'd do well in business. Here's your fee.",
		Steps = {
			{ Type = "Go", Text = "Deliver contracts to the 3 Las Colinas tower lobbies", Item = "bag", Targets = { { Town = "Irving", -135, 230 }, { Town = "Irving", -143, 160 }, { Town = "Irving", -85, 150 } } },
			{ Type = "Back", Text = "Report back to Mr. Okafor" },
		},
		Reward = { Cash = 2400, XP = 450 },
	},
	DroneCrash = {
		Title = "Drone Down",
		Giver = { Name = "Kevin", Town = "Irving", At = { 30, 162 }, Shirt = Color3.fromRGB(60, 160, 90), Hat = Color3.fromRGB(30, 30, 35) },
		Ask = "My racing drone exploded mid-air, bro. Pieces landed all over Irving. Help me find them?",
		Thanks = "All the parts! I can totally rebuild it. You're a legend. Take this.",
		Steps = {
			{ Type = "Find", Text = "Find 3 pieces of Kevin's drone around Irving", Item = "drone", Targets = { { Town = "Irving", 150, -60 }, { Town = "Irving", -200, -60 }, { Town = "Irving", 220, 180 } } },
			{ Type = "Back", Text = "Bring the parts back to Kevin" },
		},
		Reward = { Cash = 2000, XP = 380 },
	},
	CalfRoundup = {
		Title = "Calf Roundup",
		Giver = { Name = "Rancher Bo", Town = "Mesquite", At = { 30, 118 }, Shirt = Color3.fromRGB(170, 60, 50), Hat = Color3.fromRGB(150, 110, 70) },
		Ask = "Some fool left the gate open and three of my calves ran off into town! Round 'em up for me, partner?",
		Thanks = "Well I'll be. All three! You've got cowboy in you. Here's your pay.",
		Steps = {
			{ Type = "Find", Text = "Round up 3 runaway calves around Mesquite", Item = "calf", Targets = { { Town = "Mesquite", 180, -60 }, { Town = "Mesquite", -170, -40 }, { Town = "Mesquite", 240, 250 } } },
			{ Type = "Back", Text = "Bring the calves back to Rancher Bo" },
		},
		Reward = { Cash = 2300, XP = 420 },
	},
	RodeoBBQ = {
		Title = "Rodeo Grub",
		Giver = { Name = "Miss Dolly", Town = "Mesquite", At = { 30, 162 }, Shirt = Color3.fromRGB(230, 200, 120), Hair = Color3.fromRGB(230, 120, 60) },
		Ask = "The rodeo crew's starvin', sugar. Pick up the brisket at the BBQ Pit and carry it to the arena gate, would ya?",
		Thanks = "Those cowboys'll eat good tonight thanks to you. Here, darlin'.",
		Steps = {
			{ Type = "Go", Text = "Pick up brisket at Mesquite BBQ Pit", Item = "bag", Targets = { { Town = "Mesquite", 20, -112 } } },
			{ Type = "Go", Text = "Carry it to the rodeo arena gate", Item = "bag", Targets = { { Town = "Mesquite", -80, 190 } } },
		},
		Reward = { Cash = 1600, XP = 300 },
	},
	FoulBalls = {
		Title = "Foul Balls",
		Giver = { Name = "Coach Ray", Town = "Arlington", At = { 30, 118 }, Shirt = Color3.fromRGB(40, 70, 160), Hat = Color3.fromRGB(200, 30, 40) },
		Ask = "Batting practice got outta hand. Four game balls are lost in the ballpark. Go find 'em, slugger!",
		Thanks = "That's a home run, kid! Here's a little bonus from the team.",
		Steps = {
			{ Type = "Find", Text = "Find 4 baseballs in Arlington Ballpark", Item = "ball", Targets = { { Town = "Arlington", -78, 220 }, { Town = "Arlington", -98, 155 }, { Town = "Arlington", -63, 190 }, { Town = "Arlington", -118, 240 } } },
			{ Type = "Back", Text = "Bring the balls back to Coach Ray" },
		},
		Reward = { Cash = 2600, XP = 480 },
	},
	TicketRun = {
		Title = "Flyer Run",
		Giver = { Name = "Jasmine", Town = "Arlington", At = { 30, 162 }, Shirt = Color3.fromRGB(250, 200, 50), Hair = Color3.fromRGB(40, 25, 20) },
		Ask = "I'm promoting the big game this weekend! Drop flyers at the arcade, the burger spot and the hotel for me?",
		Thanks = "The whole town's gonna be there! Thanks, here's your cut.",
		Steps = {
			{ Type = "Go", Text = "Drop game flyers at 3 Arlington businesses", Item = "paper", Targets = { { Town = "Arlington", 20, -112 }, { Town = "Arlington", -20, -112 }, { Town = "Arlington", 20, -70 } } },
		},
		Reward = { Cash = 1500, XP = 280 },
	},
}

-- Turn block references into world positions
for id, quest in SideQuestData.Quests do
	quest.Id = id
	local g = quest.Giver.Block
	if quest.Giver.Town then
		-- Town givers: in the town square, facing the main street
		local town = TownData.Get(quest.Giver.Town)
		quest.Giver.Position = TownData.ToWorld(town, quest.Giver.At[1], CityLayout.GroundTop, quest.Giver.At[2])
		quest.Giver.Facing = -town.Side
	else
		quest.Giver.Position, quest.Giver.Facing = S(g[1], g[2], g[3], g[4])
	end
	for _, step in quest.Steps do
		if step.Type == "Back" then
			step.Positions = { quest.Giver.Position }
		else
			step.Positions = {}
			for _, t in step.Targets do
				local position
				if t.Town then
					position = TownData.ToWorld(TownData.Get(t.Town), t[1], CityLayout.GroundTop, t[2])
				else
					position = S(t[1], t[2], t[3], t[4])
				end
				table.insert(step.Positions, position)
			end
		end
	end
end

function SideQuestData.Get(id)
	return SideQuestData.Quests[id]
end

return SideQuestData
