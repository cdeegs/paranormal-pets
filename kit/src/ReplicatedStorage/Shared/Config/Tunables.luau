--!strict
-- Shared/Config/Tunables: values you can change live (Creator Hub Configs) and A/B test (Experiments), with their
-- typed in-code defaults. Data only; Shared/Tunables reads them. The default is what every player gets when the
-- live config has no such key, has a value of the wrong type, or can't load, so the game always runs on defaults.
-- Limits (Open Cloud configs guide, 2026-10-30): <=100 keys per repository, keys <=256 characters, and a config's
-- live value must have the same type as its default. ONE Def PER LINE with literal values only:
-- tools/oc/configs.py and tools/oc/experiments.py parse this file to validate keys and values before they send.
-- The three keys below are kit examples (Feature Backlog #8: first-upgrade price, starter reward, shop timing).
-- Replace them with your game's keys; nobody has tuned these numbers.
export type Def = {
	Default: number | boolean | string,
	Min: number?, -- numbers: live values below Min are clamped up (a typo can't break the economy)
	Max: number?, -- numbers: live values above Max are clamped down
	Integer: boolean?, -- numbers: rounded to the nearest integer
	Options: { string }?, -- strings: the allowed values; anything else falls back to Default
	MaxLen: number?, -- strings: longer values fall back to Default
	Replicate: boolean?, -- also set the player attribute Tunable_<Key> so client UI can read it (display only)
	Exposure: boolean?, -- fire Tunables.OnExposed the first time each player reaches this key (wire to analytics)
}

local Tunables = {
	Defs = {
		FirstPayoffCoins = { Default = 50, Min = 1, Max = 1000000, Integer = true, Exposure = true }, -- kit example
		FirstUpgradePrice = { Default = 25, Min = 1, Max = 1000000, Integer = true, Exposure = true }, -- kit example
		ShopOfferDelaySeconds = { Default = 120, Min = 30, Max = 900, Integer = true, Replicate = true }, -- kit example
	} :: { [string]: Def },

	-- After GetConfigForPlayerAsync fails for a player, use defaults and try again no sooner than this.
	RetrySeconds = 30,
	AttributePrefix = "Tunable_",
	ExposurePrefix = "Exposure_", -- custom event names count toward Roblox's 100-name limit (Config/Analytics)
}

return Tunables
