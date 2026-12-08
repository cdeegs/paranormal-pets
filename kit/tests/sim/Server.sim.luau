--!strict
-- sim/Server.sim: boots the REAL server services (ORDER as in Main.server) on the fake engine in tests/stubs, as a
-- LIVE server (RunService:IsStudio() = false), and plays scenarios through them: join + snapshot + funnel, the money
-- path, delta replication (one DataChanged batch per frame with changed paths only), the remote ladder (bad args,
-- extra args, rate limit, wrong-direction fire, kick), idempotent ProcessReceipt (PurchaseGranted only after a
-- confirmed save, retries never grant twice, one-time products, unsaved receipts pruned on leave), failed loads, a
-- leave during the profile load (no per-player state left), passes, flags and admin gating. Standalone only (needs tests/stubs/Engine); not installed in Studio.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local MarketplaceService = game:GetService("MarketplaceService")

local Engine = require("../stubs/Engine")
local ProfileStoreStub = require("../stubs/ProfileStore")
local T = require(script.Parent.Parent.T)
local Boot = require(ReplicatedStorage.Shared.Boot)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Products = require(ReplicatedStorage.Shared.Config.Products)
local DataConfig = require(ReplicatedStorage.Shared.Config.Data)
local NetConfig = require(ReplicatedStorage.Shared.Config.Net)

type Any = any

local function hasWarning(fragment: string): boolean
	for _, line in Engine.warnings do
		if string.find(line, fragment, 1, true) then
			return true
		end
	end
	return false
end

-- The changed paths in one DataChanged batch, as "A.B.C" -> value.
local function batchPaths(batch: Any): { [string]: Any }
	local out: { [string]: Any } = {}
	for _, change in batch do
		local parts = {}
		for _, k in change.p do
			table.insert(parts, tostring(k))
		end
		out[table.concat(parts, ".")] = if change.v == nil then "<deleted>" else change.v
	end
	return out
end

local function analyticsCalls(method: string): { Any }
	local out = {}
	for _, call in Engine.analytics do
		if call.method == method then
			table.insert(out, call.args)
		end
	end
	return out
end

