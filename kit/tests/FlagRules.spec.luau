--!strict
-- FlagRules.spec: overrides are untrusted input; unknown flags fail closed.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FlagRules = require(ReplicatedStorage.Shared.FlagRules)
local T = require(script.Parent.T)

return function(t: T.Context)
	local defaults = { Shop = true, Beta = false }
	local clean = FlagRules.sanitize({ Shop = false, Unknown = true, Beta = "yes", [1] = true }, defaults)
	t.eq(clean.Shop, false, "known boolean kept")
	t.eq(clean.Unknown, nil, "unknown flag dropped")
	t.eq(clean.Beta, nil, "non-boolean dropped")
	t.eq(next(FlagRules.sanitize("garbage", defaults)), nil, "non-table -> no overrides")
	t.eq(FlagRules.effective("Shop", defaults, {}), true, "default on")
	t.eq(FlagRules.effective("Shop", defaults, { Shop = false }), false, "override wins")
	t.eq(FlagRules.effective("Beta", defaults, {}), false, "default off")
	t.eq(FlagRules.effective("Nope", defaults, {}), false, "unknown flag is off")
	local set = FlagRules.with({}, defaults, "Shop", false)
	t.eq(set.Shop, false, "with stores an override")
	local back = FlagRules.with(set, defaults, "Shop", true)
	t.eq(back.Shop, nil, "setting back to default clears the override")
end
