--!strict
-- Config/Expedition: one run into the haunted house (Batches 4, 6 and 8).
-- ExpeditionService owns the run. (Not "RunService": that's a built-in Roblox service.)

export type ExpeditionConfig = {
	MaxSquadSize: number,
	DawnSeconds: number,
	RushSeconds: number, -- the last seconds of a night: the Lamplighter speeds up
	RushSpeed: number, -- his speed multiplier during the rush
	CountdownSeconds: number,
	SoloCountdownSeconds: number,
	ResultsSeconds: number,
	BankZoneRadius: number,
	Bank: { Mode: "Auto" | "Drop", DropSettleSeconds: number, ThrownBankRadius: number, RemoteBankRange: number, VerticalReach: number, EachDogKeeps: number },
	MinPlayersToStart: number,
	CreatureSpawnsPerRun: number,
	RelicSpawnsPerRun: number,
	Carnival: { CreatureSpawnsPerRun: number, RelicSpawnsPerRun: number, SlotSpacing: number },
	Greenhouse: { CreatureSpawnsPerRun: number, RelicSpawnsPerRun: number, SlotSpacing: number },
	Ghost: { FloatSpeed: number, FloatHeight: number, Transparency: number, PingCooldown: number, PingLifetime: number },
	Rescue: { ItemId: string, RescueCoins: number, Color: Color3, LabelDistance: number },
	Week: { Nights: number, StepBonus: { number }, FinaleBonus: number, FinaleJackpots: number, AutoNextNight: boolean, Themes: { string }, ThemesFromNights: number },
	Glitch: { PortalSeconds: number, SpawnChance: number, PortalRadius: number, AlertRadius: number, FlickerHz: number },
	Escape: { HomeRadius: number, HomeBonus: number, BannerSeconds: number, AllRescued: boolean, AllRescuedText: string },
	Alarm: { Noise: { [string]: number }, JackpotNoise: number, RookieNoiseScale: number, BannerSeconds: number },
	PortalWaitRadius: number,
}

local Expedition: ExpeditionConfig = {
	MaxSquadSize = 4, -- 1 server = 1 squad in the MVP
	RushSeconds = 60,
	RushSpeed = 1.15,
	DawnSeconds = 240, -- 4 minutes until dawn ends the run (was 10: too slow)
	CountdownSeconds = 20, -- party lobby: after the first dog steps into the portal, friends have this long to join before the night starts (also the walk to the boat)
	SoloCountdownSeconds = 5, -- a lone dog (nobody else on the server) only waits this long
	ResultsSeconds = 15, -- results screen, then back to the yard
	BankZoneRadius = 8, -- studs around the boat's bank disc (it moves with the boat). 8 (v135 review cut 1): walk anywhere into the
	-- boat (8 x 18) or onto the train and what you carry is home. No "send" button any more.
	Bank = {
		-- "Auto": carrying an item into the zone banks it (default). "Drop": it banks only when it is let go and rests in the zone
		-- (so you can toss it in). One word to switch.
		Mode = "Auto",
		DropSettleSeconds = 0.5, -- "Drop" mode: how long a loose item must sit in the zone
		ThrownBankRadius = 10, -- "Auto" mode: a loose or flying item that touches this flat radius around the bank disc banks at once (no bounce away)
		RemoteBankRange = 0, -- studs past the bank zone you could press R to send your mouthful. 0 = the send verb is off (walk in instead)
		-- Pay: the share of the squad pool EVERY dog is paid. Loot per night is fixed, so splitting it N ways made friends earn less than
		-- solo. 1 = every dog gets the whole pool (the friends bonus in Config/Extras then makes squads pay more, never less).
		EachDogKeeps = 1,
		VerticalReach = 12, -- studs above or below the disc that still count (a throw from the dock deck, a hop on the bow)
	},
	MinPlayersToStart = 1, -- players needed before the countdown starts

	CreatureSpawnsPerRun = 6, -- the Lighthouse has 2 creature markers per story (3 stories): every marker fills
	RelicSpawnsPerRun = 9, -- 3 relic markers per story

	-- Map 2, the Moonlight Carnival (Workspace.Map2.MoonlightCarnival): bigger, so more loot. Its markers are in MoonlightCarnival.Spawns
	-- (Creature / Relic with Tier 1..3: midway 1, plaza + wheel 2, big top catwalks + funhouse maze 3). Quota is in Config/Progression.
	Carnival = {
		CreatureSpawnsPerRun = 8,
		RelicSpawnsPerRun = 12,
		SlotSpacing = 4, -- studs between dogs arriving on the station platform
	},

	-- Map 3, the Overgrown Greenhouse (Workspace.Map3.Greenhouse). Markers in Greenhouse.Spawns: Tier 1 in the open beds, Tier 2 and 3
	-- behind vine walls (you need a lantern: Config/Greenhouse).
	Greenhouse = {
		CreatureSpawnsPerRun = 10,
		RelicSpawnsPerRun = 13,
		SlotSpacing = 4, -- studs between dogs arriving at the gate
	},

	Ghost = {
		FloatSpeed = 20,
		FloatHeight = 3, -- studs a ghost hovers above the floor
		Transparency = 0.55, -- how see-through a ghost is
		PingCooldown = 2,
		PingLifetime = 5, -- seconds a ping marker stays for the squad
	},

	-- Friend rescue (2026-12-11): in a squad, a caught dog leaves a glowing spirit where it was caught. Any dog can pick it up like
	-- loot and carry (or toss) it to the boat: the friend is back on their paws on the boat, and the rescuer gets RescueCoins.
	-- A lone dog is still back on its paws by itself after Config/Lamplighter.SoloReviveSeconds.
	Rescue = {
		ItemId = "Spirit", -- the item id on the spirit (Pets/CarryRules lets any dog carry it; it is Light)
		RescueCoins = 10,
		Color = Color3.fromRGB(120, 255, 225),
		LabelDistance = 150, -- studs: how far away friends can see "Carry me to the boat!"
	},

	-- Chained nights (2026-12-11): a Moon Week of Nights nights. Each night that earns a star moves you one night on; a night with no
	-- star is played again (Config/Progression.Streak.KeepOnFail; it used to throw the whole week away).
	-- Every night of the week is a different kind of night (overhaul batch 5): Themes[n] is the Config/Extras.Events id for night n
	-- ("" = a plain night; the last night is the Full Moon). Themes start once every dog going in has finished ThemesFromNights nights,
	-- so a brand new dog's first night is plain. The star goal also follows the week: night 1 is the easiest, the Full Moon the hardest.
	-- (It is the squad's star streak.) Every night pays a bigger chain bonus, and the last night is the
	-- Full Moon: two gold jackpot pets and a big FinaleBonus for every dog if you earn a star. After the Full Moon a new week starts.
	Week = {
		Nights = 5,
		StepBonus = { 0, 10, 20, 35 }, -- coins for each dog when nights 1..4 earn a star
		FinaleBonus = 150, -- coins for each dog when the Full Moon earns a star
		FinaleJackpots = 2, -- gold jackpot pets on the Full Moon (a normal night has 1)
		-- playtest 2026-12-12: "I should be able to go back home after the first night": Go home is the default, Next night is a tap
		AutoNextNight = false,
		Themes = { "", "GoldenNight", "FogNight", "BloodMoon", "" },
		ThemesFromNights = 1,
	},

	-- Dawn is an escape (2026-12-11): for the last RushSeconds of a night a horn blows and "Boat leaves 0:59" counts down, with a glowing
	-- line to the boat. At dawn a dog on the boat is Home; a dog still out loses only what is in its mouth (it goes back in its cage).
	-- Banked coins are never at risk. Every dog that made it home gets HomeBonus coins (0 = off).
	Escape = {
		HomeRadius = 10, -- flat studs from the bank disc's centre that count as "on the boat" (the boat is 8 x 18)
		HomeBonus = 15,
		BannerSeconds = 3, -- the big "The boat leaves at dawn!" line
		-- playtest 2026-12-12: once every pet on the map is rescued (or in a dog's mouth), dawn comes early: the escape starts now
		AllRescued = true,
		AllRescuedText = "Every pet is rescued! Get to the {ride}!",
	},

	-- Grabbing a rare spook sets off an alarm (2026-12-11, Steal-an-Egg style): a "RUN!" banner and a bell for the squad, and a noise
	-- the Lamplighter comes to check. Only the first grab of each spook rings it; Sheet Pups stay quiet so early trips are calm.
	Alarm = {
		Noise = { Rare = 45, Epic = 80, Legendary = 90, Secret = 0 }, -- noise radius by rarity (Secret: the GL1TCH event makes its own)
		JackpotNoise = 45, -- a gold jackpot spook of any rarity rings at least this loud
		RookieNoiseScale = 0.5, -- rookie nights (fewer than 3 nights finished): half as loud
		BannerSeconds = 2.5,
	},

	-- The countdown only waits for friends who are near the portal: a dog alone at the portal (nobody else in the lobby within this
	-- many studs of it) gets the solo countdown, even when other players are on the server.
	PortalWaitRadius = 60,

	Glitch = {
		PortalSeconds = 45, -- the escape timer after grabbing the GL1TCH Kitten
		SpawnChance = 0.25, -- chance per run that the Kitten appears (it is worth 500 coins, 2.5 quotas)
		PortalRadius = 6, -- studs: the Kitten must reach this close to the portal to escape
		AlertRadius = 80, -- studs: grabbing it makes this much noise, so the Lamplighter comes
		FlickerHz = 2, -- the glitch screen flicker, flashes per second (must stay under Config/Safety.MaxFlashesPerSecond)
	},
}

return Expedition
