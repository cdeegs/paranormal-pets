--!strict
-- Shared/SimKit/HeroText: what each hero widget (kit/builders/ui/40_hero_widgets.luau) shows. Pure, so the HUD text
-- is spec'd; SimController only copies these strings and fractions onto the authored widgets. Spec: SimHud.
local Format = require(script.Parent.Parent.Util.Format)

local HeroText = {}

-- BaseLockChip: (label, fill 0..1, locked)
function HeroText.lock(lockedUntil: number, now: number, total: number, base: string): (string, number, boolean)
	local left = lockedUntil - now
	if left <= 0 then
		return `{base} Open`, 0, false
	end
	local fill = if total > 0 then math.clamp(left / total, 0, 1) else 0
	return `{base} Locked {Format.clock(left)}`, fill, true
end

-- RestockCountdown
function HeroText.restock(endsAt: number, now: number): string
	return `Restock in {Format.timer(math.max(0, endsAt - now))}`
end

-- CapacityChip: (label, full)
function HeroText.capacity(used: number, slots: number): (string, boolean)
	return `{used} / {slots}`, used >= slots
end

-- IncomeStack: (income label, multiplier label, show multiplier)
function HeroText.income(perSecond: number, mult: number): (string, string, boolean)
	local m = math.floor(mult * 100 + 0.5) / 100
	return `+{Format.short(perSecond)}/s`, `x{m}`, math.abs(m - 1) > 1e-6
end

-- NextBuyBar: (fill 0..1, eta label). Affordable -> "Ready"; no income -> "Earn more".
function HeroText.nextBuy(money: number, price: number, perSecond: number): (number, string)
	if price <= 0 or money >= price then
		return 1, "Ready"
	end
	local fill = math.clamp(money / price, 0, 1)
	if perSecond <= 0 then
		return fill, "Earn more"
	end
	return fill, `in {Format.timer((price - money) / perSecond)}`
end

-- RollButton luck chip: (label, visible)
function HeroText.luck(luck: number): (string, boolean)
	local l = math.floor(luck * 10 + 0.5) / 10
	return `{l}x Luck`, l > 1
end

-- ProgressRail: clamp a progress value and format it as a percent label.
function HeroText.progress(p: number): (number, string)
	local v = if p ~= p then 0 else math.clamp(p, 0, 1)
	return v, `{math.floor(v * 100 + 0.5)}%`
end

return HeroText
