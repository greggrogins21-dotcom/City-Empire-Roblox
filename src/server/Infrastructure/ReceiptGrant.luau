--!strict

local ReceiptGrant = {}
type ProfileData = { [string]: any }

-- Runs synchronously. Credit must apply the entire amount or leave cash unchanged.
function ReceiptGrant.stage(
	data: ProfileData,
	purchaseId: string,
	productId: number,
	product: any,
	validVehicle: boolean,
	validHome: boolean,
	credit: (number) -> boolean
): (string, number?)
	local unlocks = data.Unlocks
	local ledger = unlocks.ReceiptLedger
	local legacy = unlocks.Receipts
	if (ledger ~= nil and type(ledger) ~= "table") or (legacy ~= nil and type(legacy) ~= "table") then
		return "invalid_ledger", nil
	end
	local existing = ledger and ledger[purchaseId]
	if existing ~= nil then
		return if existing == productId then "recorded" else "receipt_mismatch", nil
	end
	if legacy and table.find(legacy, purchaseId) then
		return "recorded", nil
	end
	if not product then
		return "unknown_product", nil
	end

	local entitlement = "Bought_" .. product.Key
	if product.OneTime and unlocks[entitlement] then
		return "already_owned", nil
	end
	local rewards = product.Rewards
	if rewards.Vehicle and not validVehicle or rewards.Unlock and not validHome then
		return "invalid_reward", nil
	end

	local vehicles = data.Vehicles.Owned
	local homes = data.Homes
	if homes ~= nil and type(homes) ~= "table" then
		return "invalid_ownership", nil
	end
	local ownedHomes = if homes then homes.Owned else nil
	if (vehicles ~= nil and type(vehicles) ~= "table") or (ownedHomes ~= nil and type(ownedHomes) ~= "table") then
		return "invalid_ownership", nil
	end

	local cash = rewards.Cash or 0
	if rewards.Vehicle and vehicles and vehicles[rewards.Vehicle] then
		cash += 50000 -- Existing cash replacement for a vehicle already in the garage.
	end
	if cash ~= 0 and not credit(cash) then
		return "credit_unavailable", nil
	end
	if rewards.Vehicle then
		vehicles = vehicles or {}
		vehicles[rewards.Vehicle] = true
		data.Vehicles.Owned = vehicles
	end
	if rewards.Unlock then
		homes = homes or {}
		ownedHomes = ownedHomes or {}
		ownedHomes[rewards.Unlock] = true
		homes.Owned = ownedHomes
		data.Homes = homes
		unlocks[rewards.Unlock] = true
	end
	if product.OneTime then
		unlocks[entitlement] = true
	end
	ledger = ledger or {}
	ledger[purchaseId] = productId
	unlocks.ReceiptLedger = ledger
	return "staged", cash
end

return ReceiptGrant
