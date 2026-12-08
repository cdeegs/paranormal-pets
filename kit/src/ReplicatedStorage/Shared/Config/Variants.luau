--!strict
-- Shared/Config/Variants: A/B/C tests (Loops - Experiment Playbook). Data only; Shared/Variants reads it.
-- A test splits players into ARMS (the first arm is the control) and tags their analytics with "<Test>:<Arm>" in
-- one reserved custom field, so Creator Hub funnel / custom-event / economy breakdowns compare the arms.
--   Backend "local":      in-house assignment: a hash of (test, salt, UserId), so the same player always gets the same
--                         arm on every server and session with no DataStore. Works at any DAU and with any number of
--                         arms. Read the result with tools/ab_calc.py (sample size, significance, SRM).
--   Backend "experiment": Roblox Experiments through Shared/Tunables (Key = a string Def whose Options are the arm
--                         names and whose Default is the control). Max 3 arms (control + 2 variants, Roblox limit),
--                         needs ~1,000+ DAU; Roblox's Experiments results page decides, tags only help explore.
-- Rules (Shared/Variants.validate enforces them; tests/Variants.spec checks this file):
--   * Never edit Arms, weights, Salt or Rollout of a "running" test: that reshuffles players. Start a new test name.
--     To drop a losing arm mid-test, set Dropped = true on it: its players get the control, untagged (out of the
--     test), and nobody else moves.
--   * One running test per analytics channel (Tags): the reserved field holds one tag per event.
--   * Arm names: 1-24 characters, letters/digits/_/- only. Test names: the same, 1-32 characters.
--   * Every arm must obey the Decision Register (no arm may break a D-rule, e.g. D8 popups); prices need Julian's OK.
export type Arm = { Name: string, Weight: number, Dropped: boolean? }
export type Test = {
	Status: "off" | "running" | "concluded", -- off: everyone gets the control, no tags; concluded: everyone gets Winner
	Backend: "local" | "experiment",
	Arms: { Arm }, -- first = control
	Tags: { string }, -- analytics channels this test tags: "Onboarding", a recurring funnel name, "Economy", a custom event name
	Rollout: number?, -- local only: share of players enrolled (0 < r <= 1, default 1); the rest get the control, untagged
	Salt: string?, -- local only: part of the hash; a new salt = a new random split
	Key: string?, -- experiment only: the Config/Tunables key Roblox's experiment varies
	Winner: string?, -- concluded only: the arm everyone gets now
	Hypothesis: string, -- one line: change -> expected effect -> why (logged; Roblox best practice)
	Goal: string, -- the ONE metric that decides, e.g. "Onboarding step 6 per-user conversion"
}

local Variants = {
	Tests = {
		-- Kit example (Status = "off" until a game fills it in): three tutorial styles from the Roblox onboarding guide's
		-- "shorter dialogue vs guided arrow" idea. Rename the arms to your game's real tutorial versions.
		TutorialStyle = {
			Status = "off",
			Backend = "local",
			Arms = {
				{ Name = "Arrow", Weight = 1 }, -- control: guided arrow + one instruction bar (UI - Onboarding and FTUE)
				{ Name = "Dialogue", Weight = 1 }, -- short NPC dialogue, then the arrow
				{ Name = "Minimal", Weight = 1 }, -- no instructions until the player idles 8 s
			},
			Tags = { "Onboarding" },
			Salt = "v1",
			Hypothesis = "A shorter first instruction gets more new players to the first payoff because they act sooner",
			Goal = "Onboarding funnel: per-user conversion to First Payoff (step 4)",
		},
	} :: { [string]: Test },

	-- The analytics custom field reserved for variant tags (Enum.AnalyticsCustomFieldKeys.CustomField03.Name). Games keep
	-- CustomField01/02 for their own dimensions. Values are strings; <= 8,000 unique combinations across the 3 fields.
	Field = "CustomField03",
	-- Player attribute prefix the server sets so client UI can branch on the arm (display only; servers decide).
	AttributePrefix = "Variant_",
	-- One custom event name for every exposure (event names are capped at 100 per experience; the tag is the field).
	ExposureEvent = "VariantExposure",
}

return Variants
