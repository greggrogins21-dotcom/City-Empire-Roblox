-- NPCData
-- Location: ReplicatedStorage > Shared > NPCData (ModuleScript)
-- Every boss in Dallas: who they are, where they stand, how they look and how they talk.
-- Story missions come from MissionData. Every boss also hands out never-ending Contracts
-- (ContractStyle says what kind). To add a boss, copy one entry and change the values.

local NPCData = {}

NPCData.NPCs = {
	Mayor = {
		Name = "Mayor Lorraine Price",
		Title = "Mayor of Dallas",
		Position = Vector3.new(25, 0.6, -28), -- in front of City Hall
		Facing = Vector3.new(0, 0, 1),
		Skin = Color3.fromRGB(198, 134, 86),
		Shirt = Color3.fromRGB(150, 30, 45),
		Pants = Color3.fromRGB(30, 30, 35),
		Outfit = { Hair = Color3.fromRGB(40, 30, 25), Chain = true },
		LocationHint = "in front of City Hall",
		Greeting = "Smile, sugar, there might be cameras. What do you want?",
		Idle = "My city runs on two things: votes and favors. You're good for both.",
		ContractStyle = "Errand",
		ContractLines = {
			"I need someone discreet. Can you be discreet? Of course you can.",
			"Little problem across town. Handle it quietly and the city remembers.",
			"The press is sniffing around. Go check on a few things for me.",
		},
	},
	Rosa = {
		Name = "Rosa \"The Closer\" Martinez",
		Title = "Uptown Real Estate",
		Position = Vector3.new(0, 0.6, -446), -- by Empire Row, north
		Facing = Vector3.new(0, 0, 1),
		Skin = Color3.fromRGB(224, 172, 105),
		Shirt = Color3.fromRGB(240, 240, 245),
		Pants = Color3.fromRGB(50, 50, 60),
		Outfit = { Hair = Color3.fromRGB(25, 20, 18), Glasses = true },
		LocationHint = "by Empire Row (north, past Uptown)",
		Greeting = "Every square foot of this city has a price. Mine's higher.",
		Idle = "Land is the only thing they aren't making more of, honey.",
		ContractStyle = "Appraisal",
		ContractLines = {
			"Three properties, one afternoon. Go look them over before my rivals do.",
			"I smell a bargain. Go check these lots and tell me I'm right.",
			"Buyers are waiting. Walk these properties for me.",
		},
	},
	Dex = {
		Name = "Dex \"Two-Step\" Okafor",
		Title = "Deep Ellum Fixer",
		Position = Vector3.new(444, 0.6, 0), -- Deep Ellum, east
		Facing = Vector3.new(-1, 0, 0),
		Skin = Color3.fromRGB(92, 60, 40),
		Shirt = Color3.fromRGB(230, 140, 30),
		Pants = Color3.fromRGB(40, 60, 90),
		Outfit = { Hat = "Cowboy", HatColor = Color3.fromRGB(30, 30, 35), Glasses = true, Chain = true },
		LocationHint = "in Deep Ellum (east of Downtown)",
		Greeting = "Hey hey! You look fast. Are you fast? You look fast.",
		Idle = "Deep Ellum never sleeps, and neither does Dex.",
		ContractStyle = "Race",
		ContractLines = {
			"New route, new record. Hit every checkpoint and don't stop for nothin'.",
			"Somebody bet me you couldn't do this run. Prove 'em wrong.",
			"Engine's warm, streets are clear. Go, go, go!",
		},
	},
	Marco = {
		Name = "\"Big\" Marco Bianchi",
		Title = "Rail Yard Boss",
		Position = Vector3.new(0, 0.6, 446), -- Southside Flats, south
		Facing = Vector3.new(0, 0, -1),
		Skin = Color3.fromRGB(234, 192, 160),
		Shirt = Color3.fromRGB(70, 110, 60),
		Pants = Color3.fromRGB(60, 50, 40),
		Outfit = { Hat = "Cap", HatColor = Color3.fromRGB(40, 70, 140), Beard = Color3.fromRGB(70, 45, 25), Vest = Color3.fromRGB(240, 150, 30) },
		LocationHint = "in Southside Flats (south of Downtown)",
		Greeting = "You want work? Real work? Lift with your legs, kid.",
		Idle = "Freight don't move itself. Neither does money.",
		ContractStyle = "Freight",
		ContractLines = {
			"Crates fell off a train. Again. Go round 'em up.",
			"Got a load scattered across town. Bring it all back, every piece.",
			"Freight's late, customers are angry. Fix it.",
		},
	},
	Tia = {
		Name = "Tia \"Jackpot\" Brooks",
		Title = "Fair Grounds Promoter",
		Position = Vector3.new(784, 0.6, 0), -- Fair Grounds, far east
		Facing = Vector3.new(-1, 0, 0),
		Skin = Color3.fromRGB(141, 85, 36),
		Shirt = Color3.fromRGB(200, 40, 160),
		Pants = Color3.fromRGB(240, 240, 240),
		Outfit = { Hat = "Cowboy", HatColor = Color3.fromRGB(240, 240, 240), Hair = Color3.fromRGB(200, 160, 90) },
		LocationHint = "at the Fair Grounds (far east)",
		Greeting = "Step right up! Fame, fortune and funnel cake, darlin'.",
		Idle = "Every crowd's a gold mine if you know where to dig.",
		ContractStyle = "Promo",
		ContractLines = {
			"Big show tonight. Hang the posters all over town, hustle!",
			"I need buzz! Get my flyers into every corner of Dallas.",
			"Tickets don't sell themselves. Spread the word, superstar.",
		},
	},
	Vince = {
		Name = "Vince \"Viper\" Castillo",
		Title = "Southside Crew Boss",
		Position = Vector3.new(-170, 0.6, 444), -- Southside Flats, south-west
		Facing = Vector3.new(0, 0, -1),
		Skin = Color3.fromRGB(198, 134, 66),
		Shirt = Color3.fromRGB(25, 25, 30),
		Pants = Color3.fromRGB(25, 25, 30),
		Outfit = { Hat = "Fedora", HatColor = Color3.fromRGB(25, 25, 30), Chain = true, Glasses = true },
		LocationHint = "in Southside Flats (south-west)",
		Greeting = "You walk into my neighborhood without knocking? Bold. I like bold.",
		Idle = "Loyalty pays better than any job in this city.",
		ContractStyle = "Turf",
		ContractLines = {
			"My corners need watching. Go show the crew's colors, no trouble.",
			"Rival crew's been snooping. Check my spots and report back.",
			"Respect is earned on the street. Go earn some.",
		},
	},
}

return NPCData
