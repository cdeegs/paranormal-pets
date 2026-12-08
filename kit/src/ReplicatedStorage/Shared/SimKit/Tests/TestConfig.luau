--!strict
-- SimKit/Tests/TestConfig: a fixed SimKit Config for the pure specs, so they assert the RULES and never a game's numbers
-- (a game replaces Config/SimKit; these specs still run under check.py --game). Not a spec: a helper.
local Types = require(script.Parent.Parent.Types)

local TestConfig = {}

function TestConfig.new(): Types.Config
	return {
		Enabled = true,
		Reasons = { Income = "UnitIncome", Buy = "Shop:Unit", Stock = "Shop:Stock", Roll = "Shop:Roll", Sell = "SellUnit", Rebirth = "Rebirth", Milestone = "IndexMilestone", Offline = "Offline" },
		Units = {
			a = { Name = "Alpha", Rarity = "Common", Income = 1, Price = 10, Weight = 60 },
			b = { Name = "Beta", Rarity = "Uncommon", Income = 4, Price = 50, Weight = 30, Sell = 30 },
			c = { Name = "Gamma", Rarity = "Rare", Income = 20, Price = 400, Weight = 9.5 },
			d = { Name = "Delta", Rarity = "Legendary", Income = 100, Price = 3000, Weight = 0.5 },
			z = { Name = "Zeta", Rarity = "Secret", Income = 1000, Price = 0, Weight = 0 },
		},
		Mutations = {
			{ Id = "Rainbow", Name = "Rainbow", Mult = 10, Chance = 0.01 },
			{ Id = "Gold", Name = "Gold", Mult = 2, Chance = 0.1 },
		},
		Slots = { Start = 3, PerRebirth = 1, Max = 5, Backpack = 2, SellShare = 0.5 },
		Income = { Collect = "Pad", TickSeconds = 1, BankCapSeconds = 60, PassMultipliers = { Double = 2 }, CollectDistance = 10 },
		Plots = { Tag = "SimKitPlot", SlotPrefix = "Slot_", Template = "PlotTemplate" },
		Conveyor = { Enabled = true, SpawnSeconds = 2, WalkSeconds = 10, Seed = 5, MaxOnBelt = 4, BuyDistance = 12, LuckPasses = { Lucky = 2 }, LuckMaxChance = 0.01 },
		Steal = { Enabled = true, LockSeconds = 60, LockPerRebirth = 10, JoinLockSeconds = 30, GrabDistance = 10, ClaimDistance = 15, CarrySeconds = 40, CarryWalkSpeed = 20, RecoverSeconds = 10, TagDistance = 8, CooldownSeconds = 5, LockDistance = 0 },
		Shop = {
			Enabled = true,
			PeriodSeconds = 300,
			Seed = 3,
			TabLabel = "Stock",
			BuyDistance = 0,
			Items = {
				{ Id = "always", Name = "Always", Rarity = "Common", Price = 5, Chance = 1, Min = 2, Max = 4, Grant = { Kind = "Item", Id = "seed", Count = 1 } },
				{ Id = "half", Name = "Half", Rarity = "Rare", Price = 100, Chance = 0.5, Min = 1, Max = 1, Grant = { Kind = "Unit", Id = "c" } },
				{ Id = "never", Name = "Never", Rarity = "Epic", Price = 1, Chance = 0, Min = 1, Max = 1, Grant = { Kind = "Unit", Id = "d" } },
			},
		},
		Rolls = { Egg = { Name = "Egg", Price = 100, Odds = { { Unit = "a", Weight = 90 }, { Unit = "d", Weight = 9.5 }, { Unit = "z", Weight = 0.5 } } } },
		RobuxRolls = {},
		Rebirth = { Enabled = true, Base = 1000, Growth = 4, BonusPerRebirth = 0.5, Max = 3, Requires = { "c" }, KeepUnits = false, KeepItems = false },
		Index = { Milestones = { { Id = "Two", Count = 2, Money = 100 }, { Id = "Four", Count = 4, Mult = 0.5 } } },
		Offline = { SessionCap = 0.5 },
		StartUnits = { "a" },
		Funnel = { FirstAction = "First Action", FirstPayoff = "First Payoff", FirstUpgrade = "First Upgrade", SecondLoop = "Second Loop" },
		Names = { Currency = "Coins", Unit = "pet", Units = "pets", Index = "Index", Base = "Base" },
	}
end

-- A fresh, empty SimData (same shape as Config/Data's template).
function TestConfig.sim(): Types.SimData
	return {
		Units = {},
		NextUid = 1,
		Items = {},
		Bank = 0,
		Rebirths = 0,
		Index = {},
		Milestones = {},
		Shop = { Cycle = -1, Bought = {} },
		Stats = { Bought = 0, Sold = 0, Steals = 0, StolenFrom = 0, Rolls = 0, Collects = 0 },
	}
end

return TestConfig
