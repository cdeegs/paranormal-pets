--!strict
-- Pets/Tests/FormRules.spec: Forms and the Collection Book rules (Batch 7). Studio: require(ReplicatedStorage.Shared.Pets.Tests["FormRules.spec"])()
local FormRules = require(script.Parent.Parent.FormRules)
local Creatures = require(script.Parent.Parent.Parent.Config.Creatures)

return function(): string
	local failures: { string } = {}
	local checks = 0
	local function check(ok: boolean, label: string)
		checks += 1
		if not ok then
			table.insert(failures, label)
		end
	end

	check(FormRules.unlocksOnBank({}, "SheetPup"), "banking a new creature unlocks its Form")
	check(not FormRules.unlocksOnBank({ SheetPup = true }, "SheetPup"), "a Form you have unlocks nothing")
	check(not FormRules.unlocksOnBank({}, "DogTreat"), "relics have no Form")
	check(not FormRules.unlocksOnBank({}, "Nope"), "unknown ids unlock nothing")
	for _, c in Creatures.List do
		check(FormRules.unlocksOnBank({}, c.Id), `{c.Id} has a Form`)
	end

	check(FormRules.canEquip({ MothBunny = true }, "MothBunny"), "you can wear a Form you unlocked")
	check(not FormRules.canEquip({ MothBunny = true }, "SheetPup"), "you can't wear a locked Form")
	check(not FormRules.canEquip({ Candlestick = true }, "DogTreat"), "you can't wear a relic")
	check(not FormRules.canEquip({ MothBunny = false }, "MothBunny"), "a false entry is locked")

	check(FormRules.nextEquipped("", "SheetPup") == "SheetPup", "equipping puts it on")
	check(FormRules.nextEquipped("SheetPup", "SheetPup") == "", "equipping it again takes it off")
	check(FormRules.nextEquipped("SheetPup", "MothBunny") == "MothBunny", "equipping another swaps")

	local have, total = FormRules.progress({ SheetPup = true, MothBunny = true, Candlestick = true, MoonlitSheetPup = true })
	local normal = 0
	for _, c in Creatures.List do
		normal += if c.Variant == nil then 1 else 0
	end
	check(have == 2 and total == normal, "progress counts only normal pets (variants and relics are bonus)")

	if #failures > 0 then
		error(`FormRules.spec failed {#failures}/{checks}: {table.concat(failures, "; ")}`)
	end
	return `FormRules.spec passed ({checks} checks)`
end
