--!strict
-- Config/Lamplighter: the one MVP monster (Batch 5). States: Patrol, Investigate, Chase, Search, Catch.

export type LamplighterConfig = {
	PatrolSpeed: number,
	InvestigateSpeed: number,
	ChaseSpeed: number,
	ChaseBurst: { Speed: number, Seconds: number },
	StartPoint: number,
	GlitchSpeedMultiplier: number,
	Vision: { Range: number, HalfAngle: number, LoseSightAfter: number, MaxHeight: number },
	Hearing: { Multiplier: number },
	SearchTime: number,
	CatchDistance: number,
	CatchCooldown: number,
	CatchWarning: number, -- seconds he must have been chasing (lantern flared) before he can catch
	RookieCatchWarning: number, -- CatchWarning on a rookie night: a longer, fairer warning
	RookieSafeSeconds: number, -- his calm start on a rookie night (fewer than 3 nights finished)
	FirstNightSafeSeconds: number, -- a brand-new dog's very first night: he sees nobody until the first pet is on the boat (at most this long)
	FirstNightAfterRescue: number, -- and then this many seconds more before he wakes
	SafeSeconds: number, -- seconds at the start of a night when he cannot see anyone
	SoloReviveSeconds: number, -- a lone dog that is caught floats this long, then is back on its paws (the night does not end)
	ReviveGrace: number,
	SavedReviveDelay: number, -- seconds before a saved (paid earlier) Revive puts a caught dog back on its paws
	ReviveDistance: number,
	RepathEvery: number,
	Flare: { Hold: number, Seconds: number, Brightness: number, Range: number },
	Roam: { Enabled: boolean, Every: { number }, Offset: number, NoiseMemory: number, MinNoise: number, MaxDistance: number, Tries: number, MaxStep: number },
	ModelScale: number,
	Legs: number,
	Ringmaster: {
		StartPoint: number,
		SafeRing: number,
		RingColor: Color3,
		GlowColor: Color3,
		BellPitch: number,
		Music: {
			Enabled: boolean,
			Play: { number },
			Warn: number,
			RookieWarn: number,
			Freeze: { number },
			RookieFreeze: number,
			React: number,
			MoveSpeed: number,
			Range: number,
			ProwlSpeed: number,
			NearNotice: number,
			LockCounts: boolean,
			FakeChance: number,
			FakeAfter: number,
		},
		Spotlight: {
			Enabled: boolean,
			Radius: number,
			Speed: number,
			EndSpeed: number,
			RookieSpeed: number,
			Sweeps: { Early: number, Late: number, LateAt: number, Span: number, Period: number, EndPeriod: number, RookieCount: number },
			React: number,
			Repick: number,
			Reach: number,
			SendEvery: number,
			Color: Color3,
			HuntColor: Color3,
		},
	},
	Path: { AgentRadius: number, AgentHeight: number, CanJump: boolean },
	InvestigateMax: number,
	PatrolArrive: number,
	Cone: {
		Rays: number,
		UpdateHz: number,
		FloorTransparency: number,
		BeamTransparency: number,
		SleepyTransparency: number,
		Color: Color3,
		ChaseColor: Color3,
		SpotBrightness: number,
	},
}

