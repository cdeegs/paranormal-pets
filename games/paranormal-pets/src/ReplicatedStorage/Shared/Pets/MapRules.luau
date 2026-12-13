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

return MapRules
