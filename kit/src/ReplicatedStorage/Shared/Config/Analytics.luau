--!strict
-- Shared/Config/Analytics: onboarding funnel + budget. Data only. Roblox records events only from published servers,
-- so Studio prints them instead. Limits (verified, Tech - Analytics Events and Funnels): 120 + 20 x CCU requests per
-- minute for the whole experience, 10 funnels, 100 steps, 100 custom event names.
local Analytics = {
	-- Onboarding funnel (LogOnboardingFunnelStepEvent step = index). One beat of the first session each, in order.
	-- Kit default from Tech - Analytics Events and Funnels §3; rename the game-specific beats (4-8) for your loop.
	-- Roblox files a step under its number: never reorder without bumping FunnelVersion.
	Funnel = {
		"Joined", -- 1: profile loaded (DataService -> AnalyticsService)
		"UI Ready", -- 2: client reports the HUD shown (ReportStep, validated)
		"First Action", -- 3: first core verb
		"First Payoff", -- 4: first reward (PayoffStep below: unlocks PopupGate on the client)
		"First Upgrade", -- 5
		"Second Loop", -- 6
		"Opened Shop", -- 7
		"Session 5 Min", -- 8: 300 s played (AnalyticsService tick)
	},
	FunnelVersion = 1,
	-- The step that counts as "first core payoff": no popups/offers before it (Bible 19, 32).
	PayoffStep = 4,
	-- Steps a CLIENT may report (ReportStep remote). Everything else is logged by server code only.
	ClientSteps = { [2] = true, [7] = true } :: { [number]: boolean },
	-- Seconds of play that log the "Session 5 Min" step.
	SessionStep = 8,
	SessionSeconds = 300,

	-- Budget: this server spends at most Share of (Base share + PerPlayer x players) per minute.
	-- Base 120/min is experience-wide, so one server takes a slice (BaseSlice); each player adds 20/min.
	BaseSlice = 12,
	PerPlayer = 20,
	Share = 0.8,
	MaxQueued = 300, -- oldest dropped past this
	EconomyFlushSeconds = 30, -- economy events are summed per player/flow/type/sku and sent this often (race-ducks)
	PrintInStudio = true,
}

return Analytics
