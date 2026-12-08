--!strict
-- Theme.spec: the generated Theme carries the house values the code relies on (Decision Register + tokens.json).
-- Byte-for-byte freshness is checked by `python -I -X utf8 kit/tools/gen_theme.py --check`.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local T = require(script.Parent.T)

return function(t: T.Context)
	t.eq(Theme.Colors.Money:ToHex(), "5BE32D", "Money")
	t.eq(Theme.Colors.MoneyBright:ToHex(), "AAFF28", "MoneyBright (money on dark backgrounds, D9)")
	t.eq(Theme.Colors.Ink:ToHex(), "0C0C0C", "Ink (every stroke, D10)")
	for _, tier in Theme.Rarity.Order do
		t.ok((Theme.Rarity.Colors :: { [string]: Color3 })[tier] ~= nil, `rarity {tier} has a color`)
	end
	t.eq(#Theme.Rarity.Order, 9, "Common..Mythic, Secret, Divine, Eternal (D11)")
	t.eq(Theme.Motion.Press.Scale, 0.92, "press scale")
	t.eq(Theme.Motion.Press.DownTime, 0.06, "press down time")
	t.eq(Theme.Motion.Press.UpTime, 0.18, "release time")
	t.eq(Theme.Motion.PanelOpen.FromScale, 0.6, "panel pops from 0.6")
	t.eq(Theme.Motion.PanelOpen.Time, 0.25, "in 0.25 s")
	t.eq(Theme.Motion.PanelClose.Time, 0.15, "closes in 0.15 s")
	t.eq(Theme.Motion.Backdrop.Blur, 14, "blur 14")
	t.eq(Theme.Layout.AutoScale.Min, 0.62, "AutoScale min")
	t.eq(Theme.Layout.AutoScale.Max, 1.25, "AutoScale max")
	t.eq(Theme.Layout.TapTargetOnScreenFloor, 44, "44 px on-screen floor (D4)")
	t.eq(Theme.Layout.TapTargetReferenceMin, 72, "72 px at the reference (D4)")
	t.eq(Theme.NameContract.PanelScale, "Pop", "name contract: Pop")
	t.eq(Theme.NameContract.ButtonScale, "Press", "name contract: Press")
	t.eq(Theme.NumberFormat.ExactBelow, 100000, "exact below 100,000 (Format uses the same)")
end
