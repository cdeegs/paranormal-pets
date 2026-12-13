--!strict
-- Config/ActionPrompt: the one-line prompt in the middle of the screen that says what to press right now (CarryController,
-- playtest 2026-12-12: "the UI for picking up should be in the middle of the screen, it should be clear and obvious").
-- Each line is per device ("Pc", "Phone", "Pad"). "[E]" at the start is drawn as a key badge. {name} is the pet's name.
-- Data only.
export type Words = { Pc: string, Phone: string, Pad: string }

export type ActionPromptConfig = {
	Height: number, -- the prompt's middle, as a share of the screen height from the top
	PlateHeight: number,
	TextSize: number,
	Rim: Color3,
	KeyColor: Color3,
	Words: { Grab: Words, Open: Words, Prize: Words, Dig: Words, Carry: Words, Send: Words },
	Home: { [string]: string }, -- {home}: where pets are taken on each map (Workspace attribute RunMap)
}

local ActionPrompt: ActionPromptConfig = {
	Height = 0.64,
	PlateHeight = 52,
	TextSize = 26,
	Rim = Color3.fromRGB(60, 255, 208),
	KeyColor = Color3.fromRGB(255, 214, 90),
	Words = {
		Grab = { Pc = "[E] Pick up {name}", Phone = "[Grab] Pick up {name}", Pad = "[RB] Pick up {name}" },
		Open = { Pc = "[Hold E] Open the cage", Phone = "[Hold Open] Open the cage", Pad = "[Hold RB] Open the cage" },
		Prize = { Pc = "[E] Tap when it's on the gold!", Phone = "[Open] Tap when it's on the gold!", Pad = "[RB] Tap when it's on the gold!" }, -- the carnival's prize game
		Dig = { Pc = "[Tap E] Dig the pet out", Phone = "[Tap Open] Dig the pet out", Pad = "[Tap RB] Dig the pet out" }, -- the greenhouse's dig
		Carry = { Pc = "[Hold Q] Throw it (E drops it)", Phone = "[Hold Toss] Throw it", Pad = "[Hold RT] Throw it (RB drops it)" },
		Send = { Pc = "[R] Send it to the {home}", Phone = "[Send] Send it to the {home}", Pad = "[Y] Send it to the {home}" },
	},
	Home = { Lighthouse = "boat", Carnival = "train", Greenhouse = "cart" },
}

return ActionPrompt
