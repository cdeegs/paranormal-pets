--!strict
-- StateMachine + Rng spec. Run in Studio: require(ReplicatedStorage.Shared.TableKit.Tests["StateMachine.spec"])()
-- or outside Studio: python -I -X utf8 kit/tools/check.py test
local StateMachine = require(script.Parent.Parent.StateMachine)
local Config = require(script.Parent.Parent.Config)
local Rng = require(script.Parent.Parent.Rng)

type Facts = StateMachine.Facts
type Machine = StateMachine.Machine

return function(): string
	local failures: { string } = {}
	local checks = 0
	local function check(ok: boolean, label: string)
		checks += 1
		if not ok then
			table.insert(failures, label)
		end
	end

	local function durations(): StateMachine.Durations
		return {
			countdown = Config.CountdownSeconds,
			prompt = Config.PromptSeconds,
			act = Config.ActDefaultSeconds,
			reveal = Config.RevealSeconds,
			score = Config.ScoreSeconds,
			results = Config.ResultsSeconds,
			botFill = Config.BotFillSeconds,
			refill = Config.RefillSeconds,
		}
	end
	local function facts(now: number, humans: number, bots: number, extra: { [string]: boolean }?): Facts
		local e: { [string]: boolean } = extra or {}
		return {
			now = now,
			humans = humans,
			bots = bots,
			seats = 2,
			allActed = e.allActed == true,
			allReady = e.allReady == true,
			instantBot = e.instantBot == true,
			matchDecided = e.matchDecided == true,
		}
	end
	-- Steps until nothing changes; returns every effect in order.
	local function settle(m: Machine, f: Facts): { string }
		local all: { string } = {}
		for _ = 1, 10 do
			local effects, changed = StateMachine.step(m, f)
			for _, e in effects do
				table.insert(all, e)
			end
			if #effects == 0 and not changed then
				break
			end
		end
		return all
	end
	local function has(list: { string }, value: string): boolean
		return table.find(list, value) ~= nil
	end

	-- D17 canonical numbers live in Config, not in code.
	check(Config.BotFillSeconds == 10, "D17 bot fill 10 s")
	check(Config.CountdownSeconds == 3 and Config.PromptSeconds == 2, "D17 countdown 3 s, prompt 2 s")
	check(Config.ActDefaultSeconds == 10 and Config.ActMinSeconds == 8 and Config.ActMaxSeconds == 20, "D17 act 10 (8-20)")
	check(Config.RevealSeconds == 4 and Config.ScoreSeconds == 2 and Config.ResultsSeconds == 5, "D17 reveal 4, score 2, results 5")
	local worst = Config.BotFillSeconds + Config.CountdownSeconds + Config.PromptSeconds + Config.ActDefaultSeconds + Config.RevealSeconds
	check(worst == 29 and worst <= Config.FirstRevealMaxSeconds, "D17 worst-case sit-to-first-reveal is 29 s (<= 30)")

	-- WAITING: empty table has no timer; the first human starts the 10 s bot timer.
	local m = StateMachine.new(durations(), 3)
	check(m.phase == "WAITING" and m.endsAt == 0, "starts WAITING with no timer")
	local eff = settle(m, facts(0, 0, 0))
	check(#eff == 0 and m.endsAt == 0, "empty table stays idle")
	settle(m, facts(100, 1, 0))
	check(m.phase == "WAITING" and m.botDeadline == 110 and m.endsAt == 110, "first human: bot deadline in 10 s")
	eff = settle(m, facts(105, 1, 0))
	check(#eff == 0 and m.phase == "WAITING", "no bots before the deadline")
	eff = settle(m, facts(110, 1, 0))
	check(has(eff, "fillBots"), "bots fill at the deadline")
	settle(m, facts(110, 1, 1))
	check(m.phase == "COUNTDOWN" and m.endsAt == 113 and m.botDeadline == 0, "full table counts down 3 s")

	-- Instant bot for a brand-new player.
	local fresh = StateMachine.new(durations(), 3)
	eff = settle(fresh, facts(50, 1, 0, { instantBot = true }))
	check(has(eff, "fillBots") and fresh.botDeadline == 0, "new player: bots fill instantly")

	-- A human leaving during the countdown refills quickly (3 s) instead of restarting the wait.
	local leave = StateMachine.new(durations(), 3)
	settle(leave, facts(0, 2, 0))
	check(leave.phase == "COUNTDOWN", "two humans count down at once")
	settle(leave, facts(1, 1, 0))
	check(leave.phase == "WAITING" and leave.botDeadline == 1 + Config.RefillSeconds, "leave in countdown -> refill timer")
	eff = settle(leave, facts(2, 0, 0))
	check(leave.phase == "WAITING" and leave.endsAt == 0 and #eff == 0, "everyone gone -> idle")

	-- Full match: COUNTDOWN -> PROMPT -> ACT -> REVEAL -> SCORE x3 -> RESULTS.
	eff = settle(m, facts(113, 1, 1))
	check(has(eff, "startMatch") and has(eff, "startRound"), "countdown end starts match and round 1")
	check(m.phase == "PROMPT" and m.round == 1 and m.roundId == 1 and m.matchId == 1, "round 1 PROMPT")
	check(m.endsAt == 115, "PROMPT lasts 2 s")
	eff = settle(m, facts(115, 1, 1))
	check(has(eff, "openAct") and m.phase == "ACT" and m.endsAt == 125, "ACT 10 s")
	eff = settle(m, facts(118, 1, 1, { allActed = true }))
	check(has(eff, "lockPicks") and has(eff, "reveal") and m.phase == "REVEAL", "ACT ends early when all acted")
	check(m.endsAt == 122, "REVEAL is 4 s")
	eff = settle(m, facts(120, 1, 1, { allActed = true }))
	check(#eff == 0 and m.phase == "REVEAL", "REVEAL never ends early (unskippable)")
	eff = settle(m, facts(122, 1, 1))
	check(has(eff, "score") and m.phase == "SCORE" and m.endsAt == 124, "SCORE 2 s")
	eff = settle(m, facts(124, 1, 1))
	check(has(eff, "startRound") and m.round == 2 and m.roundId == 2, "round 2 with a new RoundId")
	-- Round 2: ACT times out (AFK) instead of everyone acting.
	settle(m, facts(126, 1, 1))
	eff = settle(m, facts(136, 1, 1))
	check(has(eff, "lockPicks") and m.phase == "REVEAL", "ACT timeout locks picks")
	settle(m, facts(140, 1, 1))
	settle(m, facts(142, 1, 1))
	check(m.round == 3 and m.roundId == 3, "round 3")
	settle(m, facts(144, 1, 1))
	settle(m, facts(144, 1, 1, { allActed = true }))
	settle(m, facts(148, 1, 1))
	eff = settle(m, facts(150, 1, 1))
	check(has(eff, "endMatch") and m.phase == "RESULTS" and m.endsAt == 155, "after round 3: RESULTS 5 s")
	-- Rematch window: everyone voting starts the next countdown early; bots stay.
	eff = settle(m, facts(151, 1, 1, { allReady = true }))
	check(has(eff, "playAgain") and not has(eff, "clearBots"), "rematch vote ends RESULTS early, bots stay")
	check(m.phase == "COUNTDOWN" and m.round == 0, "full table counts down again")
	settle(m, facts(154, 1, 1))
	check(m.matchId == 2 and m.roundId == 4, "match 2 starts; RoundId keeps increasing")

	-- Best-of-N decided early: SCORE goes straight to RESULTS.
	local bo = StateMachine.new(durations(), 3)
	settle(bo, facts(0, 2, 0))
	settle(bo, facts(3, 2, 0))
	settle(bo, facts(5, 2, 0))
	settle(bo, facts(6, 2, 0, { allActed = true }))
	settle(bo, facts(10, 2, 0))
	eff = settle(bo, facts(12, 2, 0, { matchDecided = true }))
	check(has(eff, "endMatch") and bo.phase == "RESULTS" and bo.round == 1, "decided best-of skips remaining rounds")

	-- Everyone leaves mid-match: abort, nobody is paid, bots cleared.
	local ab = StateMachine.new(durations(), 3)
	settle(ab, facts(0, 1, 1))
	settle(ab, facts(3, 1, 1))
	check(ab.phase == "PROMPT", "abort test reaches PROMPT")
	eff = settle(ab, facts(4, 0, 1))
	check(has(eff, "abortMatch") and has(eff, "clearBots") and ab.phase == "WAITING", "0 humans mid-match aborts")
	check(not has(eff, "endMatch"), "an aborted match never pays")

	-- RESULTS with nobody left.
	local rs = StateMachine.new(durations(), 1)
	settle(rs, facts(0, 1, 1))
	settle(rs, facts(3, 1, 1))
	settle(rs, facts(5, 1, 1))
	settle(rs, facts(5, 1, 1, { allActed = true }))
	settle(rs, facts(9, 1, 1))
	settle(rs, facts(11, 1, 1))
	check(rs.phase == "RESULTS", "1-round match reaches RESULTS")
	eff = settle(rs, facts(12, 0, 1))
	check(has(eff, "clearBots") and rs.phase == "WAITING", "RESULTS with no humans clears bots")

	-- Helpers.
	check(StateMachine.inMatch("ACT") and not StateMachine.inMatch("RESULTS"), "inMatch")
	check(StateMachine.joinable("RESULTS") and not StateMachine.joinable("REVEAL"), "joinable")

	-- Rng: deterministic, in range, every value reachable.
	local a, b = Rng.new(42), Rng.new(42)
	local same = true
	local seen: { [number]: boolean } = {}
	for _ = 1, 500 do
		local x, y = a.int(1, 6), b.int(1, 6)
		same = same and x == y
		seen[x] = true
		check(x >= 1 and x <= 6, "Rng.int in range")
	end
	check(same, "same seed, same sequence")
	check(#seen == 6, "Rng.int reaches every value")
	local r = Rng.new(7)
	for _ = 1, 200 do
		local n = r.number()
		check(n >= 0 and n < 1, "Rng.number in [0,1)")
	end
	check(Rng.new(0).int(1, 10) >= 1, "seed 0 is folded to a valid state")

	if #failures > 0 then
		error(`StateMachine.spec failed ({#failures}/{checks}):\n` .. table.concat(failures, "\n"))
	end
	return `StateMachine.spec passed ({checks} checks)`
end
