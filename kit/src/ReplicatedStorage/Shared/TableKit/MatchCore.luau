--!strict
-- TableKit/MatchCore: one table's whole match logic, pure (no Instances, no clock, no remotes). It drives the
-- StateMachine and keeps the seats (humans by UserId, labelled bots), the house-minted match-point ledger, hidden
-- picks, bot and AFK picks, the reveal, round wins, the match (best-of-N, rotation playlist, rematch vote, King
-- table), placements and Cash lines. TableKitService (the Roblox shell) feeds it seats, submissions and the server
-- time, and publishes the Events it returns. Specs run whole matches with a virtual clock.
--
-- Rules enforced here (Game Bible 41b-i, Decision Register D16-D21, D57):
--   * Match points are minted at "startMatch" and destroyed at "endMatch"/"abortMatch". Payout lines never go below
--     Participation; only humans still seated at the end are paid; bots get nothing; a bot at the table pays 50%.
--   * D57: every reveal pays seated humans Cash.PerReveal (part of the match total, capped at the match's floor), so the
--     first reward lands <= 30 s after sitting; RESULTS pays the rest of the place total (never negative).
--   * A human who leaves mid-match forfeits: a labelled bot takes the seat and finishes the match.
--   * Picks are only accepted in ACT, for the current RoundId, once per round. Invalid input = violation.
--   * Two ACT timeouts in a row (AFK) stand the human up. A brand-new player gets a bot instantly.
--   * Round 1's ACT is capped so the worst-case sit-to-first-reveal stays <= FirstRevealMaxSeconds (30 s).
local Types = require(script.Parent.Types)
local StateMachine = require(script.Parent.StateMachine)
local Rng = require(script.Parent.Rng)

type Mode = Types.Mode
type MatchFormat = Types.MatchFormat
type MatchState = Types.MatchState
type RoundResult = Types.RoundResult
type Input = Types.Input
type Event = Types.Event
type PayoutLine = Types.PayoutLine
type Standing = Types.Standing
type Machine = StateMachine.Machine
type Effect = StateMachine.Effect

export type CashConfig = {
	ByPlace: { number },
	SharedTop: number,
	Participation: number,
	BotMatchMultiplier: number,
	PerReveal: number, -- D57: paid at each round reveal, counted toward the match total
}

-- The subset of TableKit/Config MatchCore reads (pass the Config module itself).
export type CoreConfig = {
	BotFillSeconds: number,
	CountdownSeconds: number,
	PromptSeconds: number,
	ActMinSeconds: number,
	ActMaxSeconds: number,
	RevealSeconds: number,
	ScoreSeconds: number,
	ResultsSeconds: number,
	FirstRevealMaxSeconds: number,
	RefillSeconds: number,
	DefaultRounds: number,
	DefaultRematch: string,
	KingMaxStreak: number,
	BotThinkMin: number,
	BotThinkMax: number,
	AfkMaxMissed: number,
	BotNames: { string },
	BotPrefix: string,
	Cash: CashConfig,
}

export type SeatState = {
	index: number,
	userId: number?, -- the seated human; nil when empty or a bot
	name: string, -- display name ("" when empty, "Bot Pip" for a bot)
	bot: boolean,
	missed: number, -- consecutive ACT timeouts
	ready: boolean, -- voted Rematch during RESULTS
	auto: boolean, -- this round's pick came from botAct (bot or AFK)
	newPlayer: boolean, -- first match ever: bots fill instantly (D17)
}

export type TableCore = {
	id: string,
	format: MatchFormat,
	seatCount: number,
	config: CoreConfig,
	rng: Rng.Rng,
	machine: Machine,
	seats: { SeatState },
	match: MatchState?, -- nil outside a match: match points exist only while this is set
	order: { number }, -- playlist index per round of the current match
	cursor: number, -- rotation "cycle": next playlist index (continues across matches)
	dataByMode: { [string]: any }, -- mode data for the current match, per mode id
	botMatch: boolean, -- a bot sat at this table during the match (pays BotMatchMultiplier)
	revealPaid: { number }, -- D57: Cash each seat's human was paid at this match's reveals (RESULTS pays the rest)
	botDue: { [number]: number }, -- ACT: seat -> server time its bot locks in
	lastResult: RoundResult?,
	lastStandings: { Standing }?,
	setupBots: { boolean }, -- which seats were bots at match start (passed to mode.setup)
	lastPlayers: { [number]: boolean }, -- UserIds paid at the last RESULTS (King table only stands these up)
	king: number?, -- King table: current King's UserId
	kingStreak: number,
}

local MatchCore = {}

---------------------------------------------------------------- mode + format validation

-- Static checks for a Mode (boot and specs). Returns a list of problems (empty = ok).
function MatchCore.validateMode(mode: Mode, config: CoreConfig?): { string }
	local problems: { string } = {}
	local function need(ok: boolean, message: string)
		if not ok then
			table.insert(problems, `{mode.id}: {message}`)
		end
	end
	local actMin = if config then config.ActMinSeconds else 8
	local actMax = if config then config.ActMaxSeconds else 20
	need(type(mode.id) == "string" and #mode.id > 0, "id missing")
	need(mode.minPlayers >= 2 and mode.maxPlayers >= mode.minPlayers, "players must be 2+ and min <= max")
	need(mode.maxPlayers <= 8, "maxPlayers must be <= 8")
	need(mode.rounds >= 1, "rounds must be >= 1")
	need(mode.winRule == nil or mode.winRule == "points" or mode.winRule == "bestOf", "winRule: points | bestOf")
	need(mode.phases.ACT >= actMin and mode.phases.ACT <= actMax, `ACT must be {actMin}-{actMax} s (D17)`)
	need(mode.startingPoints >= 0, "startingPoints must be >= 0")
	need(#mode.rules >= 1 and #mode.rules <= 3, "rules: 1-3 lines")
	for _, line in mode.rules do
		need(#string.split(line, " ") <= 6, `rule "{line}" is longer than 6 words`)
	end
	local spec = mode.input
	if spec.kind == "choice" then
		local options: { Types.ChoiceOption } = spec.options or {}
		need(#options >= 2 and #options <= 4, "choice input needs 2-4 options")
		for _, option in options do
			need(#option.id > 0 and #option.id <= 24, `option id "{option.id}" must be 1-24 chars`)
			need(#option.label > 0 and #option.label <= 12, `option label "{option.label}" must be 1-12 chars`)
			need(option.label ~= string.upper(option.label) or #option.label <= 2, `"{option.label}" is ALL CAPS (D12)`)
			local v = option.variant
			need(v == "Buy" or v == "Berry" or v == "Sky" or v == "Sun" or v == "Grape", `unknown variant {v}`)
		end
	elseif spec.kind == "number" then
		local lo, hi = spec.min, spec.max
		need(lo ~= nil and hi ~= nil and hi > lo, "number input needs min < max")
	else
		need(false, `unknown input kind {spec.kind}`)
	end
	return problems
end

-- Builds a MatchFormat. One mode = a classic table using that mode's own rounds/winRule/startingPoints.
-- Several modes = a minigame rotation (default N = config.DefaultRounds, "bestOf", 0 starting points).
export type FormatOptions = {
	rounds: number?,
	winRule: string?,
	order: string?,
	startingPoints: number?,
	king: boolean?,
	rematch: string?,
}

function MatchCore.format(playlist: { Mode }, config: CoreConfig, options: FormatOptions?): MatchFormat
	assert(#playlist >= 1, "[TableKit] a table needs at least one mode")
	local o: FormatOptions = options or {}
	local single = #playlist == 1
	local first = playlist[1]
	return {
		rounds = o.rounds or (if single then first.rounds else config.DefaultRounds),
		winRule = o.winRule or (if single then first.winRule or "points" else "bestOf"),
		playlist = playlist,
		order = o.order or "cycle",
		startingPoints = o.startingPoints or (if single then first.startingPoints else 0),
		king = o.king == true,
		rematch = o.rematch or config.DefaultRematch,
	}
end

---------------------------------------------------------------- construction

function MatchCore.new(id: string, format: MatchFormat, seatCount: number, config: CoreConfig, seed: number): TableCore
	for _, mode in format.playlist do
		local problems = MatchCore.validateMode(mode, config)
		assert(#problems == 0, `[TableKit] invalid mode: {table.concat(problems, "; ")}`)
		assert(
			seatCount >= mode.minPlayers and seatCount <= mode.maxPlayers,
			`[TableKit] table {id} has {seatCount} seats but {mode.id} needs {mode.minPlayers}-{mode.maxPlayers}`
		)
	end
	assert(format.rounds >= 1, "[TableKit] rounds must be >= 1")
	assert(format.winRule == "points" or format.winRule == "bestOf", "[TableKit] winRule: points | bestOf")
	assert(format.rematch == "auto" or format.rematch == "vote", "[TableKit] rematch: auto | vote")
	local seats: { SeatState } = {}
	for i = 1, seatCount do
		seats[i] = {
			index = i,
			userId = nil,
			name = "",
			bot = false,
			missed = 0,
			ready = false,
			auto = false,
			newPlayer = false,
		}
	end
	local machine = StateMachine.new({
		countdown = config.CountdownSeconds,
		prompt = config.PromptSeconds,
		act = format.playlist[1].phases.ACT,
		reveal = config.RevealSeconds,
		score = config.ScoreSeconds,
		results = config.ResultsSeconds,
		botFill = config.BotFillSeconds,
		refill = config.RefillSeconds,
	}, format.rounds)
	return {
		id = id,
		format = format,
		seatCount = seatCount,
		config = config,
		rng = Rng.new(seed),
		machine = machine,
		seats = seats,
		match = nil,
		order = {},
		cursor = 1,
		dataByMode = {},
		botMatch = false,
		revealPaid = {},
		botDue = {},
		lastResult = nil,
		lastStandings = nil,
		setupBots = {},
		lastPlayers = {},
		king = nil,
		kingStreak = 0,
	}
end

-- Round 1's ACT cap: FirstRevealMaxSeconds minus the fixed path a lone player waits (bot fill, countdown, prompt,
-- reveal). With D17 numbers: 30 - (10 + 3 + 2 + 4) = 11 s.
function MatchCore.firstActCap(config: CoreConfig): number
	return config.FirstRevealMaxSeconds
		- (config.BotFillSeconds + config.CountdownSeconds + config.PromptSeconds + config.RevealSeconds)
end

---------------------------------------------------------------- queries

function MatchCore.seatOf(t: TableCore, userId: number): number?
	for i, s in t.seats do
		if s.userId == userId then
			return i
		end
	end
	return nil
end

function MatchCore.humans(t: TableCore): number
	local n = 0
	for _, s in t.seats do
		if s.userId ~= nil then
			n += 1
		end
	end
	return n
end

function MatchCore.bots(t: TableCore): number
	local n = 0
	for _, s in t.seats do
		if s.bot then
			n += 1
		end
	end
	return n
end

-- The mode running the current (or upcoming) round.
function MatchCore.currentMode(t: TableCore): Mode
	local index = t.order[math.max(1, t.machine.round)] or t.cursor
	return t.format.playlist[index] or t.format.playlist[1]
end

-- Public seat value for the Seat<i> attribute: UserId for a human, -index for a bot, 0 when empty.
function MatchCore.seatValue(t: TableCore, index: number): number
	local s = t.seats[index]
	local userId = s.userId
	if userId ~= nil then
		return userId
	end
	return if s.bot then -index else 0
end

function MatchCore.acted(t: TableCore, index: number): boolean
	local match = t.match
	return match ~= nil and t.machine.phase == "ACT" and match.picks[index] ~= nil
end

function MatchCore.points(t: TableCore, index: number): number
	local match = t.match
	return if match then match.points[index] or 0 else 0
end

function MatchCore.roundWins(t: TableCore, index: number): number
	local match = t.match
	return if match then match.roundWins[index] or 0 else 0
end

-- A seat a human may take now: joinable phase, no human in it (a bot stands up for a human between matches).
function MatchCore.canSit(t: TableCore, index: number): boolean
	local s = t.seats[index]
	return s ~= nil and s.userId == nil and StateMachine.joinable(t.machine.phase)
end

function MatchCore.freeSeat(t: TableCore): number?
	for i, s in t.seats do
		if s.userId == nil and not s.bot and MatchCore.canSit(t, i) then
			return i
		end
	end
	for i, s in t.seats do
		if s.userId == nil and s.bot and MatchCore.canSit(t, i) then
			return i
		end
	end
	return nil
end

---------------------------------------------------------------- bots

local function botName(t: TableCore): string
	local used: { [string]: boolean } = {}
	for _, s in t.seats do
		if s.bot then
			used[s.name] = true
		end
	end
	local names = t.config.BotNames
	local start = t.rng.int(1, #names)
	for k = 0, #names - 1 do
		local candidate = t.config.BotPrefix .. names[(start + k - 1) % #names + 1]
		if not used[candidate] then
			return candidate
		end
	end
	return t.config.BotPrefix .. tostring(t.rng.int(10, 99))
end

local function makeBot(t: TableCore, index: number, events: { Event })
	local s = t.seats[index]
	s.userId = nil
	s.bot = true
	s.name = botName(t)
	s.missed = 0
	s.ready = true
	s.newPlayer = false
	t.botMatch = true
	table.insert(events, { kind = "seat", seat = index })
end

local function scheduleBot(t: TableCore, index: number, now: number)
	local latest = math.max(now, t.machine.endsAt - 0.5)
	t.botDue[index] = math.min(now + t.rng.range(t.config.BotThinkMin, t.config.BotThinkMax), latest)
end

-- A kit-made pick (bot or AFK human). botAct must always produce input that act accepts (spec-tested).
local function autoPick(t: TableCore, index: number, events: { Event })
	local match = t.match :: MatchState
	if match.picks[index] ~= nil then
		return
	end
	local mode = MatchCore.currentMode(t)
	local input = mode.botAct(match, index, t.rng)
	local ok, reason = mode.act(match, index, input)
	assert(ok, `[TableKit] {mode.id}.botAct gave input that act rejects: {tostring(input)} ({reason or "?"})`)
	t.seats[index].auto = true
	table.insert(events, { kind = "acted", seat = index })
end

---------------------------------------------------------------- seating

-- A human takes a seat (Quick Match, prompt, or physically sitting). The shell checks distance and the Occupant.
-- newPlayer = this player has never finished a match (bots fill instantly, D17).
function MatchCore.sit(t: TableCore, index: number, userId: number, name: string, newPlayer: boolean?): (boolean, string?, { Event })
	local events: { Event } = {}
	if MatchCore.seatOf(t, userId) ~= nil then
		return false, "already seated here", events
	end
	if not MatchCore.canSit(t, index) then
		return false, "seat not available", events
	end
	local s = t.seats[index]
	s.bot = false
	s.userId = userId
	s.name = name
	s.missed = 0
	s.ready = t.machine.phase == "RESULTS" -- joining between matches counts as a Rematch vote
	s.auto = false
	s.newPlayer = newPlayer == true
	table.insert(events, { kind = "seat", seat = index })
	return true, nil, events
end

-- A human leaves (LEAVE hold, disconnect, death, AFK). Mid-match it is a forfeit: a labelled bot takes the seat.
-- Returns whether it was a forfeit, plus events.
function MatchCore.stand(t: TableCore, userId: number, now: number): (boolean, { Event })
	local events: { Event } = {}
	local index = MatchCore.seatOf(t, userId)
	if index == nil then
		return false, events
	end
	if t.king == userId then
		t.king = nil
		t.kingStreak = 0
		table.insert(events, { kind = "king" })
	end
	local s = t.seats[index]
	if StateMachine.inMatch(t.machine.phase) then
		makeBot(t, index, events)
		if t.machine.phase == "ACT" and t.match ~= nil and (t.match :: MatchState).picks[index] == nil then
			scheduleBot(t, index, now)
		end
		return true, events
	end
	s.userId = nil
	s.name = ""
	s.bot = false
	s.ready = false
	s.missed = 0
	s.newPlayer = false
	table.insert(events, { kind = "seat", seat = index })
	return false, events
end

-- Rematch vote (Play Again) during RESULTS.
function MatchCore.ready(t: TableCore, userId: number): { Event }
	local index = MatchCore.seatOf(t, userId)
	if index ~= nil and t.machine.phase == "RESULTS" and not t.seats[index].ready then
		t.seats[index].ready = true
		return { { kind = "ready", seat = index } }
	end
	return {}
end

---------------------------------------------------------------- submissions

-- A pick from a human. Returns ok, violation (true = no honest client sends this), reason, events.
-- Late, stale or duplicate submissions are ignored without a violation: that is lag, not cheating.
function MatchCore.submit(t: TableCore, userId: number, roundId: number, input: Input): (boolean, boolean, string?, { Event })
	local events: { Event } = {}
	local index = MatchCore.seatOf(t, userId)
	local match = t.match
	if index == nil or match == nil then
		return false, false, "not playing", events
	end
	if t.machine.phase ~= "ACT" or roundId ~= t.machine.roundId then
		return false, false, "stale round", events
	end
	if match.picks[index] ~= nil then
		return false, false, "already locked", events
	end
	local mode = MatchCore.currentMode(t)
	local kind = mode.input.kind
	if (kind == "choice" and type(input) ~= "string") or (kind == "number" and type(input) ~= "number") then
		return false, true, "wrong input kind", events
	end
	local ok, reason = mode.act(match, index, input)
	if not ok then
		return false, true, reason or "rejected by mode", events
	end
	local s = t.seats[index]
	s.missed = 0
	s.auto = false
	table.insert(events, { kind = "acted", seat = index })
	return true, false, nil, events
end

---------------------------------------------------------------- results

local ORDINALS = { "1st", "2nd", "3rd", "4th", "5th", "6th", "7th", "8th" }

-- Competition ranking on a score list: ties share the better place (100, 100, 40 -> 1, 1, 3).
function MatchCore.placements(scores: { number }): { number }
	local places: { number } = {}
	for i, mine in scores do
		local better = 0
		for _, other in scores do
			if other > mine then
				better += 1
			end
		end
		places[i] = better + 1
	end
	return places
end

function MatchCore.cashFor(cash: CashConfig, place: number, matchPoints: number, tiedTop: boolean, botMatch: boolean): number
	local base
	if matchPoints <= 0 then
		base = cash.Participation -- finished with nothing (e.g. "nobody wins" every round): never negative
	elseif place == 1 and tiedTop then
		base = cash.SharedTop
	else
		base = cash.ByPlace[place] or cash.Participation
	end
	if botMatch then
		base = math.floor(base * cash.BotMatchMultiplier + 0.5)
	end
	return math.max(0, base)
end

-- D57: Cash for one human at one round reveal, given what this match already paid them at earlier reveals. It is a
-- share of the match total, never extra: reveals stop once the match's guaranteed floor (Participation, x0.5 with a
-- bot) is paid, so RESULTS can always pay the rest without going negative.
function MatchCore.revealCashFor(cash: CashConfig, paidSoFar: number, botMatch: boolean): number
	local per = cash.PerReveal or 0
	local floor = cash.Participation
	if botMatch then
		per = math.floor(per * cash.BotMatchMultiplier + 0.5)
		floor = math.floor(floor * cash.BotMatchMultiplier + 0.5)
	end
	return math.max(0, math.min(per, floor - paidSoFar))
end

local function buildResults(t: TableCore, final: { number }, wins: { number }, events: { Event })
	-- "points": rank by match points. "bestOf": rank by round wins, match points break ties.
	local scores: { number } = {}
	for i = 1, t.seatCount do
		scores[i] = if t.format.winRule == "bestOf" then wins[i] * 100000 + final[i] else final[i]
	end
	local places = MatchCore.placements(scores)
	local topCount = 0
	for _, p in places do
		if p == 1 then
			topCount += 1
		end
	end
	local standings: { Standing } = {}
	local lines: { PayoutLine } = {}
	t.lastPlayers = {}
	for i, s in t.seats do
		table.insert(standings, {
			seat = i,
			name = s.name,
			isBot = s.bot,
			place = places[i],
			matchPoints = final[i],
			roundWins = wins[i],
		})
		local userId = s.userId
		if userId ~= nil then
			t.lastPlayers[userId] = true
			local tiedTop = places[i] == 1 and topCount > 1
			local earned = if t.format.winRule == "bestOf" then wins[i] + final[i] else final[i]
			local total = MatchCore.cashFor(t.config.Cash, places[i], earned, tiedTop, t.botMatch)
			local paid = t.revealPaid[i] or 0
			local cash = math.max(0, total - paid) -- D57: the reveals already paid `paid` of this match's total
			local placeText = if earned <= 0 then "No points" elseif tiedTop then "Shared 1st" else ORDINALS[places[i]]
			local items = {}
			if t.format.winRule == "bestOf" then
				table.insert(items, { label = "Rounds won", value = tostring(wins[i]) })
			end
			table.insert(items, { label = "Match points", value = tostring(final[i]) })
			table.insert(items, { label = "Place", value = placeText })
			if t.botMatch then
				table.insert(items, { label = "Bot at table", value = `x{t.config.Cash.BotMatchMultiplier}` })
			end
			if paid > 0 then
				table.insert(items, { label = "Paid at reveals", value = `+{paid}` })
			end
			table.insert(items, { label = "Total", value = `+{paid + cash} Cash` })
			table.insert(lines, {
				seat = i,
				userId = userId,
				place = places[i],
				matchPoints = final[i],
				roundWins = wins[i],
				cash = cash,
				revealCash = paid,
				total = paid + cash,
				items = items,
			})
		end
	end
	table.sort(standings, function(a: Standing, b: Standing): boolean
		if a.place ~= b.place then
			return a.place < b.place
		end
		return a.seat < b.seat
	end)
	t.lastStandings = standings
	table.insert(events, { kind = "results", matchId = t.machine.matchId, lines = lines, standings = standings })
end

local function checkResult(t: TableCore, mode: Mode, result: RoundResult, match: MatchState)
	local n = t.seatCount
	assert(#result.awards == n and #result.spend == n, `[TableKit] {mode.id}.resolve: awards/spend need {n} entries`)
	assert(#result.picks == n and #result.labels == n, `[TableKit] {mode.id}.resolve: picks/labels need {n} entries`)
	for i = 1, n do
		assert(result.awards[i] >= 0, `[TableKit] {mode.id}.resolve: negative award (payouts are never negative)`)
		assert(result.spend[i] >= 0 and result.spend[i] <= match.points[i], `[TableKit] {mode.id}.resolve: spend outside the ledger`)
	end
	local words = #string.split(result.headline, " ")
	assert(words <= 3, `[TableKit] {mode.id}: headline "{result.headline}" > 3 words`)
	assert(
		words <= 2 or result.headline ~= string.upper(result.headline),
		`[TableKit] {mode.id}: ALL CAPS headline over 2 words (D12)`
	)
end

local function decided(t: TableCore): boolean
	local match = t.match
	if t.format.winRule ~= "bestOf" or match == nil then
		return false
	end
	local need = math.floor(t.format.rounds / 2) + 1
	local best, second = 0, 0
	for _, w in match.roundWins do
		if w > best then
			best, second = w, best
		elseif w > second then
			second = w
		end
	end
	-- Decided once someone has a majority and nobody else can still tie them.
	local left = t.format.rounds - match.round
	return best >= need and best > second + left
end

local function rollOrder(t: TableCore): { number }
	local n = #t.format.playlist
	local order: { number } = {}
	for r = 1, t.format.rounds do
		if n == 1 then
			order[r] = 1
		elseif t.format.order == "random" then
			local pick = t.rng.int(1, n)
			if r > 1 and pick == order[r - 1] then
				pick = pick % n + 1 -- no immediate repeat
			end
			order[r] = pick
		else
			order[r] = t.cursor
			t.cursor = t.cursor % n + 1
		end
	end
	return order
end

---------------------------------------------------------------- effects

local function playAgain(t: TableCore, events: { Event })
	-- King table: the match winner keeps the seat, other humans stand up. If no human won (a bot did), humans stay.
	if t.format.king and t.lastStandings then
		local winners: { number } = {}
		for _, st in t.lastStandings :: { Standing } do
			local userId = t.seats[st.seat].userId
			if st.place == 1 and userId ~= nil then
				table.insert(winners, userId)
			end
		end
		if #winners > 0 then
			local king = winners[1]
			t.kingStreak = if t.king == king then t.kingStreak + 1 else 1
			t.king = king
			local retire = t.kingStreak >= t.config.KingMaxStreak
			for i, s in t.seats do
				local userId = s.userId
				if userId ~= nil and t.lastPlayers[userId] and (userId ~= king or retire) then
					local reason = if userId == king then "king-retire" else "king"
					table.insert(events, { kind = "unseat", seat = i, userId = userId, reason = reason })
					s.userId, s.name, s.ready = nil, "", false
					table.insert(events, { kind = "seat", seat = i })
				end
			end
			if retire then
				t.king, t.kingStreak = nil, 0
			end
			table.insert(events, { kind = "king", userId = t.king })
		end
	end
	-- Rematch vote: only voters stay.
	if t.format.rematch == "vote" then
		for i, s in t.seats do
			local userId = s.userId
			if userId ~= nil and not s.ready then
				table.insert(events, { kind = "unseat", seat = i, userId = userId, reason = "no-rematch" })
				s.userId, s.name = nil, ""
				table.insert(events, { kind = "seat", seat = i })
			end
		end
	end
	for i, s in t.seats do
		if s.ready and not s.bot then
			s.ready = false
			table.insert(events, { kind = "seat", seat = i })
		end
	end
	t.lastResult = nil
	t.botMatch = MatchCore.bots(t) > 0
	table.insert(events, { kind = "points" })
end

local function apply(t: TableCore, effect: Effect, now: number, events: { Event })
	if effect == "fillBots" then
		for i, s in t.seats do
			if s.userId == nil and not s.bot then
				makeBot(t, i, events)
			end
		end
	elseif effect == "clearBots" then
		for i, s in t.seats do
			if s.bot then
				s.bot = false
				s.name = ""
				s.ready = false
				table.insert(events, { kind = "seat", seat = i })
			end
		end
	elseif effect == "startMatch" then
		local isBot: { boolean } = {}
		local points: { number } = {}
		local wins: { number } = {}
		for i, s in t.seats do
			isBot[i] = s.bot
			points[i] = t.format.startingPoints -- minted by the house for this match only
			wins[i] = 0
			s.ready = false
			s.missed = 0
			s.newPlayer = false
		end
		t.botMatch = MatchCore.bots(t) > 0
		t.revealPaid = table.create(t.seatCount, 0)
		t.order = rollOrder(t)
		t.dataByMode = {}
		t.match = {
			seatCount = t.seatCount,
			round = 0,
			rounds = t.format.rounds,
			mode = t.format.playlist[t.order[1]].id,
			points = points,
			roundWins = wins,
			picks = {},
			data = nil,
			history = {},
		}
		t.lastResult = nil
		t.lastStandings = nil
		t.setupBots = isBot -- startRound runs each mode's setup lazily, the first time it comes up
		table.insert(events, { kind = "matchStart", matchId = t.machine.matchId })
		table.insert(events, { kind = "points" })
	elseif effect == "startRound" then
		local match = t.match :: MatchState
		local round = t.machine.round
		local mode = t.format.playlist[t.order[round]]
		match.round = round
		match.mode = mode.id
		match.picks = {}
		if t.dataByMode[mode.id] == nil then
			t.dataByMode[mode.id] = mode.setup({
				seatCount = t.seatCount,
				isBot = t.setupBots,
				rng = t.rng,
			})
		end
		match.data = t.dataByMode[mode.id]
		t.machine.durations.act = if round == 1
			then math.min(mode.phases.ACT, MatchCore.firstActCap(t.config))
			else mode.phases.ACT
		t.botDue = {}
		for _, s in t.seats do
			s.auto = false
		end
		local prompt = mode.startRound(match, t.rng)
		table.insert(events, { kind = "prompt", prompt = prompt, roundId = t.machine.roundId })
		local privateInfo = mode.privateInfo
		if privateInfo then
			for i, s in t.seats do
				local userId = s.userId
				local info = privateInfo(match, i)
				if userId ~= nil and info ~= nil then
					table.insert(events, { kind = "private", seat = i, userId = userId, info = info, roundId = t.machine.roundId })
				end
			end
		end
	elseif effect == "openAct" then
		for i, s in t.seats do
			if s.bot then
				scheduleBot(t, i, now)
			end
		end
	elseif effect == "lockPicks" then
		local match = t.match :: MatchState
		for i, s in t.seats do
			if match.picks[i] == nil then
				autoPick(t, i, events)
				local userId = s.userId
				if userId ~= nil then
					s.missed += 1
					if s.missed >= t.config.AfkMaxMissed then
						-- AFK: stand them up; a bot plays the rest (a forfeit, like leaving).
						table.insert(events, { kind = "unseat", seat = i, userId = userId, reason = "afk" })
						makeBot(t, i, events)
					end
				end
			end
		end
		t.botDue = {}
	elseif effect == "reveal" then
		local match = t.match :: MatchState
		local mode = MatchCore.currentMode(t)
		local result = mode.resolve(match)
		checkResult(t, mode, result, match)
		result.mode = mode.id
		for i = 1, t.seatCount do
			match.points[i] = match.points[i] - result.spend[i] + result.awards[i]
		end
		for _, seat in result.winners do
			match.roundWins[seat] = (match.roundWins[seat] or 0) + 1
		end
		table.insert(match.history, result)
		t.lastResult = result
		-- D57: part of the match's Cash lands now, for every human still seated (bots and leavers get none).
		local cash: { number } = table.create(t.seatCount, 0)
		for i, s in t.seats do
			if s.userId ~= nil then
				local paid = t.revealPaid[i] or 0
				cash[i] = MatchCore.revealCashFor(t.config.Cash, paid, t.botMatch)
				t.revealPaid[i] = paid + cash[i]
			end
		end
		table.insert(events, { kind = "reveal", result = result, roundId = t.machine.roundId, cash = cash })
	elseif effect == "score" then
		table.insert(events, { kind = "points" })
	elseif effect == "endMatch" then
		local match = t.match :: MatchState
		local final: { number }
		if #t.format.playlist == 1 then
			final = t.format.playlist[1].payout(match)
		else
			final = table.clone(match.points) -- rotation: the shared ledger is the score
		end
		assert(#final == t.seatCount, `[TableKit] payout needs {t.seatCount} entries`)
		for i = 1, t.seatCount do
			final[i] = math.max(0, final[i])
		end
		buildResults(t, final, table.clone(match.roundWins), events)
		t.match = nil -- match points destroyed: they never leave the match
		t.dataByMode = {}
		t.botDue = {}
	elseif effect == "abortMatch" then
		t.match = nil
		t.dataByMode = {}
		t.botDue = {}
		t.lastResult = nil
		table.insert(events, { kind = "matchAbort", matchId = t.machine.matchId })
		table.insert(events, { kind = "points" })
	elseif effect == "playAgain" then
		playAgain(t, events)
	end
end

local function facts(t: TableCore, now: number): StateMachine.Facts
	local humans, bots = 0, 0
	local match = t.match
	local allActed = match ~= nil
	local allReady = true
	local instantBot = false
	for i, s in t.seats do
		if s.userId ~= nil then
			humans += 1
			if not s.ready then
				allReady = false
			end
			if s.newPlayer then
				instantBot = true
			end
		end
		if s.bot then
			bots += 1
		end
		if (s.userId ~= nil or s.bot) and (match == nil or match.picks[i] == nil) then
			allActed = false
		end
	end
	return {
		now = now,
		humans = humans,
		bots = bots,
		seats = t.seatCount,
		allActed = allActed,
		allReady = humans > 0 and allReady,
		instantBot = instantBot,
		matchDecided = decided(t),
	}
end

-- Advance the table to `now` (server time). Call at ~5 Hz and right after seat changes or submissions.
function MatchCore.tick(t: TableCore, now: number): { Event }
	local events: { Event } = {}
	if t.machine.phase == "ACT" and t.match ~= nil then
		local due: { number } = {}
		for index, at in t.botDue do
			if now >= at then
				table.insert(due, index)
			end
		end
		table.sort(due)
		for _, index in due do
			t.botDue[index] = nil
			if t.seats[index].bot then
				autoPick(t, index, events)
			end
		end
	end
	for _ = 1, 16 do
		local effects, changed = StateMachine.step(t.machine, facts(t, now))
		for _, effect in effects do
			apply(t, effect :: Effect, now, events) -- cast: the old solver widens iterated singletons
		end
		if changed then
			table.insert(events, { kind = "phase" })
		end
		if #effects == 0 and not changed then
			break
		end
	end
	return events
end

---------------------------------------------------------------- Quick Match

-- Picks the best seat for a Quick Match: a table where a human is already waiting (most humans; a counting-down
-- table whose bot stands up for you; then the one that waited longest), then a table finishing a match with humans
-- who will play again, then an empty table (smallest first: it fills, or bot-fills, fastest). King tables only take
-- challengers into a free seat. Returns nil when every seat is taken mid-match (the shell queues and retries).
function MatchCore.chooseSeat(tables: { TableCore }): (TableCore?, number?)
	local best: TableCore? = nil
	local bestSeat: number? = nil
	local bestScore = -math.huge
	for _, t in tables do
		local seat = MatchCore.freeSeat(t)
		if seat ~= nil then
			local humans = MatchCore.humans(t)
			local phase = t.machine.phase
			local score
			if humans > 0 and (phase == "WAITING" or phase == "COUNTDOWN") then
				local tiebreak = if t.machine.botDeadline > 0 then 1 / (1 + t.machine.botDeadline) else 1
				score = 3000 + humans * 100 + tiebreak
			elseif humans > 0 and phase == "RESULTS" then
				score = 2000 + humans * 100
			else
				score = 1000 - t.seatCount
			end
			if score > bestScore then
				best, bestSeat, bestScore = t, seat, score
			end
		end
	end
	return best, bestSeat
end

return MatchCore
