--!strict
-- TableKit/ModeCheck: the canonical round-module contract as a reusable checker, so every Mode (the kit's own in
-- Tests/ModeContract.spec, and every game's Modes/<Id>.luau in its own spec) is held to the same rules in one line:
--     local failures, checks = ModeCheck.contract({ MyMode }, 200)
--   * MatchCore.validateMode passes (players, ACT 8-20, rules <= 6 words, labels, variants)
--   * D17: a lone player's worst case (bot fill, countdown, prompt, capped round-1 ACT, reveal) fits in 30 s, both
--     as arithmetic and in a simulated MatchCore table with an AFK player (ModeCheck.firstRevealEnd)
--   * over N seeds x every seat count: botAct is always accepted by act; resolve is PURE (same result twice, state
--     untouched); arrays dense; awards >= 0; spend within the ledger; headline <= 3 words, ALL CAPS only <= 2 words
--     (D12); payout >= 0; the ledger never goes negative
--   * no casino words anywhere a player can read (D21, Bible 41b-i); invalid input is rejected
-- Pure: no Instances, no services. Test helper only (no game code requires it).
local Types = require(script.Parent.Types)
local MatchCore = require(script.Parent.MatchCore)
local Config = require(script.Parent.Config)
local Rng = require(script.Parent.Rng)

type Mode = Types.Mode
type MatchState = Types.MatchState
type Input = Types.Input

local ModeCheck = {}

-- The words checked below (D21, Bible 41b-i). The list itself is the one place they may appear:
-- audit:ignore policy-casino-words
ModeCheck.BANNED = { "chip", "chips", "slot", "slots", "roulette", "bet", "bets", "betting", "wager", "jackpot", "casino", "gamble", "gambling", "poker", "blackjack" }

-- Deterministic snapshot of any value (sorted keys) to prove resolve() does not mutate its input.
local function snapshot(value: any): string
	if type(value) ~= "table" then
		return tostring(value)
	end
	local keys = {}
	for k in value do
		table.insert(keys, k)
	end
	table.sort(keys, function(a: any, b: any): boolean
		return tostring(a) < tostring(b)
	end)
	local parts = {}
	for _, k in keys do
		table.insert(parts, tostring(k) .. "=" .. snapshot(value[k]))
	end
	return "{" .. table.concat(parts, ",") .. "}"
end
ModeCheck.snapshot = snapshot

-- True when `text` contains a banned casino word (whole words, any case).
function ModeCheck.casinoWord(text: string): string?
	local lower = string.lower(text)
	for _, word in ModeCheck.BANNED do
		if string.find(lower, "%f[%a]" .. word .. "%f[%A]") ~= nil then
			return word
		end
	end
	return nil
end

-- A lone AFK player sits at an empty table (bots fill after 10 s): when does the first reveal END? (D17: <= 30 s)
function ModeCheck.firstRevealEnd(mode: Mode, seats: number): number?
	local cfg: MatchCore.CoreConfig = Config :: any
	local t = MatchCore.new("Check", MatchCore.format({ mode }, cfg, nil), seats, cfg, 7)
	MatchCore.sit(t, 1, 201, "Afk")
	for k = 0, 600 do
		local now = k / 10
		for _, e in MatchCore.tick(t, now) do
			if e.kind == "reveal" then
				return now + Config.RevealSeconds
			end
		end
	end
	return nil
end

-- Runs the whole contract over `modes`. Returns (failures (first 40), checks).
function ModeCheck.contract(modes: { Mode }, seeds: number?): ({ string }, number)
	local failures: { string } = {}
	local checks = 0
	local runs = seeds or 200
	local function check(ok: boolean, label: string)
		checks += 1
		if not ok and #failures < 40 then
			table.insert(failures, label)
		end
	end
	local function clean(text: string, where: string)
		local word = ModeCheck.casinoWord(text)
		check(word == nil, `{where}: banned table word "{word or ""}" in "{text}"`)
	end
	local function headlineOk(mode: Mode, headline: string)
		local words = #string.split(headline, " ")
		check(words >= 1 and words <= 3, `{mode.id}: headline "{headline}" must be 1-3 words`)
		check(words <= 2 or headline ~= string.upper(headline), `{mode.id}: ALL CAPS headline > 2 words (D12)`)
	end

	for _, mode in modes do
		local problems = MatchCore.validateMode(mode, Config)
		check(#problems == 0, `validateMode: {table.concat(problems, "; ")}`)
		check(type(mode.botAct) == "function", `{mode.id}: botAct is required`)
		clean(mode.displayName, mode.id .. ".displayName")
		for _, line in mode.rules do
			clean(line, mode.id .. ".rules")
		end
		local options: { Types.ChoiceOption } = mode.input.options or {}
		for _, option in options do
			clean(option.label, mode.id .. ".label")
		end
		if mode.input.label then
			clean(mode.input.label, mode.id .. ".input.label")
		end
		-- D17: a lone player's worst case (bot fill, countdown, prompt, capped round-1 ACT, reveal) fits in 30 s.
		local firstAct = math.min(mode.phases.ACT, MatchCore.firstActCap(Config))
		local worst = Config.BotFillSeconds + Config.CountdownSeconds + Config.PromptSeconds + firstAct + Config.RevealSeconds
		check(worst <= Config.FirstRevealMaxSeconds, `{mode.id}: worst-case first reveal {worst} s > 30 s`)
		local simulated = ModeCheck.firstRevealEnd(mode, mode.minPlayers)
		check(simulated ~= nil and simulated <= Config.FirstRevealMaxSeconds,
			`{mode.id}: simulated lone-player first reveal ends at {tostring(simulated)} s (D17: <= 30)`)

		for seats = mode.minPlayers, mode.maxPlayers do
			for seed = 1, runs do
				local rng = Rng.new(seed * 7919 + seats)
				local isBot: { boolean } = {}
				local points: { number } = {}
				local wins: { number } = {}
				for i = 1, seats do
					isBot[i] = i > 1
					points[i] = mode.startingPoints
					wins[i] = 0
				end
				local state: MatchState = {
					seatCount = seats,
					round = 0,
					rounds = mode.rounds,
					mode = mode.id,
					points = points,
					roundWins = wins,
					picks = {},
					data = nil,
					history = {},
				}
				state.data = mode.setup({ seatCount = seats, isBot = isBot, rng = rng })
				for round = 1, mode.rounds do
					state.round = round
					state.picks = {}
					local prompt = mode.startRound(state, rng)
					clean(prompt.text .. " " .. prompt.detail, mode.id .. ".prompt")
					check(prompt.pot >= 0, `{mode.id}: pot >= 0`)
					for seat = 1, seats do
						local input = mode.botAct(state, seat, rng)
						local ok, reason = mode.act(state, seat, input)
						check(ok, `{mode.id} seed {seed} seats {seats}: botAct gave {tostring(input)} rejected ({reason or "?"})`)
						check(state.picks[seat] == input, `{mode.id}: act records the pick`)
					end
					local before = snapshot(state)
					local r1 = mode.resolve(state)
					local after = snapshot(state)
					local r2 = mode.resolve(state)
					check(before == after, `{mode.id}: resolve mutated its input (not pure)`)
					check(snapshot(r1) == snapshot(r2), `{mode.id}: resolve is not deterministic`)
					check(#r1.awards == seats and #r1.spend == seats and #r1.picks == seats and #r1.labels == seats,
						`{mode.id}: result arrays must have {seats} entries`)
					for i = 1, seats do
						check(r1.awards[i] >= 0, `{mode.id}: award >= 0`)
						check(r1.spend[i] >= 0 and r1.spend[i] <= state.points[i], `{mode.id}: spend within the ledger`)
						check(#r1.labels[i] > 0, `{mode.id}: every card has a label`)
					end
					for _, w in r1.winners do
						check(w >= 1 and w <= seats, `{mode.id}: winner seat in range`)
					end
					headlineOk(mode, r1.headline)
					clean(r1.headline .. " " .. r1.detail, mode.id .. ".result")
					-- apply like the kit does
					for i = 1, seats do
						state.points[i] = state.points[i] - r1.spend[i] + r1.awards[i]
						check(state.points[i] >= 0, `{mode.id}: ledger never negative`)
					end
					r1.mode = mode.id
					table.insert(state.history, r1)
				end
				local final = mode.payout(state)
				check(#final == seats, `{mode.id}: payout has one entry per seat`)
				for i = 1, seats do
					check(final[i] >= 0, `{mode.id}: payout >= 0`)
				end
			end
		end

		-- Invalid input is rejected (the kit counts it as a violation).
		local state: MatchState = {
			seatCount = mode.minPlayers,
			round = 1,
			rounds = mode.rounds,
			mode = mode.id,
			points = table.create(mode.minPlayers, mode.startingPoints),
			roundWins = table.create(mode.minPlayers, 0),
			picks = {},
			data = nil,
			history = {},
		}
		local rng = Rng.new(99)
		state.data = mode.setup({ seatCount = mode.minPlayers, isBot = table.create(mode.minPlayers, false), rng = rng })
		mode.startRound(state, rng)
		local bogus: { Input } = { "NotAnOption", -1, 0.5, 1e9 }
		for _, input in bogus do
			local ok = mode.act(state, 1, input)
			check(not ok, `{mode.id}: act rejects {tostring(input)}`)
		end
	end
	return failures, checks
end

return ModeCheck
