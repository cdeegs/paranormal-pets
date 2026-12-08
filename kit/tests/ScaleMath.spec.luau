--!strict
-- ScaleMath.spec: the house AutoScale formula from data/tokens.json (layout.autoScale) and the 44 px tap floor.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ScaleMath = require(ReplicatedStorage.Shared.UI.ScaleMath)
local T = require(script.Parent.T)

return function(t: T.Context)
	t.near(ScaleMath.base(1280, 720), 1, 1e-9, "reference viewport = 1")
	t.near(ScaleMath.base(667, 375), 0.62, 1e-9, "phone 667x375 clamps to 0.62 (375/720 = 0.52)")
	t.near(ScaleMath.base(1920, 1080), 1.25, 1e-9, "1080p clamps to 1.25")
	t.near(ScaleMath.base(1024, 768), 0.8, 1e-9, "tablet: min(0.8, 1.067)")
	t.eq(ScaleMath.base(0, 0), 1, "unmeasured gui -> 1")
	t.near(ScaleMath.compute(1280, 720, "Gamepad"), 1.35, 1e-9, "gamepad x1.35")
	t.near(ScaleMath.compute(1280, 720, "KeyboardAndMouse"), 1.1, 1e-9, "desktop x1.1")
	t.near(ScaleMath.compute(1280, 720, "Touch", { mult = 0.5 }), 0.5, 1e-9, "cluster ScaleMult")
	t.near(ScaleMath.compute(667, 375, "Touch", { hud = true }), 0.62 * 0.85, 1e-9, "short screen HUD x0.85")
	t.near(ScaleMath.compute(667, 375, "Touch", { hud = false }), 0.62, 1e-9, "panels don't shrink")
	-- Decision Register D4: author >= 72 px at the reference; 80 px buttons at 0.62 render 49.6 px (>= 44).
	t.ok(ScaleMath.compute(667, 375, "Touch", { touchSize = 80 }) * 80 >= 44, "80 px house buttons stay >= 44 px")
	local s = ScaleMath.compute(667, 375, "Touch", { hud = true, touchSize = 48 })
	t.near(s * 48, 44, 1e-6, "a 48 px button is grown to exactly the 44 px floor")
	t.near(ScaleMath.compute(667, 375, "KeyboardAndMouse", { touchSize = 48 }), 0.62 * 1.1, 1e-9, "tap floor is touch-only")
end
