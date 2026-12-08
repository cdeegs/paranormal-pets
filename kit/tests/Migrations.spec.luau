--!strict
-- Migrations.spec: steps run in order once, newer saves are never downgraded, a missing step errors, and the
-- Config/Data template matches CURRENT_VERSION and every Types.PlayerData field.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Migrations = require(ReplicatedStorage.Shared.Migrations)
local DataConfig = require(ReplicatedStorage.Shared.Config.Data)
local T = require(script.Parent.T)

return function(t: T.Context)
	t.eq(DataConfig.Template.Version, Migrations.CURRENT_VERSION, "template Version == CURRENT_VERSION")
	for k = 1, Migrations.CURRENT_VERSION - 1 do
		t.ok(Migrations.STEPS[k] ~= nil, `real step {k} -> {k + 1} exists`)
	end
	local steps: { [number]: Migrations.Step } = {
		[1] = function(data: Migrations.SaveData)
			data.Coins = data.Money -- v2: rename Money -> Coins (old field kept readable)
		end,
		[2] = function(data: Migrations.SaveData)
			data.Settings = data.Settings or { Music = 0.5 }
		end,
	}
	local old: Migrations.SaveData = { Version = 1, Money = 50 }
	local from, to = Migrations.run(old, steps, 3)
	t.eq(from, 1, "from v1")
	t.eq(to, 3, "to v3")
	t.eq(old.Coins, 50, "step 1 ran")
	t.eq(old.Money, 50, "old field left readable (rollback-safe)")
	t.ok(type(old.Settings) == "table", "step 2 ran")
	t.eq(old.Version, 3, "Version stamped")
	local _, again = Migrations.run(old, steps, 3)
	t.eq(again, 3, "already current: nothing runs")
	local newer: Migrations.SaveData = { Version = 9 }
	local _, kept = Migrations.run(newer, steps, 3)
	t.eq(kept, 9, "a save from a newer build is never downgraded")
	t.eq(newer.Version, 9, "and its Version is untouched")
	local noVersion: Migrations.SaveData = { Money = 1 }
	Migrations.run(noVersion, steps, 2)
	t.eq(noVersion.Version, 2, "missing Version counts as 1")
	t.throws(function()
		Migrations.run({ Version = 1 }, {}, 2)
	end, "a missing step errors (load fails -> kick, never a half-migrated save)")
	local template = DataConfig.Template :: any
	for _, key in { "Version", "Money", "LifetimeMoney", "Receipts", "OneTime", "FunnelSteps", "FunnelVersion", "Stats", "Settings", "LastSeen" } do
		t.ok(template[key] ~= nil, `template has {key}`)
	end
	for _, key in DataConfig.ReplicatedKeys do
		t.ok(key ~= "Receipts", "Receipts never replicated")
		t.ok(template[key] ~= nil, `replicated key {key} exists in the template`)
	end
end
