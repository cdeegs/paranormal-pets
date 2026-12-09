--!strict
-- Config/Lamplighter: the one MVP monster (Batch 5). States: Patrol, Investigate, Chase, Search, Catch.

export type LamplighterConfig = {
	PatrolSpeed: number,
	InvestigateSpeed: number,
	ChaseSpeed: number,
	GlitchSpeedMultiplier: number,
	Vision: { Range: number, HalfAngle: number, LoseSightAfter: number },
	Hearing: { Multiplier: number },
	SearchTime: number,
	CatchDistance: number,
	CatchCooldown: number,
	RepathEvery: number,
	HideNoticeDistance: number,
	Flare: { Hold: number, Seconds: number, Brightness: number, Range: number },
}

local Lamplighter: LamplighterConfig = {
	PatrolSpeed = 8,
	InvestigateSpeed = 12,
	ChaseSpeed = 19, -- slower than a sprinting dog (24), faster than a walking one (16)
	GlitchSpeedMultiplier = 1.25, -- during the GL1TCH event (Batch 8)

	Vision = {
		Range = 45, -- studs
		HalfAngle = 40, -- degrees each side of where he faces (an 80 degree cone)
		LoseSightAfter = 2.5, -- seconds without line of sight before Chase becomes Search
	},

	Hearing = {
		Multiplier = 1.0, -- scales every noise radius (bark, loud creatures)
	},

	SearchTime = 8, -- seconds he looks around the last spot before going back to Patrol
	CatchDistance = 4,
	CatchCooldown = 3, -- seconds before he can catch another dog
	RepathEvery = 0.5, -- seconds between path recomputes while chasing
	HideNoticeDistance = 6, -- studs: a dog hiding in a closet is invisible to him unless he is this close
	Flare = { Hold = 0.7, Seconds = 1.2, Brightness = 8, Range = 40 }, -- his lantern flares red the moment he spots you (a fair warning to run)
}

return Lamplighter
