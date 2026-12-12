--!strict
-- Pets/CarryRules: the grab rules as plain math (Batch 2), shared by CarryService (which decides) and CarryController
-- (which only uses them to pick a target and skip requests the server would refuse). No Instances here, so the spec
-- can test every rule outside Studio.
local Carry = require(script.Parent.Parent.Config.Carry)
local Creatures = require(script.Parent.Parent.Config.Creatures)
local Relics = require(script.Parent.Parent.Config.Relics)
local Expedition = require(script.Parent.Parent.Config.Expedition)
local Greenhouse = require(script.Parent.Parent.Config.Greenhouse)

export type GrabCheck = {
	mouthFull: boolean, -- the dog already holds something
	alive: boolean, -- the dog has a living character
	sinceLast: number, -- seconds since this dog's last accepted grab or drop
	speed: number, -- the dog's speed right now, studs/s
	distance: number, -- studs from the dog's MouthAttachment to the item's grab point
	itemId: string?, -- the item's ItemId attribute
	carriedBy: number?, -- the item's CarriedBy attribute (a UserId), nil when nobody holds it
}

export type CatchCheck = {
	mouthFull: boolean,
	distance: number, -- studs from the dog's MouthAttachment to the flying item
	flightTime: number, -- seconds since it was thrown
	isThrower: boolean,
}

local CarryRules = {}

-- Returns the weight class for a creature or relic id, or nil if the id is not a real item.
function CarryRules.weightOf(itemId: string): Carry.WeightClass?
	if itemId == Expedition.Rescue.ItemId then
		return "Light" -- a caught friend's spirit (GhostService): light, so carrying it home is easy
	end
	if itemId == Greenhouse.ItemId then
		return "Light" -- a greenhouse lantern (GardenerService): it shrinks the vines and the Gardener follows it
	end
	local creature = Creatures.ById[itemId]
	if creature then
		return creature.Weight
	end
	local relic = Relics.ById[itemId]
	if relic then
		return relic.Weight
	end
	return nil
end

-- Returns how much a carried weight class changes speed and jump. No weight (empty mouth) = 1 and 1.
function CarryRules.multipliers(weight: string?): (number, number)
	local info = if weight then (Carry.Weights :: any)[weight] else nil
	if info == nil then
		return 1, 1
	end
	return info.SpeedMultiplier, info.JumpMultiplier
end

-- Decides if a grab is allowed. Returns true, or false and a short reason the player can read.
-- The order matters: the most useful reason comes first.
function CarryRules.canGrab(c: GrabCheck): (boolean, string?)
	if not c.alive then
		return false, "dead"
	end
	if c.mouthFull then
		return false, "Your mouth is full"
	end
	if c.itemId == nil or CarryRules.weightOf(c.itemId) == nil then
		return false, "Can't grab that"
	end
	if c.carriedBy ~= nil then
		return false, "Someone has it"
	end
	if c.sinceLast < Carry.GrabCooldown then
		return false, "too soon" -- a double tap: ignored quietly, no message
	end
	if c.speed > Carry.MaxCarrySpeedCheck then
		return false, "Too fast to grab"
	end
	if c.distance > Carry.GrabRange then
		return false, "Too far away"
	end
	return true, nil
end

-- True for reasons worth showing the player (not the quiet ones like a double tap).
function CarryRules.shouldShow(reason: string?): boolean
	return reason ~= nil and reason ~= "too soon" and reason ~= "dead"
end

-- Returns the throw speed (studs/s) for a charge from 0 to 1 and the carried item's weight class. Heavier = shorter throw.
function CarryRules.tossSpeed(charge: number, weight: string?): number
	local t = Carry.Toss
	local info = if weight then (Carry.Weights :: any)[weight] else nil
	local mult = if info then info.TossMultiplier else 1
	return (t.MinSpeed + (t.MaxSpeed - t.MinSpeed) * math.clamp(charge, 0, 1)) * mult
end

-- Split a toss into (flat speed along the dog's look, upward speed). Server and aim preview both use this, so the arc you see is the arc you get.
function CarryRules.tossComponents(charge: number, weight: string?): (number, number)
	local speed = CarryRules.tossSpeed(charge, weight)
	local up = math.rad(Carry.Toss.UpAngle)
	return speed * math.cos(up), speed * math.sin(up)
end

-- Height gained/horizontal travel after t seconds of a ballistic flight (gravity g, studs/s^2).
function CarryRules.arcPoint(flat: number, upSpeed: number, g: number, t: number): (number, number)
	return flat * t, upSpeed * t - 0.5 * g * t * t
end

-- True if a charge is big enough to throw. A smaller tap just drops the item.
function CarryRules.isThrow(charge: number): boolean
	return charge >= Carry.Toss.MinCharge
end

-- Mouth-only catch: an item in flight is caught only by an EMPTY mouth that it passes within CatchRadius of.
-- Walking into it with your body does nothing. The thrower must wait ThrowerGrace seconds before catching their own toss.
function CarryRules.canCatch(c: CatchCheck): boolean
	if c.mouthFull or c.flightTime > Carry.Toss.FlightSeconds then
		return false
	end
	if c.isThrower and c.flightTime < Carry.Toss.ThrowerGrace then
		return false
	end
	return c.distance <= Carry.Toss.CatchRadius
end

-- True when a thrown item has landed: it slowed right down after a moment in the air, or its flight time ran out.
function CarryRules.hasLanded(speed: number, flightTime: number): boolean
	if flightTime >= Carry.Toss.FlightSeconds then
		return true
	end
	return flightTime > 0.3 and speed < Carry.Toss.LandedSpeed
end

-- True when a loose creature should be running back to its room: loose long enough, and not home yet.
function CarryRules.shouldRunBack(looseSeconds: number, distanceToHome: number): boolean
	return looseSeconds >= Carry.Panic.RunBackDelay and distanceToHome > Carry.Panic.StopDistance
end

return CarryRules
