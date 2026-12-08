--!strict
-- Shared/Config/SimKit: every SimKit number (kit/SimKit.md). Data only. The kit ships a small EXAMPLE content set (a
-- Steal-a style curve from the archetype's house defaults: price 25 * 1.9^n, payback 25 * 1.12^n s); a game replaces
-- this whole file (games/<slug>/src/ReplicatedStorage/Shared/Config/SimKit.luau, overlaid by check.py --game).
-- SimKit stays idle in a place with no SimKit content (no tagged plots, no ServerStorage.SimKit), so table games keep
-- this file untouched. Numbers marked (speculative) come from archetype notes, not measured data.
local Types = require(script.Parent.Parent.SimKit.Types)

local SimKit: Types.Config = {
	Enabled = true,
	Reasons = {
		Income = "UnitIncome",
		Buy = "Shop:Unit",
		Stock = "Shop:Stock",
		Roll = "Shop:Roll",
		Sell = "SellUnit",
		Rebirth = "Rebirth",
		Milestone = "IndexMilestone",
		Offline = "Offline",
	},
	-- Example units (house ladder D11). Income = price / payback (Steal a X house defaults, speculative).
	Units = {
		pebble = { Name = "Pebble Pal", Rarity = "Common", Income = 1, Price = 25, Weight = 30 },
		sprout = { Name = "Sprout", Rarity = "Common", Income = 2, Price = 48, Weight = 25 },
		puddle = { Name = "Puddle Pup", Rarity = "Uncommon", Income = 3, Price = 90, Weight = 18 },
		ember = { Name = "Ember Imp", Rarity = "Uncommon", Income = 5, Price = 170, Weight = 12 },
		frost = { Name = "Frost Fox", Rarity = "Rare", Income = 9, Price = 325, Weight = 7 },
		storm = { Name = "Storm Owl", Rarity = "Rare", Income = 16, Price = 620, Weight = 4 },
		nova = { Name = "Nova Newt", Rarity = "Epic", Income = 28, Price = 1170, Weight = 2.5 },
		comet = { Name = "Comet Cub", Rarity = "Legendary", Income = 50, Price = 2230, Weight = 1 },
		aurora = { Name = "Aurora Ray", Rarity = "Mythic", Income = 90, Price = 4240, Weight = 0.45 },
		eclipse = { Name = "Eclipse Eel", Rarity = "Secret", Income = 400, Price = 0, Weight = 0 }, -- rolls only
	},
	Mutations = { -- Steal a X observed: Gold 10% x1.25, Diamond 5% x1.5, Rainbow x10 (chance speculative)
		{ Id = "Rainbow", Name = "Rainbow", Mult = 10, Chance = 0.002 },
		{ Id = "Diamond", Name = "Diamond", Mult = 1.5, Chance = 0.05 },
		{ Id = "Gold", Name = "Gold", Mult = 1.25, Chance = 0.10 },
	},
	Slots = { Start = 8, PerRebirth = 1, Max = 12, Backpack = 20, SellShare = 0.5 }, -- sell 50% (SAB observed)
	Income = {
		Collect = "Pad",
		TickSeconds = 1,
		BankCapSeconds = 0,
		PassMultipliers = { DoubleCoins = 2 },
		CollectDistance = 12,
	},
	Plots = { Tag = "SimKitPlot", SlotPrefix = "Slot_", Template = "PlotTemplate" },
	Conveyor = {
		Enabled = true,
		SpawnSeconds = 2.5, -- (speculative; SAB value unknown)
		WalkSeconds = 18, -- (speculative)
		Seed = 7,
		MaxOnBelt = 12,
		BuyDistance = 14,
		LuckPasses = {},
		LuckMaxChance = 0.01,
	},
	Steal = {
		Enabled = true,
		LockSeconds = 60, -- 60 + 10 per rebirth (SAB observed); extra lock time may be sold, e.g. a 24 h base-lock dev product (D38)
		LockPerRebirth = 10,
		JoinLockSeconds = 30,
		GrabDistance = 10,
		ClaimDistance = 18,
		CarrySeconds = 45,
		CarryWalkSpeed = 20, -- thief speed 34 -> 20 (SAB observed)
		RecoverSeconds = 0,
		TagDistance = 8,
		CooldownSeconds = 5,
		LockDistance = 0,
	},
	Shop = {
		Enabled = true,
		PeriodSeconds = 300, -- 5-min global restock (Grow a X)
		Seed = 11,
		TabLabel = "Stock",
		BuyDistance = 0,
		Items = {
			{ Id = "frostBox", Name = "Frost Fox", Rarity = "Rare", Price = 300, Chance = 0.6, Min = 1, Max = 3, Grant = { Kind = "Unit", Id = "frost" } },
			{ Id = "novaBox", Name = "Nova Newt", Rarity = "Epic", Price = 1100, Chance = 0.25, Min = 1, Max = 2, Grant = { Kind = "Unit", Id = "nova" } },
			{ Id = "seed", Name = "Star Seed", Rarity = "Common", Price = 40, Chance = 1, Min = 3, Max = 6, Grant = { Kind = "Item", Id = "seed", Count = 1 } },
		},
	},
	Rolls = {
		Basic = {
			Name = "Basic Egg",
			Price = 150,
			Odds = { { Unit = "pebble", Weight = 50 }, { Unit = "puddle", Weight = 30 }, { Unit = "frost", Weight = 15 }, { Unit = "comet", Weight = 4.5 }, { Unit = "eclipse", Weight = 0.5 } },
		},
	},
	RobuxRolls = {}, -- e.g. { LuckyEgg = "Basic" } with Config/Products LuckyEgg = { Kind = "SimRoll", PaidRandom = true, ... }
	Rebirth = {
		Enabled = true,
		Base = 25000, -- example; Steal a X house default is 500e3 * 4^(r-1)
		Growth = 4,
		BonusPerRebirth = 0.5,
		Max = 25,
		Requires = {},
		KeepUnits = false,
		KeepItems = false,
	},
	Index = {
		Milestones = { -- (speculative) small money early, permanent bonus late (SAB: 75% of an index gives +0.5x)
			{ Id = "Found3", Count = 3, Money = 200 },
			{ Id = "Found6", Count = 6, Money = 1500 },
			{ Id = "Found8", Count = 8, Mult = 0.5 },
		},
	},
	Offline = { SessionCap = 0.5 }, -- D37 (revised 2026-11-02): offline counts at most half of the last session
	StartUnits = { "pebble" }, -- a free Common at spawn (Steal a X first 60 s; econ model start.units)
	Funnel = { FirstAction = "First Action", FirstPayoff = "First Payoff", FirstUpgrade = "First Upgrade", SecondLoop = "Second Loop" },
	Names = { Currency = "Coins", Unit = "pet", Units = "pets", Index = "Index", Base = "Base" },
}

return SimKit
