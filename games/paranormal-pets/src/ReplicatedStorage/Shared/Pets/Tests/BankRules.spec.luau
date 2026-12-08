--!strict
-- Pets/Tests/BankRules.spec: the banking rules (Batch 4). Studio: require(ReplicatedStorage.Shared.Pets.Tests["BankRules.spec"])()
local BankRules = require(script.Parent.Parent.BankRules)
local Expedition = require(script.Parent.Parent.Parent.Config.Expedition)
local Creatures = require(script.Parent.Parent.Parent.Config.Creatures)
local Relics = require(script.Parent.Parent.Parent.Config.Relics)

return function(): string
	local failures: { string } = {}
	local checks = 0
	local function check(ok: boolean, label: string)
		checks += 1
		if not ok then
			table.insert(failures, label)
		end
	end
	local function bank(carried: boolean, thrown: boolean, distance: number, rest: number, running: boolean?): boolean
		return BankRules.shouldBank({
			running = if running == nil then true else running,
			carried = carried,
			thrown = thrown,
			distance = distance,
			restSeconds = rest,
		})
	end

	for _, c in Creatures.List do
		check(BankRules.valueOf(c.Id) == c.BankValue, `{c.Id} is worth its BankValue`)
	end
	for _, r in Relics.List do
		check(BankRules.valueOf(r.Id) == r.Value, `{r.Id} is worth its Value`)
	end
	check(BankRules.valueOf("Nope") == nil, "unknown items are worth nothing")

	local mode = Expedition.Bank.Mode
	local inside = Expedition.BankZoneRadius - 1
	local outside = Expedition.BankZoneRadius + 1
	if mode == "Auto" then
		check(bank(true, false, inside, 0), "auto: carried into the zone banks")
		check(not bank(true, false, outside, 0), "auto: carried outside does not bank")
		check(not bank(false, false, inside, 10), "auto: a loose item in the zone does not bank")
	else
		check(bank(false, false, inside, Expedition.Bank.DropSettleSeconds), "drop: a settled loose item banks")
		check(not bank(false, false, inside, 0), "drop: it must settle first")
		check(not bank(false, true, inside, 10), "drop: a flying item does not bank yet")
		check(not bank(true, false, inside, 10), "drop: carried does not bank")
	end
	check(not bank(true, false, 0, 10, false), "nothing banks when no run is on")

	check(BankRules.share(100, 4) == 25, "even split")
	check(BankRules.share(10, 4) == 2, "split rounds down")
	check(BankRules.share(10, 0) == 10, "no divide by zero")
	check(BankRules.pickWeighted({ 0, 5 }, 0) == 2, "weight 0 is never picked")
	check(BankRules.pickWeighted({ 1, 1 }, 0.1) == 1 and BankRules.pickWeighted({ 1, 1 }, 0.9) == 2, "weighted pick follows the roll")
	check(BankRules.pickWeighted({ 0, 0 }, 0.5) == nil, "all-zero weights pick nothing")

	if #failures > 0 then
		error(`BankRules.spec failed {#failures}/{checks}: {table.concat(failures, "; ")}`)
	end
	return `BankRules.spec passed ({checks} checks)`
end
