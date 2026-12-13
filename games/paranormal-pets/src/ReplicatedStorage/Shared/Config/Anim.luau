--!strict
-- Config/Anim: how the animals and the Lamplighter move (code-driven: AnimController turns Motor6D joints on each player's screen).
-- Angles are in radians, times in seconds. Nothing here changes gameplay.

export type CreatureAnim = { BobHeight: number, BobSpeed: number, Roll: number, RollSpeed: number, Hop: number, StruggleScale: number }

export type AnimConfig = {
	Dog: {
		StrideRate: number, -- walk phase per stud travelled
		LegSwing: number, -- how far the legs swing at a full run
		RunSpeedForFull: number, -- studs/s that count as a full stride
		TailIdleWag: number,
		TailIdleSpeed: number,
		TailRunWag: number,
		TailRunSpeed: number,
		JawOpen: number, -- jaw dips this much when you grab something
		JawSeconds: number,
		HeadBob: number,
		Blend: number, -- bigger = snappier
	},
	Creature: { [string]: CreatureAnim },
	CreatureDefault: CreatureAnim,
	Legs: { Swing: number, StrideRate: number, FullSpeed: number, Kick: number, KickRate: number, Idle: number, IdleRate: number, JumpSpread: number },
	Skin: { StrideRate: number, WalkBob: number, RunBob: number, Waddle: number, Lean: number, RunSpeed: number, JumpTilt: number, Breath: number, BreathSpeed: number, Blend: number },
	CreatureRange: number, -- studs from your camera: further ones are not animated
	Lamplighter: {
		WalkSwing: number,
		WalkRate: number,
		LanternRaise: number, -- arm angle while he has spotted a dog
		RaiseSeconds: number,
		SearchSweep: number,
		Blend: number,
	},
}

local Anim: AnimConfig = {
	Dog = {
		StrideRate = 1.1,
		LegSwing = 0.75,
		RunSpeedForFull = 20,
		TailIdleWag = 0.35,
		TailIdleSpeed = 3,
		TailRunWag = 0.6,
		TailRunSpeed = 9,
		JawOpen = 0.45,
		JawSeconds = 0.18,
		HeadBob = 0.06,
		Blend = 11, -- playtest 2026-12-12: "make the animations a little better... blocky and weird" (was 16: snappy, now eased)
	},
	-- A worn pet skin (Forms): the whole pet hops along as you move (studs and radians). Playtest 2026-12-12.
	-- Pet legs (LegA_n / LegB_n, cut by tools/blender/make_pets.py rig_split): the two groups swing opposite ways, pivoting at the top of
	-- each leg. Used by loose and carried pets and by worn skins. Report card 2026-12-13: "skins are just blocks, give them walk, run, jump".
	Legs = { Swing = 0.7, StrideRate = 1.6, FullSpeed = 16, Kick = 0.55, KickRate = 14, Idle = 0.08, IdleRate = 2.5, JumpSpread = 0.6 },
	Skin = { StrideRate = 0.8, WalkBob = 0.35, RunBob = 0.6, Waddle = 0.12, Lean = 0.12, RunSpeed = 20, JumpTilt = 0.3, Breath = 0.05, BreathSpeed = 2, Blend = 12 },
	Creature = {
		SheetPup = { BobHeight = 0.18, BobSpeed = 2.4, Roll = 0.08, RollSpeed = 1.6, Hop = 0, StruggleScale = 2.5 },
		MothBunny = { BobHeight = 0.35, BobSpeed = 3.5, Roll = 0.12, RollSpeed = 5, Hop = 0.6, StruggleScale = 2 },
		PumpkinHound = { BobHeight = 0.12, BobSpeed = 1.8, Roll = 0.1, RollSpeed = 1.2, Hop = 0, StruggleScale = 3 },
		GlitchKitten = { BobHeight = 0.25, BobSpeed = 4.5, Roll = 0.2, RollSpeed = 7, Hop = 0.3, StruggleScale = 2.5 },
		-- pets pass (2026-12-11); Moonlit and Rainbow pets move like their normal pet
		JellyKitty = { BobHeight = 0.3, BobSpeed = 2.0, Roll = 0.06, RollSpeed = 1.4, Hop = 0, StruggleScale = 2.5 }, -- floats and drifts
		LanternDuckling = { BobHeight = 0.1, BobSpeed = 3.2, Roll = 0.14, RollSpeed = 5, Hop = 0.25, StruggleScale = 2.5 }, -- waddle-hop
		HermitHamster = { BobHeight = 0.08, BobSpeed = 4, Roll = 0.05, RollSpeed = 3, Hop = 0, StruggleScale = 3 },
		FogFox = { BobHeight = 0.12, BobSpeed = 2.6, Roll = 0.08, RollSpeed = 2.2, Hop = 0.3, StruggleScale = 2 },
		MoonSeal = { BobHeight = 0.1, BobSpeed = 1.8, Roll = 0.16, RollSpeed = 1.6, Hop = 0, StruggleScale = 3 }, -- wobbly
		AnchorTurtle = { BobHeight = 0.06, BobSpeed = 1.2, Roll = 0.05, RollSpeed = 0.8, Hop = 0, StruggleScale = 3 }, -- slow
		KrakenKitten = { BobHeight = 0.22, BobSpeed = 3.2, Roll = 0.16, RollSpeed = 3.6, Hop = 0.2, StruggleScale = 2.5 },
		BalloonPup = { BobHeight = 0.4, BobSpeed = 1.6, Roll = 0.12, RollSpeed = 1.2, Hop = 0, StruggleScale = 2 }, -- floaty
		PopcornHamster = { BobHeight = 0.08, BobSpeed = 4.2, Roll = 0.06, RollSpeed = 3, Hop = 0.15, StruggleScale = 3 },
		CottonCandyLamb = { BobHeight = 0.12, BobSpeed = 2.8, Roll = 0.08, RollSpeed = 2, Hop = 0.35, StruggleScale = 2.5 }, -- boing
		ClownPoodle = { BobHeight = 0.12, BobSpeed = 3.4, Roll = 0.12, RollSpeed = 4, Hop = 0.4, StruggleScale = 2 }, -- bouncy show dog
		TicketBat = { BobHeight = 0.35, BobSpeed = 5, Roll = 0.18, RollSpeed = 6, Hop = 0, StruggleScale = 2 }, -- flutter
		CarouselPony = { BobHeight = 0.3, BobSpeed = 1.4, Roll = 0.04, RollSpeed = 0.7, Hop = 0, StruggleScale = 3 }, -- merry-go-round up and down
		StarmaneCub = { BobHeight = 0.12, BobSpeed = 2.4, Roll = 0.1, RollSpeed = 2, Hop = 0.3, StruggleScale = 2.5 },
	},
	CreatureDefault = { BobHeight = 0.15, BobSpeed = 2.5, Roll = 0.08, RollSpeed = 2, Hop = 0, StruggleScale = 2 },
	CreatureRange = 120,
	Lamplighter = {
		WalkSwing = 0.55,
		WalkRate = 0.9,
		LanternRaise = 2.3,
		RaiseSeconds = 0.25,
		SearchSweep = 0.5,
		Blend = 12,
	},
}

return Anim
