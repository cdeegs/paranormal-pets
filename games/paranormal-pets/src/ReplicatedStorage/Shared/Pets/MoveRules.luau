--!strict
-- Pets/MoveRules: speed-hack and teleport checks as plain math (Batch 10). MoveGuardService feeds it positions;
-- no Instances here so the spec can test every rule outside Studio.
local AntiCheat = require(script.Parent.Parent.Config.AntiCheat)

export type Strikes = { count: number, total: number, lastDecay: number }

local MoveRules = {}

-- The most flat distance a dog may legally cover in `dt` seconds at `topSpeed` (studs/s), slack included.
function MoveRules.allowedDistance(topSpeed: number, dt: number): number
	return math.max(AntiCheat.MinAllowedStuds, topSpeed * dt * AntiCheat.SpeedSlack)
end

-- True when a flat move of `moved` studs in `dt` seconds is too fast for `topSpeed`.
function MoveRules.tooFast(moved: number, dt: number, topSpeed: number): boolean
	if dt <= 0 then
		return false
	end
	return moved > MoveRules.allowedDistance(topSpeed, dt)
end

function MoveRules.newStrikes(now: number): Strikes
	return { count = 0, total = 0, lastDecay = now }
end

-- Records one sample. Returns "ok", "snap" (put the dog back) or "kick". A clean sample slowly forgives old strikes.
function MoveRules.record(s: Strikes, bad: boolean, now: number): string
	if bad then
		s.count += 1
		if s.count >= AntiCheat.StrikesToAct then
			s.count = 0
			s.total += 1
			if AntiCheat.StrikesToKick > 0 and s.total >= AntiCheat.StrikesToKick then
				return "kick"
			end
			return "snap"
		end
		return "ok"
	end
	if now - s.lastDecay >= AntiCheat.StrikeDecaySeconds then
		s.lastDecay = now
		s.count = math.max(0, s.count - 1)
		s.total = math.max(0, s.total - 1)
	end
	return "ok"
end

-- True when a carried item is further from the mouth than any legal carry (it was teleported or the weld was cut).
function MoveRules.itemTooFar(distanceFromMouth: number): boolean
	return distanceFromMouth > AntiCheat.MaxCarryReach
end

return MoveRules
