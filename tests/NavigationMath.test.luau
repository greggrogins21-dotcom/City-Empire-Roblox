--!strict

local Navigation = require("../src/shared/NavigationMath")
local boundaries = { -Navigation.Extent, 0, Navigation.Extent }
for _, value in boundaries do
	assert(Navigation.unproject(Navigation.project(value)) == value)
end
assert(Navigation.unproject(-1) == -Navigation.Extent)
assert(Navigation.unproject(2) == Navigation.Extent)
local route = assert(Navigation.cityRoute({ X = -40, Z = 10 }, { X = 20, Z = 33 }, { -50, 0, 50 }))
assert(#route == 5)
assert(route[2].X == -50 and route[2].Z == 0)
assert(route[3].X == 0 and route[3].Z == 0)
assert(route[4].X == 0 and route[4].Z == 50)
assert(Navigation.cityRoute(route[1], { X = 100, Z = 0 }, { -50, 0, 50 }) == nil)
print("Map projection and downtown road routing passed")
