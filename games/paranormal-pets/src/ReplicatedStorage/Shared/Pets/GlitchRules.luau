--!strict
-- Pets/GlitchRules: the GL1TCH event as plain math (Batch 8): the escape, the clock, and the flicker that must never be a flash hazard.
-- GlitchService decides with it (server) and GlitchController draws with it (client). No Instances here, so the spec can test it all.
local Expedition = require(script.Parent.Parent.Config.Expedition)
local Safety = require(script.Parent.Parent.Config.Safety)

local GlitchRules = {}

-- True if the Kitten is close enough to the portal to count as escaped (flat distance).
function GlitchRules.escaped(distanceToPortal: number): boolean
	return distanceToPortal <= Expedition.Glitch.PortalRadius
end

-- Seconds left on the escape timer (never below 0).
function GlitchRules.secondsLeft(endsAt: number, now: number): number
	return math.max(0, endsAt - now)
end

-- True when the timer has run out.
function GlitchRules.timeUp(endsAt: number, now: number): boolean
	return now >= endsAt
end

-- How see-through the glitch screen tint is at time `t` (0 = solid, 1 = invisible). It blinks FlickerHz times a second between two
-- close values (a small change, never a bright flash). With Reduce Flashing on it never changes at all.
function GlitchRules.flickerAlpha(t: number, reduceFlashing: boolean): number
	if reduceFlashing then
		return 0.92
	end
	local on = math.floor(t * Expedition.Glitch.FlickerHz * 2) % 2 == 0
	return if on then 0.82 else 0.93
end

-- How see-through the portal is at time `t`: a gentle pulse, or a steady glow with Reduce Flashing.
function GlitchRules.portalAlpha(t: number, reduceFlashing: boolean): number
	if reduceFlashing then
		return 0.4
	end
	return 0.4 + 0.15 * math.sin(t * math.pi) -- one slow breath every 2 seconds
end

-- The flicker rate has to stay under the all-ages limit (Config/Safety.MaxFlashesPerSecond).
function GlitchRules.flickerIsSafe(): boolean
	return Expedition.Glitch.FlickerHz <= Safety.MaxFlashesPerSecond
end

return GlitchRules
