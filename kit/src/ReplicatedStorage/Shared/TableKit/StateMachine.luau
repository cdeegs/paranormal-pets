--!strict
-- TableKit/StateMachine: THE per-table phase machine (Decision Register D16), pure: no Instances, no clock, no RNG.
-- The caller passes the server time (workspace:GetServerTimeNow() on the server, a virtual clock in specs) and
-- the seat facts; step() moves at most ONE phase and returns the effects the caller must apply, in order.
--
--   WAITING ──table full (humans + bots)──▶ COUNTDOWN 3s ──▶ PROMPT 2s ─▶ ACT 8-20s ─▶ REVEAL 4s ─▶ SCORE 2s ─┐
--     │  1+ human waited 10 s (or a new player sat): "fillBots"     ▲                                         │
--     │                                                            └──── next round (round < N, not decided) ┘
--     │                                                   last round / best-of decided ─▶ RESULTS 5s (rematch
--     │                                                   window) ─▶ "playAgain": seated humans + bots stay;
--     ▲                                                   a full table counts down again, otherwise WAITING
--     └──── 0 humans at any point: match aborted (nobody paid), bots cleared
--
-- Timers are EndsAt timestamps (server time) written once per phase; clients count down locally.
-- RoundId increases every round and never resets, so stale or replayed submissions are rejected.
-- REVEAL never ends early (unskippable). ACT ends early when every seat has locked in.
local Types = require(script.Parent.Types)

export type Phase = Types.Phase

export type Effect =
	"fillBots" -- seat labelled bots in every empty seat
	| "clearBots" -- remove every bot (only when no human is left)
	| "startMatch" -- mint match points, roll the round order
	| "startRound" -- reset picks, run the round's mode (PROMPT)
	| "openAct" -- ACT opens: schedule bot picks
	| "lockPicks" -- ACT closed: AFK seats get an auto pick
	| "reveal" -- mode.resolve, apply the ledger, broadcast the reveal
	| "score" -- publish the new points and round wins after the reveal landed
	| "endMatch" -- payout, placements, Cash; match points destroyed
	| "abortMatch" -- every human left mid-match: nobody is paid, match points destroyed
	| "playAgain" -- RESULTS over: rematch vote / King table seat changes, reset the scoreboard

export type Durations = {
	countdown: number,
	prompt: number,
	act: number, -- set per round by the caller before PROMPT ends (each mode has its own ACT)
	reveal: number,
	score: number,
	results: number,
	botFill: number,
	refill: number,
}

export type Machine = {
	phase: Phase,
	endsAt: number, -- server time this phase's timer ends; 0 = no timer
	round: number, -- 0 outside a match
	rounds: number, -- N
	roundId: number,
	matchId: number,
	botDeadline: number, -- WAITING only: when bots fill the empty seats; 0 = nobody waiting
	durations: Durations,
}

export type Facts = {
	now: number,
	humans: number, -- humans seated and present
	bots: number,
	seats: number, -- the table's seat count
	allActed: boolean, -- ACT: every occupied seat has a pick
	allReady: boolean, -- RESULTS: every seated human voted Rematch
	instantBot: boolean, -- WAITING: a brand-new player is seated, fill bots now (D17)
	matchDecided: boolean, -- SCORE: best-of-N already has a winner, skip the remaining rounds
}

local StateMachine = {}

function StateMachine.new(durations: Durations, rounds: number): Machine
	assert(rounds >= 1, "StateMachine.new: rounds must be >= 1")
	return {
		phase = "WAITING",
		endsAt = 0,
		round = 0,
		rounds = rounds,
		roundId = 0,
		matchId = 0,
		botDeadline = 0,
		durations = durations,
	}
end

-- PROMPT/ACT/REVEAL/SCORE: a match is running and nobody may sit down.
function StateMachine.inMatch(phase: Phase): boolean
	return phase == "PROMPT" or phase == "ACT" or phase == "REVEAL" or phase == "SCORE"
end

-- Phases where a free seat can be taken.
function StateMachine.joinable(phase: Phase): boolean
	return phase == "WAITING" or phase == "COUNTDOWN" or phase == "RESULTS"
