--!strict
-- PopupRules.spec: Decision Register D8 + Game Bible 19/32 popup manners.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PopupRules = require(ReplicatedStorage.Shared.UI.PopupRules)
local UIConfig = require(ReplicatedStorage.Shared.Config.UI)
local T = require(script.Parent.T)

return function(t: T.Context)
	local rules: PopupRules.Rules = UIConfig.Popups
	local newPlayer = PopupRules.new()
	local ok, why = PopupRules.canShow(newPlayer, 100, rules)
	t.ok(not ok and why == "new player before first payoff", "new player: nothing before the first payoff")
	newPlayer.payoffSeen = true
	t.ok((PopupRules.canShow(newPlayer, 100, rules)), "after the payoff: allowed")
	PopupRules.noteShown(newPlayer)
	t.ok(not (PopupRules.canShow(newPlayer, 200, rules)), "at most one per join")

	local returning = PopupRules.new()
	returning.returning = true
	t.ok((PopupRules.canShow(returning, 100, rules)), "returning player: one card right away")
	returning.panelOpen = true
	t.ok(not (PopupRules.canShow(returning, 100, rules)), "never while a panel is open")
	returning.panelOpen = false
	PopupRules.noteClosed(returning, 100)
	t.ok(not (PopupRules.canShow(returning, 100 + rules.AfterScreenSeconds - 1, rules)), "not right after a panel closed")
	t.ok((PopupRules.canShow(returning, 100 + rules.AfterScreenSeconds, rules)), "fine after the pause")
	returning.busyUntil = 500
	t.ok(not (PopupRules.canShow(returning, 400, rules)), "not during a big moment")

	t.eq(PopupRules.pick({ "DailyReward", "OfflineEarnings", "Offer" }, rules), "OfflineEarnings", "offline earnings first")
	t.eq(PopupRules.pick({ "Offer", "DailyReward" }, rules), "DailyReward", "else the daily reward")
	t.eq(PopupRules.pick({ "Tip", "Offer" }, rules), "Tip", "unlisted: first come")
	t.eq(PopupRules.pick({}, rules), nil, "nothing waiting")
	t.eq(rules.MaxPerJoin, 1, "Config: one auto popup per join (Bible 32)")
end
