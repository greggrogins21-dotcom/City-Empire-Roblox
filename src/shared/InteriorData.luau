-- InteriorData
-- Location: ReplicatedStorage > Shared > InteriorData (ModuleScript)
-- Which city stores you can walk into, what kind of inside they have, and what they sell.
-- Prices are checked on the SERVER (InteriorService). Food heals you; some meals also give
-- a buff: "Well Fed" = +10% cash from missions and contracts, "Sugar Rush" = run faster.

local InteriorData = {}

-- Store name (from the sign outside) -> interior type
InteriorData.StoreTypes = {
	-- Towns around Dallas (TownData)
	["Plano Prime Steakhouse"] = "Diner",
	["Legacy Boutique"] = "Boutique",
	["First Plano Bank"] = "Bank",
	["Plano Fitness"] = "Gym",
	["Legacy Realty"] = "Realty",
	["Willow Spa"] = "Spa",
	["Las Colinas Cinema"] = "Cinema",
	["Mustang Diner"] = "Diner",
	["Irving Auto Works"] = "AutoShop",
	["Las Colinas Bank"] = "Bank",
	["Irving Corner Mart"] = "Mart",
	["Irving Suds Laundry"] = "Laundromat",
	["Mesquite BBQ Pit"] = "BBQ",
	["Rodeo Barbershop"] = "Barber",
	["Cowtown Western Wear"] = "Boutique",
	["Mesquite Savings Bank"] = "Bank",
	["Mesquite Feed & Mart"] = "Mart",
	["Bull Ring Saloon"] = "Lounge",
	["Arlington Arcade Hall"] = "Arcade",
	["Ballpark Burgers"] = "BurgerJoint",
	["Arlington Grand Hotel"] = "Hotel",
	["Arlington Trust Bank"] = "Bank",
	["Arlington Gun Range"] = "GunStore",
	["Dragon Wok"] = "Wok",
	-- Willow Creek Mall (Plano)
	["Kicks Kingdom"] = "Boutique",
	["Pixel Palace Mall"] = "Arcade",
	["Mall Mart Express"] = "Mart",
	["Sweet Spot Cafe"] = "Cafe",
	["Platinum Cuts"] = "Barber",
	["Willow Cinema 12"] = "Cinema",
	-- Corner stores
	["Lone Star Mart"] = "Mart",
	["Southside Market"] = "Mart",
	["Red River Pharmacy"] = "Mart",
	["Kolache Korner"] = "Mart",
	-- Places to eat
	["Big D BBQ"] = "BBQ",
	["Hot Chicken Shack"] = "Diner",
	["Wing Shack"] = "Diner",
	["Taqueria El Sol"] = "Taqueria",
	["Southside Fried Fish"] = "Diner",
	["Reunion Diner"] = "Diner",
	["Longhorn Grill"] = "Diner",
	["Tex-Mex Express"] = "Taqueria",
	["Pecan Street Pizza"] = "Pizzeria",
	["Uptown Steakhouse"] = "Diner",
	["Magnolia Bistro"] = "Cafe",
	["Mural Coffee Co."] = "Cafe",
	-- Money
	["Big D Bank"] = "Bank",
	-- Weapons
	["Lone Star Outfitters"] = "GunStore",
	-- Real estate (buy homes)
	["Lone Star Luxury"] = "Realty",
	-- Music and nightlife
	["Rattlesnake Lounge"] = "Lounge",
	["The Blue Note Room"] = "Lounge",
	["Live Music Hall"] = "Lounge",
	["Neon Armadillo"] = "Lounge",
	["Sky Lounge"] = "Lounge",
	-- Barbers and tattoos
	["Fresh Cuts Barber"] = "Barber",
	["Two-Step Tattoo"] = "Barber",
	-- Clothes, boots, jewelry, records
	["Bluebonnet Boutique"] = "Boutique",
	["McKinney Ave Jewelers"] = "Boutique",
	["Cowtown Boots Co."] = "Boutique",
	["Ellum Vintage"] = "Boutique",
	["Ellum Records"] = "Boutique",
	-- Spa
	["Golden Spur Spa"] = "Spa",
	-- Laundromat
	["Corner Laundromat"] = "Laundromat",
	-- Tire and auto shop
	["Trinity Tires"] = "AutoShop",
	-- Gyms, hotels, movies and arcades
	["Iron Longhorn Gym"] = "Gym",
	["Uptown Fitness Club"] = "Gym",
	["Southside Boxing Gym"] = "Gym",
	["Lone Star Grand Hotel"] = "Hotel",
	["The Crescent Hotel"] = "Hotel",
	["Big D Cinema"] = "Cinema",
	["Pixel Palace Arcade"] = "Arcade",
	-- Loans count as a bank branch
	["Quick Cash Loans"] = "Bank",
}

