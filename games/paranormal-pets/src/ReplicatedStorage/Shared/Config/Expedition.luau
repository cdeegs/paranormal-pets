--!strict
-- Config/Expedition: one run into the haunted house (Batches 4, 6 and 8).
-- ExpeditionService owns the run. (Not "RunService": that's a built-in Roblox service.)

export type ExpeditionConfig = {
	MaxSquadSize: number,
	DawnSeconds: number,
	CountdownSeconds: number,
	ResultsSeconds: number,
	BankZoneRadius: number,
	CreatureSpawnsPerRun: number,
	RelicSpawnsPerRun: number,
	Ghost: { FloatSpeed: number, PingCooldown: number, PingLifetime: number },
	Glitch: { PortalSeconds: number },
}

local Expedition: ExpeditionConfig = {
	MaxSquadSize = 4, -- 1 server = 1 squad in the MVP
	DawnSeconds = 600, -- 10 minutes until dawn ends the run
	CountdownSeconds = 5, -- in the yard before the house opens
	ResultsSeconds = 15, -- results screen, then back to the yard
	BankZoneRadius = 10, -- studs around the van's bank zone

	CreatureSpawnsPerRun = 6,
	RelicSpawnsPerRun = 12,

	Ghost = {
		FloatSpeed = 20,
		PingCooldown = 2,
		PingLifetime = 5, -- seconds a ping marker stays for the squad
	},

	Glitch = {
		PortalSeconds = 45, -- the escape timer after grabbing the GL1TCH Kitten
	},
}

return Expedition
