-- HomeData
-- Location: ReplicatedStorage > Shared > HomeData (ModuleScript)
-- Homes you can buy at Lone Star Realty (Uptown) and the furniture you can put in them.
-- Prices are checked on the SERVER (HomeService).
--
-- The tycoon part: every piece of furniture has Comfort points. Your home's total Comfort
-- boosts your business income: +1% for every 20 Comfort, up to +30%.
-- Bigger homes have more furniture spots and allow fancier furniture (Tier).

local HomeData = {}

HomeData.ComfortPerPercent = 20
HomeData.MaxBonus = 0.3

-- Tier 1..4: bigger homes unlock fancier furniture
-- Every home has a floor plan: a grid of rooms.
--   Cols = room widths from left to right, Rows = room depths from the front door to the back.
--   Rooms = names row by row (front row first, left to right). Neighbouring cells with the same
--   name join into one big room (no wall between them). Walls between different rooms get a doorway.
-- Furniture spots go around the walls of each room, leaving the middle free to walk around.
HomeData.Homes = {
	{
		Id = "Trailer", Tier = 1, Name = "Trinity River Trailer", Price = 15000, RequiredLevel = 2,
		Size = Vector3.new(57, 12, 27), Slots = 4, BaseComfort = 2,
		Cols = { 38, 19 }, Rows = { 27 },
		Rooms = { "Living Room", "Bedroom" },
		Blurb = "Wood paneling, a window unit and a view of the water tower. Everybody starts somewhere.",
	},
	{
		Id = "Studio", Tier = 1, Name = "Southside Studio", Price = 45000, RequiredLevel = 3,
		Size = Vector3.new(67, 14, 52), Slots = 6, BaseComfort = 5,
		Cols = { 43, 24 }, Rows = { 30, 22 },
		Rooms = { "Living Room", "Kitchen", "Bedroom", "Bathroom" },
		Blurb = "A cozy first place. Brick walls, big dreams.",
	},
	{
		Id = "House", Tier = 2, Name = "Oak Hollow House", Price = 285000, RequiredLevel = 8,
		Size = Vector3.new(94, 16, 70), Slots = 12, BaseComfort = 20,
		Cols = { 34, 31, 29 }, Rows = { 36, 34 },
		Rooms = { "Living Room", "Dining Room", "Kitchen", "Master Bedroom", "Bathroom", "Bedroom" },
		Blurb = "A real house in the suburbs: living room, kitchen, dining room and two bedrooms.",
	},
	{
		Id = "Ranch", Tier = 2, Name = "Hill Country Ranch", Price = 750000, RequiredLevel = 11,
		Size = Vector3.new(133, 20, 91), Slots = 18, BaseComfort = 35,
		Cols = { 47, 47, 39 }, Rows = { 49, 42 },
		Rooms = { "Great Room", "Great Room", "Kitchen", "Master Bedroom", "Den", "Bedroom" },
		Blurb = "Log beams, a stone fireplace in the great room and longhorns out the window.",
	},
	{
		Id = "Loft", Tier = 3, Name = "Uptown Skyline Loft", Price = 1400000, RequiredLevel = 15,
		Size = Vector3.new(129, 22, 84), Slots = 22, BaseComfort = 45,
		Cols = { 43, 43, 43 }, Rows = { 46, 38 },
		Rooms = { "Living Room", "Living Room", "Kitchen", "Bedroom", "Gym", "Lounge" },
		Blurb = "Floor-to-ceiling windows over the Uptown skyline, a home gym and a lounge.",
	},
	{
		Id = "Villa", Tier = 3, Name = "White Rock Lake Villa", Price = 3200000, RequiredLevel = 18,
		Size = Vector3.new(150, 20, 114), Slots = 28, BaseComfort = 65,
		Cols = { 50, 50, 50 }, Rows = { 38, 38, 38 },
		Rooms = { "Living Room", "Foyer", "Dining Room", "Library", "Courtyard", "Kitchen", "Master Suite", "Bathroom", "Bedroom" },
		Blurb = "Stone arches around an open courtyard fountain, a library and sailboats on the lake.",
	},
	{
		Id = "Mansion", Tier = 4, Name = "Highland Park Mansion", Price = 9500000, RequiredLevel = 25,
		Size = Vector3.new(205, 26, 153), Slots = 40, BaseComfort = 90,
		Cols = { 41, 41, 41, 41, 41 }, Rows = { 51, 51, 51 },
		Rooms = {
			"Garage", "Theater", "Grand Hall", "Living Room", "Dining Room",
			"Gym", "Game Room", "Grand Hall", "Bar Lounge", "Kitchen",
			"Pool", "Pool", "Master Suite", "Bathroom", "Bedroom",
		},
		Blurb = "Fifteen rooms: grand hall, home theater, indoor pool, garage, bar lounge and more.",
	},
	{
		Id = "Penthouse", Tier = 4, Name = "Big D Sky Penthouse", Price = 25000000, RequiredLevel = 30,
		Size = Vector3.new(230, 28, 161), Slots = 48, BaseComfort = 140,
		Cols = { 46, 46, 46, 46, 46 }, Rows = { 53, 53, 55 },
		Rooms = {
			"Car Gallery", "Theater", "Grand Living", "Grand Living", "Dining Room",
			"Gym", "Game Room", "Grand Living", "Grand Living", "Kitchen",
			"Sky Pool", "Sky Pool", "Master Suite", "Spa Bath", "Bedroom",
		},
		Blurb = "The top floor of the city: glass walls, a sky pool, a theater and a car gallery.",
	},
}

