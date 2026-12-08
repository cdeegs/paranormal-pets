--!strict
-- Config/Dog: every tunable number for the Dog (Batch 1: walk, sprint, jump, stamina, bark, camera).
-- Change numbers here, never in the code that reads them. Units: studs and seconds.

export type DogConfig = {
	WalkSpeed: number,
	SprintSpeed: number,
	JumpPower: number,
	HipHeight: number,
	Stamina: { Max: number, DrainPerSecond: number, RegenPerSecond: number, RegenDelay: number, MinToStart: number },
	Bark: { Cooldown: number, Loudness: number },
	Camera: { Distance: number, Height: number, PhoneDistance: number },
}

local Dog: DogConfig = {
	WalkSpeed = 16, -- Roblox default, so the dog feels normal before tuning
	SprintSpeed = 24, -- 1.5x walk
	JumpPower = 40, -- a little lower than default: dogs hop, they don't fly
	HipHeight = 1.2, -- legs are 1.2 studs tall on the placeholder dog (builders/20_placeholder_dog)

	Stamina = {
		Max = 100,
		DrainPerSecond = 20, -- 5 s of sprint from full
		RegenPerSecond = 25, -- 4 s back to full
		RegenDelay = 0.75, -- wait this long after sprinting before stamina comes back
		MinToStart = 15, -- can't start a sprint below this, so the bar can't flicker on and off
	},

	Bark = {
		Cooldown = 1.5, -- seconds between barks (the server enforces it)
		Loudness = 60, -- noise radius in studs the Lamplighter can hear (Batch 5)
	},

	Camera = {
		Distance = 12, -- third-person distance behind the dog on PC
		Height = 4,
		PhoneDistance = 14, -- a bit further on phones so you can see around you
	},
}

return Dog
