--!strict
-- Config/Intro: the first-join intro cutscene (IntroController). Story: story-script.md in the project files.
-- Four short shots, about 15 s, with a Skip button from the first frame. It plays for a dog that has never finished a night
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
}

local Intro: IntroConfig = {
	Enabled = true,
	MaxRuns = 1,
	Shots = {
		{ Kind = "Lamp", Seconds = 3.5, Line = "Dogs can see ghosts." },
		{ Kind = "Steal", Seconds = 4, Line = "The Lamplighter steals them." },
		{ Kind = "Dog", Seconds = 3.5, Line = "Tonight, we steal them back." },
		{ Kind = "Boat", Seconds = 4.5, Line = "" },
	},
	TitleLine = "Don't get caught.",
	FadeSeconds = 0.35,
	LetterboxScale = 0.11,
	Lamp = { StartDistance = 95, EndDistance = 60, Below = 18 },
	Dog = { StartDistance = 11, EndDistance = 7.5, Height = 1.2 },
	Boat = { Back = 26, Up = 11, Push = 10 },
	DataWaitSeconds = 3,
}

return Intro
