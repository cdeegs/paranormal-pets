--!strict
-- Config/Progression: the reason to keep playing (Charlie's pick: nightly quota with stars + the Doghouse shop).
--   * Every map has a coin QUOTA. Banking the quota before dawn earns 1 star, 1.5x earns 2, 2x earns 3. Your best stars per map are saved.
--   * Total stars unlock the next maps (the locked ones are shown in the Doghouse with a "needs N stars" line).
--   * Coins buy permanent dog PERKS in the Doghouse (lobby), 5 levels each.
-- Change numbers here only.

export type MapDef = { Id: string, Name: string, Blurb: string, Quota: number, StarsToUnlock: number, Available: boolean }
export type PerkDef = { Id: string, Name: string, Blurb: string, MaxLevel: number, Costs: { number }, PerLevel: number }

export type ProgressionConfig = {
	StarMultipliers: { number }, -- quota x this = coins needed for star 1, 2, 3
	Maps: { MapDef },
	MapById: { [string]: MapDef },
	CurrentMap: string, -- the map the lobby portal sends you to
	Perks: { PerkDef },
	PerkById: { [string]: PerkDef },
}

local Maps: { MapDef } = {
	{ Id = "Lighthouse", Name = "The Stilt Lighthouse", Blurb = "A keeper's lighthouse. The Lamplighter is on watch.", Quota = 200, StarsToUnlock = 0, Available = true },
	{ Id = "Graveyard", Name = "Foggy Graveyard", Blurb = "Crooked crypts in the mist. Coming soon.", Quota = 350, StarsToUnlock = 6, Available = false },
	{ Id = "Mill", Name = "The Midnight Mill", Blurb = "A haunted mill with moving gears. Coming soon.", Quota = 500, StarsToUnlock = 15, Available = false },
}

local Perks: { PerkDef } = {
	{ Id = "StrongJaw", Name = "Strong Jaw", Blurb = "Heavy loot slows you down less. Each level removes 20% of the slowdown.", MaxLevel = 5, Costs = { 150, 300, 600, 1200, 2400 }, PerLevel = 0.2 },
	{ Id = "SneakyPaws", Name = "Sneaky Paws", Blurb = "Carried creatures make 8% less noise per level.", MaxLevel = 5, Costs = { 150, 300, 600, 1200, 2400 }, PerLevel = 0.08 },
	{ Id = "FastPaws", Name = "Fast Paws", Blurb = "Walk and sprint 2% faster per level.", MaxLevel = 5, Costs = { 200, 400, 800, 1600, 3200 }, PerLevel = 0.02 },
	{ Id = "GoldenCollar", Name = "Golden Collar", Blurb = "Earn 5% more coins from every run per level.", MaxLevel = 5, Costs = { 250, 500, 1000, 2000, 4000 }, PerLevel = 0.05 },
}

local function index<T>(list: { T }, key: string): { [string]: T }
	local out: { [string]: T } = {}
	for _, item in list do
		out[(item :: any)[key]] = item
	end
	return out
end

local Progression: ProgressionConfig = {
	StarMultipliers = { 1, 1.5, 2 },
	Maps = Maps,
	MapById = index(Maps, "Id"),
	CurrentMap = "Lighthouse",
	Perks = Perks,
	PerkById = index(Perks, "Id"),
}

return Progression
