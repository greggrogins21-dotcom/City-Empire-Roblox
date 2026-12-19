--!strict

local Store = {}
type Record = { [string]: any }

-- Test sessions share records only within the local server process.
function Store.new(copy: (Record) -> Record)
	local records: { [string]: Record } = {}
	return {
		UpdateAsync = function(_self: any, key: string, transform: (Record?) -> Record?): Record?
			local previous = records[key]
			local updated = transform(if previous then copy(previous) else nil)
			if not updated then
				return nil
			end
			records[key] = copy(updated)
			return copy(updated)
		end,
	}
end

return Store
