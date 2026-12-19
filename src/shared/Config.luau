-- Config
-- Location: ReplicatedStorage > Shared > Config (ModuleScript)
-- All game-wide settings live here. Both server and client can READ this,
-- but the server never trusts the client's copy for anything important.

local Config = {}

Config.GameName = "Dallas Empire"
Config.Version = "1.1.0"

-- Money settings
Config.Economy = table.freeze({
	StartingCash = 500,
	StartingBank = 0,
	MaxMoney = 1000000000000, -- safety cap on any single balance
	BenefitAmount = 25, -- free "unemployment benefit" paid to players without a job
	BenefitInterval = 60, -- seconds between benefit payments
})

-- Banking / ATM settings
Config.Bank = table.freeze({
	ATMUseDistance = 12, -- how close (studs) a player must stand to an ATM to use it
	TellerTag = "BankTeller",
	TellerUseDistance = 10,
	ATMPositions = table.freeze({
		Vector3.new(-25, 0.6, 22), -- City Plaza, left of spawn
		Vector3.new(25, 0.6, 22), -- City Plaza, right of spawn
	}),
})

-- City map settings: a Dallas-inspired city, generated from these numbers every server start
Config.Map = table.freeze({
	Seed = 2026, -- change this number for a different (but always repeatable) city
	GridRadius = 5, -- blocks out from the center in each direction (5 = an 11 x 11 city)
	BlockSize = 140, -- studs across one city block
	RoadWidth = 30, -- studs across one road
	SidewalkWidth = 8, -- sidewalk around each block
	-- Blocks (column, row) kept empty for player plots ("Empire Row"). Negative row = north.
	PlotBlocks = table.freeze({
		Vector2.new(-1, -3),
		Vector2.new(0, -3),
		Vector2.new(1, -3),
	}),
	-- The district of every block, north (top) to south, west (left) to east. One letter per block:
	--   D Downtown       P City Plaza      E Deep Ellum      U Uptown         H Highland Heights
	--   S Oak Hollow     T Southside Flats I Design District F Fair Grounds   K Park
	--   W Trinity River  O Prairie         L Empire Row (player plots)
	DistrictGrid = table.freeze({
		"OOHHHHHHHOO", -- row -5 (north edge)
		"OHHHHHHHHHO", -- row -4
		"SSUULLLUUUO", -- row -3
		"SSWUUKUUEEI", -- row -2
		"SSWDDDDDEEI", -- row -1
		"SSWDDPDDEEF", -- row  0 (City Plaza in the middle)
		"SSWDDDDDEEF", -- row  1
		"SSWKTTTIIII", -- row  2
		"SSWTTTTTIII", -- row  3
		"OSWTTTTTIIO", -- row  4
		"OOWOOOOOOOO", -- row  5 (south edge)
	}),
})

-- People walking around the city (only created on each player's own screen, near them)
Config.Pedestrians = table.freeze({
	TemplateCount = 20, -- how many different-looking people the server prepares
	MaxCount = 30, -- walkers around each player on PC / console
	MobileMaxCount = 14, -- fewer on phones and tablets to keep the game smooth
	DespawnDistance = 320, -- walkers farther than this are removed and replaced nearer the player
})

-- Player plot settings
Config.Plots = table.freeze({
	PerSide = 2, -- plots per side of a plot block (2 = 4 plots per block)
	Size = 56, -- studs across one plot
})

-- Tycoon (businesses on your plot)
Config.Tycoon = table.freeze({
	UseDistance = 14, -- how close (studs) you must be to buy, upgrade or collect
	RegisterCapSeconds = 3600, -- the register stops filling after an hour of income (come back and collect!)
})

-- Cars (Empire Motors dealership on the City Plaza)
Config.Vehicles = table.freeze({
	DealershipPosition = Vector3.new(38, 0.6, 40),
	UseDistance = 14, -- how close you must be to the dealership kiosk
	SpawnCooldown = 5, -- seconds between car spawns
})

-- Levels and XP
Config.Progression = table.freeze({
	XPPerLevel = 150, -- XP needed for the next level = XPPerLevel x your current level
	MaxLevel = 100,
})

-- Mission settings
Config.Missions = table.freeze({
	GoToRadius = 14, -- how close you must get to a "go to" target
	CollectRadius = 12, -- how close you must be to pick up a mission item
})

-- Contracts: never-ending side jobs from the bosses once their story missions are done (or between them)
Config.Contracts = table.freeze({
	BaseCash = 300, -- cash for a level 1 contract
	CashPerLevel = 180, -- extra cash per player level
	BaseXP = 60,
	XPPerLevel = 18,
})

-- Lone Star Tokens: collectibles hidden all over the city
Config.Collectibles = table.freeze({
	Count = 75, -- how many tokens are hidden
	PickupRadius = 7,
	CashEach = 250,
	XPEach = 40,
	MilestoneEvery = 15, -- every 15 tokens gives a bonus
	MilestoneCash = 10000,
})

-- Saving settings
-- Day/night and weather (WeatherService)
Config.Weather = table.freeze({
	DayLengthMinutes = 24, -- one full Dallas day in real minutes
	StartHour = 15.5, -- the server starts in the afternoon
})

-- Enterable buildings (InteriorService)
Config.Interiors = table.freeze({
	Origin = Vector3.new(6000, 0, 0), -- interiors are built far outside the city
	Spacing = 260,
	UseDistance = 12,
})

Config.Data = table.freeze({
	AutosaveInterval = 180, -- seconds between autosaves
})

-- Anti-spam: how many times a player may fire the SAME remote per window
Config.Network = table.freeze({
	RateLimitMaxCalls = 10,
	RateLimitWindow = 1, -- seconds
})

-- table.freeze stops any code from accidentally changing these values while the game runs
return table.freeze(Config)
