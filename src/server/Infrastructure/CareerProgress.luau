--!strict

local CareerProgress = {}
export type Rank = { Name: string, XP: number, WageFactor: number, Chores: number }

function CareerProgress.rank(ranks: { Rank }, xp: number): (Rank, Rank?)
	for index = #ranks, 1, -1 do
		if xp >= ranks[index].XP then
			return ranks[index], ranks[index + 1]
		end
	end
	return ranks[1], ranks[2]
end

function CareerProgress.wage(base: number, rank: Rank): number
	return math.floor(base * rank.WageFactor)
end

return CareerProgress
