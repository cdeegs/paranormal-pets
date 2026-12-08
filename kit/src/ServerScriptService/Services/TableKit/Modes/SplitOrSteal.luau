--!strict
-- Modes/SplitOrSteal: the prisoner's dilemma at a 2-seat table (Archetype - Table Money Games, "Split or Steal").
-- Each round the house mints a prize of 10, 20, then 30 match points. Both players secretly pick Split or Steal and
-- the 4 s reveal flips both cards:
--   Split + Split -> each takes half · Steal + Split -> the stealer takes it all · Steal + Steal -> nobody gets any.
-- Steal weakly dominates, so the drama comes from the growing prize (round 3 is the betrayal round) and from memory:
-- bots play tit-for-tat with 20% noise, so trust pays and betrayal gets punished next round.
-- Policy: the prize is house-minted match points, decided by the two players' choices; nobody stakes saved Cash.
local Types = require(game:GetService("ReplicatedStorage").Shared.TableKit.Types)

type MatchState = Types.MatchState
type Input = Types.Input
type Rng = Types.Rng
type RoundResult = Types.RoundResult

local BASE_PRIZE = 10 -- match points; round r is worth BASE_PRIZE * r (Archetype default: x1 / x2 / x3)
local BOT_NOISE = 0.2 -- Archetype: tit-for-tat with 20% noise

type Data = { prize: number }

local function dataOf(state: MatchState): Data
	return state.data :: Data
end

local function other(seat: number): number
	return if seat == 1 then 2 else 1
end

local Mode: Types.Mode = {
	id = "SplitOrSteal",
	displayName = "Split or Steal",
	minPlayers = 2,
	maxPlayers = 2,
	rounds = 3,
	winRule = "points",
	phases = { ACT = 10 },
	startingPoints = 0,
	input = {
		kind = "choice",
		options = {
			{ id = "Split", label = "Split", variant = "Buy" },
			{ id = "Steal", label = "Steal", variant = "Berry" },
		},
	},
	rules = { "Both split: share the prize", "Steal from a splitter: take all", "Both steal: nobody wins" },

	setup = function(_ctx: Types.SetupCtx): any
		return { prize = 0 } :: Data
	end,

	startRound = function(state: MatchState, _rng: Rng): Types.RoundPrompt
		local prize = BASE_PRIZE * state.round
		dataOf(state).prize = prize
		return { text = `Round prize: {prize} points`, detail = "Split or steal?", pot = prize }
	end,

	act = function(state: MatchState, seat: number, input: Input): (boolean, string?)
		if seat ~= 1 and seat ~= 2 then
			return false, "bad seat"
		end
		if input ~= "Split" and input ~= "Steal" then
			return false, "unknown choice"
		end
		state.picks[seat] = input
		return true, nil
	end,

	botAct = function(state: MatchState, seat: number, rng: Rng): Input
		-- Tit-for-tat: copy what the other seat did in the last Split or Steal round (rotation-safe).
		local copy = "Split" -- open with trust
		for i = #state.history, 1, -1 do
			local past = state.history[i]
			if past.mode == nil or past.mode == "SplitOrSteal" then
				copy = tostring(past.picks[other(seat)])
				break
			end
		end
		if rng.chance(BOT_NOISE) then
			return if copy == "Split" then "Steal" else "Split"
		end
		return copy
	end,

	resolve = function(state: MatchState): RoundResult
		local prize = dataOf(state).prize
		local a = tostring(state.picks[1])
		local b = tostring(state.picks[2])
		local awards = { 0, 0 }
		local winners: { number } = {}
		local headline, detail, clip
		if a == "Split" and b == "Split" then
			local half = math.floor(prize / 2)
			awards = { half, half }
			winners = { 1, 2 }
			headline, detail, clip = "SPLIT!", `Both take {half}`, "split"
		elseif a == "Steal" and b == "Steal" then
			headline, detail, clip = "Nobody wins", "Both tried to steal", "void"
		else
			local thief = if a == "Steal" then 1 else 2
			awards[thief] = prize
			winners = { thief }
			headline, detail, clip = "STOLEN!", `The thief takes {prize}`, "steal"
		end
		return {
			round = state.round,
			awards = awards,
			spend = { 0, 0 },
			picks = { a, b },
			labels = { a, b },
			headline = headline,
			detail = detail,
			winners = winners,
			clip = clip,
		}
	end,

	payout = function(state: MatchState): { number }
		return table.clone(state.points)
	end,
}

return Mode
