--!strict
-- Shared/Config/Economy: money numbers and how money reasons map to analytics. Data only.
-- Only Julian changes these numbers (Game Bible 8). Every line says who decided it and why; "kit default" means
-- nobody has tuned it for this game yet, so tune it (and write your name + date) before launch.
export type ReasonDef = {
	Type: string, -- Roblox analytics transaction type: IAP, TimedReward, Onboarding, Shop, Gameplay, ContextualPurchase, or your own
	Sku: string?, -- item SKU sent with the event; for "Shop:<Item>" reasons the item is the SKU
}

local Economy = {
	-- Analytics currency name (one of max 10 resource types; the dashboard shows 5). Kit default.
	Currency = "Coins",
	-- New profiles start with this. Kit default: 0, the first payoff in minute 1 gives the first money (Bible 18-20).
	StartingMoney = 0,
	-- Hard cap so a bug or exploit can never overflow saves or the UI (1e18 = "1Qi"). race-ducks MaxMoney.
	MaxMoney = 1e18,
	-- Studio prints every money move ("[Economy] Name +50 (RoundWin) -> 150"). Live servers stay quiet.
	LogInStudio = true,
	-- Offline earnings (Shared/OfflineEarnings): Decision Register D37 house default, 10% of income for at most 4 h and at
	-- most half of the last session's length (the half: Config/SimKit.Offline.SessionCap, passed to compute).
	-- MinAwaySeconds: kit default, a server hop or quick rejoin pays nothing. Table games: set Rate = 0.
	Offline = { Rate = 0.1, MaxSeconds = 4 * 3600, MinAwaySeconds = 120 },

	-- reason -> analytics type. Reasons not listed count as "Gameplay". "Shop:<Item>" is always Type "Shop" with the
	-- item as SKU. Kit defaults from Tech - Analytics Events and Funnels §3.
	Reasons = {
		Robux = { Type = "IAP" },
		StarterPack = { Type = "IAP", Sku = "StarterPack" },
		DailyReward = { Type = "TimedReward" },
		PlaytimeGift = { Type = "TimedReward" },
		Offline = { Type = "TimedReward", Sku = "Offline" },
		Tutorial = { Type = "Onboarding" },
		Code = { Type = "Gameplay", Sku = "Code" },
		Admin = { Type = "Admin" },
		RunShare = { Type = "Gameplay", Sku = "RunShare" }, -- Paranormal Pets: your even share of the squad pool at the end of a run
		AirCatch = { Type = "Gameplay", Sku = "AirCatch" }, -- Paranormal Pets: catching a friend's throw in mid-air (Config/Fun.AirCatch)
	} :: { [string]: ReasonDef },
}

return Economy
