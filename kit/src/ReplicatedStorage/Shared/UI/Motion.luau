--!strict
-- Shared/UI/Motion: one tween helper for every controller. Respects Roblox's Reduced Motion setting (tween time 0),
-- per https://create.roblox.com/docs/production/publishing/accessibility. Client-side only in practice.
local GuiService = game:GetService("GuiService")
local TweenService = game:GetService("TweenService")

local Motion = {}

function Motion.reduced(): boolean
	local ok, value = pcall(function(): boolean
		return GuiService.ReducedMotionEnabled
	end)
	return ok and value == true
end

function Motion.tween(inst: Instance, seconds: number, style: Enum.EasingStyle, direction: Enum.EasingDirection, goals: { [string]: any }): Tween
	local info = TweenInfo.new(if Motion.reduced() then 0 else seconds, style, direction)
	local tween = TweenService:Create(inst, info, goals)
	tween:Play()
	return tween
end

return Motion
