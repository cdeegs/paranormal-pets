--!strict
-- Pets/MapRules: the maths behind each map's own rule (Config/MapRules). Pure functions, so they can be tested.
local Config = require(script.Parent.Parent.Config.MapRules)

local MapRules = {}

local PHASES = { "Low", "Rise", "High", "Fall" }

local function phaseSeconds(tide: Config.TideConfig, phase: string): number
	if phase == "Low" then
		return tide.LowSeconds
	elseif phase == "Rise" then
		return tide.RiseSeconds
	elseif phase == "High" then
		return tide.HighSeconds
	end
	return tide.FallSeconds
end

-- The tide `t` seconds into a night: its water level, the part of the cycle, and the seconds left in that part.
function MapRules.tideAt(t: number, tide: Config.TideConfig?): (number, string, number)
	local cfg = tide or Config.Tide
	local cycle = cfg.LowSeconds + cfg.RiseSeconds + cfg.HighSeconds + cfg.FallSeconds
	local first = table.find(PHASES, cfg.StartPhase) or 1
	local rest = math.max(t, 0) % math.max(cycle, 1e-3)
	for k = 0, 3 do
		local phase = PHASES[(first - 1 + k) % 4 + 1]
		local len = phaseSeconds(cfg, phase)
		if rest < len then
			local f = if len > 0 then rest / len else 1
			local eased = (1 - math.cos(f * math.pi)) / 2
			local level = if phase == "Low" then cfg.Low
				elseif phase == "High" then cfg.High
				elseif phase == "Rise" then cfg.Low + (cfg.High - cfg.Low) * eased
				else cfg.High - (cfg.High - cfg.Low) * eased
			return level, phase, len - rest
		end
		rest -= len
	end
	return cfg.Low, "Low", 0
end

-- How far through tonight we are (0 at the start, 1 at dawn), from the dawn time and the night's length.
function MapRules.nightShare(endsAt: number, now: number, dawnSeconds: number): number
	if dawnSeconds <= 0 then
		return 1
	end
	return math.clamp(1 - (endsAt - now) / dawnSeconds, 0, 1)
end

-- The prize game's marker (0..1, across and back) `t` seconds after the game started.
function MapRules.prizeMarker(t: number, period: number): number
	local f = (math.max(t, 0) / math.max(period, 1e-3)) % 1
	return if f < 0.5 then f * 2 else 2 - f * 2
end

-- True when the marker is on the gold zone (centre, width as shares of the bar), with `grace` either side.
function MapRules.prizeHit(marker: number, centre: number, width: number, grace: number): boolean
	return math.abs(marker - centre) <= width / 2 + grace
end

-- A fresh gold zone centre that keeps the whole zone on the bar (`r` is a random 0..1).
function MapRules.prizeZone(width: number, r: number): number
	local half = width / 2
	return half + r * (1 - width)
end

-- Taps needed (per rarity table) for this rarity; unknown rarity = Common.
function MapRules.taps(per: Config.PerRarity, rarity: string?): number
	local n = (per :: any)[rarity or "Common"]
	return if type(n) == "number" and n > 0 then n else per.Common
end

-- The noise of one dig: louder when you dig fast (`recent` = taps in the last FastWindow seconds, this one included).
function MapRules.digNoise(recent: number, dig: Config.DigConfig?): number
	local cfg = dig or Config.Dig
	return if recent >= cfg.FastTaps then cfg.Noise * cfg.FastMultiplier else cfg.Noise
end

-- The lighthouse lamp's turn (radians) at server time `t`: every screen and the server agree, so the beam you see is the beam that sees you.
function MapRules.beamAngle(t: number, secondsPerTurn: number, yaw0Degrees: number): number
	return (t / math.max(secondsPerTurn, 1e-3) * 2 * math.pi + math.rad(yaw0Degrees)) % (2 * math.pi)
end

-- True when a dog at `pos` is in one of the lamp's two beams (they point opposite ways) at turn `angle`.
-- Angle 0 points along -Z, and the angle grows the way CFrame.Angles(0, angle, 0) turns (counter-clockwise seen from above).
function MapRules.inBeam(pos: Vector3, lamp: Vector3, angle: number, halfAngleDegrees: number, reach: number): boolean
	local dx, dz = pos.X - lamp.X, pos.Z - lamp.Z
	local len = math.sqrt(dx * dx + dz * dz)
	if len < 1 or len > reach then
		return false
	end
	local cos = (-math.sin(angle) * dx - math.cos(angle) * dz) / len -- the beam's direction is (-sin, 0, -cos)
	local limit = math.cos(math.rad(halfAngleDegrees))
	return cos >= limit or -cos >= limit
end

-- A ride's turn (radians) `t` seconds in, for a ride that turns once every `seconds`.
function MapRules.rideAngle(t: number, seconds: number): number
	return (t / math.max(seconds, 1e-3) * 2 * math.pi) % (2 * math.pi)
end

-- A carried pet's worry (0..1) after one frame: it climbs while `upset` (Seconds to fill) and calms while not (Calm per second).
function MapRules.worry(current: number, upset: boolean, dt: number, seconds: number, calm: number): number
	if upset then
		return math.min(1, current + dt / math.max(seconds, 1e-3))
	end
	return math.max(0, current - dt * calm / math.max(seconds, 1e-3))
end

return MapRules
