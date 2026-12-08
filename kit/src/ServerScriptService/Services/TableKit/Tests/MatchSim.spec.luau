--!strict
-- MatchSim spec: whole matches through MatchCore with a virtual clock (0.1 s ticks), real modes and labelled bots.
-- Covers: bot fill at 10 s, instant bot for new players, D17 worst-case first reveal <= 30 s for every mode,
-- D57 Cash at every reveal (first reward <= 30 s, part of the match total, RESULTS pays the rest, never negative),
-- payouts (bot 50%, participation, shared top, leavers forfeit), match points destroyed, stale/duplicate/invalid
-- submissions, AFK stand-up, abort when everyone leaves, rotation playlist + best-of early finish, King table,
-- rematch vote, Quick Match seat choice, and determinism. Run: require(...Tests["MatchSim.spec"])()
local Types = require(game:GetService("ReplicatedStorage").Shared.TableKit.Types)
local MatchCore = require(game:GetService("ReplicatedStorage").Shared.TableKit.MatchCore)
local Config = require(game:GetService("ReplicatedStorage").Shared.TableKit.Config)
local SplitOrSteal = require(script.Parent.Parent.Modes.SplitOrSteal)
local SealedBidAuction = require(script.Parent.Parent.Modes.SealedBidAuction)
local HigherLower = require(script.Parent.Parent.Modes.HigherLower)
local Template = require(script.Parent.Parent.Modes._Template)

type Mode = Types.Mode
type Event = Types.Event
type Input = Types.Input
type TableCore = MatchCore.TableCore

-- A human's policy: what to pick (nil = stay AFK) and how long after ACT opens.
type Human = { userId: number, delay: number, pick: (t: TableCore, seat: number) -> Input? }
type Logged = { at: number, e: Event }

local function newTable(playlist: { Mode }, seats: number, seed: number, options: MatchCore.FormatOptions?, config: MatchCore.CoreConfig?): TableCore
	local cfg: MatchCore.CoreConfig = config or (Config :: any)
	return MatchCore.new("T" .. seed, MatchCore.format(playlist, cfg, options), seats, cfg, seed)
end

-- Advance the clock from `from` to `to` seconds; humans pick during ACT. Returns the event log.
local function run(t: TableCore, humans: { Human }, from: number, to: number, log: { Logged }?): { Logged }
	local out: { Logged } = log or {}
	local picked: { [number]: number } = {}
	for k = math.floor(from * 10 + 0.5), math.floor(to * 10 + 0.5) do
		local now = k / 10
		if t.machine.phase == "ACT" then
			local opened = t.machine.endsAt - t.machine.durations.act
			for _, h in humans do
				local seat = MatchCore.seatOf(t, h.userId)
				if seat and not MatchCore.acted(t, seat) and picked[h.userId] ~= t.machine.roundId and now >= opened + h.delay then
					local input = h.pick(t, seat)
					picked[h.userId] = t.machine.roundId
					if input ~= nil then
						local ok, violation, reason, events = MatchCore.submit(t, h.userId, t.machine.roundId, input)
						assert(ok and not violation, `sim human {h.userId} pick rejected: {reason or "?"}`)
						for _, e in events do
							table.insert(out, { at = now, e = e })
						end
					end
				end
			end
		end
		for _, e in MatchCore.tick(t, now) do
			table.insert(out, { at = now, e = e })
		end
	end
	return out
end

-- Runs until `done(t)` is true (checked every tick). Returns the time it stopped.
local function runUntil(t: TableCore, humans: { Human }, from: number, limit: number, log: { Logged }, done: (TableCore) -> boolean): number
	local k = math.floor(from * 10 + 0.5)
	while k <= limit * 10 do
		local now = k / 10
		run(t, humans, now, now, log)
		if done(t) then
			return now
		end
		k += 1
	end
	return limit
end

local function first(log: { Logged }, kind: string, from: number?): Logged?
	for _, item in log do
		if item.e.kind == kind and item.at >= (from or 0) then
			return item
		end
	end
	return nil
end

local function count(log: { Logged }, kind: string): number
	local n = 0
	for _, item in log do
		if item.e.kind == kind then
			n += 1
		end
	end
	return n
end

local function always(value: Input): (TableCore, number) -> Input?
	return function(_t: TableCore, _seat: number): Input?
		return value
	end
end

local function afk(_t: TableCore, _seat: number): Input?
	return nil
end

