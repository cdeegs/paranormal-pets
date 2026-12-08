--!strict
-- Shared/UI/MotionMath: pure motion helpers (count-up length and easing, fly-to-counter arcs). Spec: tests/MotionMath.spec.
local MotionMath = {}

-- Count-up length grows with the size of the change: 0.4 s for small gains up to 1.0 s for huge ones
-- (tokens motion.countUp). 0 for no change.
function MotionMath.countUpSeconds(delta: number, minTime: number, maxTime: number): number
	local d = math.abs(delta)
	if d == 0 or d ~= d then
		return 0
	end
	return math.clamp(minTime + math.log10(d + 1) * 0.08, minTime, maxTime)
end

function MotionMath.quadOut(alpha: number): number
	local a = math.clamp(alpha, 0, 1)
	return 1 - (1 - a) * (1 - a)
end

function MotionMath.lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

-- Point on a quadratic arc from (x0, y0) to (x1, y1) bulging `height` px upward (screen y grows down).
function MotionMath.arc(x0: number, y0: number, x1: number, y1: number, height: number, alpha: number): (number, number)
	local t = math.clamp(alpha, 0, 1)
	local cx = (x0 + x1) / 2
	local cy = math.min(y0, y1) - height
	local u = 1 - t
	local x = u * u * x0 + 2 * u * t * cx + t * t * x1
	local y = u * u * y0 + 2 * u * t * cy + t * t * y1
	return x, y
end

return MotionMath
