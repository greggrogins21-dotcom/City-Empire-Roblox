--!strict

local NavigationMath = {}
NavigationMath.Extent = 2200
export type Point = { X: number, Z: number }

function NavigationMath.project(world: number): number
	return 0.5 + world / (2 * NavigationMath.Extent)
end

function NavigationMath.unproject(screen: number): number
	return (math.clamp(screen, 0, 1) - 0.5) * 2 * NavigationMath.Extent
end

local function nearest(value: number, lines: { number }): number
	local result = lines[1]
	for _, line in lines do
		if math.abs(value - line) < math.abs(value - result) then
			result = line
		end
	end
	return result
end

function NavigationMath.cityRoute(from: Point, to: Point, roadLines: { number }): { Point }?
	local limit = roadLines[#roadLines]
	if not limit or math.abs(from.X) > limit or math.abs(from.Z) > limit
		or math.abs(to.X) > limit or math.abs(to.Z) > limit
	then
		return nil
	end
	local startX, startZ = nearest(from.X, roadLines), nearest(from.Z, roadLines)
	local endX, endZ = nearest(to.X, roadLines), nearest(to.Z, roadLines)
	return {
		from,
		{ X = startX, Z = startZ },
		{ X = endX, Z = startZ },
		{ X = endX, Z = endZ },
		to,
	}
end

return NavigationMath
