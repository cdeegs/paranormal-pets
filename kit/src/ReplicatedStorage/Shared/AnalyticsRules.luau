--!strict
-- Shared/AnalyticsRules: pure rules behind AnalyticsService (budget, onboarding funnel bookkeeping, economy summing).
-- Spec: tests/AnalyticsRules.spec. Limits: Tech - Analytics Events and Funnels §2.
local AnalyticsRules = {}

export type BudgetConfig = { BaseSlice: number, PerPlayer: number, Share: number }

-- Requests this server may send per minute.
function AnalyticsRules.budget(players: number, cfg: BudgetConfig): number
	return math.max(1, math.floor((cfg.BaseSlice + cfg.PerPlayer * players) * cfg.Share))
end

-- Onboarding: log a step at most once per account, only steps that exist, and only under the current funnel version
-- (a profile that logged under an older list logs nothing more, so old and new step numbers never mix).
function AnalyticsRules.shouldLogStep(logged: { number }, loggedVersion: number, version: number, step: number, funnelLength: number): boolean
	if step % 1 ~= 0 or step < 1 or step > funnelLength then
		return false
	end
	if #logged > 0 and loggedVersion ~= version then
		return false
	end
	return table.find(logged, step) == nil
end

-- A step reported by a CLIENT: must be on the allow-list, not logged yet, and the account must have step 1 already.
function AnalyticsRules.clientMayReport(logged: { number }, step: number, allowed: { [number]: boolean }): boolean
	return allowed[step] == true and table.find(logged, 1) ~= nil and table.find(logged, step) == nil
end

-- Economy events are summed per player and this key, then flushed (one request instead of hundreds).
function AnalyticsRules.economyKey(flow: string, currency: string, txType: string, sku: string?): string
	return `{flow}|{currency}|{txType}|{sku or ""}`
end

return AnalyticsRules