-- Rooms where furniture spots go only along the front wall, or not at all (built-ins fill them)
HomeData.RoomSpots = {
	Kitchen = "Front", Bathroom = "None", ["Spa Bath"] = "None", Garage = "None", ["Car Gallery"] = "None",
	Pool = "None", ["Sky Pool"] = "None", Theater = "None", Courtyard = "None", ["Grand Hall"] = "Sides",
	Foyer = "Sides", Library = "Sides", ["Bar Lounge"] = "Sides",
}

HomeData.Furniture = {
	{ Id = "Couch", Name = "Lone Star Sofa", Price = 2500, Comfort = 10, Tier = 1 },
	{ Id = "CoffeeTable", Name = "Coffee Table", Price = 800, Comfort = 4, Tier = 1 },
	{ Id = "TV", Name = "Big Screen TV", Price = 4000, Comfort = 12, Tier = 1 },
	{ Id = "Bed", Name = "King Bed", Price = 3000, Comfort = 12, Tier = 1, Note = "Sleep in it to heal" },
	{ Id = "Bookshelf", Name = "Bookshelf", Price = 1200, Comfort = 5, Tier = 1 },
	{ Id = "Lamp", Name = "Floor Lamp", Price = 400, Comfort = 3, Tier = 1 },
	{ Id = "Cactus", Name = "Potted Cactus", Price = 300, Comfort = 3, Tier = 1 },
	{ Id = "Rug", Name = "Texas Star Rug", Price = 600, Comfort = 4, Tier = 1 },
	{ Id = "Dining", Name = "Dining Set", Price = 3500, Comfort = 10, Tier = 1 },
	{ Id = "Kitchen", Name = "Kitchen Counter", Price = 5000, Comfort = 12, Tier = 1 },
	{ Id = "Fridge", Name = "Double Fridge", Price = 2000, Comfort = 6, Tier = 1 },
	{ Id = "Neon", Name = "Neon BIG D Sign", Price = 6000, Comfort = 10, Tier = 1 },
	{ Id = "Gym", Name = "Home Gym", Price = 9000, Comfort = 12, Tier = 2 },
	{ Id = "Arcade", Name = "Arcade Cabinet", Price = 8000, Comfort = 15, Tier = 2 },
	{ Id = "PoolTable", Name = "Pool Table", Price = 15000, Comfort = 20, Tier = 2 },
	{ Id = "Jukebox", Name = "Jukebox", Price = 12000, Comfort = 14, Tier = 2 },
	{ Id = "Fireplace", Name = "Stone Fireplace", Price = 18000, Comfort = 22, Tier = 2 },
	{ Id = "GunSafe", Name = "Gun Safe", Price = 10000, Comfort = 8, Tier = 2 },
	{ Id = "Aquarium", Name = "Aquarium", Price = 20000, Comfort = 22, Tier = 3 },
	{ Id = "TrophyCase", Name = "Trophy Case", Price = 25000, Comfort = 18, Tier = 3 },
	{ Id = "HomeBar", Name = "Home Bar", Price = 30000, Comfort = 25, Tier = 3 },
	{ Id = "Piano", Name = "Grand Piano", Price = 45000, Comfort = 30, Tier = 3 },
	{ Id = "HotTub", Name = "Hot Tub", Price = 80000, Comfort = 40, Tier = 3 },
	{ Id = "Longhorn", Name = "Gold Longhorn Statue", Price = 120000, Comfort = 50, Tier = 4 },
	{ Id = "Vault", Name = "Money Vault", Price = 250000, Comfort = 80, Tier = 4 },
}

