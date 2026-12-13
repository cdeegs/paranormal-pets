--!strict
-- Config/Squad: squads you make in the lobby (playtest 2026-12-12: "you have to load into a squad in the cemetery and invite your
-- friend, then you join together, and you wait until you're both readied up").
--   * Open the Squad tab (lobby button), press Invite next to a dog. They get a card: Join / No thanks.
--   * A squad goes in together: stepping into a portal is "ready". The night does not start while a squad mate is still in the
--     lobby (up to MaxWait seconds), and they are told where the squad is waiting.
--   * The squad chip (top middle, lobby) lists your squad with a tick for each ready dog, and has a Leave button.
-- Services/Pets/SquadService decides, Pets/SquadController draws. Data only.
export type SquadConfig = {
	MaxSize: number,
	InviteSeconds: number, -- an invite card waits this long
	HoldSeconds: number, -- the countdown is held this many seconds at a time while a squad mate is not in yet
	MaxWait: number, -- seconds a squad waits for a mate before the night starts anyway
	NudgeEvery: number, -- seconds between "your squad is waiting" messages
}

local Squad: SquadConfig = {
	MaxSize = 4,
	InviteSeconds = 20,
	HoldSeconds = 4,
	MaxWait = 60,
	NudgeEvery = 8,
}

return Squad
