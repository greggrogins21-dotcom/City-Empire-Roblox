--!strict

local Policy = require("../src/server/Infrastructure/TeleportPolicy")
local state: Policy.State = {
	alive = true, seated = false, wanted = false, indoors = false, racing = false, nextTravel = 0,
}
assert(Policy.check(state, 1) == nil)
for _, field in { "seated", "wanted", "indoors", "racing" } do
	local blocked: any = table.clone(state)
	blocked[field] = true
	assert(Policy.check(blocked, 1) ~= nil, field)
end
state.alive = false
assert(Policy.check(state, 1) ~= nil)
state.alive = true
state.nextTravel = 5
assert(Policy.check(state, 4.99) ~= nil)
assert(Policy.check(state, 5) == nil)
print("Fast travel state restrictions and shared cooldown passed")
