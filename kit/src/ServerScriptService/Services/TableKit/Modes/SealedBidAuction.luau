--!strict
-- Modes/SealedBidAuction: a sealed-bid budget draft for 2-4 seats (Archetype - Table Money Games, "Sealed-bid budget
-- draft"). Every seat gets 20 house-minted match points as a budget. Each of 5 rounds puts a mystery lot on the table
-- with its tier and value range ("Rare lot, worth 3-7"). The exact value was fixed by the house when the lot was
-- rolled, before anyone bid, and stays server-only until the reveal. Everyone secretly bids 0..their points:
--   highest bid wins the lot, pays the bid and gains the lot's value; a tie at the top voids the lot (no coin flip);
--   losers pay nothing. Final score = points left + value won, so bidding below a lot's worth wins the match.
-- Policy: budgets are match points minted for this match and destroyed after it; saved Cash is never bid.
local Types = require(game:GetService("ReplicatedStorage").Shared.TableKit.Types)

type MatchState = Types.MatchState
type Input = Types.Input
type Rng = Types.Rng
type RoundResult = Types.RoundResult

local BUDGET = 20 -- Archetype: "$20 budget" wave (Choose the Stronger Animal, Draft Wars), as match points
local BOT_LOW, BOT_HIGH = 0.6, 1.2 -- Archetype bot policy: bid expected value x random(0.6-1.2), capped by budget

-- Tier weights (percent) and value ranges. Archetype defaults, speculative: tune with analytics.
type Tier = { name: string, weight: number, min: number, max: number }
local TIERS: { Tier } = {
	{ name = "Common", weight = 50, min = 1, max = 4 },
	{ name = "Rare", weight = 35, min = 3, max = 7 },
	{ name = "Epic", weight = 15, min = 6, max = 10 },
}

-- The prize set: swap this list (and the lot models) per daily concept. Names are shown to players.
local PRIZE_SET = {
	"Rusty Robot",
	"Golden Egg",
	"Comfy Sock",
	"Space Rock",
	"Toy Rocket",
	"Mystery Snack",
	"Pirate Map",
	"Dino Tooth",
	"Disco Ball",
	"Tiny Crown",
}

type Lot = { name: string, tier: Tier, value: number }
type Data = { lot: Lot?, used: { [string]: boolean } }

local function dataOf(state: MatchState): Data
	return state.data :: Data
end

local function rollTier(rng: Rng): Tier
	local roll = rng.int(1, 100)
	local acc = 0
	for _, tier in TIERS do
		acc += tier.weight
		if roll <= acc then
			return tier
		end
	end
	return TIERS[#TIERS]
end

local Mode: Types.Mode = {
	id = "SealedBidAuction",
	displayName = "Sealed Bid Auction",
	minPlayers = 2,
	maxPlayers = 4,
	rounds = 5,
	winRule = "points",
	phases = { ACT = 12 }, -- round 1 is capped to 11 s by the kit (first reveal <= 30 s)
	startingPoints = BUDGET,
	input = { kind = "number", min = 0, max = 200, step = 1, label = "Your bid" },
	rules = { "Everyone bids in secret", "Highest bid wins the lot", "Pay less than it's worth" },
	extras = { prizeSet = PRIZE_SET, tiers = TIERS },

	setup = function(_ctx: Types.SetupCtx): any
		return { lot = nil, used = {} } :: Data
	end,

	startRound = function(state: MatchState, rng: Rng): Types.RoundPrompt
		local data = dataOf(state)
		local tier = rollTier(rng)
		local name = rng.pick(PRIZE_SET) :: string
		for _ = 1, #PRIZE_SET do
			if not data.used[name] then
				break
			end
			name = rng.pick(PRIZE_SET) :: string
		end
		data.used[name] = true
		-- The house fixes the value now, before any bid; it is never re-rolled based on who wins.
		data.lot = { name = name, tier = tier, value = rng.int(tier.min, tier.max) }
		return { text = name, detail = `{tier.name} lot, worth {tier.min}-{tier.max}`, pot = 0 }
	end,

	act = function(state: MatchState, seat: number, input: Input): (boolean, string?)
		if type(input) ~= "number" then
			return false, "bid must be a number"
		end
		if input ~= input or input < 0 or math.floor(input) ~= input then
			return false, "bid must be a whole number >= 0"
		end
		if input > (state.points[seat] or 0) then
			return false, "bid above your points"
		end
		state.picks[seat] = input
		return true, nil
	end,

	botAct = function(state: MatchState, seat: number, rng: Rng): Input
		local lot = dataOf(state).lot :: Lot
		-- Bots only use the public range, never the hidden value.
		local expected = (lot.tier.min + lot.tier.max) / 2
		local bid = math.floor(expected * rng.range(BOT_LOW, BOT_HIGH))
		return math.clamp(bid, 0, state.points[seat] or 0)
	end,

	resolve = function(state: MatchState): RoundResult
		local lot = dataOf(state).lot :: Lot
		local n = state.seatCount
		local top = -1
		local topSeats: { number } = {}
		local picks: { Input } = {}
		local labels: { string } = {}
		local awards: { number } = {}
		local spend: { number } = {}
		for i = 1, n do
			local bid = state.picks[i] :: number
			picks[i] = bid
			labels[i] = tostring(bid)
			awards[i] = 0
			spend[i] = 0
			if bid > top then
				top = bid
				topSeats = { i }
			elseif bid == top then
				table.insert(topSeats, i)
			end
		end
		local headline, detail, clip
		local winners: { number } = {}
		if top <= 0 then
			headline, detail, clip = "No bids", `It was worth {lot.value}`, "void"
		elseif #topSeats > 1 then
			headline, detail, clip = "Tie, no sale", `Tied at {top}. It was worth {lot.value}`, "void"
		else
			local w = topSeats[1]
			spend[w] = top
			awards[w] = lot.value
			winners = { w }
			headline, detail, clip = "SOLD!", `Sold for {top}. Worth {lot.value}`, "sold"
		end
		return {
			round = state.round,
			awards = awards,
			spend = spend,
			picks = picks,
			labels = labels,
			headline = headline,
			detail = detail,
			winners = winners,
			clip = clip,
		}
	end,

	payout = function(state: MatchState): { number }
		return table.clone(state.points) -- points left + values won (the ledger already holds both)
	end,
}

return Mode
