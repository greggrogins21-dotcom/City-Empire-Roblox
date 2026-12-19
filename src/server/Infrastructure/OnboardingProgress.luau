--!strict

local OnboardingProgress = {}
export type Tutorial = { Step: number, Skipped: boolean, Evidence: { [string]: boolean } }
export type Step = { Id: string, Title: string, Text: string }

function OnboardingProgress.advance(state: Tutorial, steps: { Step }, satisfied: { [string]: boolean }): boolean
	local previous = state.Step
	if not (previous >= 1 and previous <= #steps + 1 and previous % 1 == 0) then
		state.Step = 1
	end
	if state.Skipped then
		return state.Step ~= previous
	end
	while state.Step <= #steps and satisfied[steps[state.Step].Id] do
		state.Step += 1
	end
	return state.Step ~= previous
end

return OnboardingProgress