-- Interior types: title shown inside, who works there, and the menu
--   Heal = health restored   WellFed = seconds of +10% job cash   Rush = seconds of extra speed
--   Cold = half price during a heat wave
InteriorData.Types = {
	-- Themed restaurants: bigger rooms (Room) and their own food
	Taqueria = {
		Title = "Taqueria",
		Clerk = "Lupita",
		Room = { W = 84, D = 64, H = 20 },
		Greeting = { "¡Bienvenidos! Tacos al pastor fresh off the trompo.", "Hola, mijo! Grab some salsa, the green one bites.", "Best tacos in Texas. Pick a table, any color." },
		Robbable = true,
		Items = {
			{ Id = "Horchata", Name = "Horchata", Price = 20, Heal = 15, Cold = true },
			{ Id = "Elote", Name = "Street Corn", Price = 35, Heal = 30 },
			{ Id = "Pastor", Name = "Al Pastor Tacos", Price = 70, Heal = 55, WellFed = 300 },
			{ Id = "Burrito", Name = "Burrito Grande", Price = 140, Heal = 90, WellFed = 600 },
		},
	},
	BBQ = {
		Title = "Smokehouse BBQ",
		Clerk = "Big Earl",
		Room = { W = 84, D = 64, H = 20 },
		Greeting = { "Smoked low and slow for fourteen hours. Grab a tray.", "Brisket's by the pound, sauce is on the table.", "Howdy! Best smoke in Texas, no argument." },
		Robbable = true,
		Items = {
			{ Id = "BBQTea", Name = "Sweet Tea", Price = 15, Heal = 15, Cold = true },
			{ Id = "Sausage", Name = "Jalapeno Sausage", Price = 60, Heal = 45 },
			{ Id = "Ribs", Name = "Rack of Ribs", Price = 160, Heal = 90, WellFed = 500 },
			{ Id = "BBQBrisket", Name = "Brisket Plate", Price = 190, Heal = 100, WellFed = 700 },
		},
	},
	Pizzeria = {
		Title = "Pizzeria",
		Clerk = "Tony",
		Room = { W = 84, D = 64, H = 20 },
		Greeting = { "Ayy, welcome! Pies come straight outta the brick oven.", "Slice or whole pie? Either way you're gonna love it.", "Grab a table, I'll fire one up." },
		Robbable = true,
		Items = {
			{ Id = "PizzaSoda", Name = "Fountain Soda", Price = 15, Heal = 10, Rush = 40, Cold = true },
			{ Id = "Knots", Name = "Garlic Knots", Price = 30, Heal = 25 },
			{ Id = "Slice", Name = "Pepperoni Slice", Price = 45, Heal = 40, WellFed = 200 },
			{ Id = "Pie", Name = "Whole Pizza Pie", Price = 150, Heal = 100, WellFed = 600 },
		},
	},
	BurgerJoint = {
		Title = "Burger Joint",
		Clerk = "Peggy",
		Room = { W = 84, D = 64, H = 20 },
		Greeting = { "Hiya hon! Shakes are thick and burgers are juicy.", "Sit at the counter, the jukebox takes requests.", "Welcome to the best burgers this side of the Trinity!" },
		Robbable = true,
		Items = {
			{ Id = "Shake", Name = "Chocolate Shake", Price = 30, Heal = 20, Rush = 60, Cold = true },
			{ Id = "Fries", Name = "Chili Cheese Fries", Price = 35, Heal = 30 },
			{ Id = "Burger", Name = "Double Cheeseburger", Price = 75, Heal = 60, WellFed = 300 },
			{ Id = "BigTex", Name = "Big Tex Combo", Price = 130, Heal = 90, WellFed = 500 },
		},
	},
	Wok = {
		Title = "Wok House",
		Clerk = "Mei",
		Room = { W = 84, D = 64, H = 20 },
		Greeting = { "Welcome! The orange chicken is famous.", "Sit anywhere, tea is free.", "Hot from the wok, very fast!" },
		Robbable = true,
		Items = {
			{ Id = "Tea", Name = "Jasmine Tea", Price = 10, Heal = 15 },
			{ Id = "Dumplings", Name = "Pork Dumplings", Price = 40, Heal = 35 },
			{ Id = "LoMein", Name = "Lo Mein", Price = 60, Heal = 50, WellFed = 300 },
			{ Id = "Orange", Name = "Orange Chicken Platter", Price = 120, Heal = 85, WellFed = 500 },
		},
	},
	Cafe = {
		Title = "Cafe",
		Clerk = "Barista Jen",
		Room = { W = 84, D = 64, H = 20 },
		Greeting = { "Morning! Or afternoon. Coffee doesn't care.", "Pastries came out of the oven ten minutes ago.", "Grab a couch, the wifi's free." },
		Robbable = true,
		Items = {
			{ Id = "Latte", Name = "Pecan Latte", Price = 25, Heal = 10, Rush = 90 },
			{ Id = "Croissant", Name = "Butter Croissant", Price = 20, Heal = 25 },
			{ Id = "ColdBrew", Name = "Cold Brew", Price = 30, Heal = 10, Rush = 120, Cold = true },
			{ Id = "Breakfast", Name = "Breakfast Sandwich", Price = 55, Heal = 50, WellFed = 300 },
		},
	},
	Mart = {
		Title = "Corner Mart",
		Clerk = "Hank the Clerk",
		Greeting = { "Howdy! Snacks up front, cold drinks in back.", "Welcome in. No loitering, no trouble, y'hear?", "Grab what you need, partner." },
		Robbable = true,
		Items = {
			{ Id = "Taco", Name = "Breakfast Taco", Price = 35, Heal = 35 },
			{ Id = "Kolache", Name = "Kolache Box", Price = 60, Heal = 50 },
			{ Id = "Soda", Name = "Big Tex Soda", Price = 20, Heal = 10, Rush = 45, Cold = true },
			{ Id = "FirstAid", Name = "First Aid Kit", Price = 150, Heal = 100 },
		},
	},
	Diner = {
		Title = "Diner",
		Clerk = "Dolores",
		Greeting = { "Sit anywhere, sugar. Brisket's fresh.", "Well look who's hungry! Menu's on the board.", "Best food in Dallas, and that's a fact." },
		Robbable = true,
		Items = {
			{ Id = "Tea", Name = "Sweet Tea", Price = 15, Heal = 15, Cold = true },
			{ Id = "Combo", Name = "Tex-Mex Combo", Price = 90, Heal = 60, WellFed = 300 },
			{ Id = "Brisket", Name = "Brisket Plate", Price = 180, Heal = 100, WellFed = 600 },
		},
	},
	Bank = {
		Title = "Big D Bank",
		Clerk = "Mr. Whitfield",
		Greeting = { "Welcome to Big D Bank. Your money's safe with us.", "Deposits and withdrawals at the teller windows." },
		Robbable = false,
		Items = {},
	},
	GunStore = {
		Title = "Lone Star Outfitters",
		Clerk = "Earl",
		Greeting = { "Lone Star Outfitters. Look, don't touch, ask Earl.", "Protection for a dangerous city. What'll it be?" },
		Robbable = false,
		Items = {},
	},
	Realty = {
		Title = "Lone Star Realty",
		Clerk = "Agent Carla",
		Greeting = { "Lookin' for a place to call home? You came to the right office.", "From Southside studios to Highland Park mansions. Let's talk!" },
		Robbable = false,
		Items = {},
	},
	Barber = {
		Title = "Fresh Cuts Barber",
		Clerk = "Smitty the Barber",
		Greeting = { "Have a seat, boss. Who's next?", "Lookin' a little shaggy there. Let me fix you up.", "Fresh cut, fresh start. That's the Smitty guarantee." },
		Robbable = true,
		Items = {
			{ Id = "FreshCut", Name = "Fresh Cut", Price = 80, Heal = 20, WellFed = 300 },
			{ Id = "HotTowel", Name = "Hot Towel Shave", Price = 60, Heal = 40 },
			{ Id = "LineUp", Name = "Quick Line-Up", Price = 25, Heal = 10, Rush = 30 },
		},
	},
	Boutique = {
		Title = "Boutique",
		Clerk = "Belle",
		Greeting = { "Welcome in, darlin'! Everything's hand-picked.", "Boots on the back wall, sparkle in the cases.", "You've got style. Let's make it louder." },
		Robbable = true,
		Items = {
			{ Id = "Bolo", Name = "Lucky Bolo Tie", Price = 150, Heal = 10, Rush = 120 },
			{ Id = "Shades", Name = "Designer Shades", Price = 220, Heal = 10, WellFed = 600 },
		},
	},
	Spa = {
		Title = "Golden Spur Spa",
		Clerk = "Serena",
		Greeting = { "Breathe in... and leave the city outside.", "Massage tables are warm, hot tub's bubbling.", "You look tense, sugar. We can fix that." },
		Robbable = false,
		Items = {
			{ Id = "Massage", Name = "Deep Tissue Massage", Price = 200, Heal = 100, WellFed = 600 },
			{ Id = "Cucumber", Name = "Cucumber Water", Price = 15, Heal = 15, Cold = true },
		},
	},
	Laundromat = {
		Title = "Corner Laundromat",
		Clerk = "Miss Odessa",
		Greeting = { "Quarters in the machine, sugar. Don't overload it.", "Dryer number 3 eats socks. Just so you know.", "Clean clothes, clean slate." },
		Robbable = true,
		Items = {
			{ Id = "Chips", Name = "Vending Chips", Price = 5, Heal = 8 },
			{ Id = "Energy", Name = "Energy Drink", Price = 12, Heal = 5, Rush = 90, Cold = true },
		},
	},
	AutoShop = {
		Title = "Trinity Tires & Auto",
		Clerk = "Gus",
		Greeting = { "Pull it on in. Gus'll take a look.", "New tires, oil change, whatever she needs.", "Coffee's burnt but it's free... well, almost free." },
		Robbable = true,
		Items = {
			{ Id = "ShopCoffee", Name = "Shop Coffee", Price = 5, Heal = 5 },
			{ Id = "MechLunch", Name = "Mechanic's Lunch", Price = 45, Heal = 40 },
		},
	},
	Gym = {
		Title = "Iron Longhorn Gym",
		Clerk = "Coach Ray",
		Greeting = { "No pain, no gain! Hit the bags or hit the road.", "Welcome to the iron temple, rookie.", "Ring's open if you think you're tough." },
		Robbable = false,
		Items = {
			{ Id = "Protein", Name = "Protein Shake", Price = 25, Heal = 30, Rush = 60 },
			{ Id = "Training", Name = "Personal Training", Price = 150, Heal = 50, WellFed = 600 },
		},
	},
	Hotel = {
		Title = "Lone Star Grand Hotel",
		Clerk = "Mr. Beaumont",
		Greeting = { "Welcome to the Grand. Checking in?", "Our finest suites overlook the whole city.", "The bellhop will take your bags, of course." },
		Robbable = false,
		Items = {
			{ Id = "Room", Name = "Room for the Night", Price = 300, Heal = 100, WellFed = 900 },
			{ Id = "RoomService", Name = "Room Service", Price = 60, Heal = 50 },
		},
	},
	Cinema = {
		Title = "Big D Cinema",
		Clerk = "Tommy at Concessions",
		Greeting = { "Movie's starting soon! Grab a seat anywhere.", "Popcorn's fresh. Butter's extra. Just kidding, butter's free.", "No talking during the movie, partner." },
		Robbable = true,
		Items = {
			{ Id = "Popcorn", Name = "Buttered Popcorn", Price = 10, Heal = 10 },
			{ Id = "MovieCombo", Name = "Movie Combo", Price = 25, Heal = 25, Rush = 45, Cold = true },
		},
	},
	Arcade = {
		Title = "Pixel Palace Arcade",
		Clerk = "Zee",
		Greeting = { "Tokens at the counter, high scores on the wall!", "Beat my Big D Racer score and I'll give you a prize.", "Claw machine's rigged. Just kidding. Mostly." },
		Robbable = true,
		Items = {
			{ Id = "Tokens", Name = "Cup of Tokens", Price = 20, Heal = 5, Rush = 60 },
			{ Id = "Slushie", Name = "Blue Slushie", Price = 8, Heal = 10, Cold = true },
		},
	},
	Lounge = {
		Title = "Lounge",
		Clerk = "DJ Tex",
		Greeting = { "Music's loud and the floor's open. Dance it out!", "Live music every night in Dallas!" },
		Robbable = false,
		Items = {
			{ Id = "Float", Name = "Dr Pepper Float", Price = 25, Heal = 20, Rush = 20 },
			{ Id = "RootBeer", Name = "Root Beer", Price = 10, Heal = 10, Cold = true },
		},
	},
}

