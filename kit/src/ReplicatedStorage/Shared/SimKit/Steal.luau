--!strict
-- Shared/SimKit/Steal: base lock + theft rules of Steal-a formats. Pure; StealService feeds it server facts only
-- (server clock, server-measured distances, saved data), never anything a client claims.
--   lock:   the owner arms it when it is down; lockedUntil = now + LockSeconds + LockPerRebirth * rebirths. Free and
--           server-timed; a paid lock-time product may extend it (D38). A new arrival's base starts locked (JoinLockSeconds).
--   steal:  only someone else's unlocked base, within GrabDistance, not already carrying, off cooldown, with room at
--           home. The unit leaves the owner's data at once (atomic remove-then-add: no dupes on disconnect) and rides
--           the thief as a carry until delivered (ClaimDistance of the thief's own plot), recovered, or expired.
--   carry:  RecoverSeconds > 0 lets the owner tag the thief (TagDistance) to send it home; CarrySeconds is the limit.
-- Spec: SimWorld.
local Types = require(script.Parent.Types)

type StealConfig = Types.StealConfig

export type Carry = {
	Thief: number, -- UserId
	Owner: number, -- UserId
	PlotId: number,
	Unit: Types.SimUnit, -- a copy, Slot as it was at home
	StartedAt: number,
	RecoverUntil: number,
	ExpiresAt: number,
}

export type Attempt = {
	enabled: boolean, -- Config + live flag
	hasPlot: boolean, -- the thief owns a plot (somewhere to carry it)
	ownPlot: boolean, -- the target plot is the thief's own
	hasUnit: boolean, -- a unit sits in that slot
	carrying: boolean,
	cooldownUntil: number,
	lockedUntil: number,
	distance: number, -- server-measured, thief root -> slot
	roomAtHome: boolean,
	now: number,
}

local Steal = {}

function Steal.lockSeconds(rebirths: number, cfg: StealConfig, base: number?): number
	return (base or cfg.LockSeconds) + cfg.LockPerRebirth * rebirths
end

function Steal.isLocked(lockedUntil: number, now: number): boolean
	return now < lockedUntil
end

-- Seconds of lock left (0 when open).
function Steal.lockLeft(lockedUntil: number, now: number): number
	return math.max(0, lockedUntil - now)
end

-- The ladder for a steal attempt, cheapest and most common refusals first. (ok, reason)
function Steal.check(a: Attempt, cfg: StealConfig): (boolean, string?)
	if not (a.enabled and cfg.Enabled) then
		return false, "disabled"
	elseif not a.hasPlot then
		return false, "noPlot"
	elseif a.ownPlot then
		return false, "own"
	elseif not a.hasUnit then
		return false, "empty"
	elseif a.carrying then
		return false, "carrying"
	elseif a.now < a.cooldownUntil then
		return false, "cooldown"
	elseif Steal.isLocked(a.lockedUntil, a.now) then
		return false, "locked"
	elseif a.distance > cfg.GrabDistance then
		return false, "far"
	elseif not a.roomAtHome then
		return false, "full"
	end
	return true, nil
end

function Steal.start(thief: number, owner: number, plotId: number, unit: Types.SimUnit, now: number, cfg: StealConfig): Carry
	return {
		Thief = thief,
		Owner = owner,
		PlotId = plotId,
		Unit = table.clone(unit),
		StartedAt = now,
		RecoverUntil = if cfg.RecoverSeconds > 0 then now + cfg.RecoverSeconds else now,
		ExpiresAt = now + cfg.CarrySeconds,
	}
end

-- The owner may tag the thief while the recover window is open and they are close enough.
function Steal.canTag(carry: Carry, taggerUserId: number, now: number, distance: number, cfg: StealConfig): (boolean, string?)
	if taggerUserId ~= carry.Owner then
		return false, "notOwner"
	elseif now >= carry.RecoverUntil then
		return false, "late"
	elseif distance > cfg.TagDistance then
		return false, "far"
	end
	return true, nil
end

function Steal.expired(carry: Carry, now: number): boolean
	return now >= carry.ExpiresAt
end

function Steal.delivered(distanceHome: number, cfg: StealConfig): boolean
	return distanceHome <= cfg.ClaimDistance
end

return Steal
