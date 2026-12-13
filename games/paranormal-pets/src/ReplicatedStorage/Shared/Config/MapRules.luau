--!strict
-- Config/MapRules: each map's own big moment (fun review 2026-12-13: "every map plays the same, just a different skin"). The core loop
-- stays the same everywhere (find a pet, hold to open its cage, carry it home, bank it); only the map around you changes:
--   * Stilt Lighthouse: the TIDE. The sea rises and falls on a clock everyone can see. Low tide opens the sandbar and its best cages;
--     high tide floods them and slows every dog wading through. At midnight a STORM: lightning shows every cage through the walls.
--     The lighthouse beam sweeps the outside, and a dog it catches opening a cage is heard.
--   * Moonlight Carnival: the RIDES MOVE. Some cages ride the Ferris wheel (open them as they come down) and the carousel (they spin
--     past you). At midnight the PARADE rolls round. Its monster's eyes are "showtime" spotlights.
-- (Charlie, 2026-12-13: Greenhouse scrapped; keep the core loop simple, so no per-map lock kinds and no pet traits.)
-- Change numbers here only. Pure maths: Pets/MapRules. Server: Pets/TideService, Pets/RidesService, Pets/ParadeService,
-- Pets/CageService. Screens: Pets/TideController, Pets/RidesController.

export type TideConfig = {
	Enabled: boolean,
	Map: string,
	Low: number, -- the tide water's top at low tide (studs, world Y): below the sandbar, so the sandbar is dry
	High: number, -- ...and at high tide: over the sandbar, so its cages are under water
	LowSeconds: number, -- how long each part of the cycle lasts
	RiseSeconds: number,
	HighSeconds: number,
	FallSeconds: number,
	StartPhase: string, -- the first part of a night ("Low": the sandbar is open when you arrive)
	Warn: number, -- seconds before the tide turns that the HUD starts its countdown
	WadeDepth: number, -- studs of water over a dog's feet before it wades
	WadeSpeed: number, -- a wading dog's speed multiplier (no sprint through the sea)
	SplashEvery: number, -- seconds between wading splashes (a noise the Lamplighter hears)
	SplashNoise: number,
	CageDepth: number, -- studs of water over a cage's floor before its lock can't be worked ("Under water!")
	ZoneFolder: { string }, -- path under Workspace to the flood zones (invisible parts: where the tide water is drawn and felt)
	WaterColor: Color3,
	WaterTransparency: number,
}

export type StormConfig = {
	Enabled: boolean,
	Map: string,
	At: number, -- share of the night (0..1) when the storm comes ("midnight")
	Warn: number, -- seconds of "A storm is coming!" before it starts
	Seconds: number, -- how long it lasts
	FlashEvery: { number }, -- {min, max} seconds between lightning flashes
	ShowSeconds: number, -- every closed cage glows through walls this long after a flash
	Surge: number, -- the storm pushes the tide this many studs higher
	Rain: number, -- rain particles a second round your dog (your screen only)
}

export type BeamConfig = {
	Enabled: boolean,
	Map: string,
	HalfAngle: number, -- degrees each side of each of the lamp's two beams that count as "in the beam"
	Reach: number, -- studs from the lamp (flat) the beam can catch you
	NoiseEvery: number, -- seconds between "the beam saw you" noises while you crank in it
	Noise: number,
	RoofCheck: number, -- studs up: a roof this close above you hides you from the beam
	Yaw0: number, -- degrees: the beams' direction at turn 0 (set from the lamp art in Studio)
}

