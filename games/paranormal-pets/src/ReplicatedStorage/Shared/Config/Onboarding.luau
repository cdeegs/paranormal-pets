--!strict
-- Config/Onboarding: how a brand-new player meets the game (TizzyRBLX12's "rule of one": one thing at a time).
--   * Unlocks: the side systems stay hidden until you have finished this many nights. A new player sees only grab, bring
--     it back, and bank. Each unlock gets a "New!" card the moment it opens. Numbers are finished nights (Pets.Runs).
--   * Tips: short just-in-time tips, each shown once per play session, only for your first TipNights nights.
--   * FirstBank: the big moment the very first time your squad banks something.
-- Change numbers here only. OnboardingRules reads this; client and server both use it.
export type Unlock = { Id: string, Nights: number, Title: string, Line: string, Icon: string }
export type Tip = { Id: string, Pc: string, Phone: string, Pad: string }

export type OnboardingConfig = {
	Unlocks: { Unlock },
	ById: { [string]: Unlock },
	TipNights: number,
	TipSeconds: number,
	Tips: { [string]: Tip },
	FirstBank: { Seconds: number, Coins: number, Title: string },
	PhoneButtonScale: number,
	Rookie: { Enabled: boolean, StartAtLighthouse: boolean, SpawnBeforePortal: number, BerthOffset: Vector3, GiftOffset: Vector3, Countdown: number, FreeStarNights: number },
}

-- In order. "Nights" = finished nights needed. 0 = from the start.
local Unlocks: { Unlock } = {
	-- One new thing per finished night, at most (Tizzy RBLX's "rule of one"; core player = pet-loving kids 7-12 on phones,
	-- project files paranormal-pets/research/core-player.md). Collecting comes first; the harder-night extras come last.
	{ Id = "Book", Nights = 1, Title = "Pet Book", Line = "Wear the pets you rescue", Icon = "book" },
	{ Id = "Gifts", Nights = 1, Title = "Daily Gifts", Line = "A gift every day!", Icon = "gift" },
	{ Id = "Doghouse", Nights = 2, Title = "Doghouse Open", Line = "Spend coins on dog perks", Icon = "house" },
	-- Pets before the shop (overhaul batch 6): naming and growing your pets is the heart of the game, the Robux shop is not.
	{ Id = "Pets", Nights = 3, Title = "Pet Pals", Line = "Name and grow your pets", Icon = "paw" },
	{ Id = "Shop", Nights = 4, Title = "Shop Open", Line = "Boosts and Forms", Icon = "coin" },
	{ Id = "Today", Nights = 5, Title = "Daily Jobs", Line = "Coins for jobs each day", Icon = "check" },
	{ Id = "Wardrobe", Nights = 6, Title = "Wardrobe", Line = "Collars, hats and trails", Icon = "hat" },
	-- RareNights has no card any more (overhaul batch 5): the kinds of night come with the Moon Week (Config/Expedition.Week.Themes).
	-- It still marks the end of the calm "rookie" nights (the monster waits longer, the Ringmaster plays no tricks).
	{ Id = "RareNights", Nights = 8, Title = "", Line = "", Icon = "moon" },
	-- Outer ring (v135 review cut 5): Combos and Roles are for older, sweatier players, so they wait until night 15.
	{ Id = "Combo", Nights = 15, Title = "Combos", Line = "Rescue fast for more coins", Icon = "bolt" },
	{ Id = "Role", Nights = 15, Title = "", Line = "", Icon = "paw" }, -- the lobby Role button: outer-ring extra, no card of its own
}

local ById: { [string]: Unlock } = {}
for _, u in Unlocks do
	ById[u.Id] = u
end

local Onboarding: OnboardingConfig = {
	Unlocks = Unlocks,
	ById = ById,
	TipNights = 3,
	TipSeconds = 5,
	Tips = {
		Heavy = { Id = "Heavy", Pc = "Heavy! Hold Q to throw it", Phone = "Heavy! Hold Toss to throw it", Pad = "Heavy! Hold RT to throw it" },
		Chase = { Id = "Chase", Pc = "He sees you! Run out of his light", Phone = "He sees you! Run out of his light", Pad = "He sees you! Run out of his light" },
		Cage = { Id = "Cage", Pc = "Hold E on the lock", Phone = "Hold Open at the lock", Pad = "Hold R1 on the lock" },
		-- the carnival's lock is the prize game: a tap, not a hold (playtest 2026-12-16)
		CagePrize = { Id = "CagePrize", Pc = "Tap E when it's on the gold", Phone = "Tap Open when it's on the gold", Pad = "Tap R1 when it's on the gold" },
		Shh = { Id = "Shh", Pc = "Shh! He can hear the lock", Phone = "Shh! He can hear the lock", Pad = "Shh! He can hear the lock" },
		Caught = { Id = "Caught", Pc = "Caught! Click to point at pets", Phone = "Caught! Tap to point at pets", Pad = "Caught! Press RT to point at pets" },
	},
	FirstBank = { Seconds = 3.5, Coins = 24, Title = "FIRST RESCUE!" },
	PhoneButtonScale = 1.25, -- lobby buttons are this much bigger on phones
	-- A brand-new dog's first night (0 nights finished) is fast (2026-12-11, research: fun in under 60 s):
	--   * it spawns SpawnBeforePortal studs in front of the lighthouse portal, facing it (Old Wick waits on the way);
	--   * when it is the first dog in, the night starts at the LIGHTHOUSE dock with the boat moored there (no rowing on night 1);
	--   * a free, uncaged Sheet Pup waits on that dock (GiftOffset from the dock's centre);
	--   * the solo countdown is Countdown seconds.
	-- Rowing comes back from night 2.
	Rookie = {
		Enabled = true,
		-- false (Charlie, 2026-12-11): night 1 starts at the normal start dock like every night; you row over and choose whether to go in.
		-- The free Sheet Pup still waits on the lighthouse dock. true = the old v123 start at the lighthouse dock with the boat moored there.
		StartAtLighthouse = false,
		SpawnBeforePortal = 36,
		BerthOffset = Vector3.new(0, 0, 130), -- world offset from the boat's start berth to its spot beside the lighthouse dock
		GiftOffset = Vector3.new(-3, 1.6, 6),
		Countdown = 2,
		-- v135 review F6: while any dog in the squad has finished fewer nights than this, rescuing anything earns star 1
		FreeStarNights = 2,
	},
}

return Onboarding
