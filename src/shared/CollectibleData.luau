-- CollectibleData
-- Location: ReplicatedStorage > Shared > CollectibleData (ModuleScript)
-- Where the Lone Star Tokens are hidden. The spots are worked out from the map seed,
-- so the server and every player agree on them without sending a list over the network.

local Config = require(script.Parent:WaitForChild("Config"))
local CityLayout = require(script.Parent:WaitForChild("CityLayout"))

local CollectibleData = {}

local positions = {}
local random = Random.new(Config.Map.Seed + 77)
local radius = Config.Map.GridRadius
local placed = 0
local tries = 0

while placed < Config.Collectibles.Count and tries < 5000 do
	tries += 1
	local i = random:NextInteger(-radius, radius)
	local j = random:NextInteger(-radius, radius)
	local district = CityLayout.GetDistrict(i, j)
	if district ~= "River" and not CityLayout.IsPlotBlock(i, j) then
		local center = CityLayout.GetBlockCenter(i, j)
		local offset
		local roll = random:NextInteger(1, 3)
		if roll == 1 then
			-- Behind a building, at a corner of the block
			offset = Vector3.new(random:NextInteger(0, 1) * 2 - 1, 0, random:NextInteger(0, 1) * 2 - 1) * 60
		elseif roll == 2 then
			-- On the sidewalk
			offset = Vector3.new(random:NextInteger(0, 1) * 2 - 1, 0, 0) * 66 + Vector3.new(0, 0, random:NextNumber(-55, 55))
		else
			offset = Vector3.new(0, 0, random:NextInteger(0, 1) * 2 - 1) * 66 + Vector3.new(random:NextNumber(-55, 55), 0, 0)
		end
		local position = center + offset + Vector3.new(0, CityLayout.GroundTop + 3, 0)
		local tooClose = false
		for _, other in positions do
			if (other - position).Magnitude < 40 then
				tooClose = true
				break
			end
		end
		if not tooClose then
			placed += 1
			positions[placed] = position
		end
	end
end

CollectibleData.Positions = positions

return CollectibleData
