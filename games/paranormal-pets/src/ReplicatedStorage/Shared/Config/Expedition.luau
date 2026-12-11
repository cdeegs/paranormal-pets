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
	Ghost: { FloatSpeed: number, FloatHeight: number, Transparency: number, PingCooldown: number, PingLifetime: number },
	Glitch: { PortalSeconds: number, SpawnChance: number, PortalRadius: number, AlertRadius: number, FlickerHz: number },
}

local Expedition: ExpeditionConfig = {
	MaxSquadSize = 4, -- 1 server = 1 squad in the MVP
	RushSeconds = 60,
	RushSpeed = 1.15,
	DawnSeconds = 240, -- 4 minutes until dawn ends the run (was 10: too slow)
	CountdownSeconds = 20, -- party lobby: after the first dog steps into the portal, friends have this long to join before the night starts (also the walk to the boat)
	SoloCountdownSeconds = 5, -- a lone dog (nobody else on the server) only waits this long
	ResultsSeconds = 15, -- results screen, then back to the yard
	BankZoneRadius = 5, -- studs around the boat's bank disc (the disc is 10 studs across and moves with the boat)
	Bank = {
		-- "Auto": carrying an item into the zone banks it (default). "Drop": it banks only when it is let go and rests in the zone
		-- (so you can toss it in). One word to switch.
		Mode = "Auto",
		DropSettleSeconds = 0.5, -- "Drop" mode: how long a loose item must sit in the zone
		ThrownBankRadius = 8, -- "Auto" mode: a loose or flying item that touches this flat radius around the bank disc banks at once (no bounce away)
		RemoteBankRange = 10, -- studs past the edge of the bank disc you can be and still press R to send your mouthful to the boat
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

	Ghost = {
		FloatSpeed = 20,
		FloatHeight = 3, -- studs a ghost hovers above the floor
		Transparency = 0.55, -- how see-through a ghost is
		PingCooldown = 2,
		PingLifetime = 5, -- seconds a ping marker stays for the squad
	},

	Glitch = {
		PortalSeconds = 45, -- the escape timer after grabbing the GL1TCH Kitten
		SpawnChance = 0.25, -- chance per run that the Kitten appears (it is worth 500 coins, 2.5 quotas)
		PortalRadius = 6, -- studs: the Kitten must reach this close to the portal to escape
		AlertRadius = 80, -- studs: grabbing it makes this much noise, so the Lamplighter comes
		FlickerHz = 2, -- the glitch screen flicker, flashes per second (must stay under Config/Safety.MaxFlashesPerSecond)
	},
}

return Expedition
