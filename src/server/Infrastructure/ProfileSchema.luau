--!strict

local ProfileSchema = {}
ProfileSchema.Version = 2

export type Data = { [string]: any }
export type Defaults = { StartingCash: number, StartingBank: number, MaxMoney: number }

function ProfileSchema.copy(data: Data): Data
	local copy = {}
	for key, value in data do
		if type(value) == "table" then
			copy[key] = ProfileSchema.copy(value)
		else
			copy[key] = value
		end
	end
	return copy
end

local function reconcile(data: Data, template: Data): boolean
	for key, default in template do
		local value = data[key]
		if value == nil then
			data[key] = if type(default) == "table" then ProfileSchema.copy(default) else default
		elseif type(value) ~= type(default) then
			return false
		elseif type(default) == "table" and not reconcile(value, default) then
			return false
		end
	end
	return true
end

local function validInteger(value: number, minimum: number, maximum: number): boolean
	return value >= minimum and value <= maximum and value % 1 == 0
end

-- Returns an independent table and preserves optional fields owned by other services.
function ProfileSchema.load(record: any, defaults: Defaults): (Data?, string?)
	if record ~= nil and (type(record) ~= "table" or type(record.Data) ~= "table") then
		return nil, "invalid_envelope"
	end
	local version = if record == nil then ProfileSchema.Version elseif record.Version == nil then 1 else record.Version
	if version ~= 1 and version ~= ProfileSchema.Version then
		return nil, "unsupported_version"
	end
	local data = if record == nil then {} else ProfileSchema.copy(record.Data)
	if not reconcile(data, {
		Cash = defaults.StartingCash,
		Bank = defaults.StartingBank,
		Level = 1,
		XP = 0,
		Reputation = 0,
		Job = "",
		Careers = {},
		Onboarding = { Step = 1, Skipped = false, Evidence = {} },
		Properties = {},
		Businesses = {},
		Vehicles = {},
		Unlocks = {},
		Missions = { Completed = {}, Active = {} },
		Stats = { Joins = 0, PlayTime = 0, TotalEarned = 0 },
		Settings = { HomeGuests = false },
	}) then
		return nil, "invalid_field_type"
	end
	if not validInteger(data.Cash, 0, defaults.MaxMoney) or not validInteger(data.Bank, 0, defaults.MaxMoney) then
		return nil, "invalid_balance"
	end
	local maxSafeInteger = 2 ^ 53 - 1
	if not validInteger(data.Level, 1, maxSafeInteger)
		or not validInteger(data.XP, 0, maxSafeInteger)
		or not validInteger(data.Reputation, 0, maxSafeInteger)
		or not validInteger(data.Stats.Joins, 0, maxSafeInteger)
		or not validInteger(data.Stats.PlayTime, 0, maxSafeInteger)
		or not validInteger(data.Stats.TotalEarned, 0, maxSafeInteger)
	then
		return nil, "invalid_progression"
	end
	return data, nil
end

return ProfileSchema
