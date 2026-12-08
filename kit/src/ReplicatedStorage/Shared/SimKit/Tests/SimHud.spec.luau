--!strict
-- SimHud.spec: what each hero widget shows (Shared/SimKit/HeroText). House rules: Title Case labels, no ALL CAPS (D12),
-- real server-clock timers (Bible 46). Studio: require(ReplicatedStorage.Shared.SimKit.Tests["SimHud.spec"])()
local HeroText = require(script.Parent.Parent.HeroText)

return function(): string
	local failures: { string } = {}
	local checks = 0
	local function check(ok: boolean, label: string)
		checks += 1
		if not ok then
			table.insert(failures, label)
		end
	end

	local text, fill, locked = HeroText.lock(142, 100, 60, "Base")
	check(text == "Base Locked 0:42" and locked and math.abs(fill - 0.7) < 1e-9, `lock chip counting down: {text} {fill}`)
	text, fill, locked = HeroText.lock(90, 100, 60, "Island")
	check(text == "Island Open" and fill == 0 and not locked, "lock chip open (format renames the base)")
	check(HeroText.restock(400, 148) == "Restock in 4m 12s", "restock countdown")
	check(HeroText.restock(100, 148) == "Restock in 0s", "never negative")
	local cap, full = HeroText.capacity(6, 8)
	check(cap == "6 / 8" and not full, "capacity")
	check(select(2, HeroText.capacity(8, 8)) == true, "capacity full")
	local inc, mult, showMult = HeroText.income(12.4, 1)
	check(inc == "+12/s" and mult == "x1" and not showMult, `income stack at x1 (Format.short): {inc}`)
	inc, mult, showMult = HeroText.income(150000, 1.5)
	check(inc == "+150K/s" and mult == "x1.5" and showMult, `income stack with a multiplier: {inc} {mult}`)
	local f, eta = HeroText.nextBuy(50, 200, 10)
	check(f == 0.25 and eta == "in 15s", `next buy eta: {eta}`)
	check(select(2, HeroText.nextBuy(250, 200, 10)) == "Ready", "affordable -> Ready")
	check(select(2, HeroText.nextBuy(0, 200, 0)) == "Earn more", "no income -> Earn more")
	local luck, show = HeroText.luck(2)
	check(luck == "2x Luck" and show, "luck chip")
	check(not select(2, HeroText.luck(1)), "luck chip hidden at 1x")
	local p, pt = HeroText.progress(0.456)
	check(p == 0.456 and pt == "46%", "progress rail")
	check(HeroText.progress(0 / 0) == 0 and HeroText.progress(3) == 1, "progress clamps NaN and >1")
	for _, s in { HeroText.lock(142, 100, 60, "Base"), HeroText.restock(400, 148), (HeroText.nextBuy(50, 200, 10)) } :: { any } do
		if type(s) == "string" then
			check(string.match(s, "%u%u%u%u") == nil, `no ALL CAPS words (D12): {s}`)
		end
	end

	if #failures > 0 then
		error(`SimHud.spec failed ({#failures}/{checks}):\n` .. table.concat(failures, "\n"))
	end
	return `SimHud.spec passed ({checks} checks)`
end