local homesById, furnitureById = {}, {}
for _, home in HomeData.Homes do
	homesById[home.Id] = home
end
for _, item in HomeData.Furniture do
	furnitureById[item.Id] = item
end

-- The cheapest home that allows furniture of this tier (for "needs a bigger home" messages)
-- Tycoon-style decor upgrades: bought room-by-room for the whole home at the Design Board
-- by the front door. Price is a share of the home's price; each adds comfort (income bonus).
HomeData.Decor = {
	{ Id = "Floors", Name = "Designer Floors", Share = 0.03, Blurb = "Marble, walnut and stone floors with gold inlays" },
	{ Id = "Greenery", Name = "Plants & Pottery", Share = 0.04, Blurb = "Big potted plants and hanging ferns in every room" },
	{ Id = "Walls", Name = "Feature Walls", Share = 0.05, Blurb = "Wood slat accent walls and crown molding" },
	{ Id = "Art", Name = "Art Collection", Share = 0.07, Blurb = "Framed paintings and sculptures on pedestals" },
	{ Id = "Lighting", Name = "Chandeliers", Share = 0.09, Blurb = "Crystal chandeliers and brass wall sconces" },
	{ Id = "Smart", Name = "Smart Home", Share = 0.12, Blurb = "LED cove lighting and wall TVs everywhere" },
}
local decorById = {}
for _, decor in HomeData.Decor do
	decorById[decor.Id] = decor
end
function HomeData.GetDecor(id)
	return decorById[id]
end
function HomeData.DecorPrice(home, decor)
	return math.max(1500, math.floor(home.Price * decor.Share / 100 + 0.5) * 100)
end
function HomeData.DecorComfort(home)
	return math.max(1, math.ceil(home.BaseComfort * 0.15))
end

