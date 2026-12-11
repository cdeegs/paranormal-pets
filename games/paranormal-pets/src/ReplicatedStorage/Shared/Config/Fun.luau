--!strict
-- Config/Fun: the fun pass Charlie picked on 2026-12-11 (all six ideas). Change numbers here only.
--   * Jackpot: one creature a night is a gold "jackpot" that runs away from dogs; worth Multiplier x its value.
--   * AirCatch: catching a friend's throw in mid-air pays both dogs a little (a few times a night).
--   * Pay: a coin bonus for each star earned, and new players earn more on their first nights (a perk after night 1).
--   * Juice: screen shake sizes for grab and bank (the flying coins are in JuiceController).
--   * Danger: how long the "!" shows over the Lamplighter when he spots someone.

export type FunConfig = {
	Jackpot: { Enabled: boolean, Multiplier: number, FleeRadius: number, FleeSpeed: number, Leash: number, Attribute: string },
	AirCatch: { Coins: number, MaxPerNight: number },
	Pay: { StarBonus: { number }, NewPlayerNights: number, NewPlayerMultiplier: number },
	Juice: { GrabShake: number, BankShake: number, Coins: number, BigBankValue: number },
	Danger: { AlertSeconds: number },
	StarMoment: { Enabled: boolean, SecondsLeft: number, Attribute: string, BeamHeight: number },
}

local Fun: FunConfig = {
	Jackpot = {
		Enabled = true,
		Multiplier = 3, -- a jackpot Sheet Pup pays 75 instead of 25
		FleeRadius = 16, -- studs: it starts running when a dog gets this close
		FleeSpeed = 19, -- faster than a walking dog (16), slower than a sprint (24): you have to sprint or corner it
		Leash = 40, -- studs from its spawn: it never runs further than this (so it can't run into the sea)
		Attribute = "Jackpot", -- Model attribute (true) on the night's jackpot creature
	},
	-- The star moment (v135 review add 7): halfway through a night one more pet turns gold (a jackpot, Jackpot.Multiplier x its
	-- value) and a tall sparkle beam rises from it, so the middle of the night has a peak. Everyone sees "A Star Pet appeared!".
	StarMoment = {
		Enabled = true,
		SecondsLeft = 130, -- it happens when this many seconds of the night are left (a night is about 4 minutes)
		Attribute = "StarPet", -- Model attribute (true) on the star pet
		BeamHeight = 70, -- studs: how high the beam reaches
	},
	AirCatch = { Coins = 15, MaxPerNight = 6 }, -- each dog gets this many coins per caught throw, up to MaxPerNight catches a night
	Pay = {
		StarBonus = { 25, 50, 100 }, -- extra coins for each dog when the squad earns star 1, 2 and 3 (added up: 3 stars = +175)
		NewPlayerNights = 3, -- your first nights...
		NewPlayerMultiplier = 1.5, -- ...pay this much more
	},
	Juice = {
		GrabShake = 0.12, -- camera shake (studs) when your mouth closes on something
		BankShake = 0.35, -- when your squad banks
		Coins = 8, -- voxel coins that fly to the top bar on a bank
		BigBankValue = 120, -- a bank worth at least this throws twice the coins
	},
	Danger = { AlertSeconds = 1.6 },
}

return Fun
