--!strict
-- Shared/OfflineEarnings: what a returning player earned while away (Decision Register D37, revised 2026-11-02:
-- 10% of the income rate x time away, counting at most 4 h AND at most half of the LAST session's length, so offline
-- never pays more than 5% of the last session's play in income and a 10-minute Casual can't outpace a Grinder; a paid 2x offline product may exceed these free caps, D37).
-- Shown as a docked card (D8). Pure: the game's income service passes LastSeen, its income per second and the last
-- session's length (DataService.LastSessionAtJoin), then pays through EconomyService.AddMoney(player, amount, "Offline").
-- Table games: none. tools/econ models the same rule as offline.session_cap. Spec: tests/OfflineEarnings.spec.
export type Config = { Rate: number, MaxSeconds: number, MinAwaySeconds: number }

local OfflineEarnings = {}

-- (amount, secondsCounted). 0 when away less than MinAwaySeconds, for a first join (lastSeen 0), or a clock that
-- went backwards. sessionCap (D37: 0.5; the house value is Config/SimKit.Offline.SessionCap) limits the counted time to
-- sessionCap x lastSessionSeconds; nil for either skips that cap (legacy D37).
function OfflineEarnings.compute(lastSeen: number, now: number, incomePerSecond: number, cfg: Config, lastSessionSeconds: number?, sessionCap: number?): (number, number)
	if lastSeen <= 0 or incomePerSecond ~= incomePerSecond or incomePerSecond <= 0 or incomePerSecond == math.huge then
		return 0, 0
	end
	local away = now - lastSeen
	if away < cfg.MinAwaySeconds then
		return 0, 0
	end
	local counted = math.min(away, cfg.MaxSeconds)
	local share = sessionCap
	if share ~= nil and lastSessionSeconds ~= nil then
		local session = if lastSessionSeconds == lastSessionSeconds then math.max(0, lastSessionSeconds) else 0
		counted = math.min(counted, share * session)
	end
	return math.floor(counted * incomePerSecond * cfg.Rate), counted
end

return OfflineEarnings
