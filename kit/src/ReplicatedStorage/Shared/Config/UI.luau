--!strict
-- Shared/Config/UI: kit UI rules that are not visual tokens (tokens live in data/tokens.json -> Config/Theme).
-- Data only. Popup manners from Game Bible 19 + 32 and race-ducks Config/Popups (Julian 10-13: random pop-ups
-- "look a little bit forced").
local UI = {
	Popups = {
		MaxPerJoin = 1, -- at most one auto popup per join (Bible 32, Decision Register D8)
		AfterScreenSeconds = 6, -- none right after a panel closed: the player just looked up (race-ducks)
		-- D8: when several ask at once, a returning player sees offline earnings first, else the daily reward.
		Priority = { "OfflineEarnings", "DailyReward" },
		CollectSeconds = 2, -- requests in the first seconds after the HUD shows are collected, then the best one shows
	},
	FlyToCounter = {
		MaxIcons = 12, -- icons per burst (more reads as noise and costs frames on phones)
		Seconds = 0.6, -- flight time
		Stagger = 0.04, -- seconds between icons
		ArcHeight = 120, -- px the arc bulges above the straight line
	},
	Toasts = {
		MaxQueued = 10, -- beyond the 3 visible (tokens motion.toast.max); oldest dropped
	},
	-- Seconds the client waits for authored screens/templates before a boot error.
	AuthoredWaitSeconds = 15,
	-- ScreenGuis the Screens controller never treats as panels.
	NotPanels = { "HUD", "Toasts", "Fx" },
}

return UI