-- The order interiors are laid out in (each gets its own spot far outside the city)
InteriorData.Order = { "Mart", "Diner", "Taqueria", "BBQ", "Pizzeria", "BurgerJoint", "Wok", "Cafe", "Bank", "GunStore", "Lounge", "Realty", "Barber", "Boutique", "Spa", "Laundromat", "AutoShop", "Gym", "Hotel", "Cinema", "Arcade" }

-- Words in a store's name that pick its interior when it isn't listed above
local KEYWORDS = {
	{ "Taco", "Taqueria" }, { "Taqueria", "Taqueria" }, { "Tex-Mex", "Taqueria" }, { "Cantina", "Taqueria" },
	{ "BBQ", "BBQ" }, { "Smokehouse", "BBQ" }, { "Pizza", "Pizzeria" }, { "Burger", "BurgerJoint" },
	{ "Wok", "Wok" }, { "Noodle", "Wok" }, { "Coffee", "Cafe" }, { "Cafe", "Cafe" }, { "Donut", "Cafe" },
}

function InteriorData.TypeFor(storeName)
	local exact = InteriorData.StoreTypes[storeName]
	if exact or type(storeName) ~= "string" then
		return exact
	end
	for _, pair in KEYWORDS do
		if string.find(storeName, pair[1], 1, true) then
			return pair[2]
		end
	end
	return nil
end

return InteriorData
