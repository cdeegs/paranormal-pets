--!strict
-- SealedBidAuction spec: highest bid wins and pays, ties void, budgets enforced, bots use only the public range.
local Types = require(game:GetService("ReplicatedStorage").Shared.TableKit.Types)
local Rng = require(game:GetService("ReplicatedStorage").Shared.TableKit.Rng)
local Mode = require(script.Parent.Parent.Modes.SealedBidAuction)

type MatchState = Types.MatchState

local function newState(seats: number, seed: number): (MatchState, Types.RoundPrompt)
	local rng = Rng.new(seed)
	local points: { number } = {}
	local wins: { number } = {}
	for i = 1, seats do
		points[i] = Mode.startingPoints
		wins[i] = 0
	end
	local state: MatchState = {
		seatCount = seats,
		round = 1,
		rounds = Mode.rounds,
		mode = Mode.id,
		points = points,
		roundWins = wins,
		picks = {},
		data = nil,
		history = {},
	}
	state.data = Mode.setup({ seatCount = seats, isBot = table.create(seats, false), rng = rng })
	local prompt = Mode.startRound(state, rng)
	return state, prompt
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

	check(Mode.startingPoints == 20, "budget of 20 match points per seat")
	local state, prompt = newState(3, 5)
	local lot = state.data.lot
	check(prompt.detail == `{lot.tier.name} lot, worth {lot.tier.min}-{lot.tier.max}`, "prompt shows tier and range only")
	check(lot.value >= lot.tier.min and lot.value <= lot.tier.max, "hidden value inside the public range")

	-- Highest bid wins, pays its bid, gains the value; losers pay nothing.
	check((Mode.act(state, 1, 5)), "bid 5")
	check((Mode.act(state, 2, 9)), "bid 9")
	check((Mode.act(state, 3, 0)), "bid 0")
	local r = Mode.resolve(state)
	check(r.spend[2] == 9 and r.awards[2] == lot.value, "seat 2 pays 9 and gains the lot value")
	check(r.spend[1] == 0 and r.spend[3] == 0 and r.awards[1] == 0 and r.awards[3] == 0, "losers pay nothing")
	check(r.headline == "SOLD!" and #r.winners == 1 and r.winners[1] == 2, "SOLD! to seat 2")
	check(r.labels[1] == "5" and r.labels[2] == "9" and r.labels[3] == "0", "cards show the bids")

	-- A tie at the top voids the lot: no coin flip.
	local tie = newState(3, 6)
	Mode.act(tie, 1, 7)
	Mode.act(tie, 2, 7)
	Mode.act(tie, 3, 3)
	local rt = Mode.resolve(tie)
	check(rt.headline == "Tie, no sale" and #rt.winners == 0, "tie voids the lot")
	check(rt.spend[1] == 0 and rt.spend[2] == 0 and rt.awards[1] == 0 and rt.awards[2] == 0, "a void lot costs nothing")

	-- Nobody bids.
	local none = newState(2, 7)
	Mode.act(none, 1, 0)
	Mode.act(none, 2, 0)
	check(Mode.resolve(none).headline == "No bids", "all zero -> no bids")

	-- Budget enforcement.
	local b = newState(2, 8)
	check(not (Mode.act(b, 1, 21)), "cannot bid above your points")
	check(not (Mode.act(b, 1, -1)), "no negative bids")
	check(not (Mode.act(b, 1, 2.5)), "whole numbers only")
	check(not (Mode.act(b, 1, 0 / 0)), "NaN rejected")
	check(not (Mode.act(b, 1, "10")), "strings rejected")
	b.points[1] = 4
	check(not (Mode.act(b, 1, 5)), "budget shrinks after spending")
	check((Mode.act(b, 1, 4)), "bid exactly your points")

	-- Bots: never above their points, and they only use the public range (same RNG -> same bid, any hidden value).
	for seed = 1, 300 do
		local s = newState(4, seed)
		s.points[3] = seed % 6
		local bid = Mode.botAct(s, 3, Rng.new(seed)) :: number
		check(bid >= 0 and bid <= s.points[3], "bot bid within its points")
		local s2 = newState(4, seed)
		s2.points[3] = s.points[3]
		local lot2 = s2.data.lot :: { value: number, tier: { min: number, max: number } }
		lot2.value = if lot2.value == lot2.tier.min then lot2.tier.max else lot2.tier.min
		check(Mode.botAct(s2, 3, Rng.new(seed)) == bid, "bot bid does not depend on the hidden value")
	end

	-- A whole 5-lot match with the kit's ledger rules: spend never exceeds points, final = ledger.
	local rng = Rng.new(2026)
	local m = newState(4, 2026)
	for round = 1, Mode.rounds do
		if round > 1 then
			m.round = round
			m.picks = {}
			Mode.startRound(m, rng)
		end
		for seat = 1, 4 do
			check((Mode.act(m, seat, Mode.botAct(m, seat, rng))), "bot bid accepted")
		end
		local res = Mode.resolve(m)
		for i = 1, 4 do
			check(res.spend[i] <= m.points[i], "spend within ledger")
			m.points[i] = m.points[i] - res.spend[i] + res.awards[i]
			check(m.points[i] >= 0, "ledger never negative")
		end
		table.insert(m.history, res)
	end
	local final = Mode.payout(m)
	check(final[1] == m.points[1] and final[4] == m.points[4], "payout = points left + value won")
	check(#m.history == 5, "5 lots per match")

	if #failures > 0 then
		error(`SealedBidAuction.spec failed ({#failures}/{checks}):\n` .. table.concat(failures, "\n"))
	end
	return `SealedBidAuction.spec passed ({checks} checks)`
end
