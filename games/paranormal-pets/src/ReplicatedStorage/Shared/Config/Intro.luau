--!strict
-- Config/Intro: the first-join intro cutscene (IntroController). Story: STORY.md and Config/Story (overhaul batch 8).
-- Four short shots, about 15 s, with two buttons from the first frame: Next (skip this shot) and Skip all. It plays for a dog that has never finished a night
-- (Pets.Runs == 0), once per server visit. Units: seconds and studs.
-- Data only.

export type Shot = {
	Kind: string, -- "Lamp" (push in on the lighthouse lamp), "Steal" (2D panel: the Lamplighter's lantern takes a Sheet Pup),
	-- "Dog" (close on your dog in the lobby), "Boat" (over the boat toward the lighthouse, title drops in)
	Seconds: number,
	Line: string, -- the one line on screen during this shot
}

export type IntroConfig = {
	Enabled: boolean,
	MaxRuns: number, -- plays only while the dog has finished fewer nights than this
	Shots: { Shot },
	TitleLine: string, -- the line under the logo in the last shot
	FadeSeconds: number, -- line fade in and out, and the black dip between shots
	LetterboxScale: number, -- height of each black bar (fraction of the screen)
	-- camera framing per shot (studs)
	Lamp: { StartDistance: number, EndDistance: number, Below: number }, -- from the lamp, toward the boat side
	Dog: { StartDistance: number, EndDistance: number, Height: number },
	Boat: { Back: number, Up: number, Push: number },
	DataWaitSeconds: number, -- how long to wait for the save to load before deciding
	-- the two buttons, top right (pixels; 52 high is a comfortable thumb target on a phone)
	Buttons: { NextText: string, LastText: string, SkipAllText: string, Height: number, NextWidth: number, SkipAllWidth: number, Gap: number },
	OldWick: WickConfig,
}

-- Old Wick: a friendly old ghost dog by the lobby spawn (Pets/OldWickController) who tells new dogs how to play.
export type WickConfig = {
	Enabled: boolean,
	Offset: Vector3, -- from the LobbySpawn, in its own space (X right, Z forward is negative)
	RookieBack: number, -- a brand-new dog's Old Wick: this share of Onboarding.Rookie.SpawnBeforePortal in front of the portal
	RookieSide: number, -- and this many studs to the side of the path
	TalkRadius: number, -- his speech bubble shows when your dog is this close
	TipSeconds: number, -- each line stays this long
	NewNights: number, -- the "how to play" lines are for dogs with fewer finished nights than this
	Color: Color3,
	Transparency: number,
	BobHeight: number,
	BobSpeed: number,
	NewLines: { string }, -- for new dogs, in order
	Lines: { string }, -- for everyone after that, shuffled
	-- A line that is one of these keys is said in the words for the device in your paws (v163 review: he told phone players
	-- to "Press Q").
	Words: { [string]: { Pc: string, Phone: string, Pad: string } },
}

local Intro: IntroConfig = {
	Enabled = true,
	MaxRuns = 1,
	Shots = {
		{ Kind = "Lamp", Seconds = 3.5, Line = "Dogs can see ghosts." },
		{ Kind = "Steal", Seconds = 4, Line = "The Lamplighter locks them up." },
		{ Kind = "Dog", Seconds = 3.5, Line = "Tonight, we bring them home." },
		{ Kind = "Boat", Seconds = 4.5, Line = "" },
	},
	TitleLine = "Don't get caught.",
	FadeSeconds = 0.35,
	LetterboxScale = 0.11,
	Lamp = { StartDistance = 95, EndDistance = 60, Below = 18 },
	Dog = { StartDistance = 11, EndDistance = 7.5, Height = 1.2 },
	Boat = { Back = 26, Up = 11, Push = 10 },
	DataWaitSeconds = 3,
	Buttons = { NextText = "Next", LastText = "Play!", SkipAllText = "Skip all", Height = 52, NextWidth = 120, SkipAllWidth = 130, Gap = 10 },
	OldWick = {
		Enabled = true,
		Offset = Vector3.new(11, 0, -14), -- on the grass beside the path, clear of the lamp posts (2026-12-11: was inside one)
		RookieBack = 0.65,
		RookieSide = 11,
		TalkRadius = 26,
		TipSeconds = 4.5,
		NewNights = 3,
		Color = Color3.fromRGB(150, 245, 230),
		Transparency = 0.45,
		BobHeight = 0.5,
		BobSpeed = 1.6,
		NewLines = {
			"Woof! I'm Old Wick. I'm a ghost!",
			"Only dogs can see me. Lucky you!",
			"The Lamplighter locked our pets up.",
			"Go through the glowing gate.",
			"Row",
			"Grab",
			"Bring it back to the boat.",
			"Stay out of his light!",
		},
		Lines = {
			"Dogs can see ghosts. Grown-ups can't.",
			"Run! You're faster than he is.",
			"The basement has the rarest pets.",
			"Toss",
			"Walk into the boat to bring pets home.",
			"Upgrades are in the Doghouse.",
			"Caught? A friend can save you.",
			"Every pet you rescue comes home.",
			"Cuddle your pets at home each day.",
		},
		Words = {
			Row = { Pc = "Hold G to row the boat.", Phone = "Hold Row to row the boat.", Pad = "Hop in the boat and row." },
			Grab = { Pc = "Press E to grab a pet.", Phone = "Tap Grab to pick up a pet.", Pad = "Press RB to grab a pet." },
			Toss = { Pc = "Heavy? Hold Q to throw it.", Phone = "Heavy? Hold Toss to throw it.", Pad = "Heavy? Hold RT to throw it." },
		},
	},
}

return Intro
