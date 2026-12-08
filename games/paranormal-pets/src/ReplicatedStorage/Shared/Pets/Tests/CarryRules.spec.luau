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

	-- Batch 3: toss, catch, landing and panic
	local f, u = CarryRules.tossComponents(1, "Light")
	check(u > f * 0.9, "a toss is a lob: it goes up at least as fast as it goes forward")
	local px, py = CarryRules.arcPoint(f, u, 196.2, 0)
	check(px == 0 and py == 0, "the arc starts at the mouth")
	local _, peak = CarryRules.arcPoint(f, u, 196.2, u / 196.2)
	check(peak > 5, "the lob rises well above the thrower")
	check(CarryRules.tossSpeed(1, "Light") > CarryRules.tossSpeed(0.2, "Light"), "more charge throws faster")
	check(CarryRules.tossSpeed(1, "Heavy") < CarryRules.tossSpeed(1, "Light"), "heavy items fly slower")
	check(CarryRules.tossSpeed(5, "Light") == CarryRules.tossSpeed(1, "Light"), "charge is clamped to 1")
	check(CarryRules.tossSpeed(-1, "Light") == CarryRules.tossSpeed(0, "Light"), "negative charge is clamped to 0")
	check(not CarryRules.isThrow(Carry.Toss.MinCharge / 2) and CarryRules.isThrow(Carry.Toss.MinCharge), "tiny charge just drops")

	local function canCatch(change: (CarryRules.CatchCheck) -> ()): boolean
		local c: CarryRules.CatchCheck = { mouthFull = false, distance = 2, flightTime = 1, isThrower = false }
		change(c)
		return CarryRules.canCatch(c)
	end
	check(canCatch(function() end), "a teammate's empty mouth catches a close toss")
	check(not canCatch(function(c) c.mouthFull = true end), "a full mouth can't catch")
	check(not canCatch(function(c) c.distance = Carry.Toss.CatchRadius + 1 end), "too far to catch")
	check(not canCatch(function(c) c.flightTime = Carry.Toss.FlightSeconds + 1 end), "too late to catch")
	check(not canCatch(function(c) c.isThrower = true; c.flightTime = 0.1 end), "thrower can't catch at once")
	check(canCatch(function(c) c.isThrower = true; c.flightTime = 1 end), "thrower can catch it on the way back")

	check(CarryRules.hasLanded(0.5, 1) and not CarryRules.hasLanded(30, 1), "slow after a moment = landed")
	check(not CarryRules.hasLanded(0.5, 0.1), "not landed in the first moment")
	check(CarryRules.hasLanded(30, Carry.Toss.FlightSeconds), "flight time runs out")
	check(not CarryRules.shouldRunBack(0.5, 20), "waits RunBackDelay before running")
	check(CarryRules.shouldRunBack(Carry.Panic.RunBackDelay, 20), "runs back after the delay")
	check(not CarryRules.shouldRunBack(10, Carry.Panic.StopDistance), "stops when home")

	if #failures > 0 then
		error(`CarryRules.spec failed {#failures}/{checks}: {table.concat(failures, "; ")}`)
	end
	return `CarryRules.spec passed ({checks} checks)`
end
