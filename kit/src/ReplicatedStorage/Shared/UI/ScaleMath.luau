--!strict
-- Shared/UI/ScaleMath: the house AutoScale formula (tokens layout.autoScale), pure so it can be spec'd.
--   s = clamp(min(w / 1280, h / 720), 0.62, 1.25) x input (gamepad 1.35, keyboard/mouse 1.1, touch 1) x cluster mult
--   short screens (h < 500): HUD clusters x 0.85
--   touch: never let a cluster's buttons drop under the 44 px on-screen floor (TouchSize = the buttons' design px at
--   the 1280x720 reference; author them >= 72, house 80: Decision Register D4)
-- Spec: tests/ScaleMath.spec.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(ReplicatedStorage.Shared.Config.Theme)

export type Input = "Touch" | "Gamepad" | "KeyboardAndMouse"
export type Options = {
	mult: number?, -- the cluster's ScaleMult attribute
	touchSize: number?, -- the cluster's TouchSize attribute (design px of its smallest button)
	hud: boolean?, -- true for HUD clusters (short-screen shrink applies)
}

local AUTO = Theme.Layout.AutoScale
local TAP_FLOOR = Theme.Layout.TapTargetOnScreenFloor

local ScaleMath = {}

function ScaleMath.base(width: number, height: number): number
	if width <= 0 or height <= 0 then
		return 1
	end
	return math.clamp(math.min(width / AUTO.RefWidth, height / AUTO.RefHeight), AUTO.Min, AUTO.Max)
end

function ScaleMath.inputMultiplier(input: Input): number
	if input == "Gamepad" then
		return AUTO.GamepadMultiplier
	elseif input == "KeyboardAndMouse" then
		return AUTO.DesktopMultiplier
	end
	return 1
end

function ScaleMath.compute(width: number, height: number, input: Input, opts: Options?): number
	local o: Options = opts or {}
	local s = ScaleMath.base(width, height) * ScaleMath.inputMultiplier(input) * (o.mult or 1)
	if o.hud and height < AUTO.ShortScreenHeight then
		s *= AUTO.ShortScreenHudMultiplier
	end
	local touchSize = o.touchSize
	if input == "Touch" and touchSize ~= nil and touchSize > 0 then
		s = math.max(s, TAP_FLOOR / touchSize) -- grow until taps reach the 44 px on-screen floor
	end
	return s
end

return ScaleMath
