--!strict

local Progress = require("../src/server/Infrastructure/CareerProgress")
local ranks = {
	{ XP = 0, Name = "Trainee", WageFactor = 1, Chores = 2 },
	{ XP = 120, Name = "Specialist", WageFactor = 1.5, Chores = 3 },
	{ XP = 330, Name = "Team Lead", WageFactor = 2.25, Chores = 4 },
}
local current, nextRank = Progress.rank(ranks, 119)
assert(current.Name == "Trainee" and nextRank and nextRank.XP == 120)
current, nextRank = Progress.rank(ranks, 120)
assert(current.Name == "Specialist" and Progress.wage(325, current) == 487)
assert(nextRank and nextRank.Name == "Team Lead")
current, nextRank = Progress.rank(ranks, 330)
assert(current.Chores == 4 and nextRank == nil)
print("Career qualifications, promotions and wage rules passed")
