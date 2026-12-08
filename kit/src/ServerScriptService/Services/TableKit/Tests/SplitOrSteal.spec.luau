--!strict
-- SplitOrSteal spec: payoff matrix, prize escalation, tit-for-tat bot. require(...Tests["SplitOrSteal.spec"])()
local Types = require(game:GetService("ReplicatedStorage").Shared.TableKit.Types)
local Rng = require(game:GetService("ReplicatedStorage").Shared.TableKit.Rng)
local Mode = require(script.Parent.Parent.Modes.SplitOrSteal)

type MatchState = Types.MatchState

local function newState(round: number): MatchState
	local rng = Rng.new(1)
	local state: MatchState = {
		seatCount = 2,
		round = round,
		rounds = 3,
		mode = "SplitOrSteal",
		points = { 0, 0 },
		roundWins = { 0, 0 },
		picks = {},
		data = nil,
		history = {},
	}
	state.data = Mode.setup({ seatCount = 2, isBot = { false, true }, rng = rng })
	Mode.startRound(state, rng)
	return state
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

	-- Prize escalates 10 / 20 / 30 and is shown in the pot.
	for round = 1, 3 do
		local rng = Rng.new(round)
		local state = newState(round)
		local prompt = Mode.startRound(state, rng)
		check(prompt.pot == 10 * round, `round {round} prize is {10 * round}`)
	end

	-- The matrix at round 2 (prize 20).
	local cases = {
		{ a = "Split", b = "Split", awards = { 10, 10 }, headline = "SPLIT!", winners = 2, clip = "split" },
		{ a = "Steal", b = "Split", awards = { 20, 0 }, headline = "STOLEN!", winners = 1, clip = "steal" },
		{ a = "Split", b = "Steal", awards = { 0, 20 }, headline = "STOLEN!", winners = 1, clip = "steal" },
		{ a = "Steal", b = "Steal", awards = { 0, 0 }, headline = "Nobody wins", winners = 0, clip = "void" },
	}
	for _, c in cases do
		local state = newState(2)
		check((Mode.act(state, 1, c.a)), "act seat 1")
		check((Mode.act(state, 2, c.b)), "act seat 2")
		local r = Mode.resolve(state)
		check(r.awards[1] == c.awards[1] and r.awards[2] == c.awards[2], `{c.a}/{c.b} awards {r.awards[1]}/{r.awards[2]}`)
		check(r.spend[1] == 0 and r.spend[2] == 0, `{c.a}/{c.b} nobody spends`)
		check(r.headline == c.headline and r.clip == c.clip, `{c.a}/{c.b} headline {r.headline}`)
		check(#r.winners == c.winners, `{c.a}/{c.b} winners`)
		check(r.labels[1] == c.a and r.labels[2] == c.b, `{c.a}/{c.b} card labels`)
	end

	-- Invalid input.
	local state = newState(1)
	check(not (Mode.act(state, 1, "Maybe")), "rejects unknown choice")
	check(not (Mode.act(state, 3, "Split")), "rejects seat 3")
	check(not (Mode.act(state, 1, 1)), "rejects a number")

	-- Tit-for-tat: with no history the bot mostly splits; after a steal it mostly steals back.
	local splits, revenge = 0, 0
	for seed = 1, 400 do
		local rng = Rng.new(seed)
		local s = newState(1)
		if Mode.botAct(s, 2, rng) == "Split" then
			splits += 1
		end
		local s2 = newState(2)
		table.insert(s2.history, {
			round = 1,
			awards = { 10, 0 },
			spend = { 0, 0 },
			picks = { "Steal", "Split" },
			labels = { "Steal", "Split" },
			headline = "STOLEN!",
			detail = "",
			winners = { 1 },
			clip = "steal",
			mode = "SplitOrSteal",
		})
		if Mode.botAct(s2, 2, rng) == "Steal" then
			revenge += 1
		end
	end
	check(splits > 280 and splits < 360, `bot opens with trust ~80% (got {splits}/400)`)
	check(revenge > 280 and revenge < 360, `bot copies a steal ~80% (got {revenge}/400)`)

	-- Rotation safety: other modes' rounds in history are ignored.
	local s3 = newState(2)
	table.insert(s3.history, {
		round = 1,
		awards = { 0, 0 },
		spend = { 0, 0 },
		picks = { "Higher", "Lower" },
		labels = { "Higher", "Lower" },
		headline = "It's higher!",
		detail = "",
		winners = {},
		clip = "void",
		mode = "HigherLower",
	})
	local okCount = 0
	for seed = 1, 50 do
		local input = Mode.botAct(s3, 2, Rng.new(seed))
		if input == "Split" or input == "Steal" then
			okCount += 1
		end
	end
	check(okCount == 50, "botAct ignores other modes' history")

	if #failures > 0 then
		error(`SplitOrSteal.spec failed ({#failures}/{checks}):\n` .. table.concat(failures, "\n"))
	end
	return `SplitOrSteal.spec passed ({checks} checks)`
end
