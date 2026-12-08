--!strict
-- TableKit/Types: THE canonical round-module interface for every seated table / party / minigame-rotation game in
-- the vault (kit/TableKit.md, "Canonical Round Module Interface"). A daily concept = one new Mode module
-- (ServerScriptService/Services/TableKit/Modes/<Id>.luau) + a prize set + a theme. The kit owns seating, Quick Match,
-- bots, timers, the reveal, the match (best-of-N, rematch vote, King table), payouts and UI. A Mode owns only the
-- rules of ONE round (one decision, one reveal), as plain functions with no Instances.
--
--   Match  = N rounds (MatchFormat.rounds, default 3) scored by "points" (most match points) or "bestOf" (first to
--            win a majority of rounds, ends early). Its playlist holds 1 mode (a classic table) or several
--            (a minigame rotation: each round runs the next mode).
--   Round  = PROMPT 2 s -> ACT (mode: 8-20 s) -> REVEAL 4 s (unskippable) -> SCORE 2 s.
--
-- Policy baked into the contract (Game Bible 41b-i, 48a):
--   * Stakes are house-minted MATCH POINTS ("match cash"): minted at match start, destroyed at match end. Saved Cash
--     and items are never staked; payouts are never negative. Spectators watch and react, never predict or bet.
--   * Player decisions decide winners. House randomness may only roll the prize/question BEFORE anyone acts.
--   * Every mode is bot-playable (`botAct` is required). Bots are labelled and a bot at the table pays 50%.
--   * Hidden picks live in `MatchState.picks` (server memory) and become public only at REVEAL.
local Rng = require(script.Parent.Rng)

export type Rng = Rng.Rng

-- Table phases, in order. Only the server changes them (StateMachine).
export type Phase = "WAITING" | "COUNTDOWN" | "PROMPT" | "ACT" | "REVEAL" | "SCORE" | "RESULTS"

-- A pick. Choice modes send an option id (string); number modes send an integer (bids, guesses).
export type Input = string | number

-- One decision button. `variant` is a house button variant with an authored template
-- (ReplicatedStorage.UITemplates.TableKit.Decision_<variant>): "Buy" (green), "Berry" (red), "Sky", "Sun", "Grape".
export type ChoiceOption = {
	id: string, -- sent to the server, <= 24 chars
	label: string, -- button text, <= 12 chars, sentence case (no ALL CAPS)
	variant: string,
}

-- Public input spec. `kind = "choice"` shows one button per option; `kind = "number"` shows the BidPad.
-- `min`/`max` are the STATIC bounds the remote validator enforces; `act` enforces the per-seat bound (budget).
export type InputSpec = {
	kind: string, -- "choice" | "number"
	options: { ChoiceOption }?,
	min: number?,
	max: number?,
	step: number?, -- BidPad small step (default 1); the big step is 5x
	label: string?, -- BidPad caption, e.g. "Your bid"
}

-- The only mode-owned phase length. PROMPT (2 s), REVEAL (4 s) and SCORE (2 s) are fixed by the kit (Config).
-- ACT is 8-20 s; round 1 is capped so a lone player sees the first reveal within 30 s of sitting (Config).
export type PhaseDurations = {
	ACT: number,
}

-- What setup() gets. Seats are 1..seatCount; bots are flagged so a mode can tune their policy (never their payout).
export type SetupCtx = {
	seatCount: number,
	isBot: { boolean },
	rng: Rng,
}

-- Kit-owned envelope for one match. Modes read all of it and write `picks` (in act) and `data`.
export type MatchState = {
	seatCount: number,
	round: number, -- 1-based, set by the kit before startRound
	rounds: number, -- N of this match
	mode: string, -- id of the mode running this round (changes every round in a rotation)
	points: { number }, -- the house-minted match-point ledger, one entry per seat (the kit applies spend/awards)
	roundWins: { number }, -- rounds won per seat (a seat in RoundResult.winners gets +1)
	picks: { [number]: Input }, -- this round's hidden picks: server memory only, never attributes
	data: any, -- the CURRENT mode's own data (from its setup); the kit swaps it per round in a rotation
	history: { RoundResult }, -- resolved rounds of this match, oldest first (check `.mode` in a rotation)
}

-- What the table shows at PROMPT (public). Never put a hidden answer here.
export type RoundPrompt = {
	text: string, -- big line, e.g. "Golden Egg" or "Bones in an adult human body"
	detail: string, -- small line, e.g. "Rare lot, worth 3-7" or "Higher or lower than 150?"
	pot: number, -- match points visibly at stake this round (0 = hide the pot chip)
}

-- PURE result of one round. Arrays are dense, length = seatCount (0 = nothing).
export type RoundResult = {
	round: number,
	awards: { number }, -- match points each seat gains (>= 0, house-minted)
	spend: { number }, -- match points each seat pays from its ledger (>= 0, <= its points)
	picks: { Input }, -- every seat's pick, public from REVEAL on
	labels: { string }, -- how each pick reads on its flipped card ("Steal", "12", "Higher")
	headline: string, -- <= 3 words. Sentence case ("Nobody wins"), or ALL CAPS for a <= 2-word stinger (D12): "STOLEN!", "SPLIT!"
	detail: string, -- one short line: "It was worth 9", "The answer: 206"
	winners: { number }, -- seats that won this round (round wins, stinger, +N popups)
	clip: string, -- clip-moment id for analytics/FX: "steal", "split", "void", "sold", "correct"
	mode: string?, -- filled in by the kit: which mode produced this result
}

