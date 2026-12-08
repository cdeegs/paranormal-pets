--!strict
-- Pets/CarryRules: the grab rules as plain math (Batch 2), shared by CarryService (which decides) and CarryController
-- (which only uses them to pick a target and skip requests the server would refuse). No Instances here, so the spec
-- can test every rule outside Studio.
local Carry = require(script.Parent.Parent.Config.Carry)
local Creatures = require(script.Parent.Parent.Config.Creatures)
local Relics = require(script.Parent.Parent.Config.Relics)

export type GrabCheck = {
	mouthFull: boolean, -- the dog already holds something
	alive: boolean, -- the dog has a living character
	sinceLast: number, -- seconds since this dog's last accepted grab or drop
	speed: number, -- the dog's speed right now, studs/s
	distance: number, -- studs from the dog's MouthAttachment to the item's grab point
	itemId: string?, -- the item's ItemId attribute
	carriedBy: number?, -- the item's CarriedBy attribute (a UserId), nil when nobody holds it
}

local CarryRules = {}

-- Returns the weight class for a creature or relic id, or nil if the id is not a real item.
function CarryRules.weightOf(itemId: string): Carry.WeightClass?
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

return CarryRules
