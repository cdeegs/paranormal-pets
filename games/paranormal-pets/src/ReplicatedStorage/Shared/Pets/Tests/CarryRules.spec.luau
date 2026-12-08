--!strict
-- Pets/Tests/CarryRules.spec: the grab rules (Batch 2). Studio: require(ReplicatedStorage.Shared.Pets.Tests["CarryRules.spec"])()
local CarryRules = require(script.Parent.Parent.CarryRules)
local Carry = require(script.Parent.Parent.Parent.Config.Carry)

-- A grab that should pass: alive, empty mouth, close, slow, a real item nobody holds.
local function good(): CarryRules.GrabCheck
	return { mouthFull = false, alive = true, sinceLast = 10, speed = 10, distance = 2, itemId = "SheetPup", carriedBy = nil }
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
	local function refused(change: (CarryRules.GrabCheck) -> (), want: string, label: string)
		local c = good()
		change(c)
		local ok, reason = CarryRules.canGrab(c)
		check(not ok and reason == want, `{label} (got {tostring(reason)})`)
	end

	check((CarryRules.canGrab(good())), "a close, slow grab of a real item passes")
	refused(function(c) c.distance = Carry.GrabRange + 0.1 end, "Too far away", "too far is refused")
	check((CarryRules.canGrab((function() local c = good(); c.distance = Carry.GrabRange; return c end)())), "exactly at range passes")
	refused(function(c) c.speed = Carry.MaxCarrySpeedCheck + 1 end, "Too fast to grab", "too fast is refused")
	refused(function(c) c.mouthFull = true end, "Your mouth is full", "full mouth is refused")
	refused(function(c) c.carriedBy = 123 end, "Someone has it", "an item someone holds is refused")
	refused(function(c) c.itemId = "NotAThing" end, "Can't grab that", "an unknown id is refused")
	refused(function(c) c.itemId = nil end, "Can't grab that", "no id is refused")
	refused(function(c) c.sinceLast = Carry.GrabCooldown / 2 end, "too soon", "a double tap is refused")
	refused(function(c) c.alive = false end, "dead", "no character is refused")
	check(not CarryRules.shouldShow("too soon") and CarryRules.shouldShow("Too far away"), "quiet reasons stay quiet")

	check(CarryRules.weightOf("SheetPup") == "Light", "Sheet Pup is Light")
	check(CarryRules.weightOf("PumpkinHound") == "Heavy", "Pumpkin Hound is Heavy")
	check(CarryRules.weightOf("MusicBox") == "Medium", "relics have weights too")
	check(CarryRules.weightOf("Nope") == nil, "unknown id has no weight")

	local s0, j0 = CarryRules.multipliers(nil)
	check(s0 == 1 and j0 == 1, "empty mouth: no slowdown")
	local sh, jh = CarryRules.multipliers("Heavy")
	check(sh == Carry.Weights.Heavy.SpeedMultiplier and jh == Carry.Weights.Heavy.JumpMultiplier, "Heavy uses its multipliers")
	local sl = CarryRules.multipliers("Light")
	check(sl > sh, "Light is faster than Heavy")

	if #failures > 0 then
		error(`CarryRules.spec failed {#failures}/{checks}: {table.concat(failures, "; ")}`)
	end
	return `CarryRules.spec passed ({checks} checks)`
end
