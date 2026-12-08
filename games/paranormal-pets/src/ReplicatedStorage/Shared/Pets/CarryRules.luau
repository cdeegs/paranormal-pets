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

return CarryRules