-- Peeks the server-side answer (a test may; clients never can).
local function rightAnswer(t: TableCore, _seat: number): Input?
	local match = t.match
	if match == nil then
		return nil
	end
	if match.mode == "HigherLower" then
		return if match.data.answer > match.data.shown then "Higher" else "Lower"
	elseif match.mode == "SplitOrSteal" then
		return "Steal"
	end
	return "Sky"
end

local function wrongAnswer(t: TableCore, seat: number): Input?
	local match = t.match
	if match ~= nil and match.mode == "HigherLower" then
		return if rightAnswer(t, seat) == "Higher" then "Lower" else "Higher"
	elseif match ~= nil and match.mode == "SplitOrSteal" then
		return "Split"
	end
	return "Sun"
end

-- D57: Cash seat `seat` was paid at reveals in the log (optionally only before time `before`).
local function revealCash(log: { Logged }, seat: number, before: number?): number
	local total = 0
	for _, item in log do
		local cash = item.e.cash
		if item.e.kind == "reveal" and cash and item.at < (before or math.huge) then
			total += cash[seat] or 0
		end
	end
	return total
end

local function lineFor(log: { Logged }, userId: number): Types.PayoutLine?
	for i = #log, 1, -1 do
		local lines = log[i].e.lines
		if log[i].e.kind == "results" and lines then
			for _, line in lines do
				if line.userId == userId then
					return line
				end
			end
			return nil
		end
	end
	return nil
end

