--!strict
-- Pets/BoatRules: the boat's speed and turning as plain math (no Instances), so the spec can test them outside Studio.
local Boat = require(script.Parent.Parent.Config.Boat)

local BoatRules = {}

-- The speed (studs/s, negative = backwards) the boat is steering toward for a throttle of -1..1.
function BoatRules.targetSpeed(throttle: number): number
	local t = math.clamp(throttle, -1, 1)
	return if t >= 0 then t * Boat.MaxSpeed else t * Boat.MaxSpeed * Boat.ReverseFactor
end

-- Moves `current` toward `target` smoothly (exponential, frame-rate independent).
function BoatRules.approach(current: number, target: number, dt: number): number
	local blend = 1 - math.exp(-Boat.Accel * math.max(0, dt))
	return current + (target - current) * blend
end

-- Turn speed (radians/s, positive = turning right) for steering -1..1 at the boat's current speed. Slow boats turn less.
function BoatRules.turnRate(steer: number, speed: number): number
	local s = math.clamp(steer, -1, 1)
	local grip = math.clamp(math.abs(speed) / Boat.TurnNeedsSpeed, 0.25, 1)
	local direction = if speed < -0.1 then -1 else 1 -- reversing flips the steering, like a real boat
	return s * Boat.TurnRate * grip * direction
end

return BoatRules
