--!strict
-- Config/Audio: every sound id in the game (Batch 9). Paste an asset id ("rbxassetid://123") into a slot to turn that sound on;
-- an empty string means silent, so nothing breaks while sounds are missing. AudioController plays them. All sounds must be original
-- or licensed (no copyrighted music). The bark's id stays in Config/Dog.Bark.SoundId (DogController plays it).

export type AudioConfig = {
	Volume: { Music: number, Sfx: number },
	Music: { Run: string, Yard: string, Chase: string, Glitch: string }, -- loops: in the house, in the yard, while chased, during the GL1TCH event
	Sfx: { Footstep: string, Grab: string, Drop: string, Toss: string, Catch: string, Bank: string, Poof: string, Ping: string, Portal: string, NewForm: string, LamplighterStep: string, Spotted: string, Huh: string, Jackpot: string, Squeak: string, CageClick: string, CageClunk: string, CageOpen: string },
	LanternHum: string, -- a quiet 3D loop on the Lamplighter's lantern: you hear him before you see him
	StepEvery: { Walk: number, Chase: number }, -- seconds between his footsteps
	FootstepEvery: number,
}

local Audio: AudioConfig = {
	Volume = { Music = 0.35, Sfx = 0.7 },
	Music = { Run = "", Yard = "", Chase = "", Glitch = "" },
	Sfx = {
		Footstep = "", -- your dog's paws while it runs
		Grab = "", -- a chomp when a mouth closes on something
		Drop = "",
		Toss = "",
		Catch = "",
		Bank = "", -- coins into the van
		Poof = "", -- a dog becomes a ghost (soft, never loud)
		Ping = "",
		Portal = "", -- the GL1TCH portal hum
		NewForm = "",
		LamplighterStep = "", -- his heavy steps get louder as he gets close (tension comes from footsteps, not jump scares)
		Spotted = "", -- a short sting when he spots someone (with the red "!")
		Huh = "", -- a low "hm?" when he hears a noise and goes to check
		Jackpot = "", -- a sparkle when the jackpot creature is banked
		Squeak = "", -- a creature squeaks when it is grabbed
		CageClick = "", -- the padlock dial ticking while a dog unlocks a cage (quiet, 3D at the lock)
		CageClunk = "", -- a tumbler dropping: a heavier clunk each quarter of the way
		CageOpen = "", -- the padlock pops off and the door creaks open
	},
	LanternHum = "",
	StepEvery = { Walk = 0.55, Chase = 0.36 },
	FootstepEvery = 0.32, -- seconds between paw steps while moving
}

return Audio
