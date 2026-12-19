-- TycoonData
-- Location: ReplicatedStorage > Shared > TycoonData (ModuleScript)
-- The deeper tycoon systems on top of the businesses (BusinessData):
--   STAFF      - hire a Worker (serves customers for you) and a Manager (+30% income) per business
--   UPGRADES   - empire build-outs on your plot, each one boosts ALL business income
--   FRANCHISE  - max every business, then franchise your empire: businesses and staff reset,
--                but you keep a permanent income multiplier (+50% each time). The long grind.
--   OFFLINE    - your businesses keep earning (at half speed) while you're away
-- Shared so the client can show prices; the server (BusinessService) checks everything.

local BusinessData = require(script.Parent:WaitForChild("BusinessData"))

local TycoonData = {}

----------------------------------------------------------------------
-- Staff
----------------------------------------------------------------------
TycoonData.Staff = {
	Worker = {
		Name = "Worker",
		Text = "Serves a waiting customer every 10 seconds. Tips (60%) go into your register.",
		CostMultiplier = 2, -- x the business's price
		RequiredBusinessLevel = 2,
		ServeEvery = 10,
		TipShare = 0.6,
	},
	Manager = {
		Name = "Manager",
		Text = "Runs the place: +30% income at this business, and the worker serves twice as fast.",
		CostMultiplier = 6,
		RequiredBusinessLevel = 5,
		IncomeBonus = 0.3,
	},
}

function TycoonData.StaffCost(business, role)
	return math.floor(business.Cost * TycoonData.Staff[role].CostMultiplier)
end

----------------------------------------------------------------------
-- Empire upgrades (built on your plot). Bonus = extra income for ALL businesses.
----------------------------------------------------------------------
TycoonData.Upgrades = {
	{ Id = "Paving", Name = "Brick Plaza", Price = 6000, RequiredLevel = 2, Bonus = 0.04, Text = "Pave the whole lot in red brick. Classy." },
	{ Id = "Palms", Name = "Palm Garden", Price = 18000, RequiredLevel = 3, Bonus = 0.04, Text = "Palm trees and planters along the fence." },
	{ Id = "Arch", Name = "Neon Entrance Arch", Price = 45000, RequiredLevel = 4, Bonus = 0.06, Text = "A glowing arch with your name on it." },
	{ Id = "Fountain", Name = "Marble Fountain", Price = 120000, RequiredLevel = 6, Bonus = 0.06, Text = "Customers love a fountain in the middle." },
	{ Id = "Security", Name = "Security Booth", Price = 300000, RequiredLevel = 8, Bonus = 0.08, Text = "A guard booth and cameras. Business feels safe." },
	{ Id = "Van", Name = "Delivery Van", Price = 750000, RequiredLevel = 10, Bonus = 0.1, Text = "Deliveries all over Dallas." },
	{ Id = "GoldRegister", Name = "Golden Register", Price = 1800000, RequiredLevel = 12, Bonus = 0.1, RegisterHours = 2, Text = "Solid gold. Holds 2 hours of income instead of 1." },
	{ Id = "Billboard", Name = "Skyline Billboard", Price = 4500000, RequiredLevel = 15, Bonus = 0.12, Text = "A giant billboard that the whole city can see." },
	{ Id = "Blimp", Name = "Empire Blimp", Price = 12000000, RequiredLevel = 18, Bonus = 0.15, Text = "Your own blimp floating over the plot." },
}
local upgradeById = {}
for _, upgrade in TycoonData.Upgrades do
	upgradeById[upgrade.Id] = upgrade
end
function TycoonData.GetUpgrade(id)
	return upgradeById[id]
end

----------------------------------------------------------------------
-- Franchise (rebirth)
----------------------------------------------------------------------
TycoonData.FranchiseBonus = 0.5 -- +50% income per franchise, forever
TycoonData.MaxFranchises = 10

function TycoonData.FranchiseCost(count)
	return 25000000 * 2 ^ count
end

-- Every business must be at max level
function TycoonData.CanFranchise(owned)
	for _, business in BusinessData.List do
		if (owned[business.Id] or 0) < BusinessData.MaxLevel then
			return false
		end
	end
	return true
end

----------------------------------------------------------------------
-- Offline earnings
----------------------------------------------------------------------
TycoonData.OfflineRate = 0.5 -- businesses earn at half speed while you're away
TycoonData.OfflineMinSeconds = 120

----------------------------------------------------------------------
-- The one income formula everything uses
-- tycoon = data.Businesses; returns total per second and a breakdown table
----------------------------------------------------------------------
function TycoonData.Income(tycoon, homeBonus, doubleCash)
	local owned = tycoon.Owned or {}
	local staff = tycoon.Staff or {}
	local base, managers = 0, 0
	for id, level in owned do
		local business = BusinessData.Get(id)
		if business then
			local income = BusinessData.IncomeAt(business, level)
			base += income
			if staff[id] and staff[id].Manager then
				managers += income * TycoonData.Staff.Manager.IncomeBonus
			end
		end
	end
	local upgradeBonus = 0
	for id in tycoon.Upgrades or {} do
		local upgrade = upgradeById[id]
		if upgrade then
			upgradeBonus += upgrade.Bonus
		end
	end
	local franchiseBonus = (tycoon.Franchises or 0) * TycoonData.FranchiseBonus
	local home = math.clamp(homeBonus or 0, 0, 0.3)
	local total = (base + managers) * (1 + upgradeBonus) * (1 + franchiseBonus) * (1 + home) * (if doubleCash then 2 else 1)
	return total, {
		Base = base,
		Managers = managers,
		Upgrades = upgradeBonus,
		Franchise = franchiseBonus,
		Home = home,
		Double = doubleCash == true,
	}
end

-- How many hours of income the register holds
function TycoonData.RegisterHours(tycoon)
	local hours = 1
	for id in tycoon.Upgrades or {} do
		local upgrade = upgradeById[id]
		if upgrade and upgrade.RegisterHours then
			hours = math.max(hours, upgrade.RegisterHours)
		end
	end
	return hours
end

function TycoonData.OfflineCredit(tycoon, income, away, registerCapSeconds)
	if not (away >= TycoonData.OfflineMinSeconds and income > 0) then
		return 0
	end
	local cap = income * registerCapSeconds * TycoonData.RegisterHours(tycoon)
	return math.floor(math.min(income * away * TycoonData.OfflineRate, math.max(0, cap - tycoon.Register)))
end

return TycoonData
