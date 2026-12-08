--!strict
-- HigherLower spec: shown number never equals the answer, scoring + "only one right" bonus, no repeated facts.
local Types = require(game:GetService("ReplicatedStorage").Shared.TableKit.Types)
local Rng = require(game:GetService("ReplicatedStorage").Shared.TableKit.Rng)
local Mode = require(script.Parent.Parent.Modes.HigherLower)

type MatchState = Types.MatchState

local function newState(seats: number, seed: number): MatchState
	local rng = Rng.new(seed)
	local state: MatchState = {
		seatCount = seats,
		round = 1,
		rounds = Mode.rounds,
		mode = Mode.id,
		points = table.create(seats, 0),
		roundWins = table.create(seats, 0),
		picks = {},
		data = nil,
		history = {},
	}
	state.data = Mode.setup({ seatCount = seats, isBot = table.create(seats, false), rng = rng })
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

	-- The fact bank: positive whole answers, short questions, no duplicates.
	local seenQ: { [string]: boolean } = {}
	local extras = Mode.extras :: { [string]: any }
	local facts = extras.facts :: { { q: string, a: number } }
	local shownFor = extras.shownFor :: (number, number) -> number
	for _, fact in facts do
		check(fact.a >= 1 and math.floor(fact.a) == fact.a, `"{fact.q}" answer is a positive whole number`)
		check(not seenQ[fact.q], `duplicate fact "{fact.q}"`)
		check(#fact.q <= 48, `"{fact.q}" fits the prompt card (<= 48 chars)`)
		seenQ[fact.q] = true
		for _, factor in { 0.5, 0.75, 1.25, 1.5, 2 } do
			local shown = shownFor(fact.a, factor)
			check(shown ~= fact.a and shown >= 1, `shown {shown} for {fact.a} x{factor}`)
		end
	end
	check(#facts >= Mode.rounds * 4, "enough facts for several matches without repeats")

	-- Scoring: correct = 10; the only correct seat gets +5.
	local s = newState(3, 11)
	local right = if s.data.answer > s.data.shown then "Higher" else "Lower"
	local wrong = if right == "Higher" then "Lower" else "Higher"
	Mode.act(s, 1, right)
	Mode.act(s, 2, wrong)
	Mode.act(s, 3, wrong)
	local r = Mode.resolve(s)
	check(r.awards[1] == 15 and r.awards[2] == 0 and r.awards[3] == 0, "only one right: 10 + 5")
	check(#r.winners == 1 and r.winners[1] == 1, "winner is seat 1")
	check(r.headline == (if right == "Higher" then "It's higher!" else "It's lower!"), "headline names the direction")
	check(string.find(r.detail, tostring(s.data.answer), 1, true) ~= nil, "detail reveals the answer")

	local s2 = newState(3, 12)
	local right2 = if s2.data.answer > s2.data.shown then "Higher" else "Lower"
	Mode.act(s2, 1, right2)
	Mode.act(s2, 2, right2)
	Mode.act(s2, 3, if right2 == "Higher" then "Lower" else "Higher")
	local r2 = Mode.resolve(s2)
	check(r2.awards[1] == 10 and r2.awards[2] == 10 and r2.awards[3] == 0, "two right: 10 each, no bonus")

	local s3 = newState(2, 13)
	local wrong3 = if s3.data.answer > s3.data.shown then "Lower" else "Higher"
	Mode.act(s3, 1, wrong3)
	Mode.act(s3, 2, wrong3)
	local r3 = Mode.resolve(s3)
	check(r3.awards[1] == 0 and r3.awards[2] == 0 and r3.clip == "void", "nobody right: nobody scores")

	-- The prompt never contains the answer; 5 rounds never repeat a fact.
	for seed = 1, 100 do
		local rng = Rng.new(seed)
		local m = newState(2, seed)
		local asked: { [string]: boolean } = {}
		for round = 1, Mode.rounds do
			m.round = round
			local prompt = Mode.startRound(m, rng)
			check(not asked[prompt.text], `seed {seed}: fact repeated in one match`)
			asked[prompt.text] = true
			check(string.find(prompt.detail, `%f[%d]{m.data.answer}%f[%D]`) == nil, `seed {seed}: prompt leaks the answer`)
		end
	end

	-- Bot skill is around 65%.
	local correct = 0
	for seed = 1, 1000 do
		local m = newState(2, seed)
		local want = if m.data.answer > m.data.shown then "Higher" else "Lower"
		if Mode.botAct(m, 2, Rng.new(seed * 31)) == want then
			correct += 1
		end
	end
	check(correct > 590 and correct < 710, `bot right ~65% (got {correct}/1000)`)

	if #failures > 0 then
		error(`HigherLower.spec failed ({#failures}/{checks}):\n` .. table.concat(failures, "\n"))
	end
	return `HigherLower.spec passed ({checks} checks)`
end