end

function StateMachine.secondsLeft(m: Machine, now: number): number
	if m.endsAt <= 0 then
		return 0
	end
	return math.max(0, m.endsAt - now)
end

-- Typed effect list (keeps the string literals as Effect under both Luau solvers).
local function fx(...: Effect): { Effect }
	return { ... }
end

local function enter(m: Machine, phase: Phase, seconds: number, now: number)
	m.phase = phase
	m.endsAt = if seconds > 0 then now + seconds else 0
end

local function toWaiting(m: Machine, now: number, refill: boolean)
	enter(m, "WAITING", 0, now)
	m.round = 0
	if refill then
		m.botDeadline = now + m.durations.refill
		m.endsAt = m.botDeadline
	else
		m.botDeadline = 0
	end
end

function StateMachine.step(m: Machine, f: Facts): ({ Effect }, boolean)
	local now = f.now
	local d = m.durations
	local phase = m.phase
	local filled = f.humans + f.bots

	if phase == "WAITING" then
		if f.humans == 0 then
			local changed = m.botDeadline ~= 0 or m.endsAt ~= 0
			m.botDeadline = 0
			m.endsAt = 0
			if f.bots > 0 then
				return fx("clearBots"), true
			end
			return fx(), changed
		end
		if filled >= f.seats then
			m.botDeadline = 0
			enter(m, "COUNTDOWN", d.countdown, now)
			return fx(), true
		end
		if f.instantBot then
			return fx("fillBots"), true -- new player: no waiting for strangers
		end
		if m.botDeadline == 0 then
			-- First human sat down: the sign shows "Bot in 10s" from now.
			m.botDeadline = now + d.botFill
			m.endsAt = m.botDeadline
			return fx(), true
		end
		if now >= m.botDeadline then
			return fx("fillBots"), true -- the next step sees a full table and starts the countdown
		end
		return fx(), false
	elseif phase == "COUNTDOWN" then
		if f.humans == 0 then
			toWaiting(m, now, false)
			return fx("clearBots"), true
		end
		if filled < f.seats then
			-- A human stood up during the countdown: refill quickly instead of restarting the full wait.
			toWaiting(m, now, true)
			return fx(), true
		end
		if now >= m.endsAt then
			m.matchId += 1
			m.round = 1
			m.roundId += 1
			enter(m, "PROMPT", d.prompt, now)
			return fx("startMatch", "startRound"), true
		end
		return fx(), false
	elseif phase == "RESULTS" then
		if f.humans == 0 then
			toWaiting(m, now, false)
			return fx("playAgain", "clearBots"), true
		end
		if f.allReady or now >= m.endsAt then
			-- Play Again: seated humans and bots stay. If playAgain stands someone up (vote/King), the countdown
			-- notices the empty seat on the next step and refills it.
			m.round = 0
			if filled >= f.seats then
				enter(m, "COUNTDOWN", d.countdown, now)
			else
				toWaiting(m, now, true)
			end
			return fx("playAgain"), true
		end
		return fx(), false
	end

	-- In a match: PROMPT, ACT, REVEAL, SCORE.
	if f.humans == 0 then
		toWaiting(m, now, false)
		return fx("abortMatch", "clearBots"), true
	end
	if phase == "PROMPT" then
		if now >= m.endsAt then
			enter(m, "ACT", d.act, now)
			return fx("openAct"), true
		end
	elseif phase == "ACT" then
		if f.allActed or now >= m.endsAt then
			enter(m, "REVEAL", d.reveal, now)
			return fx("lockPicks", "reveal"), true
		end
	elseif phase == "REVEAL" then
		if now >= m.endsAt then
			enter(m, "SCORE", d.score, now)
			return fx("score"), true
		end
	elseif phase == "SCORE" then
		if now >= m.endsAt then
			if m.round < m.rounds and not f.matchDecided then
				m.round += 1
				m.roundId += 1
				enter(m, "PROMPT", d.prompt, now)
				return fx("startRound"), true
			end
			enter(m, "RESULTS", d.results, now)
			return fx("endMatch"), true
		end
	end
	return fx(), false
end

return StateMachine
