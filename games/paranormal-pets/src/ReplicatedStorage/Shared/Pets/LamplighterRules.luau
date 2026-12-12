--!strict
-- Pets/LamplighterRules: the Lamplighter's decisions as plain math (Batch 5): what he can see, what he can hear, and which state
-- he moves to next. LamplighterService does the walking and the raycasts and asks these rules what to do. No Instances here,
-- so the spec can test every rule outside Studio.
local Config = require(script.Parent.Parent.Config.Lamplighter)

export type State = "Patrol" | "Investigate" | "Chase" | "Search" | "Catch"

export type Senses = {
	state: State,
	stateTime: number, -- seconds in this state
	seesTarget: boolean, -- a dog is in his vision cone with a clear line
	heardNoise: boolean, -- a noise reached him since last frame
	sinceSeen: number, -- seconds since he last saw a dog (Chase)
	atDestination: boolean, -- he reached where he was walking (Investigate)
	targetDistance: number, -- distance to the dog he is chasing (huge if none)
	canCatch: boolean, -- the catch cooldown is over
	warning: number?, -- seconds of chase before a catch (default Config.CatchWarning; rookie nights pass Config.RookieCatchWarning)
}

local LamplighterRules = {}

-- True if a dog at `distance` studs and `angleDeg` degrees off his facing is inside the vision cone (a clear line is checked by the service).
function LamplighterRules.inVision(distance: number, angleDeg: number): boolean
	return distance <= Config.Vision.Range and math.abs(angleDeg) <= Config.Vision.HalfAngle
end

-- True if a noise of `radius` studs made `distance` studs away reaches him.
function LamplighterRules.hears(distance: number, radius: number): boolean
	return distance <= radius * Config.Hearing.Multiplier
end

-- Walk speed for a state (Search and Catch stand still).
function LamplighterRules.speedFor(state: State, glitch: boolean?): number
	local base = if state == "Patrol"
		then Config.PatrolSpeed
		elseif state == "Investigate" then Config.InvestigateSpeed
		elseif state == "Chase" then Config.ChaseSpeed
		else 0
	return if glitch then base * Config.GlitchSpeedMultiplier else base
end

-- The Ringmaster's trick: true if this warning should end with the music picking up again instead of stopping.
-- `freezes` = real silences so far tonight, `lastFake` = the warning before this one was a trick, `roll` = 0 up to 1.
function LamplighterRules.ringFake(freezes: number, lastFake: boolean, rookie: boolean, roll: number): boolean
	local music = Config.Ringmaster.Music
	return not rookie and not lastFake and freezes >= music.FakeAfter and roll < music.FakeChance
end

-- The state he moves to next (or the same one). Seeing a dog always wins; a noise only matters while he is not already chasing.
function LamplighterRules.nextState(s: Senses): State
	if s.state == "Catch" then
		return "Search" -- he looks around where he caught someone
	end
	local warning = s.warning or Config.CatchWarning
	if s.seesTarget then
		if s.state == "Chase" and s.targetDistance <= Config.CatchDistance and s.canCatch and s.stateTime >= warning then
			return "Catch"
		end
		return "Chase"
	end
	if s.state == "Patrol" then
		return if s.heardNoise then "Investigate" else "Patrol"
	elseif s.state == "Investigate" then
		return if s.atDestination or s.stateTime >= Config.InvestigateMax then "Search" else "Investigate"
	elseif s.state == "Chase" then
		if s.targetDistance <= Config.CatchDistance and s.canCatch and s.stateTime >= warning then
			return "Catch"
		end
		return if s.sinceSeen >= Config.Vision.LoseSightAfter then "Search" else "Chase"
	end
	-- Search
	if s.heardNoise then
		return "Investigate"
	end
	return if s.stateTime >= Config.SearchTime then "Patrol" else "Search"
end

return LamplighterRules
