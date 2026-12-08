--!strict
-- Pets/Tests/BoatRules.spec: boat speed and turning. Studio: require(ReplicatedStorage.Shared.Pets.Tests["BoatRules.spec"])()
local Boat = require(script.Parent.Parent.Parent.Config.Boat)
local BoatRules = require(script.Parent.Parent.BoatRules)

return function(): string
	local failures: { string } = {}
	local checks = 0
	local function check(ok: boolean, label: string)
		checks += 1
		if not ok then
			table.insert(failures, label)
		end
	end

	check(BoatRules.targetSpeed(1) == Boat.MaxSpeed, "full throttle is the top speed")
	check(BoatRules.targetSpeed(5) == Boat.MaxSpeed, "throttle is clamped")
	check(BoatRules.targetSpeed(0) == 0, "no throttle is a stop")
	check(math.abs(BoatRules.targetSpeed(-1) + Boat.MaxSpeed * Boat.ReverseFactor) < 1e-9, "reverse is slower")
	local v = 0.0
	for _ = 1, 600 do
		v = BoatRules.approach(v, Boat.MaxSpeed, 1 / 60)
	end
	check(math.abs(v - Boat.MaxSpeed) < 0.05, "10 s of throttle reaches the top speed")
	local half = BoatRules.approach(0, 10, 1)
	check(half > 0 and half < 10, "speeding up is gradual")
	check(BoatRules.approach(7, 7, 0.5) == 7, "already at the target stays put")
	check(BoatRules.approach(0, 10, 0) == 0, "no time passes, no change")
	check(BoatRules.turnRate(1, Boat.MaxSpeed) == Boat.TurnRate, "full steering at speed turns at the full rate")
	check(BoatRules.turnRate(-1, Boat.MaxSpeed) == -Boat.TurnRate, "steering left turns the other way")
	check(math.abs(BoatRules.turnRate(1, 0)) < Boat.TurnRate * 0.3, "a stopped boat barely turns")
	check(BoatRules.turnRate(1, -10) < 0, "reversing flips the steering")
	check(BoatRules.turnRate(0, 15) == 0, "no steering, no turn")

	if #failures > 0 then
		error("BoatRules.spec: " .. #failures .. " of " .. checks .. " failed:\n  " .. table.concat(failures, "\n  "))
	end
	return "BoatRules.spec: " .. checks .. " checks passed"
end
