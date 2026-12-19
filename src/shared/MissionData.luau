-- MissionData
-- Location: ReplicatedStorage > Shared > MissionData (ModuleScript)
-- Every mission in the game. The server reads this to run missions;
-- nothing here can be changed by players.
--
-- Step types:
--   GoTo    = walk to Position
--   TalkTo  = talk to an NPC (Npc = id from NPCData)
--   Collect = pick up items placed at Positions
--   Event   = do something Count times (Event = name from GameEvents: CrewKO, Robbery,
--             RideWheel, BuyHome, Furnish...). Position is optional: where to go.

local TownData = require(script.Parent:WaitForChild("TownData"))

-- A spot in a town (town-local x across the main street, z along it)
local function townSpot(id, x, z)
	return TownData.ToWorld(TownData.Get(id), x, 0.6, z)
end

local MissionData = {}

-- The order missions are suggested in
MissionData.Order = {
	"Welcome", "FirstDelivery", "FirstShift", "BigDTour", "PropertyScout", "ScrapRun",
	"OpenForBusiness", "LemonadeLegend", "LookThePart", "SpreadOut", "TurfWar", "HomeSweetHome", "RushHourHustle", "SkyHigh", "LostKeys", "MidnightRun", "NightPatrol", "LandSurvey", "DomeDay", "SupplyChain", "GrowingPains",
	"StreetRace", "SkylinePower", "Collector", "BigShipment", "FoodCourt", "LivingLarge", "CityTour", "Undercover", "Kingpin", "EmpireDeal",
	"MarketDay", "NeonNights", "VIPEscort", "Blackout", "HighRoller", "Smuggler", "CrewWar",
	"CityCouncil", "LandGrab", "Heist", "DockTakeover", "Election", "CityLandlord", "GoodNeighbor", "RoadTrip", "SideHustle", "BankJob", "SmallTownHero", "HotGoods", "FoodieTour", "GreatOutdoors", "NeedForSpeed", "GameDay", "ArmedAndReady", "LBJLegend", "CountryRoads", "CivicDuty", "RanchHand", "RoadFood", "GoodCitizen", "InteriorDesigner", "RustAndGlory", "DreamHome", "HiredHelp", "CurbAppeal", "FullStaff", "TycoonMogul", "FranchiseKing", "TopOfTheWorld", "KingOfTheCity",
}

