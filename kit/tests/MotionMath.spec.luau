--!strict
-- MotionMath.spec: count-up length (tokens 0.4-1.0 s), easing ends, arc endpoints.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MotionMath = require(ReplicatedStorage.Shared.UI.MotionMath)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local T = require(script.Parent.T)

return function(t: T.Context)
	local lo, hi = Theme.Motion.CountUp.MinTime, Theme.Motion.CountUp.MaxTime
	t.eq(MotionMath.countUpSeconds(0, lo, hi), 0, "no change -> no animation")
	t.near(MotionMath.countUpSeconds(1, lo, hi), lo + math.log10(2) * 0.08, 1e-9, "small gain near the minimum")
	t.eq(MotionMath.countUpSeconds(1e30, lo, hi), hi, "huge gains cap at the maximum")
	t.eq(MotionMath.countUpSeconds(-50, lo, hi), MotionMath.countUpSeconds(50, lo, hi), "losses count down as long")
	t.eq(MotionMath.quadOut(0), 0, "quadOut(0)")
	t.eq(MotionMath.quadOut(1), 1, "quadOut(1)")
	t.ok(MotionMath.quadOut(0.5) > 0.5, "quadOut front-loads")
	local x0, y0 = MotionMath.arc(0, 100, 200, 100, 50, 0)
	t.ok(x0 == 0 and y0 == 100, "arc starts at the source")
	local x1, y1 = MotionMath.arc(0, 100, 200, 100, 50, 1)
	t.ok(x1 == 200 and y1 == 100, "arc ends at the target")
	local _, ym = MotionMath.arc(0, 100, 200, 100, 50, 0.5)
	t.ok(ym < 100, "arc bulges upward")
end
