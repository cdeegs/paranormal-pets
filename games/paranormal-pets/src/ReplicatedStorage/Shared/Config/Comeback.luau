--!strict
-- Config/Comeback: reasons to come back tomorrow (Charlie, 2026-12-11; research parcel 07 R3, audit 08-I). Change numbers here only.
--   * Daily Gifts: a 7-day ladder. Tap the Gifts button in the lobby to claim today's gift (never a pop-up on join). Day 7 is big.
--     Missing ONE day per 7-day loop is forgiven ("Old Wick saved your streak!"); missing more starts again at day 1.
--   * Pet of the Week: one pet each week (a new one every Thursday 00:00 UTC, like the weekly goal). It is waiting in every night
--     with a gold "Pet of the Week" tag, it is worth EventValue x coins, and rescuing it 1 / 3 / 5 times this week pays the steps:
--     the last step is its Moonlit version for your Pet Book (and as a pet that can follow you).
--   * Treats: earned from gifts and the Pet of the Week, spent to grow your pets (Config/PetGrow).
export type Gift = { Coins: number, Treats: number? }
export type EventStep = { Need: number, Coins: number?, Treats: number?, Variant: string? }

export type ComebackConfig = {
	Ladder: { Gift },
	ForgiveDays: number,
	EventPets: { string },
	EventValue: number,
	EventSteps: { EventStep },
	EventColor: Color3,
	EventTag: string,
}

local Comeback: ComebackConfig = {
	Ladder = {
		{ Coins = 60 },
		{ Coins = 90 },
		{ Coins = 120, Treats = 1 },
		{ Coins = 150 },
		{ Coins = 200, Treats = 2 },
		{ Coins = 250 },
		{ Coins = 400, Treats = 4 }, -- day 7: the big one
	},
	ForgiveDays = 1,
	-- In rotation order (Common and Rare pets only, so every kid can carry it). It visits every map that week.
	EventPets = { "MothBunny", "JellyKitty", "BalloonPup", "FogFox", "LanternDuckling", "CottonCandyLamb", "MoonSeal", "TicketBat", "HermitHamster", "PopcornHamster", "ClownPoodle", "SheetPup" },
	EventValue = 2,
	EventSteps = {
		{ Need = 1, Coins = 100 },
		{ Need = 3, Treats = 2 },
		{ Need = 5, Variant = "Moonlit" },
	},
	EventColor = Color3.fromRGB(255, 214, 90),
	EventTag = "Pet of the Week",
}

return Comeback
