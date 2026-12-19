--!strict

local Money = {}

export type Wallet = { Cash: number, Bank: number, Stats: { TotalEarned: number } }

function Money.amount(value: unknown, limit: number): number?
	if type(value) == "number" and value > 0 and value <= limit and value % 1 == 0 then
		return value
	end
	return nil
end

function Money.cash(data: Wallet, debit: number, credit: number, limit: number): (boolean, string?)
	if (debit ~= 0 and not Money.amount(debit, limit))
		or (credit ~= 0 and not Money.amount(credit, limit))
		or (debit == 0 and credit == 0)
	then
		return false, "invalid_amount"
	end
	if debit > data.Cash then
		return false, "insufficient_funds"
	end
	local remaining = data.Cash - debit
	if credit > limit - remaining then
		return false, "balance_limit"
	end
	data.Cash = remaining + credit
	data.Stats.TotalEarned = math.min(data.Stats.TotalEarned + credit, 2 ^ 53 - 1)
	return true, nil
end

function Money.transfer(data: Wallet, amount: unknown, deposit: boolean, limit: number): (boolean, string?)
	local value = Money.amount(amount, limit)
	if not value then
		return false, "invalid_amount"
	end
	local source = if deposit then data.Cash else data.Bank
	local destination = if deposit then data.Bank else data.Cash
	if source < value then
		return false, "insufficient_funds"
	end
	if value > limit - destination then
		return false, "balance_limit"
	end
	local change = if deposit then -value else value
	data.Cash += change
	data.Bank -= change
	return true, nil
end

return Money
