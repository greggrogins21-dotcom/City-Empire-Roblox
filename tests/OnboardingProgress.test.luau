--!strict

local Progress = require("../src/server/Infrastructure/OnboardingProgress")
local steps = {
	{ Id = "Talk", Title = "Talk", Text = "" },
	{ Id = "Job", Title = "Job", Text = "" },
	{ Id = "Map", Title = "Map", Text = "" },
}
local state: Progress.Tutorial = { Step = 1, Skipped = false, Evidence = {} }
assert(not Progress.advance(state, steps, { Map = true }) and state.Step == 1)
assert(Progress.advance(state, steps, { Talk = true, Map = true }) and state.Step == 2)
state.Skipped = true
assert(not Progress.advance(state, steps, { Job = true, Map = true }) and state.Step == 2)
state.Skipped = false
assert(Progress.advance(state, steps, { Job = true, Map = true }) and state.Step == 4)
assert(not Progress.advance(state, steps, {}) and state.Step == 4)
state.Step = 0 / 0
assert(Progress.advance(state, steps, {}) and state.Step == 1)
print("Onboarding prerequisites, skip, resume and completion passed")
