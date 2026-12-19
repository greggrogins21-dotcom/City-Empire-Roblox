--!strict

local TeleportPolicy = {}
export type State = {
	alive: boolean,
	seated: boolean,
	wanted: boolean,
	indoors: boolean,
	racing: boolean,
	nextTravel: number,
}

function TeleportPolicy.check(state: State, now: number): string?
	if not state.alive then
		return "You can't travel right now."
	elseif state.seated then
		return "Get out of your seat first."
	elseif state.wanted then
		return "Lose the cops before fast travel."
	elseif state.indoors then
		return "Leave this building first."
	elseif state.racing then
		return "Finish or quit your race first."
	elseif now < state.nextTravel then
		return "Wait a few seconds before travelling again."
	end
	return nil
end

return TeleportPolicy