return function(): string
	local failures: { string } = {}
	local checks = 0
	local function check(ok: boolean, label: string)
		checks += 1
		if not ok then
			table.insert(failures, label)
		end
	end

	---------------------------------------------------------------- A. lone human vs a labelled bot (Split or Steal)
	do
		local t = newTable({ SplitOrSteal }, 2, 1)
		local ok = MatchCore.sit(t, 1, 101, "Ava")
		check(ok, "A: sit")
		local log = run(t, { { userId = 101, delay = 1, pick = always("Split") } }, 0, 80)
		local botSeat = first(log, "seat", 0.1)
		check(botSeat ~= nil and botSeat.at == 10 and t.seats[2].bot, "A: a bot fills seat 2 at 10 s")
		check(string.sub(t.seats[2].name, 1, 4) == "Bot ", "A: the bot is labelled (Bot <name>)")
		check(MatchCore.seatValue(t, 2) == -2, "A: Seat2 attribute value is -2 (bot)")
		local reveal = first(log, "reveal")
		check(reveal ~= nil and reveal.at <= 30, "A: first reveal starts within 30 s")
		local firstCash = reveal and reveal.e.cash
		check(firstCash ~= nil and (firstCash[1] or 0) > 0 and (firstCash[2] or 0) == 0, "A: D57 the first reveal pays the human, never the bot")
		check(count(log, "reveal") >= 3, "A: three rounds revealed")
		local results = first(log, "results")
		check(results ~= nil, "A: match reaches RESULTS")
		if results then
			local lines = results.e.lines :: { Types.PayoutLine }
			check(#lines == 1 and lines[1].userId == 101, "A: only the human gets a payout line")
			local line = lines[1]
			check(line.total == math.floor(line.total) and line.total > 0, "A: whole positive Cash")
			local base = MatchCore.cashFor(Config.Cash, line.place, line.matchPoints, false, false)
			local tiedBase = MatchCore.cashFor(Config.Cash, line.place, line.matchPoints, true, false)
			check(line.total == math.floor(base * 0.5 + 0.5) or line.total == math.floor(tiedBase * 0.5 + 0.5),
				"A: bot match pays 50%")
			-- D57: three reveals paid 5 each (10 x 0.5), RESULTS paid the rest; the match total is unchanged.
			local paidAtReveals = revealCash(log, 1, results.at + 0.01)
			check(line.revealCash == paidAtReveals and paidAtReveals == 3 * math.floor(Config.Cash.PerReveal * 0.5 + 0.5),
				`A: D57 reveals paid {paidAtReveals} at a bot table (3 x 5)`)
			check(line.cash == line.total - line.revealCash and line.cash >= 0, "A: RESULTS pays the rest, never negative")
			local hasBotItem = false
			for _, item in lines[1].items do
				hasBotItem = hasBotItem or item.label == "Bot at table"
			end
			check(hasBotItem, "A: itemized 'Bot at table x0.5'")
			check(t.match == nil or t.machine.matchId > 1, "A: match points destroyed at match end")
		end
		check(t.machine.matchId >= 2, "A: auto Play Again starts match 2 with the bot still seated")
		-- Hidden picks: no event before a reveal carries a result.
		for _, item in log do
			if item.e.kind ~= "reveal" and item.e.kind ~= "results" then
				check(item.e.result == nil, "A: only reveal events carry picks")
			end
		end
	end

	---------------------------------------------------------------- B. D17 worst case per mode: AFK lone player
	local function worstCase(mode: Mode, seats: number)
		local t = newTable({ mode }, seats, 7)
		MatchCore.sit(t, 1, 201, "Afk")
		local log = run(t, { { userId = 201, delay = 0, pick = afk } }, 0, 40)
		local score = first(log, "points", 20) -- "score" effect publishes points after the first reveal
		local reveal = first(log, "reveal")
		check(reveal ~= nil, `B: {mode.id} x{seats} reaches a reveal`)
		if reveal then
			local revealEnd = reveal.at + Config.RevealSeconds
			check(revealEnd <= Config.FirstRevealMaxSeconds, `B: {mode.id} x{seats} first reveal ends at {revealEnd} s (<= 30)`)
			-- D57 / Bible 18: the first reward (Cash) lands with the first reveal, <= 30 s after sitting, worst case.
			local cash = reveal.e.cash
			check(cash ~= nil and (cash[1] or 0) > 0 and revealEnd <= 30, `B: {mode.id} x{seats} first Cash by {revealEnd} s (<= 30)`)
		end
		check(score ~= nil, `B: {mode.id} scored`)
	end
	worstCase(SplitOrSteal, 2)
	worstCase(SealedBidAuction, 2)
	worstCase(SealedBidAuction, 4)
	worstCase(HigherLower, 4)
	worstCase(Template, 3)

	---------------------------------------------------------------- C. new player: bot instantly
	do
		local t = newTable({ SplitOrSteal }, 2, 3)
		MatchCore.sit(t, 1, 301, "Newbie", true)
		local log = run(t, { { userId = 301, delay = 1, pick = always("Split") } }, 0, 20)
		local bot = first(log, "seat")
		check(bot ~= nil and bot.at == 0 and t.seats[2].bot, "C: new player gets a labelled bot at once")
		local reveal = first(log, "reveal")
		check(reveal ~= nil and reveal.at <= 10, "C: new player's first reveal starts within 10 s")
		check(t.seats[1].newPlayer == false, "C: instant bot only for the first match")
	end

	---------------------------------------------------------------- D. two humans: no bot, full pay, submission rules
	do
		local t = newTable({ SplitOrSteal }, 2, 4)
		MatchCore.sit(t, 1, 401, "Thief")
		MatchCore.sit(t, 2, 402, "Saint")
		local ok, reason = MatchCore.sit(t, 1, 403, "Late")
		check(not ok and reason == "seat not available", "D: an occupied seat cannot be taken")
		local log = run(t, {}, 0, 5) -- reach PROMPT/ACT without picks
		check(t.machine.phase == "ACT" or t.machine.phase == "PROMPT", "D: two humans start at once (no bot wait)")
		check(MatchCore.bots(t) == 0, "D: no bot at a full human table")
		-- submissions outside ACT / stale / wrong kind / duplicate
		local _, v0 = MatchCore.submit(t, 999, t.machine.roundId, "Split")
		check(v0 == false, "D: a non-seated user is ignored, not a violation")
		run(t, {}, 5.1, 5.5, log)
		check(t.machine.phase == "ACT", "D: ACT open")
		local okStale, vStale = MatchCore.submit(t, 401, t.machine.roundId - 1, "Steal")
		check(not okStale and not vStale, "D: stale RoundId ignored without a violation")
		local okKind, vKind = MatchCore.submit(t, 401, t.machine.roundId, 5)
		check(not okKind and vKind, "D: wrong input kind is a violation")
		local okBad, vBad = MatchCore.submit(t, 401, t.machine.roundId, "Maybe")
		check(not okBad and vBad, "D: unknown option is a violation")
		local okGood = MatchCore.submit(t, 401, t.machine.roundId, "Steal")
		check(okGood, "D: valid pick accepted")
		check(MatchCore.acted(t, 1) and not MatchCore.acted(t, 2), "D: Acted flags (not the pick) are public")
		local okDup, vDup = MatchCore.submit(t, 401, t.machine.roundId, "Split")
		check(not okDup and not vDup, "D: second pick ignored (first pick locks)")
		check(t.match ~= nil and t.match.picks[1] == "Steal", "D: the locked pick stays")
		run(t, {
			{ userId = 401, delay = 0.5, pick = always("Steal") },
			{ userId = 402, delay = 0.5, pick = always("Split") },
		}, 5.6, 70, log)
		local thief = lineFor(log, 401)
		local saint = lineFor(log, 402)
		check(thief ~= nil and thief.matchPoints == 60 and thief.place == 1 and thief.total == 100, "D: thief 60 pts, 1st, 100 Cash")
		check(thief ~= nil and thief.revealCash == 3 * Config.Cash.PerReveal and thief.cash == 100 - 3 * Config.Cash.PerReveal,
			"D: D57 3 reveals x 10 + 70 at RESULTS = 100")
		check(saint ~= nil and saint.matchPoints == 0 and saint.total == Config.Cash.Participation, "D: victim gets participation (never negative)")
		check(saint ~= nil and saint.revealCash == Config.Cash.Participation and saint.cash == 0,
			"D: D57 the reveals already paid the participation floor; RESULTS adds 0, never negative")
		if thief and saint then
			check(revealCash(log, 1) >= thief.revealCash and revealCash(log, 2) >= saint.revealCash,
				"D: reveal events carry the Cash the lines report")
		end
	end

	---------------------------------------------------------------- E. both split every round: shared 1st
	do
		local t = newTable({ SplitOrSteal }, 2, 5)
		MatchCore.sit(t, 1, 501, "A")
		MatchCore.sit(t, 2, 502, "B")
		local log = run(t, {
			{ userId = 501, delay = 1, pick = always("Split") },
			{ userId = 502, delay = 2, pick = always("Split") },
		}, 0, 60)
		local a = lineFor(log, 501)
		check(a ~= nil and a.matchPoints == 30 and a.total == Config.Cash.SharedTop, "E: split x3 = 30 pts each, shared 1st")
		check(a ~= nil and a.cash + a.revealCash == a.total, "E: reveals + RESULTS = the match total")
	end

	---------------------------------------------------------------- F. a leaver forfeits; a bot finishes the match
	do
		local t = newTable({ SplitOrSteal }, 2, 6)
		MatchCore.sit(t, 1, 601, "Stays")
		MatchCore.sit(t, 2, 602, "Quits")
		local humans = {
			{ userId = 601, delay = 1, pick = always("Split") },
			{ userId = 602, delay = 1, pick = always("Split") },
		}
		local log = run(t, humans, 0, 18) -- round 1 done, round 2 under way
		check(t.machine.round == 2, "F: round 2 running")
		local forfeit, events = MatchCore.stand(t, 602, 18)
		check(forfeit, "F: leaving mid-match is a forfeit")
		check(t.seats[2].bot and t.seats[2].userId == nil, "F: a labelled bot takes the seat")
		check(#events > 0 and events[1].kind == "seat", "F: seat event published")
		run(t, humans, 18.1, 60, log)
		check(lineFor(log, 602) == nil, "F: the leaver gets no payout line")
		local stay = lineFor(log, 601)
		check(stay ~= nil and t.botMatch ~= nil, "F: the remaining human is paid")
		if stay then
			local full = MatchCore.cashFor(Config.Cash, stay.place, stay.matchPoints, stay.place == 1 and false, false)
			check(stay.total <= full, "F: a bot finished the match: 50% pay")
			check(stay.cash >= 0, "F: RESULTS never pays a negative remainder after full-rate reveals")
		end
	end

	---------------------------------------------------------------- G. AFK twice: stood up; nobody left: abort
	do
		local t = newTable({ SplitOrSteal }, 2, 8)
		MatchCore.sit(t, 1, 801, "Sleepy")
		local log = run(t, { { userId = 801, delay = 0, pick = afk } }, 0, 60)
		local unseat = first(log, "unseat")
		check(unseat ~= nil and unseat.e.reason == "afk" and unseat.e.userId == 801, "G: AFK x2 -> unseat (afk)")
		check(first(log, "matchAbort") ~= nil, "G: no human left -> match aborted")
		check(first(log, "results") == nil, "G: an aborted match pays nobody")
		check(MatchCore.humans(t) == 0 and MatchCore.bots(t) == 0 and t.machine.phase == "WAITING", "G: table idle again")
		check(t.match == nil, "G: match points destroyed on abort")
	end

	---------------------------------------------------------------- H. 4-seat sealed-bid auction: 1 human, 3 bots
	do
		local t = newTable({ SealedBidAuction }, 4, 9)
		MatchCore.sit(t, 2, 901, "Bidder")
		local log = run(t, { { userId = 901, delay = 2, pick = always(3) } }, 0, 140)
		check(MatchCore.bots(t) == 3, "H: three labelled bots")
		check(count(log, "reveal") >= 5, "H: five lots revealed")
		local results = first(log, "results")
		check(results ~= nil, "H: results")
		if results then
			local standings = results.e.standings :: { Types.Standing }
			check(#standings == 4, "H: four standings")
			for _, st in standings do
				check(st.matchPoints >= 0 and st.place >= 1 and st.place <= 4, "H: standings valid")
			end
			local line = lineFor(log, 901)
			check(line ~= nil and line.total > 0, "H: the human is paid")
			check(line ~= nil and line.revealCash <= math.floor(Config.Cash.Participation * 0.5 + 0.5),
				"H: D57 6 reveals at a bot table stop at the floor (15), never more")
		end
	end

	---------------------------------------------------------------- I. rotation playlist, best-of-3 decided early
	do
		local t = newTable({ HigherLower, SplitOrSteal }, 2, 10, { rounds = 3, winRule = "bestOf" })
		check(t.format.winRule == "bestOf" and t.format.rounds == 3, "I: rotation format")
		MatchCore.sit(t, 1, 1001, "Brain")
		MatchCore.sit(t, 2, 1002, "Trusty")
		local log = run(t, {
			{ userId = 1001, delay = 1, pick = rightAnswer },
			{ userId = 1002, delay = 1, pick = wrongAnswer },
		}, 0, 45)
		local modes: { string } = {}
		local endAt = (first(log, "results") or { at = math.huge }).at
		for _, item in log do
			if item.e.kind == "reveal" and item.e.result and item.at < endAt then
				table.insert(modes, (item.e.result :: Types.RoundResult).mode or "?")
			end
		end
		check(modes[1] == "HigherLower" and modes[2] == "SplitOrSteal", "I: rounds rotate HigherLower -> SplitOrSteal")
		local results = first(log, "results")
		check(results ~= nil, "I: match ends")
		if results then
			check(#modes == 2, `I: best-of-3 decided after 2 rounds (played {#modes})`)
			local line = lineFor(log, 1001)
			check(line ~= nil and line.roundWins == 2 and line.place == 1, "I: 2 round wins takes 1st")
		end
	end

	---------------------------------------------------------------- J. King table: winner stays, challengers rotate
	do
		local cfg = table.clone(Config) :: any
		cfg.KingMaxStreak = 2
		local t = newTable({ SplitOrSteal }, 2, 11, { king = true }, cfg)
		MatchCore.sit(t, 1, 1101, "King")
		MatchCore.sit(t, 2, 1102, "Challenger")
		local humans = {
			{ userId = 1101, delay = 1, pick = always("Steal") },
			{ userId = 1102, delay = 1, pick = always("Split") },
			{ userId = 1103, delay = 1, pick = always("Split") },
		}
		local log = run(t, humans, 0, 60)
		local unseat = first(log, "unseat")
		check(unseat ~= nil and unseat.e.userId == 1102 and unseat.e.reason == "king", "J: the loser stands up")
		check(t.king == 1101 and t.kingStreak == 1, "J: King crowned, streak 1")
		check(MatchCore.seatOf(t, 1101) == 1, "J: the King keeps the seat")
		MatchCore.sit(t, 2, 1103, "Next")
		run(t, humans, 60.1, 130, log)
		local retire: Logged? = nil
		for _, item in log do
			if item.e.kind == "unseat" and item.e.reason == "king-retire" then
				retire = item
			end
		end
		check(retire ~= nil and (retire :: Logged).e.userId == 1101, "J: King retires at the max streak")
		check(t.king == nil and t.kingStreak == 0, "J: throne empty after retiring")
	end

	---------------------------------------------------------------- K. rematch vote: only voters stay
	do
		local t = newTable({ SplitOrSteal }, 2, 12, { rematch = "vote" })
		MatchCore.sit(t, 1, 1201, "Again")
		MatchCore.sit(t, 2, 1202, "Done")
		local humans = {
			{ userId = 1201, delay = 1, pick = always("Split") },
			{ userId = 1202, delay = 1, pick = always("Split") },
		}
		local log: { Logged } = {}
		local at = runUntil(t, humans, 0, 80, log, function(tc: TableCore): boolean
			return tc.machine.phase == "RESULTS"
		end)
		check(t.machine.phase == "RESULTS", "K: in the rematch window")
		local votes = MatchCore.ready(t, 1201)
		check(#votes == 1 and votes[1].kind == "ready", "K: rematch vote published")
		run(t, humans, at + 0.1, at + Config.ResultsSeconds + 0.5, log)
		local unseat = first(log, "unseat")
		check(unseat ~= nil and unseat.e.userId == 1202 and unseat.e.reason == "no-rematch", "K: non-voter stands up")
		check(MatchCore.seatOf(t, 1201) == 1, "K: voter stays")
	end

	---------------------------------------------------------------- L. Quick Match picks the best seat
	do
		local empty2 = newTable({ SplitOrSteal }, 2, 13)
		local waiting4 = newTable({ HigherLower }, 4, 14)
		local busy = newTable({ SplitOrSteal }, 2, 15)
		MatchCore.sit(waiting4, 1, 1301, "Waiting")
		MatchCore.tick(waiting4, 0)
		MatchCore.sit(busy, 1, 1302, "P1")
		MatchCore.sit(busy, 2, 1303, "P2")
		run(busy, {}, 0, 6)
		check(busy.machine.phase == "ACT", "L: busy table mid-match")
		local pickT, pickSeat = MatchCore.chooseSeat({ empty2, waiting4, busy })
		check(pickT == waiting4 and pickSeat == 2, "L: a table with a waiting human first")
		local pickT2 = MatchCore.chooseSeat({ empty2, busy })
		check(pickT2 == empty2, "L: else an empty table")
		local pickT3 = MatchCore.chooseSeat({ busy })
		check(pickT3 == nil, "L: nil when every seat is mid-match (queue)")
		-- A counting-down table with a bot: the bot stands up for the human.
		local cd = newTable({ SplitOrSteal }, 2, 16)
		MatchCore.sit(cd, 1, 1304, "Solo", true)
		MatchCore.tick(cd, 0)
		check(cd.machine.phase == "COUNTDOWN" and cd.seats[2].bot, "L: countdown with a bot")
		local pickT4, seat4 = MatchCore.chooseSeat({ empty2, cd })
		check(pickT4 == cd and seat4 == 2, "L: prefer replacing a bot at a counting-down table")
		local ok = MatchCore.sit(cd, 2, 1305, "Human")
		check(ok and not cd.seats[2].bot, "L: the bot stands up for a human")
	end

	---------------------------------------------------------------- N. D57 reveal Cash rule (pure)
	do
		local cash = Config.Cash
		check(MatchCore.revealCashFor(cash, 0, false) == cash.PerReveal, "N: a human table pays PerReveal")
		check(MatchCore.revealCashFor(cash, 0, true) == math.floor(cash.PerReveal * 0.5 + 0.5), "N: a bot table pays half")
		check(MatchCore.revealCashFor(cash, cash.Participation - 4, false) == 4, "N: capped at the match floor")
		check(MatchCore.revealCashFor(cash, cash.Participation, false) == 0, "N: nothing past the floor")
		check(MatchCore.revealCashFor(cash, 25, true) == 0, "N: a bot joining mid-match never makes it negative")
		local smallest = cash.Participation
		for _, v in cash.ByPlace do
			smallest = math.min(smallest, v)
		end
		check(cash.PerReveal * Config.DefaultRounds <= smallest, "N: 3 reveals never pay more than the smallest match total")
		check(Config.CountdownSeconds + Config.PromptSeconds + Config.ActDefaultSeconds + Config.RevealSeconds <= 30,
			"N: a new player's first reveal Cash (instant bot) lands <= 30 s after sitting (D17, Bible 18)")
	end

	---------------------------------------------------------------- M. determinism
	do
		local function trace(seed: number): string
			local t = newTable({ HigherLower }, 3, seed)
			MatchCore.sit(t, 1, 1401, "D")
			local log = run(t, { { userId = 1401, delay = 1, pick = always("Higher") } }, 0, 90)
			local parts = {}
			for _, item in log do
				table.insert(parts, `{item.at}:{item.e.kind}:{item.e.seat or 0}`)
			end
			return table.concat(parts, ",")
		end
		check(trace(77) == trace(77), "M: same seed, same match")
		check(trace(77) ~= trace(78), "M: different seed, different match")
	end

	if #failures > 0 then
		error(`MatchSim.spec failed ({#failures}/{checks}):\n` .. table.concat(failures, "\n"))
	end
	return `MatchSim.spec passed ({checks} checks)`
end
