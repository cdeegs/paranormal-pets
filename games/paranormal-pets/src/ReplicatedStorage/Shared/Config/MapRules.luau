--!strict
-- Config/MapRules: each map's own rule, its own way to open a cage and its own big moment (fun review 2026-12-13: "every map plays the
-- same, just a different skin"). The three one-line pitches:
--   * Stilt Lighthouse: the TIDE. The sea rises and falls on a clock everyone can see. Low tide opens the sandbar and its best cages;
--     high tide floods them and slows every dog wading through. At midnight a STORM: lightning shows every cage through the walls.
--     Its lock is the lamp crank: hold to open, but the lighthouse beam sweeps the outside, and a dog it catches cranking is heard.
--   * Moonlight Carnival: the RIDES MOVE. Some cages ride the Ferris wheel (open them as they come down) and the carousel (they spin
--     past you). Its lock is the PRIZE GAME: tap when the marker is on the gold. Its monster's eyes are "showtime" spotlights.
--   * Overgrown Greenhouse: the GARDEN GROWS. Vine walls grow over paths through the night, so the map shrinks; the SPRINKLERS make
--     them all grow at once. Its lock is DIGGING: tap to dig a pet out of its flowerpot, and fast digging is loud.
-- Plus one pet trait per map, so pets carry the map's flavour: lighthouse pets are scared of the water, carnival pets float off like
-- balloons when you drop them, greenhouse pets are sleepy and squirm awake if you sprint the whole way.
-- Change numbers here only. Pure maths: Pets/MapRules. Server: Pets/TideService, Pets/RidesService, Pets/PetTraitService,
-- Pets/CageService (locks), Pets/GardenerService (growing vines, sprinklers). Screens: Pets/TideController, Pets/CageController.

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

export type PerRarity = { Common: number, Rare: number, Epic: number, Legendary: number, Secret: number }

export type PrizeConfig = {
	Period: number, -- seconds for the marker to go across and back
	Taps: PerRarity, -- good taps needed to open
	Zone: PerRarity, -- the gold zone's width (share of the bar)
	Grace: number, -- share of the bar each side of the gold that still counts (lag)
	Latency: number, -- seconds: a tap is also judged where the marker was this long ago
	MissLock: number, -- seconds a miss locks the game
	MissNoise: number, -- the bell of a miss (calls the Ringmaster)
	HitNoise: number,
	MinGap: number, -- seconds between taps that count (no button mashing)
}

export type DigConfig = {
	Taps: PerRarity, -- taps to dig a pet out
	MinGap: number, -- seconds between taps that count
	Noise: number, -- noise of one calm dig
	FastWindow: number, -- seconds looked back...
	FastTaps: number, -- ...this many taps or more in it is "fast digging"
	FastMultiplier: number, -- fast digging is this much louder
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

export type GrowConfig = {
	Enabled: boolean,
	Map: string,
	Folder: string, -- the map's folder of growing vine walls (same shape as Vines; attribute GrowAt = share of the night)
	GrowSeconds: number, -- how long one wall takes to grow (your screen; the collision comes at the end)
	Warn: number, -- seconds of "The vines are growing!" before a wall closes
}

export type SprinklerConfig = {
	Enabled: boolean,
	Map: string,
	At: number, -- share of the night
	Warn: number,
	Seconds: number,
	RegrowSeconds: number, -- while they run, an opened vine grows back this fast (Greenhouse.Vines.RegrowSeconds otherwise)
}

export type TraitsConfig = {
	Enabled: boolean,
	-- Lighthouse: scared of the water. Carried near the sea (feet below NearY, or wading) for Seconds and it wriggles free.
	Water: { Map: string, NearY: number, Seconds: number, Calm: number },
	-- Carnival: a dropped pet floats up like a balloon, bobs there for Hover seconds (still in reach), then floats home to its cage.
	Float: { Map: string, Rise: number, RiseSeconds: number, Hover: number },
	-- Greenhouse: sleepy. Sprint with it for Seconds in a row and it wakes and squirms out. Walking lets it doze off again (Calm a second).
	Sleepy: { Map: string, Seconds: number, Calm: number },
	WarnAt: number, -- share of the way to "squirms free" when the HUD warns you
}

export type MapRulesConfig = {
	Tide: TideConfig,
	Storm: StormConfig,
	Beam: BeamConfig,
	LockByMap: { [string]: string }, -- "Hold" (the crank), "Prize" or "Dig"
	Prize: PrizeConfig,
	Dig: DigConfig,
	Rides: RidesConfig,
	Parade: ParadeConfig,
	Grow: GrowConfig,
	Sprinklers: SprinklerConfig,
	Traits: TraitsConfig,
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
	LockByMap = { Lighthouse = "Hold", Carnival = "Prize", Greenhouse = "Dig" },
	Prize = {
		Period = 1.3,
		Taps = { Common = 1, Rare = 2, Epic = 2, Legendary = 3, Secret = 3 },
		Zone = { Common = 0.26, Rare = 0.22, Epic = 0.18, Legendary = 0.15, Secret = 0.13 },
		Grace = 0.04,
		Latency = 0.15,
		MissLock = 1,
		MissNoise = 45,
		HitNoise = 14,
		MinGap = 0.25,
	},
	Dig = {
		Taps = { Common = 6, Rare = 9, Epic = 12, Legendary = 14, Secret = 16 },
		MinGap = 0.17, -- (RequestCageHold allows 6 a second)
		Noise = 10,
		FastWindow = 1.5,
		FastTaps = 6,
		FastMultiplier = 3,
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
	Grow = {
		Enabled = true,
		Map = "Greenhouse",
		Folder = "GrowVines",
		GrowSeconds = 2.5,
		Warn = 5,
	},
	Sprinklers = {
		Enabled = true,
		Map = "Greenhouse",
		At = 0.55,
		Warn = 5,
		Seconds = 20,
		RegrowSeconds = 1.5,
	},
	Traits = {
		Enabled = true,
		Water = { Map = "Lighthouse", NearY = 3.5, Seconds = 4, Calm = 1.5 },
		Float = { Map = "Carnival", Rise = 3.5, RiseSeconds = 1.5, Hover = 7 },
		Sleepy = { Map = "Greenhouse", Seconds = 6, Calm = 1 },
		WarnAt = 0.5,
	},
	RecageOnCatch = true,
}

return MapRules
