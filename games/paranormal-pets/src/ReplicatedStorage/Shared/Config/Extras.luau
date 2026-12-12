--!strict
-- Config/Extras: the replayability layer on top of Config/Progression. Change numbers here only.
--   * Events: the kinds of night in a Moon Week (which night gets which is Config/Expedition.Week.Themes). Chance is not used any more.
--   * PushLuck: the squad can vote in the lobby for a harder, better paying night.
--   * Friends: payout bonus per extra dog in the squad.
--   * Book: the collection book (every creature and relic you bank is a page) with milestone rewards.
--   * Weekly: one big goal per week.
--   * Cosmetics: collars, hats and trails (some sold for Robux, some earned).
export type EventDef = { Id: string, Name: string, Blurb: string, Chance: number, Payout: number, LampSpeed: number, Tint: Color3, Fog: number?, Jackpots: number? }
export type Milestone = { Percent: number, Coins: number, Cosmetic: string? }
export type WeeklyGoal = { Id: string, Name: string, Event: string, Target: number, Coins: number }
export type Cosmetic = { Id: string, Name: string, Slot: string, Color: Color3, Earn: string?, Coins: number? } -- Earn set = not sold (milestone or weekly reward); Coins set = bought with coins in the Wardrobe

export type PetBonus = { Perk: string, Blurb: string }
export type RoleDef = { Id: string, Name: string, Perk: string, Levels: number, Blurb: string }

export type ExtrasConfig = {
	PetLevels: { number }, -- creature banked this many times (the Book count) = pet level 1, 2, 3...
	PetBonus: { [string]: PetBonus }, -- creature id -> the perk each pet level adds one level of
	Roles: { RoleDef },
	RoleById: { [string]: RoleDef },
	Combo: { Window: number, Step: number, Max: number },
	Events: { EventDef },
	PushLuck: { ExtraLevels: number, Payout: number },
	Friends: { PerExtraDog: number, MaxExtraDogs: number, PerPal: number, MaxPals: number },
	Milestones: { Milestone },
	Weekly: { WeeklyGoal },
	WeeklyCosmetic: string,
	Cosmetics: { Cosmetic },
	CosmeticById: { [string]: Cosmetic },
	EventById: { [string]: EventDef },
	Slots: { string },
}

local Events: { EventDef } = {
	-- Jackpots = gold pets on that night (a plain night has 1). Payout multiplies the night's coins. LampSpeed is the monster's speed.
	{ Id = "BloodMoon", Name = "Red Moon", Blurb = "He's faster tonight! Lots more coins.", Chance = 0, Payout = 1.5, LampSpeed = 1.15, Tint = Color3.fromRGB(255, 110, 110) },
	{ Id = "FogNight", Name = "Fog Night", Blurb = "Thick fog! More coins.", Chance = 0, Payout = 1.25, LampSpeed = 1, Tint = Color3.fromRGB(200, 215, 235), Fog = 110 }, -- Fog = studs at which things are fully hidden
	{ Id = "GoldenNight", Name = "Golden Night", Blurb = "Three gold pets tonight!", Chance = 0, Payout = 1.25, LampSpeed = 1, Tint = Color3.fromRGB(255, 225, 130), Jackpots = 3 },
}

