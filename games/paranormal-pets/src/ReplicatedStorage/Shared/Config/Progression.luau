--!strict
-- Config/Progression: the reason to keep playing (Charlie's pick: nightly quota with stars + the Doghouse shop).
--   * Every map has a coin QUOTA. Banking the quota before dawn earns 1 star, 1.5x earns 2, 2x earns 3. Your best stars per map are saved.
--   * Total stars unlock the next maps (the locked ones are shown in the Doghouse with a "needs N stars" line).
--   * Coins buy permanent dog PERKS in the Doghouse (lobby), 5 levels each.
-- Change numbers here only.

export type MapDef = { Id: string, Name: string, Blurb: string, Quota: number, PetsToUnlock: number, Available: boolean }
export type PerkDef = { Id: string, Name: string, Blurb: string, MaxLevel: number, Costs: { number }, PerLevel: number }

export type Contract = { Id: string, Name: string, Event: string, Target: number, Reward: number }

export type ProgressionConfig = {
	Streak: { QuotaPerNight: number, MaxQuotaNights: number, PayoutPerNight: number, MaxPayoutNights: number, KeepOnFail: boolean }, -- the light days streak
	Daily: { PerDay: number, LoginBonus: number, LoginBonusMaxDays: number, Contracts: { Contract } },
	Bonus: { VipCoins: number, BoostMultiplier: number }, -- paid perks: VIP +25% coins, the 2x boost
	Gather: { GatherSeconds: number }, -- party lobby: how long the portal waits for friends after the first dog steps in
	Gate: { SkipLockInStudio: boolean, LockedPushBack: number, LockedPushCooldown: number }, -- the star lock on a map's lobby portal
	StarMultipliers: { number }, -- quota x this = coins needed for star 1, 2, 3
	SquadScale: { number }, -- a squad of N dogs needs SquadScale[N] x the quota (more dogs: the last entry)
	Maps: { MapDef },
	MapById: { [string]: MapDef },
	CurrentMap: string, -- the default map (the lighthouse portal). Each lobby portal names its own map: see Pets/MapPlaces
	Perks: { PerkDef },
	PerkById: { [string]: PerkDef },
	RetiredPerks: { [string]: { number } }, -- perks taken out of the shop: what each level cost, paid back once when the dog next joins
}

-- playtest 2026-12-13: maps open by pets found, not stars: rescue 3 different kinds of pet to open the carnival, 6 for the greenhouse (shown as "1/3 Pets")
local Maps: { MapDef } = {
	{ Id = "Lighthouse", Name = "The Stilt Lighthouse", Blurb = "Rescue pets from the Lamplighter!", Quota = 120, PetsToUnlock = 0, Available = true },
	{ Id = "Carnival", Name = "Moonlight Carnival", Blurb = "Rescue pets from the Ringmaster!", Quota = 180, PetsToUnlock = 3, Available = true },
	{ Id = "Greenhouse", Name = "Overgrown Greenhouse", Blurb = "Rescue pets from the Gardener!", Quota = 200, PetsToUnlock = 6, Available = true },
}

local Perks: { PerkDef } = {
	{ Id = "StrongJaw", Name = "Strong Jaw", Blurb = "Heavy pets slow you less.", MaxLevel = 5, Costs = { 60, 150, 300, 700, 1500 }, PerLevel = 0.2 },
	{ Id = "SneakyPaws", Name = "Sneaky Paws", Blurb = "Make less noise.", MaxLevel = 5, Costs = { 60, 150, 300, 700, 1500 }, PerLevel = 0.08 },
	{ Id = "FastPaws", Name = "Fast Paws", Blurb = "Run faster!", MaxLevel = 5, Costs = { 80, 200, 400, 900, 1800 }, PerLevel = 0.02 },
	{ Id = "QuickRevive", Name = "Quick Revive", Blurb = "Get revived faster.", MaxLevel = 4, Costs = { 100, 250, 500, 1000 }, PerLevel = 1.5 },
	{ Id = "GoldenCollar", Name = "Golden Collar", Blurb = "Earn more coins!", MaxLevel = 5, Costs = { 100, 250, 500, 1000, 2000 }, PerLevel = 0.05 },
}

local function index<T>(list: { T }, key: string): { [string]: T }
	local out: { [string]: T } = {}
	for _, item in list do
		out[(item :: any)[key]] = item
	end
	return out
end

local Contracts: { Contract } = {
	{ Id = "BankCreatures", Name = "Rescue 3 pets", Event = "creature", Target = 3, Reward = 80 },
	{ Id = "BankRelics", Name = "Bring home 5 treasures", Event = "relic", Target = 5, Reward = 80 },
	{ Id = "BankCoins", Name = "Bring home 400 coins", Event = "coins", Target = 400, Reward = 100 },
	{ Id = "ClearNight", Name = "Clear a night (earn a star)", Event = "clear", Target = 1, Reward = 100 },
	{ Id = "ClearTwo", Name = "Clear 2 nights", Event = "clear", Target = 2, Reward = 160 },
	{ Id = "Golden", Name = "Bring home a Golden Bone", Event = "golden", Target = 1, Reward = 120 },
	{ Id = "Survivor", Name = "Finish a night without being caught", Event = "survive", Target = 1, Reward = 100 },
}

local Progression: ProgressionConfig = {
	-- KeepOnFail (overhaul batch 5): a night with no star is played again instead of sending the week back to night 1.
	Streak = { QuotaPerNight = 0.12, MaxQuotaNights = 8, PayoutPerNight = 0.1, MaxPayoutNights = 5, KeepOnFail = true },
	Daily = { PerDay = 3, LoginBonus = 40, LoginBonusMaxDays = 7, Contracts = Contracts },
	Bonus = { VipCoins = 0.25, BoostMultiplier = 2 },
	Gather = { GatherSeconds = 20 },
	-- A locked portal (too few kinds of pet found) pushes your dog back this many studs (at most once per cooldown seconds). In Studio the lock is
	-- skipped so every map can be tested.
	Gate = { SkipLockInStudio = true, LockedPushBack = 8, LockedPushCooldown = 1 },
	StarMultipliers = { 1, 1.5, 2 },
	-- v135 review F6: the quota is for one dog; bigger squads need more (research: 1 / 1.35 / 1.7 / 2.2)
	SquadScale = { 1, 1.35, 1.7, 2.2 },
	Maps = Maps,
	MapById = index(Maps, "Id"),
	CurrentMap = "Lighthouse",
	Perks = Perks,
	PerkById = index(Perks, "Id"),
	-- Long Reach (send to the boat from further away) did nothing once the send button was switched off: cut in the v163 overhaul.
	RetiredPerks = { LongReach = { 80, 200, 400, 900, 1800 } },
}

return Progression
