--!strict

local MissionOwnership = {}
type ProfileData = { [string]: any }
type Lookup = (string) -> any

local function countEntries(entries: any): number
	local count = 0
	for _, value in entries or {} do
		if value then
			count += 1
		end
	end
	return count
end

function MissionOwnership.count(data: ProfileData, what: string, getProperty: Lookup, getHome: Lookup): number
	local businesses = data.Businesses or {}
	local homes = data.Homes or {}
	local total = 0
	local district = string.match(what, "^Property:(.+)$")
	if what == "Vehicles" then
		return countEntries(data.Vehicles.Owned)
	elseif what == "Weapons" then
		return countEntries(data.Unlocks.Weapons)
	elseif what == "Homes" then
		return countEntries(homes.Owned)
	elseif what == "BiggerHome" then
		for id, owned in homes.Owned or {} do
			local home = getHome(id)
			if owned and home and home.Tier >= 2 then
				return 1
			end
		end
	elseif what == "Properties" then
		return countEntries(data.Properties)
	elseif district then
		for id in data.Properties do
			local property = getProperty(id)
			if property and property.District == district then
				total += 1
			end
		end
	elseif what == "PropertyUpgrades" then
		for _, entry in data.Properties do
			total += math.max(0, (entry.Level or 1) - 1)
		end
	elseif what == "BusinessUpgrades" or what == "BusinessStages" then
		for _, level in businesses.Owned or {} do
			if what == "BusinessUpgrades" then
				total += math.max(0, level - 1)
			else
				total += (if level >= 4 then 1 else 0) + (if level >= 7 then 1 else 0)
			end
		end
	elseif what == "BurgerUpgrades" or what == "ArcadeUpgrades" then
		local id = if what == "BurgerUpgrades" then "Burger" else "Arcade"
		return math.max(0, ((businesses.Owned or {})[id] or 1) - 1)
	elseif what == "Furniture" then
		for _, items in homes.Furniture or {} do
			total += countEntries(items)
		end
	elseif what == "ActiveFurniture" then
		return countEntries((homes.Furniture or {})[homes.Active])
	elseif what == "ActiveDecor" then
		return countEntries((homes.Decor or {})[homes.Active])
	elseif what == "CareerShifts" then
		for _, progress in data.Careers or {} do
			total += progress.Shifts or 0
		end
	end
	return total
end

return MissionOwnership
