--!strict
-- Shared/Util/Format: every number and timer the player reads goes through here (Game Bible 34).
-- Numbers: exact with commas below 100,000, then 3 significant digits with K/M/B/T/Qa/Qi/Sx/Sp/Oc/No/Dc.
-- Values are truncated, never rounded up, so a counter never shows more than the player has (999,999 -> "999K").
-- Timers: "6h 50m" / "3m 09s" / "42s". Pure (no Instances), spec: tests/Format.spec.
-- Adapted from race-ducks Shared/Util/Format (suffix tier float fix kept).
local Format = {}

local SUFFIXES = { "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc" }
local EXACT_BELOW = 100000 -- tokens.json numberFormat.exactBelow
local EPSILON = 1e-9 -- float guard: 1.23e6 / 1e6 * 100 can land at 122.999...

-- "1,234,567". Whole numbers only (floors toward zero); keeps the sign.
function Format.commas(n: number): string
	if n ~= n then
		return "0"
	end
	local whole = math.floor(math.abs(n) + EPSILON)
	-- "%.0f", not tostring: tostring switches to "1e+15" for big numbers.
	local digits = string.format("%.0f", whole)
	local out = string.reverse((string.gsub(string.reverse(digits), "(%d%d%d)", "%1,")))
	if string.sub(out, 1, 1) == "," then
		out = string.sub(out, 2)
	end
	return (if n < 0 and whole > 0 then "-" else "") .. out
end

-- Which suffix `a` (>= 1000) takes: floor(log10(a) / 3), nudged so a power of ten that log10 lands a hair under
-- (1e21 -> 20.999...) still gets its own suffix ("1Sx", not "1000Qi").
local function tierOf(a: number): number
	local tier = math.floor(math.log10(a) / 3)
	if 10 ^ ((tier + 1) * 3) <= a then
		tier += 1
	elseif tier > 0 and 10 ^ (tier * 3) > a then
		tier -= 1
	end
	return tier
end

-- 3 significant digits, truncated, trailing zeros dropped: 1.23, 12.3, 123, 1.5, 1.
local function threeSig(scaled: number): string
	local text: string
	if scaled >= 100 then
		text = string.format("%d", math.floor(scaled + EPSILON))
	elseif scaled >= 10 then
		text = string.format("%.1f", math.floor(scaled * 10 + EPSILON) / 10)
	else
		text = string.format("%.2f", math.floor(scaled * 100 + EPSILON) / 100)
	end
	if string.find(text, ".", 1, true) then
		text = string.gsub(text, "0+$", "")
		text = string.gsub(text, "%.$", "")
	end
	return text
end

-- The house number format: "99,999", "100K", "1.23M", "45.6B", "1Qa".
function Format.short(n: number): string
	if n ~= n then
		return "0"
	end
	local a = math.abs(n)
	if a < EXACT_BELOW then
		return Format.commas(n)
	end
	local sign = if n < 0 then "-" else ""
	if a == math.huge then
		return sign .. "inf"
	end
	local tier = tierOf(a)
	if tier > #SUFFIXES then
		return sign .. string.format("%.2e", a)
	end
	local scaled = a / 10 ^ (tier * 3)
	-- Truncation can't push 999.99 up to 1000, but a float landing just over 1000 moves up a tier.
	if scaled >= 1000 and tier < #SUFFIXES then
		tier += 1
		scaled /= 1000
	end
	return sign .. threeSig(scaled) .. SUFFIXES[tier]
end

-- Currency text with a symbol in front: Format.money(1500000, "$") -> "$1.5M". No symbol by default.
function Format.money(n: number, symbol: string?): string
	return (symbol or "") .. Format.short(n)
end

-- "+1,234" / "+1.5M" for gain popups; negative numbers keep their "-".
function Format.plus(n: number): string
	return (if n >= 0 then "+" else "") .. Format.short(n)
end

-- Countdown: "6h 50m" from an hour up, "3m 09s" from a minute up, else "42s". Rounds UP so a timer with time left
-- never reads 0s.
function Format.timer(seconds: number): string
	local s = if seconds ~= seconds then 0 else math.max(0, math.ceil(seconds - EPSILON))
	local h = s // 3600
	local m = (s % 3600) // 60
	local r = s % 60
	if h > 0 then
		return string.format("%dh %02dm", h, m)
	elseif m > 0 then
		return string.format("%dm %02ds", m, r)
	end
	return string.format("%ds", r)
end

-- Round/match clock: "3:09", "1:02:03" past an hour. Rounds up like Format.timer.
function Format.clock(seconds: number): string
	local s = if seconds ~= seconds then 0 else math.max(0, math.ceil(seconds - EPSILON))
	local h = s // 3600
	local m = (s % 3600) // 60
	local r = s % 60
	if h > 0 then
		return string.format("%d:%02d:%02d", h, m, r)
	end
	return string.format("%d:%02d", m, r)
end

-- "12.5%" for p = 12.5 (already a percentage). Under 1%: two significant digits ("0.25%").
function Format.percent(p: number): string
	if p >= 1 then
		local rounded = math.floor(p * 10 + 0.5) / 10
		return (string.gsub(string.format("%.1f", rounded), "%.0$", "")) .. "%"
	end
	return string.format("%.2g", p) .. "%"
end

return Format
