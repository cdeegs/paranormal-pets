--!strict
-- Config/Greenhouse: every number for map 3, the Overgrown Greenhouse, and its monster, the Gardener (Services/Pets/GardenerService).
-- Her one trick: SHE FOLLOWS THE LANTERN. A lantern in a dog's mouth (or lying on the floor) makes the vine walls near it shrink away,
-- and she always walks to the nearest lantern that is off its post, to put it back. Lantern or pet, never both: a dog has one mouth.
export type GreenhouseConfig = {
	ItemId: string,
	LanternName: string,
	Vines: { Range: number, RegrowSeconds: number, Step: number, ShrinkSeconds: number, InsidePad: number },
	Lantern: { OffPost: number, LightRange: number, LightBrightness: number, Color: Color3 },
	Gardener: {
		SafeSeconds: number,
		PatrolSpeed: number,
		FetchSpeed: number,
		ChaseSpeed: number,
		CarrySpeed: number,
		NoticeRadius: number,
		LoseRadius: number,
		CatchDistance: number,
		CatchCooldown: number,
		PickUpDistance: number,
		PostDistance: number,
		RepathEvery: number,
		StuckSeconds: number,
		Path: { AgentRadius: number, AgentHeight: number },
		HipHeight: number,
		GlowColor: Color3,
	},
}

local Greenhouse: GreenhouseConfig = {
	ItemId = "Lantern", -- the ItemId on a lantern a dog can carry (Pets/CarryRules: Light). It never banks.
	LanternName = "Lantern",
	Vines = {
		Range = 15, -- studs: a lit lantern this close to a vine wall makes it shrink away
		RegrowSeconds = 2.5, -- a vine wall grows back this long after the last lantern left (never while a dog is behind it)
		Step = 0.2, -- seconds between vine checks
		ShrinkSeconds = 0.6, -- how long the shrink looks (your screen)
		InsidePad = 2, -- studs added round a vine's inside box when checking for a dog behind it
	},
	Lantern = {
		OffPost = 3, -- studs from its post before a lantern counts as taken
		LightRange = 22,
		LightBrightness = 1.6,
		Color = Color3.fromRGB(255, 214, 120),
	},
	Gardener = {
		SafeSeconds = 12, -- a calm start: she does not move
		PatrolSpeed = 7, -- her round, when every lantern is on its post
		FetchSpeed = 10, -- walking to a lantern that lies on the floor
		ChaseSpeed = 13.5, -- after a dog (a walking dog does 16, so you can always get away with an empty or light mouth)
		CarrySpeed = 9, -- taking a lantern back to its post
		NoticeRadius = 8, -- she only notices a dog this close (she looks at her plants, not at you)
		LoseRadius = 16, -- a dog she noticed gets this far away: she forgets it
		CatchDistance = 4,
		CatchCooldown = 3,
		PickUpDistance = 4.5, -- she picks a lantern off the floor from here
		PostDistance = 5, -- she hangs a lantern back on its post from here
		RepathEvery = 0.6,
		StuckSeconds = 2.5,
		Path = { AgentRadius = 2, AgentHeight = 7 },
		HipHeight = 3,
		GlowColor = Color3.fromRGB(150, 255, 140),
	},
}

return Greenhouse
