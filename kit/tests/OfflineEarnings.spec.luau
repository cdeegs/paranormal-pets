--!strict
-- OfflineEarnings.spec: Decision Register D37 (10% of income, at most 4 h).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local OfflineEarnings = require(ReplicatedStorage.Shared.OfflineEarnings)
local EconomyConfig = require(ReplicatedStorage.Shared.Config.Economy)
local T = require(script.Parent.T)

return function(t: T.Context)
	local cfg = EconomyConfig.Offline
	t.eq(cfg.Rate, 0.1, "house default 10%")
	t.eq(cfg.MaxSeconds, 4 * 3600, "house default 4 h cap")
	local amount, counted = OfflineEarnings.compute(1000, 1000 + 3600, 10, cfg)
	t.eq(counted, 3600, "1 h away counts 1 h")
	t.eq(amount, 3600, "1 h x 10/s x 10% = 3,600")
	local capped, cappedSeconds = OfflineEarnings.compute(1000, 1000 + 86400, 10, cfg)
	t.eq(cappedSeconds, 4 * 3600, "a day away counts 4 h")
	t.eq(capped, 14400, "4 h x 10/s x 10%")
	t.eq((OfflineEarnings.compute(1000, 1000 + cfg.MinAwaySeconds - 1, 10, cfg)), 0, "quick rejoin pays nothing")
	t.eq((OfflineEarnings.compute(0, 5000, 10, cfg)), 0, "first join (LastSeen 0) pays nothing")
	t.eq((OfflineEarnings.compute(5000, 1000, 10, cfg)), 0, "clock went backwards pays nothing")
	t.eq((OfflineEarnings.compute(1000, 9000, 0 / 0, cfg)), 0, "NaN income pays nothing")
	-- D37 revised: at most half of the last session's length counts.
	local HALF = 0.5 -- D37 revised 2026-11-02 (Config/SimKit.Offline.SessionCap)
	local short, shortSeconds = OfflineEarnings.compute(1000, 1000 + 86400, 10, cfg, 600, HALF)
	t.eq(shortSeconds, 300, "a 10-min session counts 5 min of a day away")
	t.eq(short, 300, "5 min x 10/s x 10%")
	t.eq(select(2, OfflineEarnings.compute(1000, 1000 + 86400, 10, cfg, 3 * 3600, HALF)), 5400, "a 3-h session counts 1.5 h")
	t.eq(select(2, OfflineEarnings.compute(1000, 1000 + 86400, 10, cfg, 10 * 3600, HALF)), 4 * 3600, "the 4 h cap still applies")
	t.eq((OfflineEarnings.compute(1000, 1000 + 86400, 10, cfg, 0, HALF)), 0, "no recorded session pays nothing")
	t.eq((OfflineEarnings.compute(1000, 1000 + 86400, 10, cfg, 0 / 0, HALF)), 0, "NaN session pays nothing")
end
