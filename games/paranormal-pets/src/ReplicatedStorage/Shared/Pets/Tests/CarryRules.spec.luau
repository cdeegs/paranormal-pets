--!strict
-- Pets/Tests/CarryRules.spec: grab rules and weight slowdown (Batch 2). Studio: require(ReplicatedStorage.Shared.Pets.Tests["CarryRules.spec"])()
local Carry = require(script.Parent.Parent.Parent.Config.Carry)
local CarryRules = require(script.Parent.Parent.CarryRules)

-- A grab that is fine, to change one thing at a time.
local function good(): CarryRules.GrabInput
	return { itemKnown = true, itemCarried = false, mouthFull = false, distance = 3, speed = 10, sinceLastAction = 5 }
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
	local function refused(change: (CarryRules.GrabInput) -> (), reason: string, label: string)
		local input = good()
		change(input)
		local ok, why = CarryRules.canGrab(input, Carry)
		check(ok == false and why == reason, label)
	end

	local ok = CarryRules.canGrab(good(), Carry)
	check(ok == true, "a normal grab is allowed")
	refused(function(i) i.itemKnown = false end, "unknown_item", "unknown item refused")
	refused(function(i) i.itemCarried = true end, "taken", "an item in someone's mouth refused")
	refused(function(i) i.mouthFull = true end, "mouth_full", "full mouth refused")
	refused(function(i) i.sinceLastAction = 0.1 end, "cooldown", "grab spam refused")
	refused(function(i) i.speed = Carry.MaxCarrySpeedCheck + 1 end, "too_fast", "speed hack refused")
	refused(function(i) i.distance = Carry.GrabRange + 0.5 end, "too_far", "too far refused")
	local edge = good()
	edge.distance = Carry.GrabRange
	check(CarryRules.canGrab(edge, Carry) == true, "exactly at grab range is allowed")

	local lightSpeed, lightJump = CarryRules.multipliers("Light", Carry)
	local heavySpeed, heavyJump = CarryRules.multipliers("Heavy", Carry)
	local emptySpeed, emptyJump = CarryRules.multipliers(nil, Carry)
	check(emptySpeed == 1 and emptyJump == 1, "empty mouth = no slowdown")
	check(CarryRules.multipliers("Banana", Carry) == 1, "unknown weight = no slowdown")
	check(heavySpeed < lightSpeed and lightSpeed < 1, "heavier = slower")
	check(heavyJump < lightJump and lightJump <= 1, "heavier = lower jump")

	-- Toss: more charge = faster, heavier = shorter, tiny charge = drop
	check(CarryRules.tossSpeed(1, "Light", Carry) > CarryRules.tossSpeed(0.2, "Light", Carry), "more charge throws faster")
	check(CarryRules.tossSpeed(1, "Heavy", Carry) < CarryRules.tossSpeed(1, "Light", Carry), "heavy items fly slower")
	check(CarryRules.tossSpeed(5, "Light", Carry) == CarryRules.tossSpeed(1, "Light", Carry), "charge is clamped to 1")
	check(CarryRules.tossSpeed(-1, "Light", Carry) == CarryRules.tossSpeed(0, "Light", Carry), "negative charge is clamped to 0")
	check(not CarryRules.isThrow(Carry.Toss.MinCharge / 2, Carry) and CarryRules.isThrow(Carry.Toss.MinCharge, Carry), "tiny charge just drops")

	-- Catch: mouth only, empty mouth, in range, in time
	local function catchInput(change: (CarryRules.CatchInput) -> ()): boolean
		local input: CarryRules.CatchInput = { mouthFull = false, distance = 2, flightTime = 1, isThrower = false }
		change(input)
		return CarryRules.canCatch(input, Carry)
	end
	check(catchInput(function() end), "a teammate's empty mouth catches a close toss")
	check(not catchInput(function(i) i.mouthFull = true end), "a full mouth can't catch")
	check(not catchInput(function(i) i.distance = Carry.Toss.CatchRadius + 1 end), "too far to catch")
	check(not catchInput(function(i) i.flightTime = Carry.Toss.FlightSeconds + 1 end), "too late to catch")
	check(not catchInput(function(i) i.isThrower = true; i.flightTime = 0.1 end), "thrower can't catch at once")
	check(catchInput(function(i) i.isThrower = true; i.flightTime = 1 end), "thrower can catch it on the way back")

	-- Landing and panic
	check(CarryRules.hasLanded(0.5, 1, Carry) and not CarryRules.hasLanded(30, 1, Carry), "slow after a moment = landed")
	check(not CarryRules.hasLanded(0.5, 0.1, Carry), "not landed in the first moment")
	check(CarryRules.hasLanded(30, Carry.Toss.FlightSeconds, Carry), "flight time runs out")
	check(not CarryRules.shouldRunBack(0.5, 20, Carry), "waits RunBackDelay before running")
	check(CarryRules.shouldRunBack(Carry.Panic.RunBackDelay, 20, Carry), "runs back after the delay")
	check(not CarryRules.shouldRunBack(10, Carry.Panic.StopDistance, Carry), "stops when home")

	if #failures > 0 then
		error(`CarryRules.spec failed ({#failures}/{checks}):\n` .. table.concat(failures, "\n"))
	end
	return `CarryRules.spec passed ({checks} checks)`
end
