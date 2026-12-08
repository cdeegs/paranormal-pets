--!strict
-- tests/run: THE spec manifest + standalone runner (luau.exe). Every spec of the kit is listed here exactly once:
-- core (tests/*.spec), TableKit (src/**/Tests/*.spec, wrapped in T.plain) and the sims. Two tools read this list:
--   python -I -X utf8 kit/tools/check.py test        (fails if a *.spec.luau file exists that is not listed here)
--   python -I -X utf8 tools/oc/luau_ci.py --local    (bundles the pure ones for Open Cloud Luau Execution)
-- The *.spec modules are pure and also run in Studio edit mode from ReplicatedStorage/Tests (Starter Kit.md).
-- `-- kit-data` marks specs that assert the kit's own example Config (house defaults, example keys, kit products):
-- `check.py --game` skips them, because a game replaces that Config (its emitted GameConfig.spec covers it).
-- sim/*.sim boots the real server services on the fake engine in tests/stubs and only runs here.
local T = require("./T")

local specs: { { name: string, spec: T.Spec } } = {
	{ name = "Format", spec = require("./Format.spec") },
	{ name = "RateLimiter", spec = require("./RateLimiter.spec") },
	{ name = "Signal", spec = require("./Signal.spec") },
	{ name = "Trove", spec = require("./Trove.spec") },
	{ name = "Validate", spec = require("./Validate.spec") },
	{ name = "IncomePrice", spec = require("./IncomePrice.spec") },
	{ name = "Migrations", spec = require("./Migrations.spec") },
	{ name = "LiveGuardRules", spec = require("./LiveGuardRules.spec") },
	{ name = "ReceiptRing", spec = require("./ReceiptRing.spec") },
	{ name = "EconomyRules", spec = require("./EconomyRules.spec") },
	{ name = "FlagRules", spec = require("./FlagRules.spec") },
	{ name = "AnalyticsRules", spec = require("./AnalyticsRules.spec") },
	{ name = "OfflineEarnings", spec = require("./OfflineEarnings.spec") }, -- kit-data
	{ name = "Boot", spec = require("./Boot.spec") },
	{ name = "Ladder", spec = require("./Ladder.spec") },
	{ name = "Remotes", spec = require("./Remotes.spec") },
	{ name = "Theme", spec = require("./Theme.spec") },
	{ name = "ScaleMath", spec = require("./ScaleMath.spec") },
	{ name = "PopupRules", spec = require("./PopupRules.spec") },
	{ name = "ToastQueue", spec = require("./ToastQueue.spec") },
	{ name = "MotionMath", spec = require("./MotionMath.spec") },
	{ name = "Tunables", spec = require("./Tunables.spec") }, -- kit-data
	{ name = "Variants", spec = require("./Variants.spec") }, -- kit-data
	{ name = "DataDelta", spec = require("./DataDelta.spec") },
	{ name = "ShopRules", spec = require("./ShopRules.spec") },
	-- TableKit (kit/TableKit.md): plain specs that error on failure, adapted by T.plain.
	{ name = "StateMachine", spec = T.plain(require("../src/ReplicatedStorage/Shared/TableKit/Tests/StateMachine.spec")) },
	{ name = "KitIntegration", spec = T.plain(require("../src/ReplicatedStorage/Shared/TableKit/Tests/KitIntegration.spec")) },
	{ name = "SplitOrSteal", spec = T.plain(require("../src/ServerScriptService/Services/TableKit/Tests/SplitOrSteal.spec")) },
	{ name = "SealedBidAuction", spec = T.plain(require("../src/ServerScriptService/Services/TableKit/Tests/SealedBidAuction.spec")) },
	{ name = "HigherLower", spec = T.plain(require("../src/ServerScriptService/Services/TableKit/Tests/HigherLower.spec")) },
	{ name = "ModeContract", spec = T.plain(require("../src/ServerScriptService/Services/TableKit/Tests/ModeContract.spec")) },
	{ name = "MatchSim", spec = T.plain(require("../src/ServerScriptService/Services/TableKit/Tests/MatchSim.spec")) },
	-- SimKit (kit/SimKit.md): pure rules, plain specs like TableKit's.
	{ name = "SimEconomy", spec = T.plain(require("../src/ReplicatedStorage/Shared/SimKit/Tests/SimEconomy.spec")) },
	{ name = "SimWorld", spec = T.plain(require("../src/ReplicatedStorage/Shared/SimKit/Tests/SimWorld.spec")) },
	{ name = "SimHud", spec = T.plain(require("../src/ReplicatedStorage/Shared/SimKit/Tests/SimHud.spec")) },
	-- Sims last: they boot real services on the fake engine.
	{ name = "Server.sim", spec = require("./sim/Server.sim") }, -- kit-data
	{ name = "SimKit.sim", spec = require("./sim/SimKit.sim") }, -- kit-data
}

local passed, failed = T.runAll(specs)
print(string.format("%d specs, %d checks passed, %d specs failed", #specs, passed, failed))
if failed > 0 then
	error(`{failed} spec(s) failed`, 0)
end