export type RidesConfig = {
	Enabled: boolean,
	Map: string,
	WheelSeconds: number, -- one turn of the Ferris wheel
	CarouselSeconds: number, -- one turn of the carousel
	WheelCages: number, -- how many of the night's cages ride a gondola
	CarouselCages: number, -- ...and the carousel
	-- the ride art's shape (tools/blender/make_carnival.py): studs from each ride's RotatePivot / HangPivot
	GondolaFloor: number, -- a gondola's floor is this far under its HangPivot
	CarouselRadius: number, -- where on the carousel's deck a cage rides (the outer horses are at 11, the deck edge 14.5)
	CarouselDeck: number, -- the deck's top over the carousel's pivot
	CarouselSlotAngle: number, -- degrees: the first cage sits here (between two outer horses), the next ones spread evenly
	CageHeight: number, -- a riding cage is shrunk to at most this tall (a gondola is about 5 studs inside)
	WheelDrop: Vector3, -- a pet let out of a gondola hops to this point (from the wheel's pivot): the boarding deck
	CarouselDrop: number, -- ...and off the carousel, this far out from its middle, on the ground
	Step: number, -- seconds between ride updates on the server (every screen also turns the rides itself, smoothly)
}

export type ParadeConfig = {
	Enabled: boolean,
	Map: string,
	At: number, -- share of the night: the midnight parade
	Warn: number, -- seconds of "The parade is coming!" first
	Seconds: number, -- how long it rolls
	Floats: number,
	Spacing: number, -- studs between floats along the route
	Speed: number, -- studs a second: faster than a walking dog, slower than a sprinting one
	DeckHeight: number, -- the deck's top over the route point (jump on)
	Size: Vector3, -- one float (width, deck thickness, length)
	Colors: { Color3 },
}

export type MapRulesConfig = {
	Tide: TideConfig,
	Storm: StormConfig,
	Beam: BeamConfig,
	Rides: RidesConfig,
	Parade: ParadeConfig,
	RecageOnCatch: boolean, -- a caught dog's pet goes back into its cage (it doesn't lie on the floor to grab again)
}

local MapRules: MapRulesConfig = {
	Tide = {
		Enabled = true,
		Map = "Lighthouse",
		-- the sea part's top is at -2.5 and the docks at 0; the sandbar (Map.Tide.Flats) is built at about y 0.6, so the low tide
		-- leaves it dry and the high tide puts 2.5 studs of sea over it. The boat floats on the real sea and is never moved.
		Low = -1,
		High = 3.2,
		LowSeconds = 45,
		RiseSeconds = 12,
		HighSeconds = 35,
		FallSeconds = 12,
		StartPhase = "Low",
		Warn = 10,
		WadeDepth = 1,
		WadeSpeed = 0.6,
		SplashEvery = 1.2,
		SplashNoise = 22,
		CageDepth = 1.2,
		ZoneFolder = { "Map", "Tide", "Zones" },
		WaterColor = Color3.fromRGB(40, 120, 140),
		WaterTransparency = 0.35,
	},
	Storm = {
		Enabled = true,
		Map = "Lighthouse",
		At = 0.5,
		Warn = 6,
		Seconds = 22,
		FlashEvery = { 3, 5 },
		ShowSeconds = 1.2,
		Surge = 1.2,
		Rain = 160,
	},
	Beam = {
		Enabled = true,
		Map = "Lighthouse",
		HalfAngle = 9,
		Reach = 220,
		NoiseEvery = 1,
		Noise = 60,
		RoofCheck = 40,
		Yaw0 = 0,
	},
	Rides = {
		Enabled = true,
		Map = "Carnival",
		WheelSeconds = 36,
		CarouselSeconds = 24,
		WheelCages = 2,
		CarouselCages = 2,
		GondolaFloor = 7,
		CarouselRadius = 12.8,
		CarouselDeck = 1,
		CarouselSlotAngle = 15,
		CageHeight = 4.4,
		WheelDrop = Vector3.new(8, -36.5, 0),
		CarouselDrop = 18.5,
		Step = 1 / 20,
	},
	-- The carnival's big moment: the midnight parade. Floats roll round the Ringmaster's route: dodge them, or jump on one as a fast
	-- lane home (it carries you, no stamina), but it only goes where it goes and his lights still see you. Not a hiding place.
	-- Pets/ParadeService.
	Parade = {
		Enabled = true,
		Map = "Carnival",
		At = 0.45,
		Warn = 6,
		Seconds = 45,
		Floats = 3,
		Spacing = 26,
		Speed = 18,
		DeckHeight = 2,
		Size = Vector3.new(8, 1, 12),
		Colors = { Color3.fromRGB(200, 70, 90), Color3.fromRGB(90, 200, 190), Color3.fromRGB(230, 190, 80) },
	},
	RecageOnCatch = true,
}

return MapRules
