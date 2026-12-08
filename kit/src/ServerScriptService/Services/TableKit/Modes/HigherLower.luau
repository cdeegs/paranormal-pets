--!strict
-- Modes/HigherLower: number trivia at a 2-4 seat table (Archetype - Word Trivia and Guessing Table Games; Table Duel
-- "Higher/lower number"). Each round shows a fact and a shown number: "Keys on a standard piano: higher or lower
-- than 64?" Everyone secretly picks Higher or Lower; the 4 s reveal slams the real number down.
--   Correct = 10 match points; the only correct seat at the table gets +5 more ("called it").
-- Knowledge decides, not dice: the house only picks which question comes up. The fact bank lives in this
-- server-only module, so answers never reach clients before the reveal.
local Types = require(game:GetService("ReplicatedStorage").Shared.TableKit.Types)

type MatchState = Types.MatchState
type Input = Types.Input
type Rng = Types.Rng
type RoundResult = Types.RoundResult

local CORRECT = 10
local ONLY_ONE_BONUS = 5
local BOT_SKILL = 0.65 -- chance a bot is right; Table Duel archetype targets ~40% bot win rate vs new players

-- Well-known, verifiable integer facts (re-check any new entry against a reliable source before shipping).
-- Swap or extend per concept (themed packs: animals, space, sports). No free text, so nothing to filter.
type Fact = { q: string, a: number }
local FACTS: { Fact } = {
	{ q = "Bones in an adult human body", a = 206 },
	{ q = "Legs on a spider", a = 8 },
	{ q = "Keys on a standard piano", a = 88 },
	{ q = "Days in a leap year", a = 366 },
	{ q = "Minutes in a day", a = 1440 },
	{ q = "Hearts in an octopus", a = 3 },
	{ q = "Players per team on a soccer field", a = 11 },
	{ q = "Planets in our solar system", a = 8 },
	{ q = "Squares on a chessboard", a = 64 },
	{ q = "Strings on a standard guitar", a = 6 },
	{ q = "Degrees in a right angle", a = 90 },
	{ q = "Teeth in a full adult set", a = 32 },
	{ q = "Hours in a week", a = 168 },
	{ q = "Seconds in an hour", a = 3600 },
	{ q = "Weeks in a year", a = 52 },
	{ q = "Letters in the English alphabet", a = 26 },
	{ q = "States in the USA", a = 50 },
	{ q = "Degrees in a circle", a = 360 },
	{ q = "Water's boiling point at sea level (C)", a = 100 },
	{ q = "Holes on a standard golf course", a = 18 },
	{ q = "Players per team on a basketball court", a = 5 },
	{ q = "Continents on Earth", a = 7 },
	{ q = "Sides on a stop sign", a = 8 },
	{ q = "Legs on an insect", a = 6 },
	{ q = "Years in a century", a = 100 },
	{ q = "Months with 31 days", a = 7 },
	{ q = "Zeros in one million", a = 6 },
}

-- The shown number is the answer scaled by one of these, never equal to it.
local FACTORS = { 0.5, 0.75, 1.25, 1.5, 2 }

type Data = { answer: number, shown: number, used: { [number]: boolean } }

local function dataOf(state: MatchState): Data
	return state.data :: Data
end

local function correctPick(data: Data): string
	return if data.answer > data.shown then "Higher" else "Lower"
end

-- Exposed for specs: the shown number for an answer and a factor (never equal to the answer, never below 1).
local function shownFor(answer: number, factor: number): number
	local shown = math.floor(answer * factor + 0.5)
	if shown == answer then
		shown = if factor > 1 then answer + 1 else answer - 1
	end
	if shown < 1 then
		shown = answer + 1
	end
	return shown
end

local Mode: Types.Mode = {
	id = "HigherLower",
	displayName = "Higher or Lower",
	minPlayers = 2,
	maxPlayers = 4,
	rounds = 5,
	winRule = "points",
	phases = { ACT = 10 },
	startingPoints = 0,
	input = {
		kind = "choice",
		options = {
			{ id = "Higher", label = "Higher", variant = "Sky" },
			{ id = "Lower", label = "Lower", variant = "Sun" },
		},
	},
	rules = { "Guess the real number", "Higher or lower than shown?", "Only one right: +5 bonus" },
	extras = { facts = FACTS, shownFor = shownFor },

	setup = function(_ctx: Types.SetupCtx): any
		return { answer = 0, shown = 0, used = {} } :: Data
	end,

	startRound = function(state: MatchState, rng: Rng): Types.RoundPrompt
		local data = dataOf(state)
		local index = rng.int(1, #FACTS)
		for _ = 1, #FACTS do
			if not data.used[index] then
				break
			end
			index = index % #FACTS + 1
		end
		data.used[index] = true
		local fact = FACTS[index]
		data.answer = fact.a
		data.shown = shownFor(fact.a, rng.pick(FACTORS) :: number)
		return { text = fact.q, detail = `Higher or lower than {data.shown}?`, pot = CORRECT }
	end,

	act = function(state: MatchState, seat: number, input: Input): (boolean, string?)
		if seat < 1 or seat > state.seatCount then
			return false, "bad seat"
		end
		if input ~= "Higher" and input ~= "Lower" then
			return false, "unknown choice"
		end
		state.picks[seat] = input
		return true, nil
	end,

	botAct = function(state: MatchState, _seat: number, rng: Rng): Input
		local right = correctPick(dataOf(state))
		if rng.chance(BOT_SKILL) then
			return right
		end
		return if right == "Higher" then "Lower" else "Higher"
	end,

	resolve = function(state: MatchState): RoundResult
		local data = dataOf(state)
		local right = correctPick(data)
		local n = state.seatCount
		local awards: { number } = {}
		local picks: { Input } = {}
		local labels: { string } = {}
		local spend: { number } = {}
		local winners: { number } = {}
		for i = 1, n do
			local pick = tostring(state.picks[i])
			picks[i] = pick
			labels[i] = pick
			spend[i] = 0
			awards[i] = if pick == right then CORRECT else 0
			if pick == right then
				table.insert(winners, i)
			end
		end
		if #winners == 1 then
			awards[winners[1]] += ONLY_ONE_BONUS
		end
		return {
			round = state.round,
			awards = awards,
			spend = spend,
			picks = picks,
			labels = labels,
			headline = if right == "Higher" then "It's higher!" else "It's lower!",
			detail = if #winners == 1 then `The answer: {data.answer}. Called it!` else `The answer: {data.answer}`,
			winners = winners,
			clip = if #winners > 0 then "correct" else "void",
		}
	end,

	payout = function(state: MatchState): { number }
		return table.clone(state.points)
	end,
}

return Mode