-- Mode-specific per-seat private info (a bluffer's own hidden card). Sent only to that seat's player.
export type PrivateInfo = { text: string, value: number? }

-- A round module. Copy Modes/_Template.luau to make one.
export type Mode = {
	id: string, -- PascalCase, equals the ModuleScript name (and the table's ModeId / Playlist entry)
	displayName: string, -- "Split or Steal"
	minPlayers: number,
	maxPlayers: number,
	rounds: number, -- recommended N when this mode runs alone (MatchFormat may override)
	winRule: string?, -- recommended match win rule when alone: "points" (default) | "bestOf"
	phases: PhaseDurations,
	startingPoints: number, -- match points minted per seat at match start when this mode runs alone (budgets)
	input: InputSpec,
	rules: { string }, -- the first-sit mode card: 1-3 lines, <= 6 words each

	-- Called the first time this mode runs in a match. Returns the mode-owned `data`.
	setup: (ctx: SetupCtx) -> any,
	-- Called at each PROMPT (state.round already set). House rolls the prize/question here. Returns public info.
	startRound: (state: MatchState, rng: Rng) -> RoundPrompt,
	-- Validates one seat's input against the spec AND the state (budget), then records state.picks[seat].
	-- Return false + a reason for anything invalid; the kit counts that as a violation.
	act: (state: MatchState, seat: number, input: Input) -> (boolean, string?),
	-- REQUIRED. A bot's (or an AFK seat's) pick. Must always be accepted by `act`.
	botAct: (state: MatchState, seat: number, rng: Rng) -> Input,
	-- PURE: reads state (picks, data, points), returns the round result. No RNG, no mutation, no Instances.
	resolve: (state: MatchState) -> RoundResult,
	-- PURE: final match points per seat (>= 0) after the last round. Most modes return a copy of state.points.
	payout: (state: MatchState) -> { number },
	-- Optional private info per seat at each PROMPT (bluff modes). nil = nothing to send.
	privateInfo: ((state: MatchState, seat: number) -> PrivateInfo?)?,
	-- Optional mode constants for specs and tools (fact bank, prize set). Never read by the kit.
	extras: { [string]: any }?,
}

-- How a table runs matches. MatchCore.format() fills defaults from the playlist's first mode.
export type MatchFormat = {
	rounds: number, -- N: best-of-N or N scored rounds (default 3; a lone mode's `rounds`)
	winRule: string, -- "points": most match points after N rounds | "bestOf": most round wins, ends early
	playlist: { Mode }, -- 1 mode = classic table; 2+ = minigame rotation (one mode per round)
	order: string, -- rotation order: "cycle" (continues across matches) | "random" (no immediate repeat)
	startingPoints: number, -- match points minted per seat at match start
	king: boolean, -- King table: the match winner keeps the seat, everyone else stands up
	rematch: string, -- "auto": seated humans play again unless they leave | "vote": only Rematch voters stay
}

-- One itemized line on the results card.
export type ResultItem = { label: string, value: string }

-- What one human gets at RESULTS. Bots and leavers get no line.
export type PayoutLine = {
	seat: number,
	userId: number,
	place: number, -- 1-based, ties share the better place
	matchPoints: number,
	roundWins: number,
	cash: number, -- persistent Cash paid at RESULTS through EconomyService (>= 0; buys cosmetics, idle items or match advantages, D21): total - revealCash
	revealCash: number, -- D57: Cash this match already paid at its round reveals
	total: number, -- the match's whole Cash (revealCash + cash): Config.Cash place total, x0.5 with a bot
	items: { ResultItem },
}

export type Standing = {
	seat: number,
	name: string,
	isBot: boolean,
	place: number,
	matchPoints: number,
	roundWins: number,
}

-- Events MatchCore emits for the Roblox shell (TableKitService) to publish. One flat record, `kind` says which
-- fields are set:
--   "phase"                      -> publish Phase/EndsAt/Round/Rounds/RoundId/MatchId/RoundMode
--   "seat"     seat              -> publish Seat<i>/SeatName<i>/Acted<i>/Ready<i>; add/remove the bot stand-in
--   "prompt"   prompt, roundId   -> publish Prompt/PromptDetail/Pot; reset Acted<i>
--   "acted"    seat              -> publish Acted<i> = true (never the pick itself)
--   "ready"    seat              -> publish Ready<i> = true (rematch vote)
--   "reveal"   result, roundId, cash -> FireAll TableReveal (picks are public now); pay each seated human cash[i] (D57)
--   "points"                     -> publish Points<i>/Wins<i> for every seat (after the reveal lands)
--   "results"  lines, standings, matchId -> pay Cash, fire TableResults
--   "unseat"   seat, userId, reason -> stand that player up ("afk", "king", "king-retire", "no-rematch")
--   "private"  seat, userId, info, roundId -> fire TablePrivate to that player only
--   "king"     userId            -> publish King/KingStreak
--   "matchStart" / "matchAbort"  -> analytics
export type Event = {
	kind: string,
	seat: number?,
	userId: number?,
	reason: string?,
	roundId: number?,
	matchId: number?,
	prompt: RoundPrompt?,
	result: RoundResult?,
	lines: { PayoutLine }?,
	cash: { number }?, -- "reveal": D57 Cash per seat paid at this reveal (0 for bots and empty seats)
	standings: { Standing }?,
	info: PrivateInfo?,
}

return {}
