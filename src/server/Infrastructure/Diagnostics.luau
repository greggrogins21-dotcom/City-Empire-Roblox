--!strict

local Diagnostics = {}
local totals: { [string]: number } = {}

function Diagnostics.increment(name: string, delta: number?)
	totals[name] = (totals[name] or 0) + (delta or 1)
end

function Diagnostics.snapshot(): { [string]: number }
	return table.clone(totals)
end

return Diagnostics
