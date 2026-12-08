--!strict
-- Shared/Pets/CarryRules: the grab rules and the weight slowdown, with no Roblox calls so they can be tested outside
-- Studio. The SERVER uses canGrab to accept or refuse a RequestGrab. Server and client both use multipliers so your
-- own screen slows down at the same moment the server does (client prediction, server correction).
local Carry = require(script.Parent.Parent.Config.Carry)

export type GrabInput = {
	itemKnown: boolean, -- the model is a real item from Config/Creatures or Config/Relics
	itemCarried: boolean, -- someone already has it in their mouth
	mouthFull: boolean, -- you already carry something
	distance: number, -- studs from your MouthAttachment to the item
	speed: number, -- studs/s you are moving right now
	sinceLastAction: number, -- seconds since your last grab or drop request
}

export type CatchInput = {
	mouthFull: boolean,
	distance: number, -- studs from your MouthAttachment to the flying item
	flightTime: number, -- seconds since it was thrown
	isThrower: boolean,
}

local CarryRules = {}

-- Returns true if the grab is allowed, or false and a short reason for the server log.
function CarryRules.canGrab(input: GrabInput, cfg: Carry.CarryConfig): (boolean, string?)
	if not input.itemKnown then
		return false, "unknown_item"
	end
	if input.itemCarried then
		return false, "taken"
	end
	if input.mouthFull then
		return false, "mouth_full"
	end
	if input.sinceLastAction < cfg.GrabCooldown then
		return false, "cooldown"
	end
	if input.speed > cfg.MaxCarrySpeedCheck then
		return false, "too_fast"
	end
	if input.distance > cfg.GrabRange then
		return false, "too_far"
	end
	return true, nil
end

-- Returns (speed multiplier, jump multiplier) for a weight class. nil or an unknown value = empty mouth = (1, 1).
function CarryRules.multipliers(weight: unknown, cfg: Carry.CarryConfig): (number, number)
	if weight == "Light" then
		return cfg.Weights.Light.SpeedMultiplier, cfg.Weights.Light.JumpMultiplier
	elseif weight == "Medium" then
		return cfg.Weights.Medium.SpeedMultiplier, cfg.Weights.Medium.JumpMultiplier
	elseif weight == "Heavy" then
		return cfg.Weights.Heavy.SpeedMultiplier, cfg.Weights.Heavy.JumpMultiplier
	end
	return 1, 1
end

-- Returns the throw speed (studs/s) for a charge from 0 to 1 and the carried item's weight class. Heavier = shorter throw.
function CarryRules.tossSpeed(charge: number, weight: unknown, cfg: Carry.CarryConfig): number
	local c = math.clamp(charge, 0, 1)
	local t = cfg.Toss
	local mult = 1
	if weight == "Light" then
		mult = cfg.Weights.Light.TossMultiplier
	elseif weight == "Medium" then
		mult = cfg.Weights.Medium.TossMultiplier
	elseif weight == "Heavy" then
		mult = cfg.Weights.Heavy.TossMultiplier
	end
	return (t.MinSpeed + (t.MaxSpeed - t.MinSpeed) * c) * mult
end

-- True if a charge is big enough to throw. A smaller tap just drops the item.
function CarryRules.isThrow(charge: number, cfg: Carry.CarryConfig): boolean
	return charge >= cfg.Toss.MinCharge
end

-- Mouth-only catch: an item in flight is caught only by an EMPTY mouth that it passes within CatchRadius of.
-- Walking into it with your body does nothing. The thrower must wait ThrowerGrace seconds before catching their own toss.
function CarryRules.canCatch(input: CatchInput, cfg: Carry.CarryConfig): boolean
	if input.mouthFull or input.flightTime > cfg.Toss.FlightSeconds then
		return false
	end
	if input.isThrower and input.flightTime < cfg.Toss.ThrowerGrace then
		return false
	end
	return input.distance <= cfg.Toss.CatchRadius
end

-- True when a thrown item has landed: it slowed right down after a moment in the air, or its flight time ran out.
function CarryRules.hasLanded(speed: number, flightTime: number, cfg: Carry.CarryConfig): boolean
	if flightTime >= cfg.Toss.FlightSeconds then
		return true
	end
	return flightTime > 0.3 and speed < cfg.Toss.LandedSpeed
end

-- True when a loose creature should be running back to its room: it has been loose long enough and is not home yet.
function CarryRules.shouldRunBack(looseSeconds: number, distanceToHome: number, cfg: Carry.CarryConfig): boolean
	return looseSeconds >= cfg.Panic.RunBackDelay and distanceToHome > cfg.Panic.StopDistance
end

return CarryRules
