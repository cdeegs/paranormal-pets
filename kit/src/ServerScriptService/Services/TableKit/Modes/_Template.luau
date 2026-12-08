--!strict
-- Modes/_Template: copy this file to Modes/<YourModeId>.luau to make a new table game (see kit/TableKit.md,
-- "Add a new Mode in under an hour"). TableKitService skips modules whose name starts with "_", so this one never
-- runs live, but it is a complete, spec-tested mode: "Match Up", a coordination game for 2-4 seats.
--   Each round everyone secretly picks a color. You score 10 match points for every other seat that picked the
--   same color. The reveal flips every card at once ("Matched!" / "No match").
--
-- Checklist when you copy it:
--   1. Rename the file AND `id` (PascalCase, identical). Set the table's ModeId attribute (builder 40_tables LAYOUT).
--   2. Players: minPlayers/maxPlayers must cover the seat count of every table that runs this mode.
--   3. Input: "choice" (2-4 options, label <= 12 chars, a house variant each) or "number" (min/max/step/label).
--   4. Write resolve() PURE: read state.picks/state.data/state.points, return a RoundResult. No RNG, no mutation.
--   5. botAct is required and must always return input that act() accepts (ModeContract.spec checks 200 seeds).
--   6. Policy: match points only (startingPoints is minted per match); decisions decide winners; no casino words
--      (chips, slots, roulette, bet, wager, jackpot); headline <= 3 words, sentence case.
--   7. Add a <YourModeId>.spec.luau next to the others and add the mode to ModeContract.spec's list.
local Types = require(game:GetService("ReplicatedStorage").Shared.TableKit.Types)

type MatchState = Types.MatchState
type Input = Types.Input
type Rng = Types.Rng
type RoundResult = Types.RoundResult

local PER_MATCH = 10 -- match points per other seat that picked your color

local COLORS = { "Sky", "Sun", "Grape" }

type Data = { herd: string } -- what bots lean towards this round (public flavour, not a secret)

local Mode: Types.Mode = {
	id = "MatchUp",
	displayName = "Match Up",
	minPlayers = 2,
	maxPlayers = 4,
	rounds = 3,
	winRule = "bestOf", -- most round wins takes the match; ends early once decided
	phases = { ACT = 8 },
	startingPoints = 0,
	input = {
		kind = "choice",
		options = {
			{ id = "Sky", label = "Blue", variant = "Sky" },
			{ id = "Sun", label = "Gold", variant = "Sun" },
			{ id = "Grape", label = "Purple", variant = "Grape" },
		},
	},
	rules = { "Pick a color in secret", "Score for every match" },

	setup = function(_ctx: Types.SetupCtx): any
		return { herd = "Sky" } :: Data
	end,

	startRound = function(state: MatchState, rng: Rng): Types.RoundPrompt
		local data = state.data :: Data
		data.herd = rng.pick(COLORS) :: string
		return { text = `Round {state.round}: match the table`, detail = "Pick the color others pick", pot = PER_MATCH }
	end,

	act = function(state: MatchState, seat: number, input: Input): (boolean, string?)
		if seat < 1 or seat > state.seatCount then
			return false, "bad seat"
		end
		if input ~= "Sky" and input ~= "Sun" and input ~= "Grape" then
			return false, "unknown color"
		end
		state.picks[seat] = input
		return true, nil
	end,

	botAct = function(state: MatchState, _seat: number, rng: Rng): Input
		local data = state.data :: Data
		return if rng.chance(0.6) then data.herd else rng.pick(COLORS) :: string
	end,

	resolve = function(state: MatchState): RoundResult
		local n = state.seatCount
		local picks: { Input } = {}
		local labels: { string } = {}
		local awards: { number } = {}
		local spend: { number } = {}
		local winners: { number } = {}
		local nameOf = { Sky = "Blue", Sun = "Gold", Grape = "Purple" }
		for i = 1, n do
			local pick = tostring(state.picks[i])
			picks[i] = pick
			labels[i] = nameOf[pick] or pick
			spend[i] = 0
			local same = 0
			for j = 1, n do
				if j ~= i and tostring(state.picks[j]) == pick then
					same += 1
				end
			end
			awards[i] = same * PER_MATCH
			if same > 0 then
				table.insert(winners, i)
			end
		end
		return {
			round = state.round,
			awards = awards,
			spend = spend,
			picks = picks,
			labels = labels,
			headline = if #winners > 0 then "Matched!" else "No match",
			detail = `{#winners} of {n} matched`,
			winners = winners,
			clip = if #winners == n then "all-match" elseif #winners > 0 then "match" else "void",
		}
	end,

	payout = function(state: MatchState): { number }
		return table.clone(state.points)
	end,
}

return Mode
