--!strict
-- TableKit/Config: every TableKit number. Data only (Game Bible rule 8). Only Julian changes these.
-- "D17" etc. = 01 Game Bible/Decision Register (canonical, 2026-11-02). "Archetype" = Archetype - Table Money Games
-- defaults (speculative starting values, tune with analytics).
local Config = {
	-- Phase timings (D17). PROMPT, REVEAL and SCORE are kit-fixed; a mode sets only ACT (ActMin..ActMax).
	BotFillSeconds = 10, -- D17: a labelled bot fills an empty seat after 10 s of waiting
	InstantBotForNewPlayers = true, -- D17: a brand-new player's first match seats a labelled bot instantly
	CountdownSeconds = 3, -- D17
	PromptSeconds = 2, -- D17
	ActDefaultSeconds = 10, -- D17 (modes may set ActMinSeconds..ActMaxSeconds)
	ActMinSeconds = 8,
	ActMaxSeconds = 20,
	RevealSeconds = 4, -- D17: unskippable, seen by spectators too
	ScoreSeconds = 2, -- D17
	ResultsSeconds = 5, -- D17: results + rematch window
	FirstRevealMaxSeconds = 30, -- D17: worst-case sit-to-first-reveal; round 1 ACT is capped to keep it (29 s)
	RefillSeconds = 3, -- kit default: a human stood up during the countdown -> bot refill delay

	-- Matches (D16, lead 2026-11-02): best-of-N rounds, rematch vote, optional King table.
	DefaultRounds = 3, -- N when a table runs a rotation playlist (a lone mode uses its own `rounds`)
	DefaultRematch = "auto", -- "auto": seated humans play again unless they leave | "vote": only voters stay
	KingMaxStreak = 5, -- Table Duel archetype: the King retires after 5 wins so nobody holds a table all night
	QuickMatchMaxSeconds = 10, -- Bible 41b-i: Quick Match seats a player in <= 10 s (needs D22 table count)

	-- Seating
	LeaveHoldSeconds = 1, -- Bible 41b-i: LEAVE needs a 1 s hold
	SitRange = 14, -- studs from HumanoidRootPart to a Seat for a prompt sit (Round pattern)
	SpectateRadius = 40, -- studs: standing players this close see the reveal banner and may react
	AfkMaxMissed = 2, -- Archetype: two ACT timeouts in a row stand you up (a bot takes the seat)
	TickHz = 5, -- one shared loop for every table (Round pattern: 5 Hz is cheap)
	TablesPerServerFactor = 1.25, -- D22: tables = ceil(1.25 * maxPlayers / seatsPerTable)

	-- Bots (D18: labelled BOT plate, 50% pay, replace leavers)
	BotThinkMin = 1.5, -- seconds into ACT before a bot locks in
	BotThinkMax = 5,
	BotNames = { "Pip", "Mochi", "Biscuit", "Nugget", "Pebble", "Waffle", "Sprout", "Taco" },
	BotPrefix = "Bot ", -- seat plates read "Bot Pip" next to the BOT tag

	-- Persistent Cash per match (D21: cosmetics and idle-collection items only; never staked).
	-- Archetype: win 100, split 70, loss 30. D57 (2026-11-02): part of it lands at EVERY round reveal, so the first
	-- reward comes <= 30 s after sitting (D17) instead of at RESULTS (~62 s). Each reveal pays PerReveal to every seated
	-- human (x BotMatchMultiplier at a bot table) until the match's guaranteed floor (Participation, x0.5 with a bot) is
	-- paid; RESULTS pays the rest of the place total. The match total is unchanged: 1st = 3 x 10 + 70 at RESULTS.
	Cash = {
		ByPlace = { 100, 50, 40, 30 }, -- 1st..4th with match points > 0 (the whole match, reveals included)
		SharedTop = 70, -- a tie for 1st with points > 0 (both split every round)
		Participation = 30, -- 0 match points, still finished the match (payouts are never negative)
		BotMatchMultiplier = 0.5, -- D18: a match with a bot at the table pays 50%
		PerReveal = 10, -- D57: Cash at each round reveal, part of (never on top of) the totals above
	},

	-- Icon reactions (D19, D20): authored icons only (UITemplates.TableKit.Reactions.<Id>), no text, no emoji,
	-- rate-limited. Spectators may react too. Swap the shape-art faces for ImageLabels of real art, same names.
	Reactions = {
		Ids = { "Laugh", "Wow", "Cool", "Sad", "Mad", "Love" },
		CooldownSeconds = 1.5,
		ShowSeconds = 2.5,
	},

	-- Seat colors (house palette, text/chips only per D9): seat 1 Sky, 2 Berry, 3 Sun, 4 Grape.
	SeatColors = { "2F9BFF", "E8384F", "FFC928", "B347F0" },

	-- Onboarding funnel: the STEP NUMBERS TableKit logs in the kit's one onboarding funnel (Shared/Config/Analytics.Funnel,
	-- which owns the names; TableKitService sends Analytics.Funnel[step]). They map onto the kit beats 3-6:
	-- First Action = sat at a table, First Payoff = the first reveal (= Analytics.PayoffStep, so PopupGate opens only
	-- after it, D8), then the first finished match and the second match. A table game renames beats 3-6 in its
	-- Config/Analytics override ("Sat At Table", "First Reveal", ...; tools/spec.py emit does it).
	-- TableKit/Tests/KitIntegration.spec checks the alignment.
	Funnel = {
		Sat = 3,
		FirstReveal = 4,
		MatchDone = 5,
		PlayAgain = 6,
	},
}

-- Frozen so nothing changes tuning at runtime. Frozen through an untyped helper so the module keeps its plain table
-- type (MatchCore.CoreConfig reads it).
local function freeze(t: any)
	for _, v in t do
		if type(v) == "table" and not table.isfrozen(v) then
			freeze(v)
		end
	end
	table.freeze(t)
end
freeze(Config)

return Config
