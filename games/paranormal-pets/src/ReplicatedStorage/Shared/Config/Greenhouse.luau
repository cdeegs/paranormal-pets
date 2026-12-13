--!strict
-- Config/Greenhouse: every number for map 3, the Overgrown Greenhouse, and its monster, the Gardener (Services/Pets/GardenerService).
-- Her one trick: SHE WATERS THE GARDEN. She walks a loop and stops to water at each stop; a glowing circle on the floor in front of her
-- is her watering circle, and a dog that stands in it is spotted. Vine walls block the shortcuts and shrink while a dog stands by a
-- lantern post (the lanterns hang on posts and cannot be carried).
export type GreenhouseConfig = {
	ItemId: string,
	LanternName: string,
	Vines: { Range: number, RegrowSeconds: number, Step: number, ShrinkSeconds: number, InsidePad: number },
	Lantern: { OpenRadius: number, LightRange: number, LightBrightness: number, Color: Color3 },
	Cone: { Radius: number, WaterRadius: number, Ahead: number, SpotSeconds: number, WaterSeconds: number, Color: Color3, Transparency: number },
	Gardener: {
		SafeSeconds: number,
		PatrolSpeed: number,
		ChaseSpeed: number,
		NoticeRadius: number,
		LoseRadius: number,
		CatchDistance: number,
		CatchCooldown: number,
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
		Range = 18, -- studs: a lantern post this close to a vine wall can open it (when a dog stands at the post)
		RegrowSeconds = 8, -- a vine wall grows back this long after the last lantern left (never while a dog is behind it)
		Step = 0.2, -- seconds between vine checks
		ShrinkSeconds = 0.6, -- how long the shrink looks (your screen)
		InsidePad = 2, -- studs added round a vine's inside box when checking for a dog behind it
	},
	Lantern = {
		OpenRadius = 9, -- studs: a dog this close to a lantern post opens the vine walls near it
		LightRange = 22,
		LightBrightness = 1.6,
		Color = Color3.fromRGB(255, 214, 120),
	},
	Cone = {
		Radius = 7, -- her watering circle, in studs, while she walks
		WaterRadius = 11, -- ...and while she stops to water
		Ahead = 9, -- studs in front of her that the circle is centred
		SpotSeconds = 0.8, -- standing in the circle this long and she spots you (a fair warning to run)
		WaterSeconds = 3.5, -- she stops this long at each stop on her round
		Color = Color3.fromRGB(120, 255, 120),
		Transparency = 0.6,
	},
	Gardener = {
		SafeSeconds = 12, -- a calm start: she does not move
		PatrolSpeed = 7, -- her round, when every lantern is on its post
		-- Fun review 2026-12-13: at 13.5 she was slower than a walking dog, so she could never catch anyone. Now she is faster than a
		-- walking dog (16) and slower than a sprinting one (24): once she has you, sprint, or she gets you (the house rule: a sprinting
		-- dog always gets away). Her circle is still the fair warning: she only chases a dog it has lit for SpotSeconds.
		ChaseSpeed = 18,
		NoticeRadius = 6, -- a dog this close beside her is spotted at once (her circle is how she sees)
		LoseRadius = 28, -- a dog she noticed gets this far away: she forgets it
		CatchDistance = 4,
		CatchCooldown = 3,
		RepathEvery = 0.6,
		StuckSeconds = 2.5,
		Path = { AgentRadius = 2, AgentHeight = 7 },
		HipHeight = 3,
		GlowColor = Color3.fromRGB(150, 255, 140),
	},
}

return Greenhouse
