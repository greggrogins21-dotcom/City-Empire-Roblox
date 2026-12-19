--!strict

local Diagnostics = require("../src/server/Infrastructure/Diagnostics")
Diagnostics.increment("remote.CareerAction.invalid_arguments")
Diagnostics.increment("remote.CareerAction.invalid_arguments")
Diagnostics.increment("economy.withdrawal.bank_delta", -40)
local captured = Diagnostics.snapshot()
assert(captured["remote.CareerAction.invalid_arguments"] == 2)
assert(captured["economy.withdrawal.bank_delta"] == -40)
captured["economy.withdrawal.bank_delta"] = 0
assert(Diagnostics.snapshot()["economy.withdrawal.bank_delta"] == -40)
print("Diagnostics counters and snapshot isolation passed")