return function(t: T.Context)
	local errorsBefore = #Engine.errors
	Engine.studio = false -- a live server: Id-0 products are never free, Mock stores are refused, analytics really sent

	-- Edit time: a half-authored place (one remote with the wrong class, one correct, one unknown), then the real
	-- builder: it must replace the wrong one, keep the right one, create the rest, and leave the unknown one listed.
	local pre = Instance.new("Folder")
	pre.Name = "Remotes"
	pre.Parent = ReplicatedStorage
	Instance.new("RemoteFunction", pre).Name = "Notify"
	Instance.new("RemoteEvent", pre).Name = "DataChanged"
	Instance.new("RemoteEvent", pre).Name = "Legacy"
	local summary: string = require("../../tools/build_remotes")
	t.ok(string.find(summary, "1 replaced, 1 kept", 1, true) ~= nil, "builder replaced the wrong class, kept the right one: " .. summary)
	t.ok(string.find(summary, "Legacy", 1, true) ~= nil, "builder lists remotes that are not in the registry")
	local folder = ReplicatedStorage:FindFirstChild("Remotes") :: Instance
	t.eq(folder, pre, "builder reuses the authored folder (idempotent, no duplicates)")
	t.eq((folder:FindFirstChild("Notify") :: Instance).ClassName, "RemoteEvent", "Notify fixed to RemoteEvent")
	local firstCount = #folder:GetChildren()

	-- Dashboard ids for the sim (Config tables are plain data).
	Products.Items.Coins500.Id = 1001
	Products.Items.StarterPack.Id = 1005
	Products.Passes.VIP.Id = 2001
	Products.Passes.DoubleCoins.Id = 2002
	Engine.ownedPasses[101] = { [2001] = true }
	-- A running 3-arm tutorial test (kit example, off in the shipped Config).
	local VariantsConfig = require(ReplicatedStorage.Shared.Config.Variants)
	VariantsConfig.Tests.TutorialStyle.Status = "running"

	-- Boot exactly like Main.server.
	Net.Server.boot()
	local entries: { Boot.Entry } = {
		{ name = "FlagService", module = require(ServerScriptService.Services.FlagService) },
		{ name = "SoftShutdown", module = require(ServerScriptService.Services.SoftShutdown) },
		{ name = "DataService", module = require(ServerScriptService.Services.DataService) },
		{ name = "AnalyticsService", module = require(ServerScriptService.Services.AnalyticsService) },
		{ name = "EconomyService", module = require(ServerScriptService.Services.EconomyService) },
		{ name = "PurchaseService", module = require(ServerScriptService.Services.PurchaseService) },
		{ name = "PassService", module = require(ServerScriptService.Services.PassService) },
		{ name = "AdminService", module = require(ServerScriptService.Services.AdminService) },
		{ name = "LiveGuard", module = require(ServerScriptService.Services.LiveGuard) },
	}
	local names: { string } = {}
	for _, entry in entries do
		table.insert(names, entry.name)
	end
	local missing, unlisted = Boot.plan(names, Boot.listModules(ServerScriptService:FindFirstChild("Services") :: Instance))
	t.eq(#missing, 0, "every ORDER entry has a module")
	t.eq(#unlisted, 0, "no service left out of ORDER (folders like TableKit/Modes are not boot candidates): " .. table.concat(unlisted, ", "))
	local bootLog: { string } = {}
	local failures = Boot.phases(entries, { "Init", "Start" }, function(line: string)
		table.insert(bootLog, line)
	end)
	t.eq(#failures, 0, "every service Inits and Starts on a live server: " .. table.concat(failures, " | "))

	local DataService = entries[3].module
	local EconomyService = entries[5].module
	local FlagService = entries[1].module
	local PassService = entries[7].module
	local PurchaseService = entries[6].module

	t.eq(#folder:GetChildren(), firstCount, "boot never creates remotes at runtime")
	t.ok(hasWarning("Remotes.Legacy is not in Shared/Net/Remotes"), "Net.Server.boot warns about unregistered remotes")

	Engine.run(function()
		-- Join -------------------------------------------------------------------------------------------------
		local ana: Any = Engine.addPlayer(101, "Ana")
		task.wait(2)
		t.ok(DataService.IsLoaded(ana), "profile loaded on join")
		t.eq(#Engine.sentTo(ana, "DataSnapshot"), 1, "one DataSnapshot")
		local snapshot = Engine.sentTo(ana, "DataSnapshot")[1][1]
		t.ok(snapshot.Money == 0 and snapshot.Receipts == nil, "snapshot has replicated keys only (no Receipts)")
		t.eq(ana:GetAttribute("Pass_VIP"), true, "owned pass found on join")
		t.eq(ana:GetAttribute("Pass_DoubleCoins"), nil, "unowned pass stays off")
		t.eq(ana:GetAttribute("Returning"), false, "first join is not a returning player")
		t.eq(ana:GetAttribute("PaidRandomRestricted"), false, "PaidRandomRestricted mirrored for client shops")
		local onboarding = analyticsCalls("LogOnboardingFunnelStepEvent")
		t.ok(#onboarding == 1 and onboarding[1][2] == 1, "funnel step 1 sent to Roblox (live, budgeted)")
		local tag = onboarding[1] and onboarding[1][4] and onboarding[1][4].CustomField03
		t.ok(type(tag) == "string" and string.find(tag, "^TutorialStyle:") ~= nil, "step 1 carries the variant tag in CustomField03")
		t.eq(ana:GetAttribute("Variant_TutorialStyle"), string.sub(tag or "", 15), "client attribute = the tagged arm")
		local exposures = analyticsCalls("LogCustomEvent")
		t.ok(#exposures == 1 and exposures[1][2] == "VariantExposure" and exposures[1][4].CustomField03 == tag, "one exposure event with the tag")

		-- Money path -------------------------------------------------------------------------------------------
		local batchesBefore = #Engine.sentTo(ana, "DataChanged")
		t.eq(EconomyService.AddMoney(ana, 100.7, "RoundWin"), 100, "AddMoney floors and returns the amount added")
		t.eq(EconomyService.GetMoney(ana), 100, "GetMoney")
		t.eq(EconomyService.AddMoney(ana, 0 / 0, "RoundWin"), 0, "NaN refused")
		t.eq(EconomyService.AddMoney(ana, -50, "RoundWin"), 0, "negative refused")
		t.eq(EconomyService.AddMoney(ana, 5, ""), 0, "a reason is required")
		t.ok(EconomyService.SpendMoney(ana, 30, "Shop:Sword"), "SpendMoney ok")
		t.ok(not EconomyService.SpendMoney(ana, 1000, "Shop:Castle"), "can't overspend")
		t.eq(EconomyService.GetMoney(ana), 70, "balance after spend")
		t.eq(#Engine.sentTo(ana, "DataChanged"), batchesBefore, "nothing sent mid-frame (Replicate only marks keys dirty)")
		task.wait(0.1) -- one Heartbeat flush
		local changes = Engine.sentTo(ana, "DataChanged")
		t.eq(#changes, batchesBefore + 1, "every money change of that frame arrives as ONE DataChanged batch")
		local paths = batchPaths(changes[#changes][1])
		t.eq(paths.Money, 70, "the batch carries the final Money (path {\"Money\"})")
		t.eq(paths.LifetimeMoney, 100, "and LifetimeMoney")
		local count = 0
		for _ in paths do
			count += 1
		end
		t.eq(count, 2, "only changed paths: no Receipts, no unchanged keys")
		local statsBatches = #Engine.sentTo(ana, "DataChanged")
		local playBefore = DataService.Get(ana).Stats.PlaySeconds
		DataService.Get(ana).Stats.PlaySeconds += 5
		DataService.Replicate(ana, "Stats")
		DataService.Replicate(ana, "Receipts")
		t.ok(hasWarning("Receipts is not in Config/Data.ReplicatedKeys"), "a non-replicated key warns and is never sent")
		task.wait(0.1)
		local statsChanges = Engine.sentTo(ana, "DataChanged")
		local statsPaths: { [string]: Any } = if #statsChanges == statsBatches + 1 then batchPaths(statsChanges[#statsChanges][1]) else {}
		t.ok(statsPaths["Stats.PlaySeconds"] == playBefore + 5 and statsPaths.Stats == nil, "a nested change sends its path, not the whole key")
		DataService.Replicate(ana, "Settings")
		task.wait(0.1)
		t.eq(#Engine.sentTo(ana, "DataChanged"), statsBatches + 1, "a dirty key with no real change sends nothing")
		task.wait(31)
		local economy = analyticsCalls("LogEconomyEvent")
		local sawSource, sawSink = false, false
		for _, args in economy do
			if args[3] == "Coins" and args[4] == 100 and args[6] == "Gameplay" and args[7] == "RoundWin" then
				sawSource = true
			elseif args[4] == 30 and args[6] == "Shop" and args[7] == "Sword" then
				sawSink = true
			end
		end
		t.ok(sawSource and sawSink, "economy source + sink summed and flushed with type/SKU from the reason")

		-- Remote ladder ----------------------------------------------------------------------------------------
		Engine.clientFire(ana, "RequestPurchase", "FreeRobux")
		t.ok(hasWarning("RequestPurchase: arg #1"), "unknown product key -> violation")
		Engine.clientFire(ana, "RequestPurchase", "Coins500", "junk")
		t.ok(hasWarning("RequestPurchase: 2 args"), "extra argument -> violation")
		Engine.clientFire(ana, "DataChanged", "Money", 1e9)
		t.ok(hasWarning("fired server->client remote DataChanged"), "client firing a server->client remote -> violation")
		task.wait(5)
		local before = #Engine.prompts
		Engine.clientFire(ana, "RequestPurchase", "Coins500")
		t.eq(#Engine.prompts, before + 1, "valid request -> Robux prompt for Id 1001")
		t.eq(Engine.prompts[#Engine.prompts].id, 1001, "prompted the dashboard id")
		local notifiesBefore = #Engine.sentTo(ana, "Notify")
		for _ = 1, 10 do
			Engine.clientFire(ana, "RequestPurchase", "Coins1200") -- Id 0 on a live server
		end
		local soon = #Engine.sentTo(ana, "Notify") - notifiesBefore
		t.eq(soon, 3, "burst 4 (one token spent above): only 3 of 10 spam requests reach the handler")
		t.ok(hasWarning("rate limit RequestPurchase"), "rate limit counted as a violation")
		t.eq(Engine.prompts[#Engine.prompts].id, 1001, "an Id-0 product is never prompted live")

		-- Kick after too many violations (fresh player).
		local spammer: Any = Engine.addPlayer(102, "Spam")
		task.wait(1)
		for _ = 1, NetConfig.KickAfter do
			Engine.clientFire(spammer, "ReportStep", "not a number") -- one token per second: each is a bad-arg violation
			task.wait(1.01)
		end
		t.eq(Engine.kicks[102], NetConfig.KickMessage, "kicked after Config/Net.KickAfter violations")

		-- ProcessReceipt ---------------------------------------------------------------------------------------
		ProfileStoreStub.saveDelay = 2
		local decision: Any = nil
		local granted0 = #Engine.sentTo(ana, "PurchaseGranted")
		task.spawn(function()
			decision = MarketplaceService.ProcessReceipt({ PlayerId = 101, ProductId = 1001, PurchaseId = "r1", CurrencySpent = 49 })
		end)
		task.wait(1)
		t.eq(EconomyService.GetMoney(ana), 570, "granted in memory first")
		t.eq(decision, nil, "no answer before the save lands")
		t.eq(#Engine.sentTo(ana, "PurchaseGranted"), granted0, "client NOT told before the save is confirmed")
		task.wait(2)
		t.eq(decision, Enum.ProductPurchaseDecision.PurchaseGranted, "PurchaseGranted after the confirmed save")
		local grantedMsgs = Engine.sentTo(ana, "PurchaseGranted")
		t.eq(#grantedMsgs, granted0 + 1, "client told once, after the save")
		t.ok(grantedMsgs[#grantedMsgs][1] == "Coins500", "with the product key")
		local saved = ProfileStoreStub.saved[DataConfig.StoreName]["Player_101"]
		t.ok(saved and table.find(saved.Receipts, "r1") ~= nil, "the SAVED profile holds the PurchaseId")
		local retry = MarketplaceService.ProcessReceipt({ PlayerId = 101, ProductId = 1001, PurchaseId = "r1", CurrencySpent = 49 })
		t.eq(retry, Enum.ProductPurchaseDecision.PurchaseGranted, "a retry of a saved receipt answers Granted")
		t.eq(EconomyService.GetMoney(ana), 570, "and never grants twice")

		-- Save failure: answer NotProcessedYet, then the retry confirms without granting again.
		ProfileStoreStub.saveDelay = 0.5
		ProfileStoreStub.saveFails = true
		local failed = MarketplaceService.ProcessReceipt({ PlayerId = 101, ProductId = 1001, PurchaseId = "r2", CurrencySpent = 49 })
		t.eq(failed, Enum.ProductPurchaseDecision.NotProcessedYet, "unconfirmed save -> NotProcessedYet")
		t.eq(EconomyService.GetMoney(ana), 1070, "granted once in memory")
		t.eq(#Engine.sentTo(ana, "PurchaseGranted"), granted0 + 1, "client not told while unconfirmed")
		ProfileStoreStub.saveFails = false
		local confirmed = MarketplaceService.ProcessReceipt({ PlayerId = 101, ProductId = 1001, PurchaseId = "r2", CurrencySpent = 49 })
		t.eq(confirmed, Enum.ProductPurchaseDecision.PurchaseGranted, "retry confirms the save")
		t.eq(EconomyService.GetMoney(ana), 1070, "retry did not grant again")
		t.eq(#Engine.sentTo(ana, "PurchaseGranted"), granted0 + 2, "client told after the late confirmation")

		t.eq(MarketplaceService.ProcessReceipt({ PlayerId = 101, ProductId = 9999, PurchaseId = "r3", CurrencySpent = 5 }), Enum.ProductPurchaseDecision.NotProcessedYet, "unknown product id left unprocessed")
		t.eq(MarketplaceService.ProcessReceipt({ PlayerId = 999, ProductId = 1001, PurchaseId = "r4", CurrencySpent = 5 }), Enum.ProductPurchaseDecision.NotProcessedYet, "buyer not in this server: retried on a later join")

		-- One-time product.
		local starter = MarketplaceService.ProcessReceipt({ PlayerId = 101, ProductId = 1005, PurchaseId = "r5", CurrencySpent = 99 })
		t.eq(starter, Enum.ProductPurchaseDecision.PurchaseGranted, "starter pack granted")
		t.eq(EconomyService.GetMoney(ana), 3570, "starter pack coins")
		t.eq(DataService.Get(ana).OneTime.StarterPack, true, "marked owned")
		local twice = MarketplaceService.ProcessReceipt({ PlayerId = 101, ProductId = 1005, PurchaseId = "r6", CurrencySpent = 99 })
		t.eq(twice, Enum.ProductPurchaseDecision.PurchaseGranted, "a second one-time receipt is kept (never left hanging)")
		t.eq(EconomyService.GetMoney(ana), 3570, "but grants nothing more")
		t.eq(DataService.Get(ana).Stats.RobuxSpent, 49 + 49 + 99 + 99, "RobuxSpent counts every receipt once")

		-- Failed load: kick, never write -------------------------------------------------------------------------
		ProfileStoreStub.failKeys["Player_103"] = true
		local unlucky: Any = Engine.addPlayer(103, "Unlucky")
		task.wait(1)
		t.eq(Engine.kicks[103], DataConfig.LoadFailMessage, "failed load kicks with the friendly message")
		t.ok(not DataService.IsLoaded(unlucky), "no profile")
		t.eq(ProfileStoreStub.saved[DataConfig.StoreName]["Player_103"], nil, "and nothing was written")

		-- Leaving while the profile still loads: nothing stored for them (eval defect 23) ---------------------------
		task.wait(0.1)
		local stateBefore = DataService._stateCount()
		ProfileStoreStub.loadDelay = 2
		local ghost: Any = Engine.addPlayer(104, "Ghost")
		task.wait(0.5)
		Engine.removePlayer(ghost)
		task.wait(3)
		ProfileStoreStub.loadDelay = 0
		t.eq(DataService._stateCount(), stateBefore, "a player who left mid-load leaves no per-player state in DataService")
		t.ok(not DataService.IsLoaded(ghost), "and no profile")
		t.eq(ProfileStoreStub.active["Player_104"], nil, "the session lock was released (EndSession)")

		-- An unsaved receipt whose buyer leaves is pruned (eval defect 24) --------------------------------------------
		local bob: Any = Engine.addPlayer(105, "Bob")
		task.wait(1)
		t.ok(DataService.IsLoaded(bob), "Bob loaded")
		ProfileStoreStub.saveFails = true
		local bobDecision = MarketplaceService.ProcessReceipt({ PlayerId = 105, ProductId = 1001, PurchaseId = "r7", CurrencySpent = 49 })
		t.eq(bobDecision, Enum.ProductPurchaseDecision.NotProcessedYet, "Bob's save never confirms -> NotProcessedYet")
		t.eq(PurchaseService._unsavedCount(), 1, "the receipt waits in the unsaved map")
		Engine.removePlayer(bob)
		task.wait(1)
		ProfileStoreStub.saveFails = false
		t.eq(PurchaseService._unsavedCount(), 0, "pruned when the buyer leaves (no Player reference kept)")

		-- Client-reported onboarding steps (allow-listed) ------------------------------------------------------------
		Engine.clientFire(ana, "ReportStep", 2)
		Engine.clientFire(ana, "ReportStep", 5)
		local steps = DataService.Get(ana).FunnelSteps
		t.ok(table.find(steps, 2) ~= nil, "allow-listed client step logged")
		t.ok(table.find(steps, 5) == nil, "server-only step refused from the client")

		-- Passes: a purchase signal is only a claim ----------------------------------------------------------------
		local finished: Any = MarketplaceService.PromptGamePassPurchaseFinished -- the fake engine's test hook
		finished:Fire(ana, 2002, true)
		task.wait(1)
		t.eq(ana:GetAttribute("Pass_DoubleCoins"), nil, "a claim alone grants nothing")
		Engine.ownedPasses[101][2002] = true
		task.wait(6)
		t.ok(PassService.Owns(ana, "DoubleCoins"), "granted once Roblox confirms ownership")

		-- Flags + admin gating -------------------------------------------------------------------------------------
		t.ok(FlagService.Set("Shop", false, "sim"), "flag set")
		t.eq(ReplicatedStorage:GetAttribute("Flag_Shop"), false, "mirrored to clients as an attribute")
		t.ok(not FlagService.On("Shop"), "service sees it off")
		local moneyBefore = EconomyService.GetMoney(ana)
		Engine.clientFire(ana, "AdminCommand", "money", "100000")
		t.ok(hasWarning("AdminCommand from a non-admin"), "non-admin command is a violation (live)")
		t.eq(EconomyService.GetMoney(ana), moneyBefore, "and does nothing")

		-- Leave: final save ------------------------------------------------------------------------------------------
		Engine.removePlayer(ana)
		task.wait(1)
		local final = ProfileStoreStub.saved[DataConfig.StoreName]["Player_101"]
		t.eq(final.Money, 3570, "final save on leave")
		t.ok(final.LastSeen > 0, "LastSeen stamped")
		t.ok(not DataService.IsLoaded(ana), "session released")
	end, 900)

	local newErrors = { table.unpack(Engine.errors, errorsBefore + 1) }
	t.eq(#newErrors, 0, "no errors in any server thread: " .. table.concat(newErrors, " | "))
	t.ok(hasWarning("LIVE: products not created yet"), "LiveGuard audit ran and reported Id-0 products on a live server")
end
