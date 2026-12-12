--!strict
-- Config/Tutorial: the first-night checklist (playtest 2026-12-12: "the first time a player plays, it should tell them what to do...
-- exactly what buttons to press"). A card on the right lists each first thing to do with the exact button for your device; each line
-- ticks off when you do it, and the next one to do is lit. It shows on nights while you have finished fewer than Nights nights.
-- Pets/TutorialController. The middle-of-screen prompt (Config/ActionPrompt) still says what to press at the moment it matters.
-- Data only.
export type Words = { Pc: string, Phone: string, Pad: string }
export type Step = { Id: string, Words: Words }

export type TutorialConfig = {
	Nights: number,
	Title: string,
	MoveStuds: number, -- studs walked that tick "Move"
	SprintSpeed: number, -- flat speed (studs a second) that ticks "Sprint"
	DoneSeconds: number, -- the card stays this long once every line is ticked
	Steps: { Step },
}

local Tutorial: TutorialConfig = {
	Nights = 1,
	Title = "Your first night",
	MoveStuds = 10,
	SprintSpeed = 20,
	DoneSeconds = 4,
	Steps = {
		{ Id = "Move", Words = { Pc = "Move: W A S D", Phone = "Move: drag the left stick", Pad = "Move: left stick" } },
		{ Id = "Sprint", Words = { Pc = "Run: hold Shift", Phone = "Run: tap Sprint", Pad = "Run: hold L3" } },
		{ Id = "Open", Words = { Pc = "Free a pet: stand by a cage, hold E", Phone = "Free a pet: stand by a cage, hold Open", Pad = "Free a pet: stand by a cage, hold RB" } },
		{ Id = "Grab", Words = { Pc = "Pick it up: E", Phone = "Pick it up: Grab", Pad = "Pick it up: RB" } },
		{ Id = "Bank", Words = { Pc = "Take it to the boat (or hold Q to throw)", Phone = "Take it to the boat (or hold Toss to throw)", Pad = "Take it to the boat (or hold RT to throw)" } },
	},
}

return Tutorial
