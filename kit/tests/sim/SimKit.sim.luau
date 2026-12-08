--!strict
-- sim/SimKit.sim: boots the REAL SimKit services (after tests/sim/Server.sim booted the kit services, live server) on a
-- fake SimKit place (tests/sim/SimHarness) with the kit's example Config/SimKit, and plays one collector session:
-- plot + free starter unit, income banking + collect pad distance, conveyor buy, restock stock buy, an odds roll,
-- delta replication of the Sim key, index milestones, rebirth (preview -> apply), offline earnings with the D37
-- half-session cap, and plot release. kit-data: a game replaces Config/SimKit (its own match spec covers it).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Engine = require("../stubs/Engine")
local ProfileStoreStub = require("../stubs/ProfileStore")
local Harness = require("./SimHarness")
local T = require(script.Parent.Parent.T)
local Config = require(ReplicatedStorage.Shared.Config.SimKit)
local DataConfig = require(ReplicatedStorage.Shared.Config.Data)
local Restock = require(ReplicatedStorage.Shared.SimKit.Restock)

type Any = any

return function(t: T.Context)
	local errorsBefore = #Engine.errors
	ProfileStoreStub.loadDelay = 0
	ProfileStoreStub.saveDelay = 0
	ProfileStoreStub.saveFails = false
	Harness.world(4)
	local S = Harness.boot(false)
	local Plot, Unit, Shop, Belt, Progress = S.PlotService, S.UnitService, S.ShopService, S.ConveyorService, S.ProgressService
	local DataService, Economy = S.DataService, S.EconomyService

	Engine.run(function()
		-- Join: plot 1, the free starter unit, HUD attributes --------------------------------------------------------
		local ava: Any = Harness.join(201, "Ava", 100, -20)
		task.wait(1)
		local plot = Plot.Get(ava)
		t.ok(plot ~= nil and plot.Id == 1, "first player gets plot 1")
		t.eq(plot.Model:GetAttribute("OwnerUserId"), 201, "plot owner attribute")
		local sim = DataService.Get(ava).Sim
		local starter = sim.Units.u1
		t.ok(starter ~= nil and starter.Id == Config.StartUnits[1] and starter.Slot == 1, "free starter unit placed in slot 1")
		t.eq(sim.Index[Config.StartUnits[1]], true, "starter unit is in the index")
		t.eq(ava:GetAttribute("SimIncome"), Config.Units[Config.StartUnits[1]].Income, "SimIncome attribute for the HUD")
		t.eq(#plot.Units:GetChildren(), 1, "one unit model cloned from the authored template")

		-- Income banks; collecting needs the pad ----------------------------------------------------------------------
		task.wait(5)
		t.ok(sim.Bank >= 4, "income banked on the plot")
		Harness.move(ava, 500, 500)
		Engine.clientFire(ava, "SimCollectIncome")
		t.eq(Economy.GetMoney(ava), 0, "too far from the CollectPad: nothing")
		Harness.moveTo(ava, plot.CollectPad)
		Engine.clientFire(ava, "SimCollectIncome")
		t.ok(Economy.GetMoney(ava) >= 4 and sim.Bank < 1, "collected on the pad")
		t.ok(table.find(DataService.Get(ava).FunnelSteps, 4) ~= nil, "first collect = First Payoff (funnel 4)")

		-- Delta replication: a Sim change sends paths, not the whole key -------------------------------------------------
		task.wait(1)
		local batches = Engine.sentTo(ava, "DataChanged")
		local sawSimPath = false
		for _, args in batches do
			for _, change in args[1] do
				if change.p[1] == "Sim" and #change.p >= 2 then
					sawSimPath = true
				end
			end
		end
		t.ok(sawSimPath, "Sim changes replicate as paths (Bible 56a)")

		-- Conveyor buy -------------------------------------------------------------------------------------------------------
		Economy.AddMoney(ava, 100000, "Admin")
		local beltNow = Belt.Belt()
		local k, entry = next(beltNow)
		t.ok(k ~= nil, "the conveyor has units on it")
		if k ~= nil then
			local conveyor: Any = workspace:FindFirstChild("Conveyor")
			local model = conveyor.Belt:FindFirstChild("Belt" .. k)
			t.ok(model ~= nil and model:GetAttribute("UnitId") == entry.unitId, "belt unit cloned from its template")
			Engine.clientFire(ava, "SimBuyUnit", k)
			t.eq(Belt.Belt()[k] ~= nil, true, "too far from the belt unit: not sold")
			Harness.moveTo(ava, model)
			local before = Economy.GetMoney(ava)
			Engine.clientFire(ava, "SimBuyUnit", k)
			t.eq(Belt.Belt()[k], nil, "bought: off the belt")
			t.eq(before - Economy.GetMoney(ava), entry.price, "paid the belt price")
			t.eq(sim.Stats.Bought, 1, "purchase counted")
		end

		-- Restock shop (global clock) + an odds roll -----------------------------------------------------------------------
		local cycle = Restock.cycle(workspace:GetServerTimeNow(), Config.Shop.PeriodSeconds)
		local stock = Restock.stock(Config.Shop, cycle)
		t.ok((stock.seed or 0) >= 3, "Chance 1 item always stocked")
		Engine.clientFire(ava, "SimBuyStock", "seed")
		t.eq(sim.Items.seed, 1, "stock buy grants the item")
		t.eq(Restock.left(sim, Config.Shop, cycle, "seed"), stock.seed - 1, "per-player stock counted")
		local unitsBefore = 0
		for _ in sim.Units do
			unitsBefore += 1
		end
		Engine.clientFire(ava, "SimRollUnit", "Basic")
		local unitsAfter = 0
		for _ in sim.Units do
			unitsAfter += 1
		end
		t.eq(unitsAfter, unitsBefore + 1, "a roll adds one unit")
		t.eq(#Engine.sentTo(ava, "SimRolled"), 1, "roll result sent for the reveal")
		t.eq(Shop.RollEntries("Basic", 1)[1].weight, Config.Rolls.Basic.Odds[1].Weight, "roll table = the Odds view table")

		-- Index milestone -----------------------------------------------------------------------------------------------------
		local found = 0
		for _ in sim.Index do
			found += 1
		end
		local first = Config.Index.Milestones[1]
		if found >= first.Count then
			local money0 = Economy.GetMoney(ava)
			Engine.clientFire(ava, "SimClaimMilestone", first.Id)
			t.eq(sim.Milestones[first.Id], true, "reached milestone claimed")
			t.eq(Economy.GetMoney(ava) - money0, first.Money, "milestone money paid once")
			Engine.clientFire(ava, "SimClaimMilestone", first.Id)
			t.eq(Economy.GetMoney(ava) - money0, first.Money, "claiming again pays nothing")
		end

		-- Rebirth: the preview says Ready, then units/money reset, index stays --------------------------------------------
		Economy.AddMoney(ava, Config.Rebirth.Base * 2, "Admin")
		local preview = Progress.Preview(ava)
		t.ok(preview.Ready, "rebirth ready with the money")
		Engine.clientFire(ava, "SimRebirth")
		t.eq(sim.Rebirths, 1, "rebirth counted")
		t.eq(next(sim.Units), nil, "units reset")
		t.eq(Economy.GetMoney(ava), 0, "money reset (spent through EconomyService)")
		t.ok(sim.Index[Config.StartUnits[1]] == true, "index kept")
		t.eq(#plot.Units:GetChildren(), 0, "unit models removed")

		-- Leave + rejoin later: offline earnings with the D37 half-session cap -------------------------------------------------
		Unit.Give(ava, "aurora", "", "Admin")
		local income = Unit.Income(ava)
		task.wait(60)
		Engine.removePlayer(ava)
		task.wait(1)
		t.eq(plot.Model:GetAttribute("OwnerUserId"), nil, "plot released on leave")
		local saved = ProfileStoreStub.saved[DataConfig.StoreName]["Player_201"]
		t.ok(saved.Sim.Rebirths == 1 and saved.LastSessionSeconds >= 60, "Sim + session length saved")
		Engine.wallOffset += 86400 -- a day away
		local back: Any = Harness.join(201, "Ava", 100, -20)
		task.wait(1)
		local offline = Engine.sentTo(back, "SimOffline")
		t.eq(#offline, 1, "offline card sent once")
		local counted = offline[1] and offline[1][2] or 0
		t.ok(counted <= saved.LastSessionSeconds * Config.Offline.SessionCap + 1, "D37: at most half the last session counted")
		t.ok(offline[1] and offline[1][1] <= math.floor(counted * income * 0.1) + 1, "10% of income over the counted time")
		t.eq(next(DataService.Get(back).Sim.Units) ~= nil, true, "a returning profile gets no second starter unit")
		Engine.removePlayer(back)
		task.wait(1)
	end, 900)

	local newErrors = { table.unpack(Engine.errors, errorsBefore + 1) }
	t.eq(#newErrors, 0, "no errors in any server thread: " .. table.concat(newErrors, " | "))
	local failed = Harness.handlerFailures()
	t.eq(#failed, 0, "no remote handler failed: " .. table.concat(failed, " | "))
end
