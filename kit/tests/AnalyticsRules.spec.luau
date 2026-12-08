--!strict
-- AnalyticsRules.spec: budget math, onboarding once-per-account, client step allow-list, config sanity.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AnalyticsRules = require(ReplicatedStorage.Shared.AnalyticsRules)
local AnalyticsConfig = require(ReplicatedStorage.Shared.Config.Analytics)
local T = require(script.Parent.T)

return function(t: T.Context)
	t.eq(AnalyticsRules.budget(0, AnalyticsConfig), 9, "empty server: 80% of the 12/min slice")
	t.eq(AnalyticsRules.budget(10, AnalyticsConfig), 169, "10 players: (12 + 200) x 0.8")
	t.ok(AnalyticsRules.shouldLogStep({}, 0, 1, 1, 8), "first step logs")
	t.ok(not AnalyticsRules.shouldLogStep({ 1 }, 1, 1, 1, 8), "same step never twice")
	t.ok(AnalyticsRules.shouldLogStep({ 1 }, 1, 1, 3, 8), "skipping ahead is allowed (Roblox fills earlier steps)")
	t.ok(not AnalyticsRules.shouldLogStep({}, 0, 1, 9, 8), "past the funnel end")
	t.ok(not AnalyticsRules.shouldLogStep({}, 0, 1, 2.5, 8), "fractional step")
	t.ok(not AnalyticsRules.shouldLogStep({}, 0, 1, 0, 8), "step 0")
	t.ok(not AnalyticsRules.shouldLogStep({ 1 }, 1, 2, 2, 8), "old funnel version logs nothing more")
	local allowed = { [2] = true }
	t.ok(AnalyticsRules.clientMayReport({ 1 }, 2, allowed), "allow-listed client step after step 1")
	t.ok(not AnalyticsRules.clientMayReport({}, 2, allowed), "not before step 1")
	t.ok(not AnalyticsRules.clientMayReport({ 1 }, 3, allowed), "not an allow-listed step")
	t.ok(not AnalyticsRules.clientMayReport({ 1, 2 }, 2, allowed), "not twice")
	t.eq(AnalyticsRules.economyKey("Source", "Coins", "Shop", "Sword"), "Source|Coins|Shop|Sword", "economy key")
	t.eq(AnalyticsRules.economyKey("Sink", "Coins", "Gameplay", nil), "Sink|Coins|Gameplay|", "economy key without sku")
	for step in AnalyticsConfig.ClientSteps do
		t.ok(AnalyticsConfig.Funnel[step] ~= nil, `client step {step} exists`)
	end
	t.ok(AnalyticsConfig.Funnel[AnalyticsConfig.PayoffStep] ~= nil, "payoff step exists")
	t.ok(AnalyticsConfig.Funnel[AnalyticsConfig.SessionStep] ~= nil, "session step exists")
	t.ok(#AnalyticsConfig.Funnel <= 100, "Roblox: <= 100 steps per funnel")
end
