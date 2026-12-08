--!strict
-- Pets/Tests/Stamina.spec: the shared stamina math (Batch 1). Studio: require(ReplicatedStorage.Shared.Pets.Tests["Stamina.spec"])()
local Stamina = require(script.Parent.Parent.Stamina)

local CFG: Stamina.Config = { Max = 100, DrainPerSecond = 20, RegenPerSecond = 25, RegenDelay = 0.75, MinToStart = 15 }

-- Runs the state forward in small steps, like frames.
local function run(state: Stamina.State, wants: boolean, moving: boolean, seconds: number): Stamina.State
	local steps = math.floor(seconds / 0.05 + 0.5)
	for _ = 1, steps do
		Stamina.step(state, CFG, wants, moving, 0.05)
	end
	return state
end

-- Runs every check and errors with the list of failures, or returns a summary line.
return function(): string
	local failures: { string } = {}
	local checks = 0
	local function check(ok: boolean, label: string)
		checks += 1
		if not ok then
			table.insert(failures, label)
		end
	end

	local s = Stamina.new(CFG)
	check(s.value == 100 and not s.sprinting, "starts full, walking")

	run(s, true, true, 1)
	check(s.sprinting and math.abs(s.value - 80) < 0.01, "1 s of sprint drains 20")

	run(s, true, true, 10)
	check(not s.sprinting and s.exhausted, "runs out after 5 s and stops sprinting")
	check(s.value > 0 and not s.sprinting, "holding sprint at empty only regenerates, it doesn't restart the sprint")

	local tired = Stamina.new(CFG)
	run(tired, true, true, 5)
	check(tired.value == 0, "exactly empty after 5 s")
	run(tired, true, true, 0.5)
	check(tired.value == 0, "no regen during the regen delay")

	run(s, false, true, 0.05)
	check(not s.exhausted, "letting go clears the out-of-breath lock")
	run(s, false, true, 20)
	run(s, true, true, 0.1)
	check(s.sprinting, "after letting go and regenerating, sprint starts again")

	local low = Stamina.new(CFG)
	low.value = 10
	run(low, true, true, 0.05)
	check(not low.sprinting, "can't start a sprint below MinToStart")

	local still = Stamina.new(CFG)
	run(still, true, false, 1)
	check(not still.sprinting and still.value == 100, "standing still with sprint held doesn't drain")

	local letGo = Stamina.new(CFG)
	run(letGo, true, true, 1)
	run(letGo, false, true, 0.05)
	check(not letGo.sprinting and letGo.regenWait > 0, "letting go stops the sprint and starts the regen delay")

	run(letGo, false, true, 20)
	check(letGo.value == 100, "regen caps at Max")

	local hitch = Stamina.new(CFG)
	hitch.sprinting = true
	Stamina.step(hitch, CFG, true, true, 30)
	check(hitch.value >= 80 - 0.01, "a 30 s frame hitch counts as 1 s at most")

	check(Stamina.reconcile(50, 80, 15, 0.3) == 80, "big gap snaps to the server")
	check(math.abs(Stamina.reconcile(50, 60, 15, 0.3) - 53) < 0.001, "small gap eases toward the server")

	local sprinting = Stamina.new(CFG)
	run(sprinting, true, true, 0.1)
	check(Stamina.speed(sprinting, 16, 24) == 24 and Stamina.speed(Stamina.new(CFG), 16, 24) == 16, "speed follows sprinting")

	if #failures > 0 then
		error(`Stamina.spec failed ({#failures}/{checks}):\n` .. table.concat(failures, "\n"))
	end
	return `Stamina.spec passed ({checks} checks)`
end