local Cosmetics: { Cosmetic } = {
	{ Id = "RubyCollar", Name = "Ruby Collar", Slot = "Collar", Color = Color3.fromRGB(220, 40, 70) },
	{ Id = "SkyCollar", Name = "Sky Collar", Slot = "Collar", Color = Color3.fromRGB(80, 170, 255) },
	{ Id = "CollectorCollar", Name = "Collector Collar", Slot = "Collar", Color = Color3.fromRGB(255, 200, 60), Earn = "Fill the collection book" },
	{ Id = "WeeklyMedal", Name = "Weekly Medal", Slot = "Collar", Color = Color3.fromRGB(190, 120, 255), Earn = "Finish a weekly goal" },
	{ Id = "TopHat", Name = "Top Hat", Slot = "Hat", Color = Color3.fromRGB(35, 35, 45) },
	{ Id = "Crown", Name = "Crown", Slot = "Hat", Color = Color3.fromRGB(255, 205, 50) },
	{ Id = "StarTrail", Name = "Star Trail", Slot = "Trail", Color = Color3.fromRGB(255, 240, 120) },
	{ Id = "GhostTrail", Name = "Ghost Trail", Slot = "Trail", Color = Color3.fromRGB(140, 255, 235) },
	-- bought with coins (Wardrobe), more to save up for between nights
	{ Id = "MintCollar", Name = "Mint Collar", Slot = "Collar", Color = Color3.fromRGB(120, 240, 180), Coins = 600 },
	{ Id = "PumpkinCollar", Name = "Pumpkin Collar", Slot = "Collar", Color = Color3.fromRGB(255, 140, 40), Coins = 900 },
	{ Id = "PurpleTopHat", Name = "Purple Top Hat", Slot = "Hat", Color = Color3.fromRGB(120, 70, 190), Coins = 1500 },
	{ Id = "MoonTrail", Name = "Moon Trail", Slot = "Trail", Color = Color3.fromRGB(200, 210, 255), Coins = 2000 },
	{ Id = "CandyTrail", Name = "Candy Trail", Slot = "Trail", Color = Color3.fromRGB(255, 130, 200), Coins = 3000 },
}

local EventById: { [string]: EventDef } = {}
for _, e in Events do
	EventById[e.Id] = e
end
local CosmeticById: { [string]: Cosmetic } = {}
for _, c in Cosmetics do
	CosmeticById[c.Id] = c
end

local Roles: { RoleDef } = {
	{ Id = "Carrier", Name = "Carrier", Perk = "StrongJaw", Levels = 2, Blurb = "Carry heavy pets easily." },
	{ Id = "Scout", Name = "Scout", Perk = "SneakyPaws", Levels = 2, Blurb = "Quiet. See him through walls." },
	{ Id = "Decoy", Name = "Decoy", Perk = "FastPaws", Levels = 2, Blurb = "Extra fast paws." },
}
local RoleById: { [string]: RoleDef } = {}
for _, r in Roles do
	RoleById[r.Id] = r
end

local Extras: ExtrasConfig = {
	PetLevels = { 1, 3, 8, 15, 30 },
	PetBonus = {
		SheetPup = { Perk = "FastPaws", Blurb = "Faster each level" },
		MothBunny = { Perk = "SneakyPaws", Blurb = "Quieter each level" },
		PumpkinHound = { Perk = "StrongJaw", Blurb = "Carry easier each level" },
		GlitchKitten = { Perk = "GoldenCollar", Blurb = "More coins each level" },
	},
	Roles = Roles,
	RoleById = RoleById,
	Combo = { Window = 45, Step = 0.1, Max = 1.5 }, -- banking again within 45 s of the last bank, with no chase in between: +10% each time, up to x1.5
	Events = Events,
	EventById = EventById,
	PushLuck = { ExtraLevels = 2, Payout = 1.25 }, -- +2 streak levels of quota, and +25% payout on top of the streak bonus
	-- Squad bonus for every dog (+10% per extra dog), and the Pack bonus (PackService) on top: +15% for each real Roblox
	-- friend in your squad, up to 3.
	Friends = { PerExtraDog = 0.1, MaxExtraDogs = 3, PerPal = 0.15, MaxPals = 3 },
	Milestones = {
		{ Percent = 25, Coins = 150 },
		{ Percent = 50, Coins = 300 },
		{ Percent = 100, Coins = 800, Cosmetic = "CollectorCollar" },
	},
	Weekly = {
		{ Id = "Golden3", Name = "Bring home 3 Golden Bones", Event = "golden", Target = 3, Coins = 500 },
		{ Id = "Relics25", Name = "Bring home 25 treasures", Event = "relic", Target = 25, Coins = 500 },
		{ Id = "Clear5", Name = "Clear 5 nights", Event = "clear", Target = 5, Coins = 500 },
	},
	WeeklyCosmetic = "WeeklyMedal",
	Cosmetics = Cosmetics,
	CosmeticById = CosmeticById,
	Slots = { "Collar", "Hat", "Trail" },
}

return Extras
