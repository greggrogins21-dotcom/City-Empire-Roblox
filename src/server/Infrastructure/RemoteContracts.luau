--!strict

local Contracts = {}
type Validator = (any) -> boolean
export type Contract = {
	args: { Validator }?,
	actions: { [string]: { Validator } }?,
	limit: number,
}

local function id(value: any): boolean
	return type(value) == "string" and #value <= 64 and string.match(value, "^[%w_:-]+$") ~= nil
end

local function integer(limit: number): Validator
	return function(value)
		return type(value) == "number" and value >= 1 and value <= limit and value % 1 == 0
	end
end

local index = integer(10000)
local function boolean(value: any): boolean
	return type(value) == "boolean"
end

local aimTypes: { [string]: boolean } = { Vector3 = true }
local function target(value: any): boolean
	if not aimTypes[typeof(value)] then
		return false
	end
	-- Component comparisons reject non-finite aim positions.
	return math.abs(value.X) <= 1000000 and math.abs(value.Y) <= 1000000 and math.abs(value.Z) <= 1000000
end

local events: { [string]: Contract } = {
	ClientReady = { args = {}, limit = 2 },
	GoToPlot = { args = {}, limit = 2 },
	CollectItem = { args = { index }, limit = 15 },
	CollectToken = { args = { index }, limit = 10 },
	FireWeapon = { args = { id, target }, limit = 40 },
	ReloadWeapon = { args = { id }, limit = 8 },
}
local functions: { [string]: Contract } = {
	BankTransaction = { limit = 12, actions = { Deposit = { integer(10 ^ 12) }, Withdraw = { integer(10 ^ 12) } } },
	MissionAction = { limit = 6, actions = { Accept = { id }, Abandon = {}, Journal = {} } },
	VehicleAction = { limit = 12, actions = { List = {}, Buy = { id }, Spawn = { id }, Despawn = {} } },
	WeaponAction = { limit = 12, actions = { List = {}, Buy = { id } } },
	RaceAction = { limit = 8, actions = { Start = { id }, Quit = {} } },
	HustleAction = { limit = 12, actions = { Info = { id }, Buy = { id, id, integer(100) }, Sell = { id, id } } },
	TycoonAction = {
		limit = 12,
		actions = { Info = {}, HireWorker = { id }, HireManager = { id }, BuyUpgrade = { id }, Franchise = {} },
	},
	SideQuestAction = { limit = 10, actions = { Accept = { id }, Quit = {}, State = {} } },
	PropertyAction = { limit = 12, actions = { List = {}, Locations = {}, Buy = { id }, Collect = { id }, Upgrade = { id } } },
	CareerAction = {
		limit = 12,
		actions = { Board = {}, Apply = { id }, Resign = {}, Start = {}, Cancel = {}, Work = {}, CollectPay = {} },
	},
	OnboardingAction = { limit = 6, actions = { Skip = {}, Resume = {}, MapUsed = {} } },
	HomeAction = {
		limit = 12,
		actions = {
			List = {}, BuyHome = { id }, MoveIn = { id }, GoHome = {}, Furnish = { id, index },
			BuyDecor = { id }, Visitable = {}, Visit = { integer(2 ^ 53 - 1) }, SetGuests = { boolean },
		},
	},
}

function Contracts.get(name: string, isFunction: boolean): Contract?
	return (if isFunction then functions else events)[name]
end

function Contracts.validate(contract: Contract, ...: any): boolean
	local offset = 0
	local validators = contract.args
	local actions = contract.actions
	if actions then
		local action = ...
		if type(action) ~= "string" then
			return false
		end
		validators = actions[action]
		offset = 1
	end
	if not validators or select("#", ...) > 4 then
		return false
	end
	for i, validator in validators do
		if not validator(select(i + offset, ...)) then
			return false
		end
	end
	for i = #validators + offset + 1, select("#", ...) do
		if select(i, ...) ~= nil then
			return false
		end
	end
	return true
end

return Contracts
