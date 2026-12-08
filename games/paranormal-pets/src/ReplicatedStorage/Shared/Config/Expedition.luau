--!strict
-- Config/Expedition: one run into the haunted house (Batches 4, 6 and 8).
-- ExpeditionService owns the run. (Not "RunService": that's a built-in Roblox service.)

export type ExpeditionConfig = {
	MaxSquadSize: number,
	DawnSeconds: number,
	CountdownSeconds: number,
	ResultsSeconds: number,
	BankZoneRadius: number,
	Bank: { Mode: "Auto" | "Drop", DropSettleSeconds: number },
	MinPlayersToStart: number,
	CreatureSpawnsPerRun: number,
	RelicSpawnsPerRun: number,
	Ghost: { FloatSpeed: number, FloatHeight: number, Transparency: number, PingCooldown: number, PingLifetime: number },
	Glitch: { PortalSeconds: number, SpawnChance: number, PortalRadius: number, AlertRadius: number, FlickerHz: number },
}

local Expedition: ExpeditionConfig = {
	MaxSquadSize = 4, -- 1 server = 1 squad in the MVP
	DawnSeconds = 600, -- 10 minutes until dawn ends the run
	CountdownSeconds = 5, -- in the yard before the house opens
	ResultsSeconds = 15, -- results screen, then back to the yard
	BankZoneRadius = 6, -- studs around the boat's bank disc (the disc is 12 studs across and moves with the boat)
	Bank = {
		-- "Auto": carrying an item into the zone banks it (default). "Drop": it banks only when it is let go and rests in the zone
		-- (so you can toss it in). One word to switch.
		Mode = "Auto",
		DropSettleSeconds = 0.5, -- "Drop" mode: how long a loose item must sit in the zone
	},
	MinPlayersToStart = 1, -- players needed before the countdown starts

	CreatureSpawnsPerRun = 10, -- the Lighthouse has 2 creature markers per floor (5 floors): every marker fills
	RelicSpawnsPerRun = 15, -- 3 relic markers per floor

	Ghost = {
		FloatSpeed = 20,
		FloatHeight = 3, -- studs a ghost hovers above the floor
		Transparency = 0.55, -- how see-through a ghost is
		PingCooldown = 2,
		PingLifetime = 5, -- seconds a ping marker stays for the squad
	},

	Glitch = {
		PortalSeconds = 45, -- the escape timer after grabbing the GL1TCH Kitten
		SpawnChance = 1, -- chance per run that the Kitten appears (1 = every run, for testing; lower it before launch)
		PortalRadius = 6, -- studs: the Kitten must reach this close to the portal to escape
		AlertRadius = 80, -- studs: grabbing it makes this much noise, so the Lamplighter comes
		FlickerHz = 2, -- the glitch screen flicker, flashes per second (must stay under Config/Safety.MaxFlashesPerSecond)
	},
}

return Expedition
