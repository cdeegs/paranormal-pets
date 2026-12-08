--!strict
-- SimEconomy.spec: Units (slots, backpack, swap, income, multipliers, sell, items, bank cap), Rebirth (cost, preview
-- kept/lost, apply), Index (discover, milestones, bonus) and the D37 offline session cap. Studio:
-- require(ReplicatedStorage.Shared.SimKit.Tests["SimEconomy.spec"])()  · outside: python -I -X utf8 kit/tools/check.py test
local Units = require(script.Parent.Parent.Units)
local Rebirth = require(script.Parent.Parent.Rebirth)
local Index = require(script.Parent.Parent.Index)
local TestConfig = require(script.Parent.TestConfig)
local OfflineEarnings = require(script.Parent.Parent.Parent.OfflineEarnings)

return function(): string
	local failures: { string } = {}
	local checks = 0
	local function check(ok: boolean, label: string)
		checks += 1
		if not ok then
			table.insert(failures, label)
		end
	end
	local function near(a: number, b: number, label: string)
		check(math.abs(a - b) < 1e-6, `{label}: expected {b}, got {a}`)
	end

	local cfg = TestConfig.new()
	local none: { [string]: boolean } = {}

	-- Units: slots fill first, then the backpack, then "full" -----------------------------------------------------
	local sim = TestConfig.sim()
	check(Units.slots(sim, cfg) == 3, "3 slots at rebirth 0")
	local u1, s1 = Units.add(sim, cfg, "a", "", 100)
	local u2 = Units.add(sim, cfg, "b", "", 100)
	local u3 = Units.add(sim, cfg, "c", "Gold", 100)
	check(u1 == "u1" and s1 == 1, "first unit -> slot 1, uid u1")
	check(sim.Units[u3 :: string].Slot == 3, "third unit -> slot 3")
	local u4, s4 = Units.add(sim, cfg, "a", "", 100)
	check(u4 ~= nil and s4 == 0, "no free slot -> backpack (slot 0)")
	Units.add(sim, cfg, "a", "", 100)
	local u6, why = Units.add(sim, cfg, "a", "", 100)
	check(u6 == nil and why == "full", "backpack cap 2 -> full")
	check(not Units.hasRoom(sim, cfg), "hasRoom false when slots and backpack are full")
	check((Units.add(sim, cfg, "nope", "", 1)) == nil, "unknown unit refused")
	check(sim.NextUid == 6, "uids never reused (5 added)")
	local placed, packed = Units.counts(sim)
	check(placed == 3 and packed == 2, "counts: 3 placed, 2 packed")

	-- Income: placed only, mutation x, (1 + rebirth + index) x pass
	near(Units.baseIncome(sim, cfg), 1 + 4 + 20 * 2, "base income = placed units x mutation (Gold x2)")
	near(Units.income(sim, cfg, none), 45, "no bonuses -> x1")
	near(Units.income(sim, cfg, { Double = true }), 90, "x2 pass multiplies the total")
	sim.Rebirths = 2
	near(Units.multiplier(sim, cfg, none), 2, "rebirth 2 x 0.5 = +1 -> x2")
	near(Units.multiplier(sim, cfg, { Double = true }), 4, "(1 + 1) x 2")
	sim.Rebirths = 0

	-- Place / swap / backpack
	local ok, reason = Units.place(sim, cfg, u4 :: string, 1)
	check(ok and sim.Units[u4 :: string].Slot == 1 and sim.Units[u1 :: string].Slot == 0, "placing into an occupied slot swaps")
	check(reason == nil, "no reason on success")
	check(not (Units.place(sim, cfg, u1 :: string, 9)), "slot beyond the unlocked count refused")
	check(not (Units.place(sim, cfg, u2 :: string, 0)), "backpack full -> can't pack another")
	check((Units.atSlot(sim, 3)) == u3, "atSlot finds the unit")
	check(Units.weakest(sim, cfg) == u4, "weakest placed unit (Alpha, income 1)")

	-- Sell value: explicit Sell, else Price x SellShare, x mutation
	check(Units.sellValue(cfg, sim.Units[u2 :: string]) == 30, "explicit Sell")
	check(Units.sellValue(cfg, sim.Units[u3 :: string]) == 400, "Price 400 x 0.5 x Gold 2")
	check(Units.remove(sim, u2 :: string) ~= nil and sim.Units[u2 :: string] == nil, "remove")
	check(Units.freeSlot(sim, cfg) == 2, "removed unit frees its slot")

	-- Items
	Units.addItem(sim, "seed", 3)
	Units.addItem(sim, "seed", 0.5)
	check(Units.itemCount(sim, "seed") == 3, "items stack; fractional adds ignored")
	check(not Units.removeItem(sim, "seed", 4), "can't remove more than owned")
	check(Units.removeItem(sim, "seed", 3) and sim.Items.seed == nil, "removing all clears the key")

	-- Bank cap (Pad mode): grows to BankCapSeconds of income, never shrinks an existing bank
	near(Units.bankAfter(0, 2, 10, cfg), 20, "bank grows")
	near(Units.bankAfter(100, 2, 10, cfg), 120, "cap = 60 s x 2 = 120")
	near(Units.bankAfter(150, 2, 10, cfg), 150, "a bank over the cap stays, never shrinks")

	-- Rebirth ------------------------------------------------------------------------------------------------------
	check(Rebirth.cost(0, cfg) == 1000 and Rebirth.cost(2, cfg) == 16000, "cost = 1000 x 4^r")
	check(Rebirth.slots(1, cfg) == 4 and Rebirth.slots(9, cfg) == 5, "slots +1 per rebirth, capped at Max")
	local rsim = TestConfig.sim()
	Units.add(rsim, cfg, "a", "", 1)
	Units.addItem(rsim, "seed", 2)
	local p = Rebirth.preview(rsim, 5000, cfg, 0, 1)
	check(p.CanAfford and not p.Ready and p.Missing[1] == "c", "affordable but missing a required unit -> not Ready")
	Units.add(rsim, cfg, "c", "", 1)
	p = Rebirth.preview(rsim, 5000, cfg, 0, 2)
	check(p.Ready and p.Next == 1 and p.Cost == 1000, "Ready with the required unit")
	near(p.MultNow, 2, "mult now = (1 + 0) x pass 2")
	near(p.MultAfter, 3, "mult after = (1 + 0.5) x 2")
	check(p.SlotsAfter == 4 and p.LockAfter == 70, "preview: +1 slot, lock 60 + 10")
	local loseText = table.concat(p.Lose, "|")
	check(string.find(loseText, "All Coins", 1, true) ~= nil and string.find(loseText, "pets", 1, true) == nil, "Lose lists the money")
	check(string.find(loseText, "Every pet on your Base", 1, true) ~= nil, "Lose lists the units (KeepUnits false)")
	check(string.find(table.concat(p.Keep, "|"), "Your Index", 1, true) ~= nil, "Keep lists the index")
	check(not Rebirth.preview(rsim, 999, cfg, 0, 1).CanAfford, "can't afford below cost")
	Index.discover(rsim, "a")
	Rebirth.apply(rsim, cfg)
	check(rsim.Rebirths == 1 and next(rsim.Units) == nil and next(rsim.Items) == nil and rsim.Bank == 0, "apply resets units, items, bank")
	check(rsim.Index.a == true, "apply keeps the index")
	rsim.Rebirths = 3
	check(not Rebirth.preview(rsim, 1e12, cfg, 0, 1).Ready, "Max rebirths reached -> not Ready")

	-- Index ----------------------------------------------------------------------------------------------------------
	local isim = TestConfig.sim()
	check(Index.discover(isim, "a") and not Index.discover(isim, "a"), "discover is new once")
	local found, total = Index.count(isim, cfg)
	check(found == 1 and total == 5, "count found/total over Config units")
	check(#Index.claimable(isim, cfg) == 0, "nothing claimable at 1")
	local goal = Index.nextGoal(isim, cfg)
	check(goal ~= nil and goal.Id == "Two", "next goal = Two")
	local m, notYet = Index.claim(isim, cfg, "Two")
	check(m == nil and notYet == "notYet", "can't claim early")
	Index.discover(isim, "b")
	local claimed = Index.claim(isim, cfg, "Two")
	check(claimed ~= nil and claimed.Money == 100, "claim returns the milestone (Money paid by the shell)")
	local _, again = Index.claim(isim, cfg, "Two")
	check(again == "claimed", "a milestone pays once")
	Index.discover(isim, "c")
	Index.discover(isim, "d")
	Index.claim(isim, cfg, "Four")
	near(Index.bonus(isim, cfg), 0.5, "claimed Mult milestones add to the income multiplier")
	isim.Index.removedUnit = true
	check((Index.count(isim, cfg)) == 4, "ids not in Config don't count")
	check(Index.nextGoal(isim, cfg) == nil, "no goal left")

	-- D37 (revised) offline: at most 4 h and at most half of the last session ------------------------------------------
	local offCfg: OfflineEarnings.Config = { Rate = 0.1, MaxSeconds = 4 * 3600, MinAwaySeconds = 120 }
	local half = cfg.Offline.SessionCap
	local day = 1000 + 86400
	check((OfflineEarnings.compute(1000, day, 10, offCfg, 600, half)) == 300, "10-min session -> 5 min counted -> 300")
	check((OfflineEarnings.compute(1000, day, 10, offCfg, 10 * 3600, half)) == 14400, "long session keeps the 4 h cap")
	check((OfflineEarnings.compute(1000, day, 10, offCfg)) == 14400, "no session passed -> legacy D37 (4 h)")
	-- D37 session cap, Casual vs Grinder: offline income per second PLAYED is never higher for the shorter session.
	local casual = (OfflineEarnings.compute(1000, day, 10, offCfg, 600, half)) / 600
	local grinder = (OfflineEarnings.compute(1000, day, 10, offCfg, 3 * 3600, half)) / (3 * 3600)
	check(casual <= grinder + 1e-9, "D37: offline per played second, casual <= grinder")
	check(math.abs(casual - 10 * 0.1 * 0.5) < 1e-9, "offline never pays more than 5% of the last session's income")

	if #failures > 0 then
		error(`SimEconomy.spec failed ({#failures}/{checks}):\n` .. table.concat(failures, "\n"))
	end
	return `SimEconomy.spec passed ({checks} checks)`
end
