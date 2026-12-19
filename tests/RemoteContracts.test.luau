--!strict

local Contracts = require("../src/server/Infrastructure/RemoteContracts")
local function request(name: string, ...: any): boolean
	return Contracts.validate(assert(Contracts.get(name, true)), ...)
end

assert(request("BankTransaction", "Deposit", 1))
assert(not request("BankTransaction", "Withdraw", 0 / 0))
assert(not request("BankTransaction", "Deposit", "10"))
assert(not request("BankTransaction", "Other", 1))
assert(not request("BankTransaction", "Deposit"))
assert(not request("BankTransaction", {}, 1))
assert(request("HomeAction", "List", nil, nil))
assert(request("HomeAction", "Furnish", "Sofa", 7))
assert(not request("HomeAction", "Furnish", "Sofa", 1.1))
assert(not request("HomeAction", "List", "Sofa"))
assert(request("MissionAction", "Accept", "Job:Mayor"))
assert(not request("MissionAction", "Accept", string.rep("a", 65)))
assert(request("HustleAction", "Buy", "BigMo", "Pulse", 100))
assert(not request("HustleAction", "Buy", "BigMo", "Pulse", 101))
assert(Contracts.validate(assert(Contracts.get("GoToPlot", false))))
assert(not Contracts.validate(assert(Contracts.get("GoToPlot", false)), "anywhere"))
assert(not Contracts.validate(assert(Contracts.get("FireWeapon", false)), "Pistol", {}))
assert(Contracts.get("Notify", false) == nil)
print("Incoming remote types, action shapes and bounds passed")
