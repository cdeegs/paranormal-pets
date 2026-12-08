--!strict
-- Shared/SimKit/Types: the SimKit Config schema (kit/SimKit.md). Types only. The saved shape (SimData, SimUnit) lives in
-- Shared/Types with the rest of the save schema; it is re-exported here for SimKit code.
local Types = require(script.Parent.Parent.Types)

export type SimData = Types.SimData
export type SimUnit = Types.SimUnit

-- One collectible/earner (brainrot, comet, pet, crop, tycoon dropper...). Rarity is a D11 tier name.
export type UnitDef = {
	Name: string,
	Rarity: string,
	Income: number, -- money per second while placed, at x1
	Price: number, -- buy price on the conveyor / in rolls' expected value; 0 = never sold directly
	Sell: number?, -- sell value; default Price * Config.Slots.SellShare
	Weight: number?, -- conveyor spawn weight (relative); nil or 0 = never on the conveyor
	Model: string?, -- template under ReplicatedStorage.SimKit.Units (default: the unit id)
}

export type Mutation = { Id: string, Name: string, Mult: number, Chance: number } -- Chance per spawn/roll (0..1)

export type Grant = { Kind: "Unit" | "Item", Id: string, Count: number? }

export type ShopItem = {
	Id: string,
	Name: string,
	Rarity: string,
	Price: number, -- in-game currency
	Chance: number, -- 0..1: chance the item is in stock in a cycle
	Min: number, -- stock when it appears (per player, like Grow a Garden)
	Max: number,
	Grant: Grant,
}

export type RollEntry = { Unit: string, Weight: number }
export type RollTable = { Name: string, Price: number, Odds: { RollEntry } } -- in-game currency rolls (eggs, crates)

export type Milestone = { Id: string, Count: number, Money: number?, Mult: number? } -- Mult: permanent additive income bonus

export type ConveyorConfig = {
	Enabled: boolean,
	SpawnSeconds: number,
	WalkSeconds: number, -- time from the first to the last waypoint
	Seed: number,
	MaxOnBelt: number,
	BuyDistance: number,
	LuckPasses: { [string]: number }, -- pass key -> server luck while an owner is in the server
	LuckMaxChance: number, -- luck only boosts entries at or below this base chance (egg card: <= 1%)
	Tunable: string?, -- Config/Tunables key that overrides SpawnSeconds (server-wide default)
}

export type StealConfig = {
	Enabled: boolean,
	Flag: string?, -- FlagService kill switch
	LockSeconds: number,
	LockPerRebirth: number,
	JoinLockSeconds: number, -- a new arrival's base is locked this long (Steal-a pitfall: new-player robbery)
	GrabDistance: number,
	ClaimDistance: number, -- how close the thief must get to their own plot to keep the unit
	CarrySeconds: number, -- carry time limit; the unit goes home after it
	CarryWalkSpeed: number,
	RecoverSeconds: number, -- the owner can tag the thief this long after the grab (0 = never)
	TagDistance: number,
	CooldownSeconds: number, -- per thief, after any steal attempt that started a carry
	LockDistance: number, -- 0 = arm from anywhere (HUD button); else studs from the plot's LockButton
	Tunable: string?, -- Config/Tunables key that overrides LockSeconds
}

export type ShopConfig = {
	Enabled: boolean,
	PeriodSeconds: number, -- global restock clock (workspace:GetServerTimeNow): same stock in every server
	Seed: number,
	TabLabel: string, -- the Shop screen's Stock tab label
	BuyDistance: number, -- 0 = buy from anywhere (screen shop); else studs from a part tagged SimKitShop
	Items: { ShopItem },
}

export type IncomeConfig = {
	Collect: "Pad" | "Auto", -- Pad: income banks until the owner collects; Auto: paid every tick
	TickSeconds: number,
	BankCapSeconds: number, -- Pad mode: the bank stops growing at this many seconds of income (0 = no cap)
	PassMultipliers: { [string]: number }, -- Config/Products.Passes key -> income multiplier (x2 pass = 2)
	CollectDistance: number, -- studs from the plot's CollectPad
}

export type RebirthConfig = {
	Enabled: boolean,
	Base: number, -- cost(r) = Base * Growth ^ r, r = rebirths so far
	Growth: number,
	BonusPerRebirth: number, -- income multiplier bonus per rebirth (additive)
	Max: number,
	Requires: { string }, -- unit ids that must be owned (kept, not consumed)
	KeepUnits: boolean,
	KeepItems: boolean,
}

export type Config = {
	Enabled: boolean, -- false = every SimKit service stays idle even when content exists
	Reasons: {
		Income: string,
		Buy: string,
		Stock: string,
		Roll: string,
		Sell: string,
		Rebirth: string,
		Milestone: string,
		Offline: string,
	},
	Units: { [string]: UnitDef },
	Mutations: { Mutation }, -- rarest first; one exclusive roll per spawn
	Slots: {
		Start: number, -- placed slots at rebirth 0
		PerRebirth: number,
		Max: number, -- authored slots per plot (Slot_01..Slot_NN)
		Backpack: number, -- unplaced units a player can hold
		SellShare: number, -- default sell value = Price * SellShare
	},
	Income: IncomeConfig,
	Plots: {
		Tag: string, -- CollectionService tag on each authored plot slot (attribute PlotId = 1..N)
		SlotPrefix: string, -- slot parts inside a plot: Slot_01, Slot_02, ...
		Template: string, -- optional ServerStorage.SimKit.<Template> model cloned into a claimed plot's Build folder
	},
	Conveyor: ConveyorConfig,
	Steal: StealConfig,
	Shop: ShopConfig,
	Rolls: { [string]: RollTable },
	RobuxRolls: { [string]: string }, -- Config/Products key (Kind "SimRoll", PaidRandom = true) -> Rolls table id
	Rebirth: RebirthConfig,
	Index: { Milestones: { Milestone } },
	Offline: { SessionCap: number }, -- D37 (revised): offline time counted <= SessionCap x the last session's length (0.5)
	StartUnits: { string }, -- free units granted once to a brand-new profile (Steal-a: a free Common at spawn)
	Funnel: { FirstAction: string, FirstPayoff: string, FirstUpgrade: string, SecondLoop: string }, -- Config/Analytics names
	Names: { Currency: string, Unit: string, Units: string, Index: string, Base: string }, -- player-facing words
}

return {}
