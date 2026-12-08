--!strict
-- SimWorld.spec: Rng (deterministic hash, luck only on rare entries, odds = roll table), Restock (global clock, same
-- stock everywhere, per-player counts reset per cycle), Conveyor (seeded stream, belt window), Steal (lock + the
-- theft ladder + carry), Plots and Geometry. Studio: require(ReplicatedStorage.Shared.SimKit.Tests["SimWorld.spec"])()
local Rng = require(script.Parent.Parent.Rng)
local Restock = require(script.Parent.Parent.Restock)
local Conveyor = require(script.Parent.Parent.Conveyor)
local Steal = require(script.Parent.Parent.Steal)
local Plots = require(script.Parent.Parent.Plots)
local Geometry = require(script.Parent.Parent.Geometry)
local TestConfig = require(script.Parent.TestConfig)

return function(): string
	local failures: { string } = {}
	local checks = 0
	local function check(ok: boolean, label: string)
		checks += 1
		if not ok then
			table.insert(failures, label)
		end
	end

	local cfg = TestConfig.new()

	-- Rng ------------------------------------------------------------------------------------------------------------
	check(Rng.hash(1, 2, 3) == Rng.hash(1, 2, 3), "hash is deterministic")
	check(Rng.hash(1, 2, 3) ~= Rng.hash(1, 2, 4) and Rng.hash(1, 2, 3) ~= Rng.hash(2, 2, 3), "hash depends on every input")
	local lo, hi, sum, buckets = 1, 0, 0, { 0, 0, 0, 0 }
	for i = 1, 4000 do
		local r = Rng.unit(42, i)
		lo, hi, sum = math.min(lo, r), math.max(hi, r), sum + r
		buckets[math.floor(r * 4) + 1] += 1
	end
	check(lo >= 0 and hi < 1, "unit in [0, 1)")
	check(math.abs(sum / 4000 - 0.5) < 0.03, "unit mean ~0.5")
	check(buckets[1] > 850 and buckets[4] > 850, "unit roughly uniform (quarters)")
	check(Rng.fromString("job-1") == Rng.fromString("job-1") and Rng.fromString("job-1") ~= Rng.fromString("job-2"), "fromString stable")
	local entries = { { id = "common", weight = 99 }, { id = "rare", weight = 1 } }
	local boosted = Rng.weights(entries, 2, 0.01)
	check(boosted[1].weight == 99 and boosted[2].weight == 2, "luck x2 only on entries with base chance <= 1%")
	check(Rng.weights(entries, 1, 0.01)[2].weight == 1, "luck 1 changes nothing")
	local pct = Rng.percents(boosted)
	check(math.abs(pct.common + pct.rare - 100) < 1e-9, "percents sum to 100")
	check(Rng.pick(entries, 0) == "common" and Rng.pick(entries, 0.995) == "rare" and Rng.pick({}, 0.5) == nil, "pick")

	-- Restock --------------------------------------------------------------------------------------------------------
	local shop = cfg.Shop
	check(Restock.cycle(1_700_000_299, 300) == Restock.cycle(1_700_000_100, 300), "same 5-min window -> same cycle")
	check(Restock.endsAt(1_700_000_100, 300) == (Restock.cycle(1_700_000_100, 300) + 1) * 300, "endsAt = next boundary")
	local c = Restock.cycle(1_700_000_100, 300)
	local a1, a2 = Restock.stock(shop, c), Restock.stock(shop, c)
	check(a1.always == a2.always and a1.half == a2.half, "every server computes the same stock")
	local alwaysOk, neverSeen, halfSeen = true, true, 0
	for k = 1, 400 do
		local st = Restock.stock(shop, c + k)
		local n = st.always
		alwaysOk = alwaysOk and n ~= nil and n >= 2 and n <= 4
		neverSeen = neverSeen and st.never == nil
		if st.half then
			halfSeen += 1
		end
	end
	check(alwaysOk, "Chance 1 item always in stock, Min..Max")
	check(neverSeen, "Chance 0 item never in stock")
	check(halfSeen > 150 and halfSeen < 250, `Chance 0.5 item in ~half the cycles ({halfSeen}/400)`)
	local sim = TestConfig.sim()
	local stock = Restock.stock(shop, c).always
	check(Restock.left(sim, shop, c, "always") == stock, "nothing bought -> full stock left")
	Restock.record(sim, c, "always")
	check(Restock.left(sim, shop, c, "always") == stock - 1, "per-player count")
	check(Restock.left(sim, shop, c + 1, "always") == Restock.stock(shop, c + 1).always, "a new cycle restocks everyone")
	Restock.record(sim, c + 1, "always")
	check(sim.Shop.Cycle == c + 1 and sim.Shop.Bought.always == 1, "recording in a new cycle resets the counts")
	check(Restock.item(shop, "half") ~= nil and Restock.item(shop, "nope") == nil, "item lookup")
	local odds = Restock.odds(shop)
	check(#odds == 3 and odds[1].Percent == 100 and odds[2].Percent == 50 and odds[3].Percent == 0, "odds view = Chance x 100")

	-- Conveyor -------------------------------------------------------------------------------------------------------
	local ce = Conveyor.entries(cfg)
	check(#ce == 4 and ce[1].id == "a" and ce[4].id == "d", "entries: priced + weighted units, sorted by id (z excluded)")
	local u1, m1 = Conveyor.roll(cfg, 9, 1234, 1)
	local u2, m2 = Conveyor.roll(cfg, 9, 1234, 1)
	check(u1 ~= nil and u1 == u2 and m1 == m2, "same seed + index -> same unit and mutation")
	local count: { [string]: number } = {}
	local muts = 0
	for k = 1, 3000 do
		local u, m = Conveyor.roll(cfg, 9, k, 1)
		count[u :: string] = (count[u :: string] or 0) + 1
		if m ~= "" then
			muts += 1
		end
	end
	check((count.a or 0) > 1600 and (count.a or 0) < 2000, `weights respected: a ~60% ({count.a})`)
	check((count.d or 0) < 40, "rare stays rare")
	check(muts > 230 and muts < 430, `mutation ~11% ({muts}/3000)`)
	local luckyOdds, plainOdds = Conveyor.odds(cfg, 2), Conveyor.odds(cfg, 1)
	check(luckyOdds.d > plainOdds.d and luckyOdds.a < plainOdds.a, "luck raises the rare share in the odds view")
	check(Conveyor.mutation(cfg, 0.005) == "Rainbow" and Conveyor.mutation(cfg, 0.05) == "Gold" and Conveyor.mutation(cfg, 0.5) == "", "mutation ladder rarest first")
	local now = 1000
	local act = Conveyor.active(now, 2, 10, 4)
	check(#act == 4 and act[4] == 500 and act[1] == 497, "belt holds the newest MaxOnBelt spawns")
	local act2 = Conveyor.active(now, 2, 3, 10)
	check(#act2 == 2, "walk 3 s with spawns every 2 s -> 2 on the belt")
	check(Conveyor.progress(500, 1001, 2, 10) == 0.1, "progress = time walked / WalkSeconds")

	-- Steal ------------------------------------------------------------------------------------------------------------
	local S = cfg.Steal
	check(Steal.lockSeconds(2, S) == 80 and Steal.lockSeconds(0, S, 45) == 45, "lock 60 + 10/rebirth, tunable base")
	check(Steal.isLocked(110, 100) and not Steal.isLocked(100, 100) and Steal.lockLeft(110, 100) == 10, "lock window")
	local function attempt(over: { [string]: any }): (boolean, string?)
		local a: Steal.Attempt = {
			enabled = true, hasPlot = true, ownPlot = false, hasUnit = true, carrying = false, cooldownUntil = 0,
			lockedUntil = 0, distance = 5, roomAtHome = true, now = 100,
		}
		for k, v in over do
			(a :: any)[k] = v
		end
		return Steal.check(a, S)
	end
	check((attempt({})), "unlocked, close, room -> ok")
	local _, r1 = attempt({ enabled = false })
	local _, r2 = attempt({ ownPlot = true })
	local _, r3 = attempt({ lockedUntil = 150 })
	local _, r4 = attempt({ distance = 11 })
	local _, r5 = attempt({ carrying = true })
	local _, r6 = attempt({ cooldownUntil = 101 })
	local _, r7 = attempt({ roomAtHome = false })
	local _, r8 = attempt({ hasUnit = false })
	local _, r9 = attempt({ hasPlot = false })
	check(r1 == "disabled" and r2 == "own" and r3 == "locked" and r4 == "far", "ladder: disabled / own / locked / far")
	check(r5 == "carrying" and r6 == "cooldown" and r7 == "full" and r8 == "empty" and r9 == "noPlot", "ladder: carrying / cooldown / full / empty / noPlot")
	local carry = Steal.start(7, 8, 2, { Id = "c", Slot = 3, Mut = "", At = 1 }, 100, S)
	check(carry.RecoverUntil == 110 and carry.ExpiresAt == 140 and carry.Unit.Slot == 3, "carry windows")
	check((Steal.canTag(carry, 8, 105, 5, S)), "owner tags in time and close")
	local _, t1 = Steal.canTag(carry, 9, 105, 5, S)
	local _, t2 = Steal.canTag(carry, 8, 111, 5, S)
	local _, t3 = Steal.canTag(carry, 8, 105, 9, S)
	check(t1 == "notOwner" and t2 == "late" and t3 == "far", "tag refusals")
	check(Steal.expired(carry, 140) and not Steal.expired(carry, 139), "carry expires at CarrySeconds")
	check(Steal.delivered(15, S) and not Steal.delivered(16, S), "delivery within ClaimDistance")

	-- Plots + Geometry ---------------------------------------------------------------------------------------------------
	check(Plots.pick({ 3, 1, 2 }, { [1] = 99 }) == 2, "lowest free plot id")
	check(Plots.pick({ 1 }, { [1] = 99 }) == nil, "no free plot -> nil")
	check(Plots.slotName("Slot_", 7) == "Slot_07" and Plots.slotOf("Slot_", "Slot_07") == 7, "slot names")
	check(Plots.slotOf("Slot_", "Slot_x") == nil and Plots.slotOf("Slot_", "Base") == nil, "non-slot names")
	local path = { { X = 0, Y = 0, Z = 0 }, { X = 10, Y = 0, Z = 0 }, { X = 10, Y = 0, Z = 10 } }
	local x, _, z, seg = Geometry.along(path, 0.75)
	check(x == 10 and z == 5 and seg == 2, "along: 75% of a 20-stud path")
	local x0 = Geometry.along(path, 0)
	check(x0 == 0, "along: start")
	check(Geometry.distance({ X = 0, Y = 0, Z = 0 }, { X = 3, Y = 4, Z = 0 }) == 5, "distance")
	check(Geometry.flat({ X = 0, Y = 50, Z = 0 }, { X = 3, Y = 0, Z = 4 }) == 5, "flat distance ignores height")

	if #failures > 0 then
		error(`SimWorld.spec failed ({#failures}/{checks}):\n` .. table.concat(failures, "\n"))
	end
	return `SimWorld.spec passed ({checks} checks)`
end