local Lamplighter: LamplighterConfig = {
	-- playtest 2026-12-12: "slightly too easy... a little bit faster, don't go too crazy": 8 / 12 / 17.5 before
	PatrolSpeed = 10,
	InvestigateSpeed = 14,
	ChaseSpeed = 18.5, -- slower than a sprinting dog (24), a little faster than a walking one (16)
	-- The first seconds of a chase he lunges (v135 review, change 5): a walking dog gets closer, a sprinting dog (24) still gets away.
	-- So the chase is a real "run!" moment and kids learn Sprint, and the "just outrun him" rule holds (no hiding spots).
	ChaseBurst = { Speed = 19, Seconds = 2 },
	-- He starts each night on this patrol point (Spawns.Lamplighter.Patrol_NN): the top story, far from the dock stairs, so the first
	-- meeting is him coming down toward you, not him standing at the door when you walk up (v135 review F10).
	StartPoint = 11,
	-- The carnival's monster (v135 review add 3): the Ringmaster. Same brain, speeds and fair-warning rules as the Lamplighter (so you
	-- can always just outrun him), with his own rig (ServerStorage.Monsters.Ringmaster) and patrol (Map2.MoonlightCarnival.Spawns.Patrol).
	-- He rings a bell when he spots you, and the glowing ring around the train is safe: he can't see or catch a dog inside it.
	Ringmaster = {
		StartPoint = 13, -- Patrol_13, the far end of the midway from the train (the route has 18 points since the v163 walk test)
		SafeRing = 16, -- studs around the train's bank disc
		RingColor = Color3.fromRGB(120, 255, 170),
		GlowColor = Color3.fromRGB(255, 70, 60), -- his eyes' light (his "lantern")
		BellPitch = 1.5, -- his bell is the dawn bell sound, higher
		-- "When the music stops, freeze!" (Charlie, 2026-12-11): his own pattern, not the Lamplighter's light. The carnival music plays
		-- (Play seconds, random in the range) and he can't see anyone new: he dances along his route. Then a clear warning (Warn
		-- seconds: the music slows, "Music stopping... 3 2 1") and the music stops (Freeze seconds): he looks all round. After React
		-- seconds (time to let go of the stick), any dog within Range studs he has a clear line to that moves faster than MoveSpeed
		-- studs a second is spotted and chased, with the same fair chase as always (sprint beats him). A dog he is already chasing
		-- stays chased while he can see it. The safe ring around the train still works. Nothing happens in his calm start.
		-- The rebuild (overhaul batch 4, approved 2026-12-12). The old game was solved by letting go of the stick, and he stood still
		-- while he looked, so nothing was at stake. Now:
		--   * He keeps walking in the silence (ProwlSpeed, slower than his patrol), so who he has a clear line to keeps changing:
		--     you hold still while he walks past.
		--   * Working a cage lock counts as moving (LockCounts). The lock keeps what you did, so you let go and carry on after.
		--   * While the music plays he still notices a dog within NearNotice studs on his floor: no dancing round his feet.
		--   * The rhythm is uneven: the music plays Play[1]..Play[2] seconds, the silence lasts Freeze[1]..Freeze[2] seconds and
		--     nobody is told how long. After FakeAfter real silences, a warning is a trick FakeChance of the time: the music picks
		--     up again ("Just kidding!"). Never two tricks in a row, never on a rookie night (those use RookieFreeze too).
		-- The music game is off (playtest 2026-12-12: "I don't even like the music idea, change it"). Kept for reference.
		Music = {
			Enabled = false,
			Play = { 7, 16 },
			Warn = 3,
			RookieWarn = 4,
			Freeze = { 3, 6.5 },
			RookieFreeze = 3.5,
			React = 0.6,
			MoveSpeed = 3,
			Range = 70,
			ProwlSpeed = 6,
			NearNotice = 8,
			LockCounts = true,
			FakeChance = 0.2,
			FakeAfter = 2,
		},
		-- "Stay out of the spotlight!" (playtest 2026-12-12: a new, clear, suspenseful rule). His big circus spotlight glides over the
		-- ground after the nearest dog, slower than a walking dog, so you can always step out of it. Stand in it for React seconds and
		-- he knows where you are: the bell rings and he chases (sprint still beats him). The train's safe ring is still safe, the
		-- spotlight sleeps through his calm start, and while it hunts one dog it re-picks the nearest every Repick seconds.
		-- He has no lantern cone: the spotlight is how he sees. Pets/RingmasterController draws it from Workspace attribute RingSpot.
		Spotlight = {
			Enabled = true,
			Radius = 8, -- studs: the circle of light
			-- Fun review 2026-12-13 ("the easiest threat in the game": 9.5, so you just stepped out). SHOWTIME: his hunting light starts
			-- at Speed and speeds up through the night to EndSpeed, faster than a walking dog (16) and slower than a sprinting one (24):
			-- a walking dog gets caught by it, a sprinting dog gets out. Sprint is the answer, like the Lamplighter's chase.
			Speed = 13,
			EndSpeed = 17.5,
			RookieSpeed = 7,
			-- ...and more lights sweep the midway in patterns, like a light show: Early of them from the start, Late after LateAt of the
			-- night. Each sweeps Span studs back and forth (or round) one of his route points, once every Period seconds at the start and
			-- EndPeriod by dawn. The patterns are steady, so you can read them and dance through. A rookie night has RookieCount.
			Sweeps = { Early = 2, Late = 3, LateAt = 0.5, Span = 22, Period = 11, EndPeriod = 6.5, RookieCount = 1 },
			React = 0.8, -- seconds in the light before he knows (the light turns red at once: that is the warning)
			Repick = 5,
			Reach = 140, -- studs from him: a dog further than this is not hunted
			SendEvery = 0.1, -- seconds between position updates sent to the screens
			Color = Color3.fromRGB(255, 240, 190),
			HuntColor = Color3.fromRGB(255, 70, 60),
		},
	},
	GlitchSpeedMultiplier = 1.25, -- during the GL1TCH event (Batch 8)

	Vision = {
		Range = 45, -- studs
		HalfAngle = 40, -- degrees each side of where he faces (an 80 degree cone)
		LoseSightAfter = 2.5, -- seconds without line of sight before Chase becomes Search
		MaxHeight = 9, -- studs up or down: he never spots a dog on another floor (the stories are 14 to 16 studs apart)
	},

	Hearing = {
		Multiplier = 1.0, -- scales every noise radius (bark, loud creatures)
	},

	SearchTime = 8, -- seconds he looks around the last spot before going back to Patrol
	CatchDistance = 4,
	CatchCooldown = 3, -- seconds before he can catch another dog
	CatchWarning = 1.2, -- the red lantern flare is a fair warning: no catch until he has chased you this long
	RookieCatchWarning = 3, -- rookie nights: 3 s of red lantern before he can catch (the house rule: every threat gets 3 s+)
	RookieSafeSeconds = 50,
	-- Overhaul batch 7: on a phone the row alone took longer than the 50 s calm start, and he caught the new dog seconds after
	-- its first grab. The first rescue is now always a win; he wakes after it.
	FirstNightSafeSeconds = 600,
	FirstNightAfterRescue = 12,
	SafeSeconds = 20, -- a calm start: he cannot see anyone for the first 20 s of a night
	SoloReviveSeconds = 10,
	ReviveDistance = 35, -- a dog revived closer than this to him wakes at the nearest loot spot at least this far away
	SavedReviveDelay = 1.5,
	ReviveGrace = 6, -- seconds a revived dog is invisible to him (so you are not caught again on the spot)
	RepathEvery = 0.5, -- seconds between path recomputes while chasing
	Flare = { Hold = 0.7, Seconds = 1.2, Brightness = 4, Range = 28 }, -- his lantern flares red the moment he spots you (a fair warning to run)
	-- He roams the whole map (Charlie, 2026-12-11: "you can just go to the underside of the lighthouse or the shipwreck island and you
	-- don't get chased"). Every Every[1]..Every[2] seconds on patrol he sets out to look: toward the last loud noise anywhere on the map
	-- (one he was too far to hear properly, louder than MinNoise, in the last NoiseMemory seconds), else to a spot about Offset studs
	-- from a random dog. He walks there at Investigate speed and everyone sees "He heard something...", so it is never a surprise.
	-- MaxDistance: he only roams toward a dog this close (studs). A dog still at the far start dock is across the sea, he cannot get there.
	-- Tries: how many spots round the dog he lines up (ground within MaxStep studs of the dog's own floor); if he finds no way to one he
	-- tries the next, and last of all the spot the dog stood on.
	-- playtest 2026-12-12: he stayed up top too long (Every was 22..34, MaxDistance 150)
	Roam = { Enabled = true, Every = { 13, 22 }, Offset = 14, NoiseMemory = 25, MinNoise = 20, MaxDistance = 200, Tries = 4, MaxStep = 3 },
	ModelScale = 0.9, -- a little shorter so he fits under beams and through doors (he used to get stuck)
	-- Legs (studs, before ModelScale): both monster rigs have one tall root box that stood flat on the floor, so they had nothing to
	-- step with and stuttered at the foot of every ramp and on door sills. At spawn the box is shortened from below by this much and the
	-- humanoid holds it up by the same amount: he stands exactly where he did and walks ramps and small steps cleanly. 0 = off.
	Legs = 1.5,
	-- Pathfinding size (matches ModelScale). CanJump false: he never jumps, so his paths must not use jumps or drops (a path with a
	-- jump made him walk into a rail and stand there). The boat stairs and the top ramp have a PathfindingLink each (Link_Stairs,
	-- Link_Ramp2 in the map), because the path finder cannot see those two ramps (a Roblox quirk: a sloped part within a few studs of
	-- the world's x = 0 line gets no walkable mesh); with them he can walk anywhere a dog can. NoGo_UnderRamp2 (a no-collide box with a
	-- PathfindingModifier, label NoGo) stops his paths cutting through the space under that ramp, which the path finder thinks is open.
	Path = { AgentRadius = 1.6, AgentHeight = 5, CanJump = false },
	InvestigateMax = 45, -- seconds: if he has not reached the noise by then he stops and looks around (he used to stand still all night)
	-- Studs from a patrol point that count as reaching it. It was 3 for everything, which cut every corner of his route by 3 studs: in the
	-- tower that walked him into the ramp rails and up the side of the top ramp. Route points are placed for this value: check a new
	-- route with a body-width sweep before changing it.
	PatrolArrive = 1.5,
	-- "Stay out of his light" (2026-12-11): every screen draws his vision cone as a beam of lantern light reaching out from his lamp
	-- onto the floor, cut off by walls. It is exactly Vision.Range and Vision.HalfAngle, so the light IS where he can see you.
	-- Pets/LightConeController draws it; nothing is sent to the server.
	Cone = {
		Rays = 18, -- rays across the cone (more = smoother edge against walls)
		UpdateHz = 30,
		FloorTransparency = 0.72, -- the pool of light on the floor
		BeamTransparency = 0.9, -- the see-through beam from the lamp down to the floor
		SleepyTransparency = 0.96, -- the calm start of a night, when he can't see anyone yet: the light is faint
		Color = Color3.fromRGB(255, 214, 120), -- warm lantern yellow
		ChaseColor = Color3.fromRGB(255, 105, 80), -- he has spotted someone: the light turns red-orange
		SpotBrightness = 2.5, -- the real light it casts on the floor and walls
	},
}

return Lamplighter