function HomeData.FirstWithTier(tier)
	for _, home in HomeData.Homes do
		if home.Tier >= tier then
			return home
		end
	end
	return HomeData.Homes[#HomeData.Homes]
end

function HomeData.GetHome(id)
	return homesById[id]
end

function HomeData.GetFurniture(id)
	return furnitureById[id]
end

-- Income bonus (0 .. 0.3) for a Comfort total
function HomeData.BonusFor(comfort)
	return math.min(comfort / HomeData.ComfortPerPercent / 100, HomeData.MaxBonus)
end

----------------------------------------------------------------------
-- Floor plan helpers (shared by the server builder and the furniture spots)
----------------------------------------------------------------------
-- All grid cells: { Name, Col, Row, X, Z, W, D } (X, Z = cell center relative to the floor center)
function HomeData.Cells(home)
	local cells = {}
	local W, D = home.Size.X, home.Size.Z
	local z0 = -D / 2
	local index = 0
	for row, depth in home.Rows do
		local x0 = -W / 2
		for col, width in home.Cols do
			index += 1
			table.insert(cells, { Name = home.Rooms[index], Col = col, Row = row, X = x0 + width / 2, Z = z0 + depth / 2, W = width, D = depth })
			x0 += width
		end
		z0 += depth
	end
	return cells
end

-- Rooms: cells with the same name merged into one rectangle { Name, X, Z, W, D }
function HomeData.RoomList(home)
	local rooms, byName = {}, {}
	for _, cell in HomeData.Cells(home) do
		local room = byName[cell.Name]
		local minX, maxX = cell.X - cell.W / 2, cell.X + cell.W / 2
		local minZ, maxZ = cell.Z - cell.D / 2, cell.Z + cell.D / 2
		if room then
			room.MinX = math.min(room.MinX, minX)
			room.MaxX = math.max(room.MaxX, maxX)
			room.MinZ = math.min(room.MinZ, minZ)
			room.MaxZ = math.max(room.MaxZ, maxZ)
		else
			room = { Name = cell.Name, MinX = minX, MaxX = maxX, MinZ = minZ, MaxZ = maxZ }
			byName[cell.Name] = room
			table.insert(rooms, room)
		end
	end
	for _, room in rooms do
		room.X = (room.MinX + room.MaxX) / 2
		room.Z = (room.MinZ + room.MaxZ) / 2
		room.W = room.MaxX - room.MinX
		room.D = room.MaxZ - room.MinZ
	end
	return rooms
end

-- Interior walls between different rooms: { X, Z, Length, AlongX, Door = Vector3 }
-- Each wall has a doorway in its middle.
function HomeData.Walls(home)
	local walls = {}
	local cells = HomeData.Cells(home)
	local grid = {}
	for _, cell in cells do
		grid[cell.Row * 100 + cell.Col] = cell
	end
	for _, cell in cells do
		local right = grid[cell.Row * 100 + cell.Col + 1]
		if right and right.Name ~= cell.Name then
			table.insert(walls, { X = cell.X + cell.W / 2, Z = cell.Z, Length = cell.D, AlongX = false })
		end
		local back = grid[(cell.Row + 1) * 100 + cell.Col]
		if back and back.Name ~= cell.Name then
			table.insert(walls, { X = cell.X, Z = cell.Z + cell.D / 2, Length = cell.W, AlongX = true })
		end
	end
	return walls
end

-- Furniture spots: around the walls of every room, facing the middle of the room.
-- Returns positions and the point each piece should face (both relative to the floor center).
function HomeData.SlotLayout(home)
	local doors = {}
	for _, wall in HomeData.Walls(home) do
		table.insert(doors, Vector3.new(wall.X, 0, wall.Z))
	end
	table.insert(doors, Vector3.new(0, 0, -home.Size.Z / 2)) -- the front door
	local perRoom = {}
	local inset, spacing = 5, 10
	for _, room in HomeData.RoomList(home) do
		local mode = HomeData.RoomSpots[room.Name] or "Perimeter"
		local list = {}
		if mode ~= "None" then
			local function try(x, z)
				local spot = Vector3.new(x, 0, z)
				for _, door in doors do
					if (Vector3.new(door.X, 0, door.Z) - spot).Magnitude < 7.5 then
						return
					end
				end
				for _, other in list do
					if (other - spot).Magnitude < 8.5 then
						return
					end
				end
				table.insert(list, spot)
			end
			local minX, maxX = room.MinX + inset, room.MaxX - inset
			local minZ, maxZ = room.MinZ + inset, room.MaxZ - inset
			if maxX >= minX and maxZ >= minZ then
				local function alongX(z)
					local count = math.max(1, math.floor((maxX - minX) / spacing) + 1)
					local step = if count > 1 then (maxX - minX) / (count - 1) else 0
					for k = 0, count - 1 do
						try(minX + k * step, z)
					end
				end
				local function alongZ(x)
					local count = math.max(1, math.floor((maxZ - minZ) / spacing) + 1)
					local step = if count > 1 then (maxZ - minZ) / (count - 1) else 0
					for k = 0, count - 1 do
						try(x, minZ + k * step)
					end
				end
				if mode == "Front" then
					alongX(minZ)
				elseif mode == "Sides" then
					alongZ(minX)
					alongZ(maxX)
				else
					alongX(maxZ) -- back wall first (looks best)
					alongZ(minX)
					alongZ(maxX)
					alongX(minZ)
				end
			end
		end
		table.insert(perRoom, { Room = room, Spots = list })
	end
	-- Hand out spots one room at a time so every room gets some furniture
	local positions, looks = {}, {}
	local taken = 0
	local round = 1
	while taken < home.Slots do
		local added = false
		for _, entry in perRoom do
			local spot = entry.Spots[round]
			if spot and taken < home.Slots then
				taken += 1
				positions[taken] = spot
				looks[taken] = Vector3.new(entry.Room.X, 0, entry.Room.Z)
				added = true
			end
		end
		if not added then
			break
		end
		round += 1
	end
	return positions, looks
end

function HomeData.SlotPositions(home)
	local positions = HomeData.SlotLayout(home)
	return positions
end

return HomeData
