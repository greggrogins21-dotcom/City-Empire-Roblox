-- Format
-- Location: ReplicatedStorage > Shared > Format (ModuleScript)
-- Small helpers for showing numbers nicely. Used by both server and client.

local Format = {}

-- 1234567 -> "$1,234,567"
-- Money per second: small rates keep their cents ($1.35), big ones are whole dollars
function Format.Rate(amount)
	if typeof(amount) == "number" and amount < 10 and amount > 0 and math.floor(amount) ~= amount then
		return string.format("$%.2f", amount)
	end
	return Format.Money(amount)
end

function Format.Money(amount)
	if typeof(amount) ~= "number" or amount ~= amount then
		return "$0"
	end
	local whole = math.floor(math.abs(amount))
	local digits = string.format("%d", whole)
	local withCommas = digits:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if withCommas:sub(1, 1) == "," then
		withCommas = withCommas:sub(2)
	end
	return (if amount < 0 then "-$" else "$") .. withCommas
end

return Format