MissionData.Missions = {
	FirstShift = {
		Title = "First Shift",
		Giver = "Mayor",
		RequiredLevel = 1,
		Requires = "Welcome",
		Offer = "Dallas needs people on its payroll. Open Careers, pick a job, and finish your first shift.",
		Steps = {
			{ Type = "Have", Have = "CareerShifts", Text = "Complete a career shift and collect your wages" },
			{ Type = "TalkTo", Npc = "Mayor", Text = "Tell the Mayor how your first shift went" },
		},
		Reward = { Cash = 200, XP = 90 },
	},
	------------------------------------------------------------------
	-- CITY PROPERTIES: buy stores all over Dallas
	------------------------------------------------------------------
	SpreadOut = {
		Title = "Spread Out",
		Giver = "Rosa",
		RequiredLevel = 5,
		Requires = "LookThePart",
		Offer = "One plot is a business. Stores all over town? That's an empire, honey. Look for the red FOR SALE signs by the doors. Southside is cheap. Start there.",
		Steps = {
			{ Type = "Have", Have = "Properties", Text = "Own any city property" },
			{ Type = "Event", Event = "CollectProperty", Count = 1500, Text = "Collect $1,500 from your property tills (go back to the signs)" },
			{ Type = "TalkTo", Text = "Tell Rosa you're a landlord now", Npc = "Rosa", Reply = "Feels good when the city pays YOU rent, doesn't it? Keep buying." },
		},
		Reward = { Cash = 8000, XP = 1200 },
	},

	GoodNeighbor = {
		Title = "Good Neighbor",
		Giver = "Rosa",
		RequiredLevel = 6,
		Requires = "SpreadOut",
		Offer = "Money opens doors, honey, but people open hearts. See the folks with a yellow '!' over their heads? Help them out. A name everyone loves is worth more than gold.",
		Steps = {
			{ Type = "Event", Event = "SideQuest", Count = 3, Text = "Help 3 people around the city (look for a yellow '!' and press E)" },
			{ Type = "Event", Event = "SideQuest", Count = 5, Text = "Help 5 more people (the same folks have new favors after a while)" },
			{ Type = "TalkTo", Text = "Tell Rosa about your good deeds", Npc = "Rosa", Reply = "Ms. Pearl called me crying happy tears about her cat. That's how you build a REAL empire." },
		},
		Reward = { Cash = 12000, XP = 2500 },
	},

	------------------------------------------------------------------
	-- OUT OF TOWN: the towns around Dallas, the hustle and bank heists
	------------------------------------------------------------------
	RoadTrip = {
		Title = "Road Trip",
		Giver = "Dex",
		RequiredLevel = 4,
		Requires = "LemonadeLegend",
		Offer = "Dallas is big, but the money's spread out, my friend. Take the highways out of the city and see the towns: Plano, Irving, Mesquite, Arlington. Every town has people who need help and traders who pay.",
		Steps = {
			{ Type = "GoTo", Text = "Drive north to Plano (take the highway out of the north edge of Dallas)", Position = townSpot("Plano", 0, -120), Radius = 45 },
			{ Type = "GoTo", Text = "Drive west to Irving", Position = townSpot("Irving", 0, -120), Radius = 45 },
			{ Type = "GoTo", Text = "Drive south to Arlington", Position = townSpot("Arlington", 0, -120), Radius = 45 },
			{ Type = "GoTo", Text = "Drive east to Mesquite", Position = townSpot("Mesquite", 0, -120), Radius = 45 },
			{ Type = "TalkTo", Text = "Tell Dex what you saw", Npc = "Dex", Reply = "Four towns, four markets. Now you see it. Buy low in one, sell high in another." },
		},
		Reward = { Cash = 3000, XP = 900 },
	},

	SideHustle = {
		Title = "Side Hustle",
		Giver = "Dex",
		RequiredLevel = 5,
		Requires = "RoadTrip",
		Offer = "Everybody's going crazy for Lone Star Fizz. Big Mo at the Design District Depot sells cases cheap. Slim in Deep Ellum pays more. Look for the green $ over their heads.",
		Steps = {
			{ Type = "Event", Event = "HustleBuy", Count = 5, Text = "Buy 5 goods from a trader (Big Mo, Design District)" },
			{ Type = "Event", Event = "HustleSale", Count = 2, Text = "Sell goods to traders 2 times" },
			{ Type = "Event", Event = "HustleProfit", Count = 1500, Text = "Make $1,500 profit trading" },
			{ Type = "TalkTo", Text = "Report to Dex", Npc = "Dex", Reply = "That's the hustle. Watch the prices, they change every 10 minutes." },
		},
		Reward = { Cash = 4000, XP = 1200 },
	},

	HotGoods = {
		Title = "Hot Goods",
		Giver = "Dex",
		RequiredLevel = 11,
		Requires = "SideHustle",
		Offer = "Ricky in Irving has Pulse 5 consoles. Don't ask where from. Plano and Mesquite pay crazy money for them. Just know: somebody might snitch, and the cops take hot stuff if they bust you.",
		Steps = {
			{ Type = "Event", Event = "Hustle_Pulse", Text = "Sell Pulse 5 consoles to a trader" },
			{ Type = "Event", Event = "HustleProfit", Count = 25000, Text = "Make $25,000 profit trading" },
			{ Type = "TalkTo", Text = "Talk to Dex", Npc = "Dex", Reply = "Now you're a real trader. Dusty in Mesquite has HyperCore GPUs when you're ready for the big leagues." },
		},
		Reward = { Cash = 20000, XP = 5000 },
	},

	BankJob = {
		Title = "The Bank Job",
		Giver = "Vince",
		RequiredLevel = 8,
		Requires = "RoadTrip",
		Offer = "Every bank in Dallas and the towns has a vault in the back. Walk in, get behind the tellers, crack it. Ten seconds and the alarm screams. Grab every cart of cash and lose the cops. You in?",
		Steps = {
			{ Type = "Event", Event = "BankHeist", Text = "Crack a bank vault (any bank, hold F at the vault)" },
			{ Type = "Event", Event = "HeistClean", Text = "Grab all 4 cash carts before the vault closes" },
			{ Type = "Event", Event = "LostCops", Text = "Lose the police" },
			{ Type = "TalkTo", Text = "Meet Vince", Npc = "Vince", Reply = "Ha! The whole city's talking about it. You've got nerve, I'll give you that." },
		},
		Reward = { Cash = 15000, XP = 4000 },
	},

	SmallTownHero = {
		Title = "Small Town Hero",
		Giver = "Mayor",
		RequiredLevel = 7,
		Requires = "RoadTrip",
		Offer = "Our neighbors in Plano, Irving, Mesquite and Arlington could use a hand. Folks with a yellow '!' in each town square need favors. Make Dallas look good.",
		Steps = {
			{ Type = "Event", Event = "SideQuest", Count = 4, Text = "Help 4 people (town squares have new faces with a yellow '!')" },
			{ Type = "TalkTo", Text = "Report to the Mayor", Npc = "Mayor", Reply = "Four towns singing your praises. Dallas thanks you." },
		},
		Reward = { Cash = 10000, XP = 2500 },
	},

	NeedForSpeed = {
		Title = "Need for Speed",
		Giver = "Tia",
		RequiredLevel = 4,
		Requires = "LemonadeLegend",
		Offer = "Honey, the real action in this town is on the street after dark. Look for the green start gates with the checkered banners. Roll in, hit START, and burn rubber!",
		Steps = {
			{ Type = "Event", Event = "StreetRace", Count = 2, Text = "Finish 2 street races (drive into a green START gate)" },
			{ Type = "Event", Event = "RaceGold", Text = "Win a GOLD medal in any race" },
			{ Type = "TalkTo", Text = "Tell Tia about your win", Npc = "Tia", Reply = "Gold! You drive like the cops are already behind you. I love it." },
		},
		Reward = { Cash = 5000, XP = 1500 },
	},

	LBJLegend = {
		Title = "LBJ Legend",
		Giver = "Tia",
		RequiredLevel = 12,
		Requires = "NeedForSpeed",
		Offer = "The LBJ Grand Prix: all the way around Dallas on I-635. The start gate's where US-75 crosses the loop, north of the city. Only legends finish it fast.",
		Steps = {
			{ Type = "Event", Event = "Race_LBJGrandPrix", Text = "Finish the LBJ Grand Prix (I-635 loop)" },
			{ Type = "TalkTo", Text = "Celebrate with Tia", Npc = "Tia", Reply = "Around the whole city! They're gonna name a lane after you." },
		},
		Reward = { Cash = 20000, XP = 6000 },
	},

	DomeDay = {
		Title = "Dome Day",
		Giver = "Tia",
		RequiredLevel = 6,
		Requires = "RoadTrip",
		Offer = "The Big D Dome by Arlington is the biggest stadium in Texas. Eighty thousand seats! Go walk out onto that field, baby. Football's coming to Dallas Empire.",
		Steps = {
			{ Type = "GoTo", Text = "Go to the Big D Dome (east of Arlington)", Position = TownData.Dome.Center + Vector3.new(-220, 0.6, 0), Radius = 40 },
			{ Type = "Event", Event = "DomeField", Text = "Walk through a tunnel onto the field" },
			{ Type = "TalkTo", Text = "Tell Tia how it felt", Npc = "Tia", Reply = "Goosebumps, right? Wait till it's game day." },
		},
		Reward = { Cash = 3500, XP = 1000 },
	},

	GreatOutdoors = {
		Title = "The Great Outdoors",
		Giver = "Mayor",
		RequiredLevel = 3,
		Requires = "LemonadeLegend",
		Offer = "All work and no play! Take a break. Hike Cedar Ridge northwest of the city, and take a swim in White Rock Lake northeast. Both are off the I-635 loop corners.",
		Steps = {
			{ Type = "Event", Event = "HikeSummit", Text = "Hike the Cedar Ridge Trail to the summit (start at the trailhead gate)" },
			{ Type = "Event", Event = "SwimFinish", Text = "Do the White Rock Swim (start gate on the beach)" },
			{ Type = "TalkTo", Text = "Tell the Mayor about your trip", Npc = "Mayor", Reply = "Fresh air suits you! Texas is beautiful once you get out of the traffic." },
		},
		Reward = { Cash = 3000, XP = 1200 },
	},

	FoodieTour = {
		Title = "Foodie Tour",
		Giver = "Rosa",
		RequiredLevel = 2,
		Requires = "LemonadeLegend",
		Offer = "To run food businesses, you've got to know food, mijo. Go eat around Dallas: a taqueria, a BBQ smokehouse, a pizzeria and a wok house. Learn from the best!",
		Steps = {
			{ Type = "Event", Event = "Enter_Taqueria", Text = "Visit a taqueria (try Taqueria El Sol or Tex-Mex Express)" },
			{ Type = "Event", Event = "Enter_BBQ", Text = "Visit a BBQ smokehouse (Big D BBQ, Mesquite BBQ Pit)" },
			{ Type = "Event", Event = "Enter_Pizzeria", Text = "Visit a pizzeria (Pecan Street Pizza)" },
			{ Type = "Event", Event = "Eat", Count = 3, Text = "Order 3 things to eat" },
			{ Type = "TalkTo", Text = "Tell Rosa what you learned", Npc = "Rosa", Reply = "Good food, good vibes, good money. Now you get it!" },
		},
		Reward = { Cash = 2500, XP = 800 },
	},

	ArmedAndReady = {
		Title = "Armed and Ready",
		Giver = "Vince",
		RequiredLevel = 6,
		Requires = "RoadTrip",
		Offer = "Lone Star Outfitters got new stock: a Six-Shooter, a Coach Gun, a Ranch Hand lever rifle. The Red River Kings are getting bolder. Gear up.",
		Steps = {
			{ Type = "Have", Have = "Weapons", Text = "Own a weapon from Lone Star Outfitters" },
			{ Type = "Event", Event = "CrewKO", Count = 5, Text = "Knock out 5 rival crew members" },
			{ Type = "TalkTo", Text = "Report to Vince", Npc = "Vince", Reply = "Now they'll think twice before they roll through Southside." },
		},
		Reward = { Cash = 6000, XP = 1800 },
	},

	CityLandlord = {
		Title = "City Landlord",
		Giver = "Rosa",
		RequiredLevel = 16,
		Requires = "SpreadOut",
		Offer = "Southside, Deep Ellum, Uptown, Downtown. Own a piece of every one and nobody in this city can ignore you.",
		Steps = {
			{ Type = "Have", Have = "Property:Deep Ellum", Text = "Own a property in Deep Ellum" },
			{ Type = "Have", Have = "Property:Uptown", Text = "Own a property in Uptown" },
			{ Type = "Have", Have = "Property:Downtown", Text = "Own a property Downtown" },
			{ Type = "Have", Have = "PropertyUpgrades", Count = 5, Text = "Have 5 property upgrades" },
			{ Type = "Event", Event = "CollectProperty", Count = 100000, Text = "Collect $100,000 from property tills" },
			{ Type = "TalkTo", Text = "Celebrate with Rosa", Npc = "Rosa", Reply = "Four neighborhoods, one name on every deed. Yours. I'm proud of you, honey." },
		},
		Reward = { Cash = 150000, XP = 9000 },
	},

	------------------------------------------------------------------
	-- AROUND TOWN: walk-in shops and the Empire Sky Tower
	------------------------------------------------------------------
	LookThePart = {
		Title = "Look the Part",
		Giver = "Rosa",
		RequiredLevel = 3,
		Requires = "LemonadeLegend",
		Offer = "Nobody buys from a mogul who looks like a mess, honey. Get a fresh cut, pick up something sharp, then come let me look at you.",
		Steps = {
			{ Type = "Event", Event = "Enter_Barber", Text = "Walk into a barber shop (Fresh Cuts Barber in Southside, or Two-Step Tattoo)" },
			{ Type = "Event", Event = "Eat", Text = "Buy a Fresh Cut (or anything at the shop)" },
			{ Type = "Event", Event = "Enter_Boutique", Text = "Shop a boutique (Uptown or Deep Ellum: boots, jewelry, vintage)" },
			{ Type = "Event", Event = "Enter_Spa", Text = "Treat yourself at the Golden Spur Spa (Uptown)" },
			{ Type = "TalkTo", Text = "Show Rosa the new look", Npc = "Rosa", Reply = "Now THAT is a business owner. People trust a sharp suit." },
		},
		Reward = { Cash = 2500, XP = 450 },
	},

	SkyHigh = {
		Title = "Sky High",
		Giver = "Dex",
		RequiredLevel = 6,
		Requires = "BigDTour",
		Offer = "Have you SEEN the Empire Sky Tower? Tallest thing in Dallas! The lobby's all marble, and the Sky Deck... whoo! Go see it. Go go go!",
		Steps = {
			{ Type = "GoTo", Text = "Go to the Empire Sky Tower (Downtown, south-west of the plaza)", Position = Vector3.new(-170, 0.6, 122) },
			{ Type = "Event", Event = "SkyDeck", Text = "Take the lobby elevator to the Sky Deck (floor 50)" },
			{ Type = "Event", Event = "Enter_AutoShop", Text = "Back on the ground: visit Trinity Tires & Auto in Southside" },
			{ Type = "TalkTo", Text = "Tell Dex about the view", Npc = "Dex", Reply = "Floor 50! Now imagine floor 100. The penthouse. Someday, right? Someday!" },
		},
		Reward = { Cash = 5000, XP = 800 },
	},

	TopOfTheWorld = {
		Title = "Top of the World",
		Giver = "Mayor",
		RequiredLevel = 30,
		Requires = "SkyHigh",
		Offer = "Only a handful of people have ever stood in the Sky Penthouse. You've earned a key. Go up there, look down at your city... and then come tell me you're still humble.",
		Steps = {
			{ Type = "Event", Event = "SkyPenthouse", Text = "Ride the Empire Sky Tower elevator to the Sky Penthouse (floor 100)" },
			{ Type = "Event", Event = "Helipad", Text = "Climb up to the rooftop helipad" },
			{ Type = "TalkTo", Text = "Report back to the Mayor at City Hall", Npc = "Mayor", Reply = "From up there, the whole city looks like yours. Funny thing is... it kind of is." },
		},
		Reward = { Cash = 250000, XP = 12000 },
	},

	------------------------------------------------------------------
	-- TYCOON: run your businesses (serve, upgrade, collect, grow)
	------------------------------------------------------------------
	LemonadeLegend = {
		Title = "Lemonade Legend",
		Giver = "Rosa",
		RequiredLevel = 2,
		Requires = "OpenForBusiness",
		Offer = "Every empire starts with a sour lemon and a sweet smile, honey. Go work your stand: serve the line, fix it up, and bring in some real money.",
		Steps = {
			{ Type = "Event", Event = "Serve_Lemonade", Count = 5, Text = "Serve 5 customers at your Lemonade Stand (stand at the counter, press E)" },
			{ Type = "Have", Have = "BusinessUpgrades", Count = 3, Text = "Have 3 business upgrades" },
			{ Type = "Event", Event = "Collect", Count = 300, Text = "Collect $300 from your Cash Register" },
			{ Type = "TalkTo", Text = "Show Rosa your numbers", Npc = "Rosa", Reply = "Look at that line! Level 4 turns it into a proper stand with a lemon tree. Keep squeezing." },
		},
		Reward = { Cash = 1200, XP = 300 },
	},

	RushHourHustle = {
		Title = "Rush Hour Hustle",
		Giver = "Rosa",
		RequiredLevel = 4,
		Requires = "LemonadeLegend",
		Offer = "When the lunch crowd hits, you'd better be behind that counter. Rush hours pay double tips. Don't miss them.",
		Steps = {
			{ Type = "Event", Event = "Serve", Count = 15, Text = "Serve 15 customers at any of your businesses" },
			{ Type = "Event", Event = "RushServe", Count = 5, Text = "Serve 5 customers during a RUSH HOUR (watch for the alert)" },
			{ Type = "Event", Event = "Collect", Count = 2500, Text = "Collect $2,500 from your Cash Register" },
			{ Type = "TalkTo", Text = "Report to Rosa on Empire Row", Npc = "Rosa", Reply = "That's hustle. Customers remember who served them fast." },
		},
		Reward = { Cash = 4000, XP = 700 },
	},

	GrowingPains = {
		Title = "Growing Pains",
		Giver = "Rosa",
		RequiredLevel = 6,
		Requires = "RushHourHustle",
		Offer = "Small businesses stay small if you let them. Pour money back in until one of them turns into something bigger. Then keep going.",
		Steps = {
			{ Type = "Have", Have = "BusinessUpgrades", Count = 6, Text = "Have 6 business upgrades" },
			{ Type = "Have", Have = "BusinessStages", Count = 1, Text = "Reach 1 business stage milestone" },
			{ Type = "Event", Event = "Serve", Count = 20, Text = "Serve 20 customers" },
			{ Type = "Event", Event = "Collect", Count = 8000, Text = "Collect $8,000 from your Cash Register" },
			{ Type = "TalkTo", Text = "Bring Rosa the books", Npc = "Rosa", Reply = "Now THAT is a real business. Bankers are going to start returning your calls." },
		},
		Reward = { Cash = 12000, XP = 1400 },
	},

	FoodCourt = {
		Title = "Big D Food Court",
		Giver = "Marco",
		RequiredLevel = 9,
		Requires = "GrowingPains",
		Offer = "Hot dogs, coffee, burgers. You feed this neighborhood, you own this neighborhood. Show me you can run the whole food court.",
		Steps = {
			{ Type = "Event", Event = "Serve_HotDog", Count = 8, Text = "Serve 8 customers at your Hot Dog stand" },
			{ Type = "Event", Event = "Serve_Coffee", Count = 8, Text = "Serve 8 customers at your Coffee shop" },
			{ Type = "Event", Event = "Serve_Burger", Count = 10, Text = "Open the Burger Joint and serve 10 customers inside" },
			{ Type = "Have", Have = "BurgerUpgrades", Count = 3, Text = "Have 3 Burger Joint upgrades (level 4 adds a drive-thru)" },
			{ Type = "Event", Event = "Collect", Count = 25000, Text = "Collect $25,000 from your Cash Register" },
			{ Type = "TalkTo", Text = "Have a burger with Marco", Npc = "Marco", Reply = "Best burger in Dallas, and you didn't even cook it. That's ownership." },
		},
		Reward = { Cash = 30000, XP = 2600 },
	},

	NeonNights = {
		Title = "Neon Nights",
		Giver = "Dex",
		RequiredLevel = 12,
		Requires = "FoodCourt",
		Offer = "Daytime money is cute. Night money is where it's at! Arcade by day, club by night, and you never close. Never!",
		Steps = {
			{ Type = "Event", Event = "Serve_Arcade", Count = 15, Text = "Serve 15 customers at your Arcade prize counter" },
			{ Type = "Have", Have = "ArcadeUpgrades", Count = 4, Text = "Have 4 Arcade upgrades" },
			{ Type = "Event", Event = "Serve_Nightclub", Count = 15, Text = "Open Club Lone Star and serve 15 customers at the bar" },
			{ Type = "Event", Event = "RushServe", Count = 10, Text = "Work 10 customers during rush hours" },
			{ Type = "TalkTo", Text = "Meet Dex in Deep Ellum", Npc = "Dex", Reply = "Searchlights, velvet rope, a line around the block. You're nightlife royalty now!" },
		},
		Reward = { Cash = 90000, XP = 5000 },
	},

	HiredHelp = {
		Title = "Hired Help",
		Giver = "Rosa",
		RequiredLevel = 5,
		Requires = "GrowingPains",
		Offer = "Honey, a boss doesn't flip every burger herself. Open EMPIRE, go to STAFF and hire people to work the counter for you.",
		Steps = {
			{ Type = "Have", Have = "Workers", Count = 2, Text = "Have 2 workers (EMPIRE button > STAFF)" },
			{ Type = "Event", Event = "Collect", Count = 5000, Text = "Collect $5,000 from your register" },
			{ Type = "TalkTo", Text = "Tell Rosa your crew is working", Npc = "Rosa", Reply = "Look at you, signing paychecks. That's how empires grow." },
		},
		Reward = { Cash = 6000, XP = 900 },
	},

	CurbAppeal = {
		Title = "Curb Appeal",
		Giver = "Rosa",
		RequiredLevel = 6,
		Requires = "HiredHelp",
		Offer = "People spend more where it looks nice. Pave that lot, plant some palms, put your NAME up in lights. EMPIRE > UPGRADES.",
		Steps = {
			{ Type = "Have", Have = "Upgrades", Count = 3, Text = "Own 3 empire upgrades (EMPIRE > UPGRADES)" },
			{ Type = "Have", Have = "Managers", Count = 1, Text = "Hire a manager (the business must be Lv 5)" },
			{ Type = "TalkTo", Text = "Show Rosa your new look", Npc = "Rosa", Reply = "Your name in neon! Now THAT'S a Dallas business." },
		},
		Reward = { Cash = 25000, XP = 2500 },
	},

	FullStaff = {
		Title = "Full Staff",
		Giver = "Rosa",
		RequiredLevel = 14,
		Requires = "CurbAppeal",
		Offer = "Every counter covered, every business managed. Then build the big stuff: the van, the golden register.",
		Steps = {
			{ Type = "Have", Have = "Workers", Count = 6, Text = "Have a worker at all 6 businesses (EMPIRE > STAFF)" },
			{ Type = "Have", Have = "Managers", Count = 4, Text = "Have 4 managers" },
			{ Type = "Have", Have = "Upgrades", Count = 7, Text = "Own 7 empire upgrades" },
			{ Type = "TalkTo", Text = "Report to Rosa", Npc = "Rosa", Reply = "Fully staffed and shining. You're not a hustler anymore. You're an employer." },
		},
		Reward = { Cash = 400000, XP = 15000 },
	},

	FranchiseKing = {
		Title = "Franchise King",
		Giver = "Rosa",
		RequiredLevel = 22,
		Requires = "FullStaff",
		Offer = "Max out every business to level 10. Then franchise the whole thing, sell the name, and build it all again bigger. That's real money, baby.",
		Steps = {
			{ Type = "Have", Have = "Franchises", Count = 1, Text = "Franchise your empire (EMPIRE > FRANCHISE, needs every business at Lv 10)" },
			{ Type = "Have", Have = "Businesses", Count = 6, Text = "Rebuild all 6 businesses" },
			{ Type = "TalkTo", Text = "Celebrate with Rosa", Npc = "Rosa", Reply = "Your stands are all over Texas now. And you're just getting started." },
		},
		Reward = { Cash = 2000000, XP = 60000 },
	},

	TycoonMogul = {
		Title = "Tycoon Mogul",
		Giver = "Rosa",
		RequiredLevel = 20,
		Requires = "NeonNights",
		Offer = "Last lesson, honey. Every business at the top of its game, money pouring in, and you behind every counter when it counts.",
		Steps = {
			{ Type = "Have", Have = "BusinessUpgrades", Count = 20, Text = "Have 20 business upgrades" },
			{ Type = "Have", Have = "BusinessStages", Count = 3, Text = "Reach 3 business stage milestones" },
			{ Type = "Event", Event = "Serve", Count = 100, Text = "Serve 100 customers" },
			{ Type = "Event", Event = "Collect", Count = 250000, Text = "Collect $250,000 from your Cash Register" },
			{ Type = "TalkTo", Text = "Sit down with Rosa", Npc = "Rosa", Reply = "Every square foot of your plot is printing money. I couldn't have closed it better myself." },
		},
		Reward = { Cash = 400000, XP = 14000 },
	},

	------------------------------------------------------------------
	-- LANDMARKS, HOMES AND TURF (long multi-part missions)
	------------------------------------------------------------------
	BigDTour = {
		Title = "Big D Sightseeing",
		Giver = "Mayor",
		RequiredLevel = 2,
		Requires = "FirstDelivery",
		Offer = "You can't run this city if you don't know it. Take the grand tour: Reunion Tower, the Big D Bank Tower, Lone Star Stadium and the Texas Star. Then come tell me what you saw.",
		Steps = {
			{ Type = "GoTo", Text = "Go to Reunion Tower (downtown, west of the plaza)", Position = Vector3.new(-340, 0.6, -144) },
			{ Type = "Event", Event = "ObservationDeck", Text = "Ride the elevator to the observation deck", Position = Vector3.new(-340, 0.6, -161) },
			{ Type = "GoTo", Text = "Visit the Big D Bank Tower (the green one)", Position = Vector3.new(170, 0.6, -128) },
			{ Type = "Event", Event = "Enter_Bank", Text = "Step inside Big D Bank", Position = Vector3.new(170, 0.6, -136) },
			{ Type = "Event", Event = "Deposit", Text = "Open an account: deposit any amount at a teller" },
			{ Type = "TalkTo", Text = "Head east and meet Tia outside Lone Star Stadium", Npc = "Tia", Reply = "Welcome to the Fair Grounds, sugar! Go stand on that field. Feel the roar!" },
			{ Type = "Event", Event = "StadiumField", Text = "Walk through a tunnel onto the stadium field", Position = Vector3.new(850, 0.6, 0) },
			{ Type = "Event", Event = "RideWheel", Text = "Ride the Texas Star at Lone Star Thrills", Position = Vector3.new(783, 0.6, 170) },
			{ Type = "TalkTo", Text = "Tell the Mayor about your tour", Npc = "Mayor", Reply = "Now you know Big D. Every landmark, every corner. Now go make your mark on it." },
		},
		Reward = { Cash = 3500, XP = 600 },
	},

	HomeSweetHome = {
		Title = "Home Sweet Home",
		Giver = "Rosa",
		RequiredLevel = 5,
		Requires = "BigDTour",
		Offer = "A real player needs a real address. Save up, see my friend Carla at Lone Star Realty in Uptown, and buy yourself a place. Then make it nice.",
		Steps = {
			{ Type = "Event", Event = "Enter_Realty", Text = "Visit Lone Star Realty in Uptown (look for HOMES FOR SALE)" },
			{ Type = "Have", Have = "Homes", Text = "Own a home (the Trinity River Trailer costs $15,000)" },
			{ Type = "Have", Have = "Furniture", Count = 3, Text = "Have 3 furnished spots across your homes" },
			{ Type = "TalkTo", Text = "Invite Rosa to see the place", Npc = "Rosa", Reply = "Look at you, a homeowner! Comfy homes make for happy businesses. Keep decorating." },
		},
		Reward = { Cash = 6000, XP = 900 },
	},

	TurfWar = {
		Title = "Turf War",
		Giver = "Vince",
		RequiredLevel = 4,
		Requires = "BigDTour",
		Offer = "The Red River Kings think Southside is theirs. It ain't. Gear up at Lone Star Outfitters and show 'em who runs these streets.",
		Steps = {
			{ Type = "Have", Have = "Weapons", Text = "Own a weapon from Lone Star Outfitters" },
			{ Type = "Event", Event = "CrewKO", Count = 5, Text = "Knock out 5 Red River Kings (Southside / Design District)" },
			{ Type = "TalkTo", Text = "Check in with Vince", Npc = "Vince", Reply = "Not bad. But they're regrouping by the tracks. Finish it." },
			{ Type = "Event", Event = "CrewKO", Count = 8, Text = "They're regrouping! Knock out 8 more" },
			{ Type = "TalkTo", Text = "Report back to Vince", Npc = "Vince", Reply = "Southside breathes easy tonight. You got heart, kid." },
		},
		Reward = { Cash = 6000, XP = 950 },
	},

	MidnightRun = {
		Title = "Midnight Run",
		Giver = "Vince",
		RequiredLevel = 6,
		Requires = "TurfWar",
		Offer = "Registers are fullest after dark. Hit two stores, ditch the cops, then lay low somewhere with good food. Classic Southside night.",
		Steps = {
			{ Type = "Event", Event = "Robbery", Count = 2, Text = "Rob 2 store registers (they pay more at night)" },
			{ Type = "Event", Event = "LostCops", Text = "Lose the cops (fog helps!)" },
			{ Type = "Event", Event = "Enter_Restaurant", Text = "Lay low inside a restaurant (diner, taqueria, BBQ, pizza...)" },
			{ Type = "Event", Event = "Eat", Text = "Order something to eat" },
			{ Type = "TalkTo", Text = "Meet Vince to split the take", Npc = "Vince", Reply = "Clean work. Nobody saw nothing, and you even got brisket out of it." },
		},
		Reward = { Cash = 9000, XP = 1200 },
	},

	GameDay = {
		Title = "Game Day",
		Giver = "Tia",
		RequiredLevel = 8,
		Requires = "BigDTour",
		Offer = "Big game tonight at Lone Star Stadium and I've got the promo rights! Grab supplies from Marco, round up the game balls, then help me hype the crowd at the park.",
		Steps = {
			{ Type = "TalkTo", Text = "Pick up the game-day supplies from Marco", Npc = "Marco", Reply = "Foam fingers, banners, the works. Tia owes me." },
			{ Type = "GoTo", Text = "Bring them to Lone Star Stadium", Position = Vector3.new(778, 0.6, 0) },
			{ Type = "Collect", Text = "Gather the game footballs on the field", Item = "Package", Positions = {
				Vector3.new(832, 0.6, -10), Vector3.new(858, 0.6, 9), Vector3.new(872, 0.6, -6), Vector3.new(826, 0.6, 12),
			} },
			{ Type = "Event", Event = "RideDrop", Text = "Hype video: ride the Big D Drop at Lone Star Thrills", Position = Vector3.new(783, 0.6, 170) },
			{ Type = "Event", Event = "RideCarousel", Text = "Film the carousel for the kids' ad" },
			{ Type = "Event", Event = "RideWheel", Text = "Sunset shot from the Texas Star" },
			{ Type = "TalkTo", Text = "Bring the footage to Tia", Npc = "Tia", Reply = "JACKPOT! The jumbotron's gonna love this. You're my new favorite promoter." },
		},
		Reward = { Cash = 14000, XP = 1600 },
	},

	SkylinePower = {
		Title = "Skyline Power",
		Giver = "Dex",
		RequiredLevel = 11,
		Requires = "GameDay",
		Offer = "Investors are coming to town. Show up in a nice car, put money in the bank where they can see it, and meet them at the top of Reunion Tower.",
		Steps = {
			{ Type = "Have", Have = "Vehicles", Text = "Own a vehicle" },
			{ Type = "GoTo", Text = "Drive to the Big D Bank Tower", Position = Vector3.new(170, 0.6, -128) },
			{ Type = "Event", Event = "Deposit", Text = "Deposit cash at a teller inside", Position = Vector3.new(170, 0.6, -136) },
			{ Type = "Event", Event = "ObservationDeck", Text = "Meet the investors on the Reunion Tower deck", Position = Vector3.new(-340, 0.6, -152) },
			{ Type = "TalkTo", Text = "Get Rosa to close the deal", Npc = "Rosa", Reply = "They signed. Dallas money talks, and it's talking to US." },
			{ Type = "TalkTo", Text = "Celebrate with Dex", Npc = "Dex", Reply = "Two-Step's moving uptown, baby! Couldn't have done it without you." },
		},
		Reward = { Cash = 25000, XP = 2400 },
	},

	LivingLarge = {
		Title = "Living Large",
		Giver = "Rosa",
		RequiredLevel = 15,
		Requires = "HomeSweetHome",
		Offer = "The studio was cute. Now it's time to live like a boss. Fill your place with the good stuff, then trade up to something bigger.",
		Steps = {
			{ Type = "Have", Have = "Furniture", Count = 8, Text = "Have 8 furnished spots across your homes" },
			{ Type = "Event", Event = "Enter_Realty", Text = "Go back to Lone Star Realty" },
			{ Type = "Have", Have = "BiggerHome", Text = "Own a tier 2 or larger home" },
			{ Type = "Have", Have = "ActiveFurniture", Count = 6, Text = "Have 6 furnished spots in your active home" },
			{ Type = "TalkTo", Text = "Throw a housewarming for Rosa", Npc = "Rosa", Reply = "Now THIS is a boss's house. I'm proud of you, partner." },
		},
		Reward = { Cash = 60000, XP = 4000 },
	},

	Welcome = {
		Title = "Welcome to the City",
		Giver = "Mayor",
		RequiredLevel = 1,
		Requires = nil, -- mission that must be finished first
		Offer = "New in town? Let me show you around. Visit an ATM here on the plaza, then go meet Rosa up north. She deals in land.",
		Steps = {
			{ Type = "GoTo", Text = "Visit an ATM on the City Plaza", Position = Vector3.new(25, 0.6, 22) },
			{
				Type = "TalkTo",
				Text = "Meet Rosa in the Empire Row (north)",
				Npc = "Rosa",
				Reply = "So the Mayor sent you? Good. Come back when you're ready to work.",
			},
		},
		Reward = { Cash = 250, XP = 100 },
	},

	FirstDelivery = {
		Title = "First Delivery",
		Giver = "Dex",
		RequiredLevel = 1,
		Requires = "Welcome",
		Offer = "Three packages fell off my truck around this block. Grab them and take them down to Marco at the rail yard in Southside.",
		Steps = {
			{
				Type = "Collect",
				Text = "Pick up the lost packages",
				Item = "Package",
				Positions = {
					Vector3.new(274, 0.6, 50),
					Vector3.new(340, 0.6, 66),
					Vector3.new(406, 0.6, -50),
				},
			},
			{
				Type = "TalkTo",
				Text = "Deliver the packages to Marco in the Design District (south)",
				Npc = "Marco",
				Reply = "Packages from Dex? Perfect timing. Tell him I said thanks.",
			},
		},
		Reward = { Cash = 400, XP = 150 },
	},

	PropertyScout = {
		Title = "Property Scout",
		Giver = "Rosa",
		RequiredLevel = 2,
		Requires = "Welcome",
		Offer = "I need a fresh pair of eyes. Scout two corners of the city center for me, then report back.",
		Steps = {
			{ Type = "GoTo", Text = "Scout the north-east Commercial corner", Position = Vector3.new(255, 0.6, -255) },
			{ Type = "GoTo", Text = "Scout the north-west Commercial corner", Position = Vector3.new(-255, 0.6, -255) },
			{
				Type = "TalkTo",
				Text = "Report back to Rosa",
				Npc = "Rosa",
				Reply = "Nice work. You've got an eye for property.",
			},
		},
		Reward = { Cash = 300, XP = 120 },
	},

	ScrapRun = {
		Title = "Scrap Run",
		Giver = "Marco",
		RequiredLevel = 2,
		Requires = "FirstDelivery",
		Offer = "There's scrap metal all over my yard. Collect five pieces and I'll pay you well.",
		Steps = {
			{
				Type = "Collect",
				Text = "Collect scrap metal around the Design District",
				Item = "Scrap",
				Positions = {
					Vector3.new(60, 0.6, 446),
					Vector3.new(-60, 0.6, 446),
					Vector3.new(66, 0.6, 510),
					Vector3.new(-66, 0.6, 510),
					Vector3.new(0, 0.6, 574),
				},
			},
			{
				Type = "TalkTo",
				Text = "Bring the scrap to Marco",
				Npc = "Marco",
				Reply = "That's a lot of metal. You're a hard worker.",
			},
		},
		Reward = { Cash = 500, XP = 200 },
	},
	OpenForBusiness = {
		Title = "Open for Business",
		Giver = "Mayor",
		RequiredLevel = 2,
		Requires = "Welcome",
		Offer = "Every citizen gets a plot on Empire Row, up north. Go see the plots for yourself, then come tell me what you'll build.",
		Steps = {
			{ Type = "GoTo", Text = "Visit Empire Row (north)", Position = Vector3.new(0, 0.6, -425) },
			{ Type = "TalkTo", Text = "Report back to the Mayor", Npc = "Mayor", Reply = "A lemonade stand today, an empire tomorrow. I like it." },
		},
		Reward = { Cash = 600, XP = 150 },
	},

	LostKeys = {
		Title = "Lost Keys",
		Giver = "Dex",
		RequiredLevel = 3,
		Requires = "FirstDelivery",
		Offer = "My drivers keep losing truck keys around Downtown. Find all four sets.",
		Steps = {
			{ Type = "Collect", Text = "Find the lost truck keys in Downtown", Item = "Package", Positions = {
				Vector3.new(85, 0.6, -85), Vector3.new(-85, 0.6, 85), Vector3.new(255, 0.6, 85), Vector3.new(-255, 0.6, -85),
			} },
			{ Type = "TalkTo", Text = "Return the keys to Dex", Npc = "Dex", Reply = "All four? You're better than my whole crew." },
		},
		Reward = { Cash = 900, XP = 250 },
	},

	NightPatrol = {
		Title = "Night Patrol",
		Giver = "Mayor",
		RequiredLevel = 3,
		Requires = "OpenForBusiness",
		Offer = "There's talk of trouble on the edges of town. Check all four corners of the city.",
		Steps = {
			{ Type = "GoTo", Text = "Check the south-east corner", Position = Vector3.new(425, 0.6, 425) },
			{ Type = "GoTo", Text = "Check the south-west corner", Position = Vector3.new(-425, 0.6, 425) },
			{ Type = "GoTo", Text = "Check the north-west corner", Position = Vector3.new(-425, 0.6, -425) },
			{ Type = "GoTo", Text = "Check the north-east corner", Position = Vector3.new(425, 0.6, -425) },
			{ Type = "TalkTo", Text = "Report to the Mayor", Npc = "Mayor", Reply = "Quiet for now. Keep your eyes open, the crews are watching." },
		},
		Reward = { Cash = 1200, XP = 300 },
	},

	LandSurvey = {
		Title = "Land Survey",
		Giver = "Rosa",
		RequiredLevel = 4,
		Requires = "PropertyScout",
		Offer = "Developers want the north side. Survey three lots along the north road before they do.",
		Steps = {
			{ Type = "GoTo", Text = "Survey the west lot", Position = Vector3.new(-85, 0.6, -425) },
			{ Type = "GoTo", Text = "Survey the middle lot", Position = Vector3.new(85, 0.6, -425) },
			{ Type = "GoTo", Text = "Survey the east lot", Position = Vector3.new(255, 0.6, -425) },
			{ Type = "TalkTo", Text = "Bring the survey to Rosa", Npc = "Rosa", Reply = "Prime land. We'll make a fortune." },
		},
		Reward = { Cash = 1500, XP = 350 },
	},

	SupplyChain = {
		Title = "Supply Chain",
		Giver = "Marco",
		RequiredLevel = 4,
		Requires = "ScrapRun",
		Offer = "Six crates of supplies are scattered across the Design District. Round them up and take them to Dex.",
		Steps = {
			{ Type = "Collect", Text = "Collect supply crates in the Design District", Item = "Package", Positions = {
				Vector3.new(-255, 0.6, 425), Vector3.new(-85, 0.6, 425), Vector3.new(85, 0.6, 425),
				Vector3.new(255, 0.6, 425), Vector3.new(170, 0.6, 595), Vector3.new(-170, 0.6, 595),
			} },
			{ Type = "TalkTo", Text = "Deliver the crates to Dex (east)", Npc = "Dex", Reply = "Marco's crates! Right on schedule." },
		},
		Reward = { Cash = 2000, XP = 400 },
	},

	StreetRace = {
		Title = "Street Race",
		Giver = "Dex",
		RequiredLevel = 5,
		Requires = "LostKeys",
		Offer = "Think you're fast? Hit all four checkpoints on the outer roads. A car would help...",
		Steps = {
			{ Type = "GoTo", Text = "Checkpoint 1 (east road)", Position = Vector3.new(425, 0.6, -255) },
			{ Type = "GoTo", Text = "Checkpoint 2 (east road)", Position = Vector3.new(425, 0.6, 255) },
			{ Type = "GoTo", Text = "Checkpoint 3 (west road)", Position = Vector3.new(-425, 0.6, 255) },
			{ Type = "GoTo", Text = "Checkpoint 4 (west road)", Position = Vector3.new(-425, 0.6, -255) },
			{ Type = "TalkTo", Text = "Cross the finish line at Dex", Npc = "Dex", Reply = "Not bad! You drive like you've got somewhere to be." },
		},
		Reward = { Cash = 2600, XP = 500 },
	},

	Collector = {
		Title = "The Collector",
		Giver = "Rosa",
		RequiredLevel = 6,
		Requires = "LandSurvey",
		Offer = "Old property deeds blew all over the north side. Every deed is worth money. Bring me five.",
		Steps = {
			{ Type = "Collect", Text = "Collect the lost property deeds", Item = "Package", Positions = {
				Vector3.new(-170, 0.6, -255), Vector3.new(170, 0.6, -255), Vector3.new(-340, 0.6, -85),
				Vector3.new(340, 0.6, -85), Vector3.new(0, 0.6, -255),
			} },
			{ Type = "TalkTo", Text = "Bring the deeds to Rosa", Npc = "Rosa", Reply = "These are worth more than you know. Here's your cut." },
		},
		Reward = { Cash = 3500, XP = 650 },
	},

	BigShipment = {
		Title = "Big Shipment",
		Giver = "Marco",
		RequiredLevel = 7,
		Requires = "SupplyChain",
		Offer = "The biggest shipment of the year got split up all over the city. Eight pieces. Find them all.",
		Steps = {
			{ Type = "Collect", Text = "Recover the shipment pieces across the city", Item = "Scrap", Positions = {
				Vector3.new(595, 0.6, 0), Vector3.new(-595, 0.6, 0), Vector3.new(0, 0.6, 595), Vector3.new(0, 0.6, -595),
				Vector3.new(425, 0.6, 85), Vector3.new(-425, 0.6, -85), Vector3.new(85, 0.6, 255), Vector3.new(-85, 0.6, -255),
			} },
			{ Type = "TalkTo", Text = "Bring everything back to Marco", Npc = "Marco", Reply = "You found it ALL? You've earned this." },
		},
		Reward = { Cash = 5000, XP = 800 },
	},

	CityTour = {
		Title = "City Tour",
		Giver = "Mayor",
		RequiredLevel = 8,
		Requires = "NightPatrol",
		Offer = "Investors are visiting. Make sure both city parks and Rosa's office look their best.",
		Steps = {
			{ Type = "GoTo", Text = "Inspect Deck Park (north of Downtown)", Position = Vector3.new(0, 0.6, -340) },
			{ Type = "GoTo", Text = "Inspect Riverside Park (south-west)", Position = Vector3.new(-340, 0.6, 340) },
			{ Type = "TalkTo", Text = "Check in with Rosa", Npc = "Rosa", Reply = "The investors loved it. Tell the Mayor." },
			{ Type = "TalkTo", Text = "Report to the Mayor", Npc = "Mayor", Reply = "This city is going places, and so are you." },
		},
		Reward = { Cash = 6500, XP = 1000 },
	},

	Undercover = {
		Title = "Undercover",
		Giver = "Dex",
		RequiredLevel = 10,
		Requires = "StreetRace",
		Offer = "A rival crew is meeting at the far edges of town. Watch both spots, then warn Marco.",
		Steps = {
			{ Type = "GoTo", Text = "Watch the far south-east edge", Position = Vector3.new(595, 0.6, 595) },
			{ Type = "GoTo", Text = "Watch the far north-west edge", Position = Vector3.new(-595, 0.6, -595) },
			{ Type = "TalkTo", Text = "Warn Marco", Npc = "Marco", Reply = "A rival crew? Then we move first." },
		},
		Reward = { Cash = 9000, XP = 1300 },
	},

	Kingpin = {
		Title = "Kingpin's Evidence",
		Giver = "Mayor",
		RequiredLevel = 12,
		Requires = "CityTour",
		Offer = "Someone is running this city from the shadows. Gather ten pieces of evidence and bring them to me.",
		Steps = {
			{ Type = "Collect", Text = "Gather evidence across the city", Item = "Package", Positions = {
				Vector3.new(255, 0.6, 255), Vector3.new(-255, 0.6, 255), Vector3.new(255, 0.6, -255), Vector3.new(-255, 0.6, -255),
				Vector3.new(595, 0.6, -340), Vector3.new(-595, 0.6, 340), Vector3.new(340, 0.6, 595), Vector3.new(-340, 0.6, -595),
				Vector3.new(85, 0.6, 0), Vector3.new(-85, 0.6, 0),
			} },
			{ Type = "TalkTo", Text = "Give the evidence to the Mayor", Npc = "Mayor", Reply = "This changes everything. The city owes you." },
		},
		Reward = { Cash = 15000, XP = 2000 },
	},

	EmpireDeal = {
		Title = "The Empire Deal",
		Giver = "Rosa",
		RequiredLevel = 15,
		Requires = "Collector",
		Offer = "The biggest land deal in city history. Mark both far corners, get Dex on board, then we sign.",
		Steps = {
			{ Type = "GoTo", Text = "Mark the far north-east corner", Position = Vector3.new(595, 0.6, -595) },
			{ Type = "GoTo", Text = "Mark the far south-west corner", Position = Vector3.new(-595, 0.6, 595) },
			{ Type = "TalkTo", Text = "Get Dex on board", Npc = "Dex", Reply = "I'm in. Let's build something huge." },
			{ Type = "TalkTo", Text = "Sign the deal with Rosa", Npc = "Rosa", Reply = "Signed. Welcome to the top, partner." },
		},
		Reward = { Cash = 25000, XP = 3000 },
	},

	MarketDay = {
	Title = "Market Day",
	Giver = "Marco",
	RequiredLevel = 9,
	Requires = "BigShipment",
	Offer = "The street market opens tomorrow and my stock is all over the city center. Bring back six crates.",
	Steps = {
	{ Type = "Collect", Text = "Collect market crates in the city center", Item = "Package", Positions = {
	Vector3.new(-255, 0.6, -170), Vector3.new(255, 0.6, -170), Vector3.new(-255, 0.6, 170),
	Vector3.new(255, 0.6, 170), Vector3.new(-170, 0.6, 255), Vector3.new(170, 0.6, -255),
	} },
	{ Type = "TalkTo", Text = "Bring the crates to Marco", Npc = "Marco", Reply = "Market's saved. Folks will be talking about this one." },
	},
	Reward = { Cash = 7000, XP = 1100 },
	},

	VIPEscort = {
	Title = "VIP Escort",
	Giver = "Mayor",
	RequiredLevel = 11,
	Requires = "CityTour",
	Offer = "A very important guest is touring Downtown. Check the route ahead of the motorcade, then hand them over to Rosa.",
	Steps = {
	{ Type = "GoTo", Text = "Check the route: north Downtown", Position = Vector3.new(0, 0.6, -85) },
	{ Type = "GoTo", Text = "Check the route: east Downtown", Position = Vector3.new(85, 0.6, 0) },
	{ Type = "GoTo", Text = "Check the route: south Downtown", Position = Vector3.new(0, 0.6, 85) },
	{ Type = "TalkTo", Text = "Hand the guest over to Rosa", Npc = "Rosa", Reply = "Smooth as silk. The guest wants to invest!" },
	},
	Reward = { Cash = 8500, XP = 1200 },
	},

	Blackout = {
	Title = "Blackout",
	Giver = "Dex",
	RequiredLevel = 12,
	Requires = "Undercover",
	Offer = "That rival crew pulled the fuses all over the east side. Find all six and get the lights back on.",
	Steps = {
	{ Type = "Collect", Text = "Find the missing fuses on the east side", Item = "Scrap", Positions = {
	Vector3.new(425, 0.6, -170), Vector3.new(425, 0.6, 170), Vector3.new(595, 0.6, -170),
	Vector3.new(595, 0.6, 170), Vector3.new(340, 0.6, -425), Vector3.new(340, 0.6, 425),
	} },
	{ Type = "TalkTo", Text = "Report back to Dex", Npc = "Dex", Reply = "Lights are on. That crew just made an enemy." },
	},
	Reward = { Cash = 11000, XP = 1500 },
	},

	HighRoller = {
	Title = "High Roller",
	Giver = "Rosa",
	RequiredLevel = 14,
	Requires = "Collector",
	Offer = "A high roller wants Downtown towers. Show them three corners, then let the Mayor seal it.",
	Steps = {
	{ Type = "GoTo", Text = "Show the north-west towers", Position = Vector3.new(-85, 0.6, -85) },
	{ Type = "GoTo", Text = "Show the north-east towers", Position = Vector3.new(85, 0.6, -85) },
	{ Type = "GoTo", Text = "Show the south-east towers", Position = Vector3.new(85, 0.6, 85) },
	{ Type = "TalkTo", Text = "Let the Mayor seal the deal", Npc = "Mayor", Reply = "Rosa's buyer signed. The city thanks you." },
	},
	Reward = { Cash = 13000, XP = 1700 },
	},

	Smuggler = {
	Title = "Catch the Smuggler",
	Giver = "Marco",
	RequiredLevel = 16,
	Requires = "MarketDay",
	Offer = "Someone is smuggling goods through MY rail yard. Grab the eight stashes they left around town.",
	Steps = {
	{ Type = "Collect", Text = "Seize the smuggler's stashes", Item = "Scrap", Positions = {
	Vector3.new(-595, 0.6, -425), Vector3.new(-595, 0.6, 425), Vector3.new(595, 0.6, -425), Vector3.new(595, 0.6, 425),
	Vector3.new(-425, 0.6, -595), Vector3.new(425, 0.6, -595), Vector3.new(-425, 0.6, 595), Vector3.new(425, 0.6, 595),
	} },
	{ Type = "TalkTo", Text = "Bring the stashes to Marco", Npc = "Marco", Reply = "Eight stashes! That smuggler's finished in this town." },
	},
	Reward = { Cash = 18000, XP = 2200 },
	},

	CrewWar = {
	Title = "Crew War",
	Giver = "Dex",
	RequiredLevel = 18,
	Requires = "Blackout",
	Offer = "The rival crew wants a fight. Scout their four hideouts, then rally Marco before we strike.",
	Steps = {
	{ Type = "GoTo", Text = "Scout hideout 1 (west)", Position = Vector3.new(-595, 0.6, -85) },
	{ Type = "GoTo", Text = "Scout hideout 2 (south)", Position = Vector3.new(-85, 0.6, 595) },
	{ Type = "GoTo", Text = "Scout hideout 3 (east)", Position = Vector3.new(595, 0.6, 85) },
	{ Type = "GoTo", Text = "Scout hideout 4 (north)", Position = Vector3.new(85, 0.6, -595) },
	{ Type = "TalkTo", Text = "Rally Marco", Npc = "Marco", Reply = "My yard crew is with you." },
	{ Type = "Event", Event = "CrewKO", Count = 10, Text = "Strike! Knock out 10 Red River Kings (Southside / Design District)" },
	{ Type = "Event", Event = "LostCops", Text = "Shake off the police after the fight" },
	{ Type = "TalkTo", Text = "Report to Dex", Npc = "Dex", Reply = "They won't show their faces on our streets again. That's real power." },
	},
	Reward = { Cash = 24000, XP = 2600 },
	},

	CityCouncil = {
	Title = "City Council",
	Giver = "Mayor",
	RequiredLevel = 20,
	Requires = "Kingpin",
	Offer = "I want you on the City Council. Win the support of Rosa, Dex and Marco, then come back to me.",
	Steps = {
	{ Type = "TalkTo", Text = "Win Rosa's vote", Npc = "Rosa", Reply = "You have my vote, councillor." },
	{ Type = "TalkTo", Text = "Win Dex's vote", Npc = "Dex", Reply = "Ha! Sure, you've earned it." },
	{ Type = "TalkTo", Text = "Win Marco's vote", Npc = "Marco", Reply = "The rail yard is behind you." },
	{ Type = "TalkTo", Text = "Return to the Mayor", Npc = "Mayor", Reply = "Welcome to the City Council." },
	},
	Reward = { Cash = 30000, XP = 3000 },
	},

	LandGrab = {
	Title = "Land Grab",
	Giver = "Rosa",
	RequiredLevel = 22,
	Requires = "EmpireDeal",
	Offer = "The outer edges are up for grabs. Plant our flag on all four far corners before anyone else does.",
	Steps = {
	{ Type = "GoTo", Text = "Claim the far north-west corner", Position = Vector3.new(-595, 0.6, -595) },
	{ Type = "GoTo", Text = "Claim the far north-east corner", Position = Vector3.new(595, 0.6, -595) },
	{ Type = "GoTo", Text = "Claim the far south-east corner", Position = Vector3.new(595, 0.6, 595) },
	{ Type = "GoTo", Text = "Claim the far south-west corner", Position = Vector3.new(-595, 0.6, 595) },
	{ Type = "TalkTo", Text = "Report to Rosa", Npc = "Rosa", Reply = "The whole edge of the city is ours now." },
	},
	Reward = { Cash = 40000, XP = 3500 },
	},

	Heist = {
	Title = "The Big Heist",
	Giver = "Dex",
	RequiredLevel = 24,
	Requires = "CrewWar",
	Offer = "The rival boss hid his gold all over the city. Ten bars. Find every one and stash them with Marco.",
	Steps = {
	{ Type = "Collect", Text = "Find the hidden gold bars", Item = "Package", Positions = {
	Vector3.new(-425, 0.6, -255), Vector3.new(425, 0.6, 255), Vector3.new(-255, 0.6, 425), Vector3.new(255, 0.6, -425),
	Vector3.new(-85, 0.6, -425), Vector3.new(85, 0.6, 425), Vector3.new(-595, 0.6, 255), Vector3.new(595, 0.6, -255),
	Vector3.new(-170, 0.6, 85), Vector3.new(170, 0.6, -85),
	} },
	{ Type = "TalkTo", Text = "Stash the gold with Marco", Npc = "Marco", Reply = "That's a LOT of gold. Take some of the cash and clean it up at the bank." },
	{ Type = "GoTo", Text = "Head to the Big D Bank Tower downtown", Position = Vector3.new(170, 0.6, -128) },
	{ Type = "Event", Event = "Deposit", Text = "Deposit cash with a teller (keep it legit)", Position = Vector3.new(170, 0.6, -136) },
	{ Type = "Event", Event = "ObservationDeck", Text = "Lay low at the top of Reunion Tower", Position = Vector3.new(-340, 0.6, -152) },
	{ Type = "TalkTo", Text = "Tell Dex it's done", Npc = "Dex", Reply = "Gold in the yard, cash in the bank, and nobody the wiser. Legendary." },
	},
	Reward = { Cash = 65000, XP = 4800 },
	},

	DockTakeover = {
	Title = "Rail Yard Takeover",
	Giver = "Marco",
	RequiredLevel = 26,
	Requires = "Smuggler",
	Offer = "I'm expanding the rail yard across the whole south side. Recover the eight freight permits.",
	Steps = {
	{ Type = "Collect", Text = "Recover the freight permits on the south side", Item = "Package", Positions = {
	Vector3.new(-595, 0.6, 510), Vector3.new(-425, 0.6, 510), Vector3.new(-255, 0.6, 510), Vector3.new(-85, 0.6, 510),
	Vector3.new(85, 0.6, 510), Vector3.new(255, 0.6, 510), Vector3.new(425, 0.6, 510), Vector3.new(595, 0.6, 510),
	} },
	{ Type = "TalkTo", Text = "Give the permits to Marco", Npc = "Marco", Reply = "The rail yard is ours. Biggest freight hub in Texas!" },
	},
	Reward = { Cash = 70000, XP = 4800 },
	},

	Election = {
	Title = "Election Day",
	Giver = "Mayor",
	RequiredLevel = 28,
	Requires = "CityCouncil",
	Offer = "Elections are coming. Visit every district so the people know your face, then report back.",
	Steps = {
	{ Type = "GoTo", Text = "Visit the Empire Row", Position = Vector3.new(0, 0.6, -425) },
	{ Type = "GoTo", Text = "Visit the city center", Position = Vector3.new(-255, 0.6, 0) },
	{ Type = "GoTo", Text = "Visit Downtown", Position = Vector3.new(85, 0.6, 85) },
	{ Type = "GoTo", Text = "Visit the Design District", Position = Vector3.new(0, 0.6, 425) },
	{ Type = "GoTo", Text = "Visit Riverside Park", Position = Vector3.new(-340, 0.6, 340) },
	{ Type = "GoTo", Text = "Visit Deck Park", Position = Vector3.new(0, 0.6, -340) },
	{ Type = "TalkTo", Text = "Report to the Mayor", Npc = "Mayor", Reply = "The people love you. This city is in good hands." },
	},
	Reward = { Cash = 90000, XP = 5500 },
	},

	KingOfTheCity = {
	Title = "King of the City",
	Giver = "Rosa",
	RequiredLevel = 30,
	Requires = "LandGrab",
	Offer = "One last thing, partner. Get every boss in this city to shake your hand. Then the city is yours.",
	Steps = {
	{ Type = "TalkTo", Text = "Shake hands with the Mayor", Npc = "Mayor", Reply = "The city is yours to lead." },
	{ Type = "TalkTo", Text = "Shake hands with Dex", Npc = "Dex", Reply = "Boss of bosses. Respect." },
	{ Type = "TalkTo", Text = "Shake hands with Marco", Npc = "Marco", Reply = "The rail yard will always back you." },
	{ Type = "GoTo", Text = "Stand in the middle of the City Plaza", Position = Vector3.new(0, 0.6, 8) },
	{ Type = "TalkTo", Text = "Finish with Rosa", Npc = "Rosa", Reply = "From a lemonade stand to King of the City. I knew you had it in you." },
	},
	Reward = { Cash = 150000, XP = 7000 },
	},
	------------------------------------------------------------------
	-- THE COUNTRY, HOME DECOR AND THE STEEL MILL
	------------------------------------------------------------------
	CountryRoads = {
		Title = "Country Roads",
		Giver = "Dex",
		RequiredLevel = 4,
		Requires = "RoadTrip",
		Offer = "There's a whole lot of Texas past the city limits. Grab a snack at the Lone Star Travel Center on the I-30 out to Mesquite, catch a movie at the drive-in past the southeast corner of the LBJ loop, then swing by the fire station on Civic Way in Plano.",
		Steps = {
			{ Type = "GoTo", Text = "Stop at the Lone Star Travel Center (I-30 toward Mesquite)", Position = TownData.TravelStop(TownData.Get("Mesquite")), Radius = 60 },
			{ Type = "GoTo", Text = "Visit the Lone Star Drive-In (southeast of the LBJ loop)", Position = TownData.DriveIn.Center, Radius = 70 },
			{ Type = "GoTo", Text = "Visit Plano's fire station on Civic Way", Position = townSpot("Plano", 160, -65), Radius = 40 },
			{ Type = "TalkTo", Text = "Tell Dex about the drive", Npc = "Dex", Reply = "Told you. Brisket at a gas station, cows on every corner. That's Texas, baby." },
		},
		Reward = { Cash = 3500, XP = 1200 },
	},

	CivicDuty = {
		Title = "Civic Duty",
		Giver = "Mayor",
		RequiredLevel = 4,
		Requires = "RoadTrip",
		Offer = "Every town around Dallas has a Civic Way now: fire station, police department, high school and a church. Go meet the folks who keep those towns running. Walk inside each one!",
		Steps = {
			{ Type = "Event", Event = "Visit_FireStation", Text = "Walk into a town fire station (Civic Way)" },
			{ Type = "Event", Event = "Visit_PoliceStation", Text = "Walk into a town police department" },
			{ Type = "Event", Event = "Visit_School", Text = "Walk into a town high school" },
			{ Type = "Event", Event = "Visit_Church", Text = "Walk into a community church" },
			{ Type = "TalkTo", Text = "Report back to the Mayor", Npc = "Mayor", Reply = "Good people out there. A real empire builder knows the community." },
		},
		Reward = { Cash = 3500, XP = 1200 },
	},

	GoodCitizen = {
		Title = "Good Citizen",
		Giver = "Mayor",
		RequiredLevel = 5,
		Requires = "CivicDuty",
		Offer = "Now lend a hand. Wash a fire engine, file some police paperwork, erase a chalkboard, fold church bulletins or sort mail at the apartments. Every bit helps... and they pay a little too.",
		Steps = {
			{ Type = "Event", Event = "CivicChore", Count = 4, Text = "Help out 4 times at Civic Way buildings" },
			{ Type = "TalkTo", Text = "Tell the Mayor", Npc = "Mayor", Reply = "Folks are talking about you, in a good way. That's worth more than cash." },
		},
		Reward = { Cash = 5000, XP = 1600 },
	},

	RanchHand = {
		Title = "Ranch Hand",
		Giver = "Dex",
		RequiredLevel = 4,
		Requires = "CountryRoads",
		Offer = "My cousin runs a ranch out in the country and he's short-handed. Find any ranch, head into the barn, then do some chores: feed the horses, muck the stalls, collect eggs, fix the fence.",
		Steps = {
			{ Type = "Event", Event = "VisitBarn", Text = "Find a ranch in the countryside and walk into the barn" },
			{ Type = "Event", Event = "RanchChore", Count = 3, Text = "Do 3 ranch chores (horses, stalls, eggs, fence)" },
			{ Type = "Event", Event = "RanchSupper", Text = "Have supper in the farmhouse kitchen" },
			{ Type = "TalkTo", Text = "Tell Dex how it went", Npc = "Dex", Reply = "He says you're hired anytime. Ranch work builds character, and calluses." },
		},
		Reward = { Cash = 4500, XP = 1500 },
	},

	RoadFood = {
		Title = "Road Food",
		Giver = "Marco",
		RequiredLevel = 4,
		Requires = "CountryRoads",
		Offer = "You want to understand Texas food? Brisket sandwich at a Lone Star Travel Center, popcorn at the Lone Star Drive-In, and supper at a ranch farmhouse. Research, my friend!",
		Steps = {
			{ Type = "Event", Event = "TravelStopFood", Text = "Buy food inside a Lone Star Travel Center" },
			{ Type = "Event", Event = "DriveInSnack", Text = "Get popcorn & soda at the Drive-In snack bar" },
			{ Type = "Event", Event = "RanchSupper", Text = "Have supper at a ranch farmhouse" },
			{ Type = "TalkTo", Text = "Tell Marco what you ate", Npc = "Marco", Reply = "Gas station brisket! See? Great food is everywhere. That's a business lesson." },
		},
		Reward = { Cash = 3000, XP = 1100 },
	},

	InteriorDesigner = {
		Title = "Interior Designer",
		Giver = "Rosa",
		RequiredLevel = 5,
		Requires = "HomeSweetHome",
		Offer = "A house isn't a home until it has style, honey. Go home and use the DESIGN BOARD by your front door. Buy three decor upgrades: floors, plants, art, whatever speaks to you.",
		Steps = {
			{ Type = "Have", Have = "ActiveDecor", Count = 3, Text = "Have 3 decor upgrades in your active home" },
			{ Type = "TalkTo", Text = "Show Rosa your style", Npc = "Rosa", Reply = "Gorgeous! And comfy homes pay better, remember. Every upgrade raises your comfort bonus." },
		},
		Reward = { Cash = 4000, XP = 1000 },
	},

	RustAndGlory = {
		Title = "Rust and Glory",
		Giver = "Tia",
		RequiredLevel = 6,
		Requires = "GreatOutdoors",
		Offer = "Ever been to the old Trinity Steel Works? Shut down in '86, southwest past the LBJ loop. People say the old foreman left a safe in his office... and something at the top of the big smokestack. I dare you.",
		Steps = {
			{ Type = "Event", Event = "Visit_Mill", Text = "Go inside Trinity Steel Works (road off the southwest LBJ corner)" },
			{ Type = "Event", Event = "MillOffice", Text = "Climb the catwalks and search the foreman's safe" },
			{ Type = "Event", Event = "MillSummit", Text = "Get onto the roof and climb the tallest smokestack" },
			{ Type = "TalkTo", Text = "Tell Tia what you found", Npc = "Tia", Reply = "You actually climbed it?! Okay, you've got guts. Respect." },
		},
		Reward = { Cash = 5000, XP = 1500 },
	},

	DreamHome = {
		Title = "Dream Home",
		Giver = "Rosa",
		RequiredLevel = 10,
		Requires = "InteriorDesigner",
		Offer = "You've got taste now. Let's go all the way: every decor upgrade in the home you live in. Designer floors, chandeliers, smart home, the works.",
		Steps = {
			{ Type = "Have", Have = "ActiveDecor", Count = 6, Text = "Own all 6 decor upgrades in your active home" },
			{ Type = "TalkTo", Text = "Invite Rosa over", Npc = "Rosa", Reply = "Ay, it's like a magazine! You've earned every bit of this." },
		},
		Reward = { Cash = 20000, XP = 4000 },
	},
}

return MissionData
