--!strict
-- Shared/Types: the save schema as Luau types (source of truth for PlayerData). The template that matches it lives in
-- Shared/Config/Data; renames/moves need a step in Shared/Migrations. Additive fields need no step (Reconcile).
export type Stats = {
	RobuxSpent: number,
	Joins: number,
	PlaySeconds: number,
	TableMatchesPlayed: number, -- finished TableKit matches; mirrored to the player attribute (D17 instant bot for new players)
}

export type Settings = {
	Music: number, -- 0..1
	Sfx: number, -- 0..1
	ReduceFlashing: boolean, -- Paranormal Pets: turns off every flicker, pulse and flash (all-ages rule)
}

-- SimKit (kit/SimKit.md): collector/simulator progress. Additive (Reconcile fills it), so every kit game carries the
-- empty table; a game without SimKit content never writes it.
export type SimUnit = {
	Id: string, -- a Config/SimKit.Units key
	Slot: number, -- 1..slots on the plot; 0 = in the backpack (owned, not placed, earns nothing)
	Mut: string, -- mutation id from Config/SimKit.Mutations ("" = none)
	At: number, -- os.time() when acquired
}

export type SimStats = {
	Bought: number,
	Sold: number,
	Steals: number,
	StolenFrom: number,
	Rolls: number,
	Collects: number,
}

export type SimData = {
	Units: { [string]: SimUnit }, -- uid ("u12") -> unit; uids are never reused (NextUid)
	NextUid: number,
	Items: { [string]: number }, -- stackable inventory (seeds, eggs, gear): item id -> count
	Bank: number, -- income waiting on the collect pad (Config/SimKit.Income.Collect = "Pad")
	Rebirths: number,
	Index: { [string]: boolean }, -- unit ids ever owned (the collection book)
	Milestones: { [string]: boolean }, -- index milestone ids already claimed
	Shop: { Cycle: number, Bought: { [string]: number } }, -- restock cycle the bought counts belong to
	Stats: SimStats,
}

-- Paranormal Pets progress (Batch 7). Additive (Reconcile fills it for older saves).
export type PetsData = {
	Forms: { [string]: boolean }, -- creature ids whose Form you unlocked (a creature banked by your squad unlocks it for everyone)
	Equipped: string, -- the Form you wear ("" = the plain dog)
	Banked: { [string]: number }, -- creature id -> how many your squad banked while you were in the run (the Collection Book)
	Runs: number, -- runs you finished
	Stars: { [string]: number }, -- map id -> your best stars (0..3) on that map (Config/Progression)
	Perks: { [string]: number }, -- Doghouse perk id -> level you bought (0..MaxLevel)
	Streak: number, -- nights cleared in a row (a night with no star resets only this)
	BestStreak: number,
	BoostUntil: number, -- os.time() until which the 2x coins boost runs (0 = none)
	Daily: { Day: number, LoginStreak: number, Progress: { [string]: number }, Done: { [string]: boolean } }, -- today's contracts (Day = days since 1970, UTC)
	Book: { [string]: number }, -- item id -> times you banked it (collection book pages)
	BookClaimed: { [string]: boolean }, -- milestone percent (as text) -> reward claimed
	Owned: { [string]: boolean }, -- cosmetic ids you own
	Wear: { [string]: string }, -- slot -> cosmetic id worn ("" = none)
	Weekly: { Week: number, Progress: number, Done: boolean },
	Pet: string, -- the creature id of your equipped pet ("" = none)
	Role: string, -- squad role: Carrier, Scout or Decoy
	Gift: { Last: number, Streak: number, Forgiven: boolean }, -- the daily gift ladder (Config/Comeback): last day claimed, streak, forgiven-day used
	Treats: number, -- pet treats (Config/Comeback gifts, Pet of the Week), spent to grow pets (Config/PetGrow)
	EventWeek: { Week: number, Count: number, Got: { [string]: boolean } }, -- Pet of the Week rescues this week, steps claimed
	Grow: { [string]: number }, -- creature id -> grow stage bought (Config/PetGrow)
	Lucky: number, -- Lucky Bones waiting: each one adds Config/PetGrow.Lucky.Bonus to your next night's coins
}

export type PlayerData = {
	Version: number, -- schema version (Shared/Migrations.CURRENT_VERSION)
	Money: number, -- only EconomyService writes this
	LifetimeMoney: number, -- total ever earned (never drops: leaderboards rank this)
	Receipts: { string }, -- last Config/Products.ReceiptMemory PurchaseIds (server only, never replicated)
	OneTime: { [string]: boolean }, -- one-time product keys already granted (starter pack)
	FunnelSteps: { number }, -- onboarding steps already logged (AnalyticsService), so rejoins don't re-log
	FunnelVersion: number, -- Config/Analytics.FunnelVersion the steps above belong to
	Stats: Stats,
	Settings: Settings,
	LastSeen: number, -- os.time() of the last save (offline progress)
	LastSessionSeconds: number, -- length of the last finished session (D37: offline counts at most half of it)
	Sim: SimData, -- SimKit progress (empty in games without SimKit)
	Pets: PetsData, -- Paranormal Pets: Forms, equipped Form, Collection Book counts, runs finished
}

return {}
