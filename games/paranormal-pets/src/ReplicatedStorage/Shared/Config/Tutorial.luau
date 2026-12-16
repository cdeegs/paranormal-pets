--!strict
-- Config/Tutorial: the step-by-step first night (report card 2026-12-13: "a tutorial that walks a new player through each first
-- action... like 'here's your first pet, hold Q to throw'"). One step at a time: a coach card at the top says exactly what to do
-- with the exact button for your device ([keys] turn gold, and the phone button itself glows), GuideController's paw trail leads to
-- the thing to go to, and the step ticks off by itself when you do it ("Nice!" pop), then the next one comes in.
-- Pets/TutorialController. It runs while you have finished fewer than Nights nights, and a step you have already done (on an
-- earlier night) is skipped. Data only.
export type Words = { Pc: string, Phone: string, Pad: string }
export type Step = {
	Id: string,
	Words: Words,
	Button: string?, -- the phone button that glows during this step (a child of PlayerGui.DogHUD)
	Target: string?, -- what the paw trail leads to: "Portal", "Cage", "Pet", "Bank", or nil (none)
	Seconds: number?, -- a step with no action ends by itself after this long
	Where: string?, -- "Lobby" = shown before the night (in the lobby), else during a night
	Boat: boolean?, -- only on a night that starts at the start dock with the boat (the Lighthouse)
	PrizeWords: Words?, -- said instead on a map whose cages open by the prize game (Config/MapRules.LockByMap: the carnival)
}

export type TutorialConfig = {
	Nights: number,
	MoveStuds: number, -- studs walked that finish "Move"
	SprintSpeed: number, -- flat speed (studs a second) that finishes "Run"
	TossSpeed: number, -- a pet leaving your mouth this fast counts as a throw
	NiceSeconds: number, -- how long the "Nice!" tick shows before the next step
	CoachTop: number, -- pixels from the top: where the coach card sits when no HUD message line is showing
	CoachGap: number, -- ...and its gap under the HUD message line when one is (it used to cover "RUN!" and "Shh!")
	Steps: { Step },
}

local Tutorial: TutorialConfig = {
	Nights = 1,
	MoveStuds = 10,
	SprintSpeed = 20,
	TossSpeed = 14,
	NiceSeconds = 1.1,
	CoachTop = 160,
	CoachGap = 8,
	Steps = {
		{ Id = "Portal", Where = "Lobby", Target = "Portal",
			Words = { Pc = "Walk into the glowing portal with [W A S D] to start!", Phone = "Drag the [left stick] to walk into the glowing portal!", Pad = "Walk into the glowing portal with the [left stick]!" } },
		{ Id = "Move",
			Words = { Pc = "Walk with [W A S D]", Phone = "Drag the [left stick] to walk", Pad = "Walk with the [left stick]" } },
		{ Id = "Boat", Boat = true,
			Words = { Pc = "Get in the boat: hold [G] at the wheel", Phone = "Get in the boat: hold [Row]", Pad = "Get in the boat: hold the [Row] button" } },
		{ Id = "Row", Boat = true,
			Words = { Pc = "Row to the lighthouse with [W A S D]", Phone = "Row to the lighthouse with the [stick]", Pad = "Row to the lighthouse with the [left stick]" } },
		{ Id = "HopOut", Boat = true,
			Words = { Pc = "Press [Space] to hop out", Phone = "Tap [Jump] to hop out", Pad = "Press [A] to hop out" } },
		{ Id = "Cage", Target = "Cage",
			Words = { Pc = "Follow the paws to a locked pet!", Phone = "Follow the paws to a locked pet!", Pad = "Follow the paws to a locked pet!" } },
		{ Id = "Open", Target = "Cage", Button = "Grab",
			Words = { Pc = "Hold [E] to open the lock", Phone = "Hold the [Open] button", Pad = "Hold [RB] to open the lock" },
			-- the carnival's lock is a tap, not a hold (playtest 2026-12-16: it said "Hold" there)
			PrizeWords = { Pc = "Tap [E] when the marker is on the gold!", Phone = "Tap [Open] when the marker is on the gold!", Pad = "Tap [RB] when the marker is on the gold!" } },
		{ Id = "Grab", Target = "Pet", Button = "Grab",
			Words = { Pc = "Here's your first pet! Press [E] to pick it up", Phone = "Here's your first pet! Tap [Grab]", Pad = "Here's your first pet! Press [RB]" } },
		{ Id = "Run", Target = "Bank", Button = "Sprint",
			Words = { Pc = "Hold [Shift] to run to the {ride}!", Phone = "Hold [Sprint] and run to the {ride}!", Pad = "Hold [L3] and run to the {ride}!" } },
		{ Id = "Bank", Target = "Bank",
			Words = { Pc = "Bring it into the {ride}!", Phone = "Bring it into the {ride}!", Pad = "Bring it into the {ride}!" } },
		{ Id = "Toss", Target = "Pet", Button = "Toss",
			Words = { Pc = "Grab another pet, then hold [Q] and let go to throw it!", Phone = "Grab another pet, then hold [Toss] and let go to throw!", Pad = "Grab another pet, then hold [RT] and let go to throw!" } },
		{ Id = "Monster", Seconds = 5,
			Words = { Pc = "He's awake! Stay out of his light!", Phone = "He's awake! Stay out of his light!", Pad = "He's awake! Stay out of his light!" } },
		{ Id = "Done", Seconds = 5,
			Words = { Pc = "You've got it! Save every pet before dawn!", Phone = "You've got it! Save every pet before dawn!", Pad = "You've got it! Save every pet before dawn!" } },
	},
}

return Tutorial
