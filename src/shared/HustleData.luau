-- HustleData
-- Location: ReplicatedStorage > Shared > HustleData (ModuleScript)
-- THE HUSTLE: buy hyped goods cheap from one trader and sell them for more to another.
-- Every trader sells some goods and buys others, at their own prices, and prices shift every
-- 10 minutes, so you have to drive around Dallas and the towns to find the best deals.
-- "Hot" goods pay the most, but a sale might get you snitched on (wanted stars), and the
-- police take them if you get busted.

local CityLayout = require(script.Parent:WaitForChild("CityLayout"))
local TownData = require(script.Parent:WaitForChild("TownData"))

local HustleData = {}

HustleData.PriceWindow = 600 -- seconds between price changes

HustleData.Items = {
	Fizz = {
		Name = "Lone Star Fizz",
		Unit = "case",
		Text = "The energy drink everyone in Texas is hooked on. Sold out everywhere.",
		Base = 60,
		RequiredLevel = 3,
		Heat = 0, -- chance a sale draws the police
		Color = Color3.fromRGB(40, 200, 120),
	},
	Kicks = {
		Name = "Air Longhorn Kicks",
		Unit = "pair",
		Text = "Limited-drop sneakers. Resellers fight over them.",
		Base = 350,
		RequiredLevel = 6,
		Heat = 0.05,
		Color = Color3.fromRGB(230, 90, 30),
	},
	Pulse = {
		Name = "Pulse 5 Console",
		Unit = "console",
		Text = "The console nobody can find in stores. These ones 'fell off a truck'. HOT.",
		Base = 1100,
		RequiredLevel = 10,
		Heat = 0.25,
		Color = Color3.fromRGB(90, 60, 230),
	},
	GPU = {
		Name = "HyperCore GPU",
		Unit = "card",
		Text = "Top-end graphics cards smuggled past customs. Very HOT, very valuable.",
		Base = 3200,
		RequiredLevel = 15,
		Heat = 0.35,
		Color = Color3.fromRGB(60, 200, 230),
	},
}
HustleData.Order = { "Fizz", "Kicks", "Pulse", "GPU" }

-- How many goods you can carry: 10, plus 1 per level
function HustleData.Capacity(level)
	return 10 + math.floor(level or 1)
end

-- A spot on a city sidewalk (block i, j; side N/S/E/W; along the edge)
local NORMALS = { N = Vector3.new(0, 0, -1), S = Vector3.new(0, 0, 1), E = Vector3.new(1, 0, 0), W = Vector3.new(-1, 0, 0) }
local function citySpot(i, j, side, along)
	local center = CityLayout.GetBlockCenter(i, j)
	local normal = NORMALS[side]
	local alongDir = Vector3.new(-normal.Z, 0, normal.X)
	return Vector3.new(center.X, CityLayout.GroundTop, center.Z) + normal * 63.5 + alongDir * along, normal
end

-- Traders. Sells = what you can BUY from them (price factor), Buys = what they pay for (factor)
HustleData.Traders = {
	{ Id = "Depot", Name = "Design District Depot", Trader = "Big Mo", Where = "Design District, Dallas", Sells = { Fizz = 0.8, Kicks = 1.05 }, Buys = { GPU = 1.25 } },
	{ Id = "Ellum", Name = "Deep Ellum Plug", Trader = "Slim", Where = "Deep Ellum, Dallas", Sells = { Kicks = 0.85 }, Buys = { Fizz = 1.35, Pulse = 1.3 } },
	{ Id = "Plano", Name = "Plano Wholesale", Trader = "Chad", Where = "Plano", Sells = { Fizz = 1.0 }, Buys = { Kicks = 1.5, Pulse = 1.45, GPU = 1.4 } },
	{ Id = "Irving", Name = "Irving Wholesale", Trader = "Ricky", Where = "Irving", Sells = { Pulse = 0.8 }, Buys = { Fizz = 1.3, Kicks = 1.3 } },
	{ Id = "Mesquite", Name = "Mesquite Wholesale", Trader = "Dusty", Where = "Mesquite", Sells = { GPU = 0.8, Fizz = 0.75 }, Buys = { Pulse = 1.35, Kicks = 1.4 } },
	{ Id = "Arlington", Name = "Arlington Wholesale", Trader = "Tasha", Where = "Arlington", Sells = { Kicks = 0.8, Pulse = 0.9 }, Buys = { GPU = 1.5, Fizz = 1.45 } },
}

local byId = {}
for _, trader in HustleData.Traders do
	byId[trader.Id] = trader
	local town = TownData.Get(trader.Id)
	if town then
		-- Out front of the town's wholesale warehouse, facing the street
		trader.Position = TownData.ToWorld(town, -(TownData.StreetWidth / 2 + 5), CityLayout.GroundTop, -212)
		trader.Facing = town.Side
	elseif trader.Id == "Depot" then
		trader.Position, trader.Facing = citySpot(4, 2, "N", 20)
	elseif trader.Id == "Ellum" then
		trader.Position, trader.Facing = citySpot(4, 0, "W", -12)
	end
end

function HustleData.GetTrader(id)
	return byId[id]
end

-- A steady number between 0 and 1 for (text, window), the same on every server
local function hash(text, window)
	local h = 2166136261
	local s = text .. ":" .. window
	for k = 1, #s do
		h = bit32.bxor(h, string.byte(s, k))
		h = (h * 16777619) % 4294967296
	end
	return (h % 10000) / 10000
end

function HustleData.Window(now)
	return math.floor((now or os.time()) / HustleData.PriceWindow)
end

-- Price at a trader right now. side = "Sells" (what you pay) or "Buys" (what you get). nil if not traded there.
function HustleData.Price(traderId, itemId, side, now)
	local trader = byId[traderId]
	local item = HustleData.Items[itemId]
	if not trader or not item then
		return nil
	end
	local factor = trader[side][itemId]
	if not factor then
		return nil
	end
	local wave = 0.85 + hash(traderId .. itemId .. side, HustleData.Window(now)) * 0.35 -- 0.85 to 1.2
	return math.max(1, math.floor(item.Base * factor * wave))
end

-- The trader paying the most for an item right now (for tips)
function HustleData.BestBuyer(itemId, now)
	local best, bestPrice = nil, 0
	for _, trader in HustleData.Traders do
		local price = HustleData.Price(trader.Id, itemId, "Buys", now)
		if price and price > bestPrice then
			best, bestPrice = trader, price
		end
	end
	return best, bestPrice
end

return HustleData
