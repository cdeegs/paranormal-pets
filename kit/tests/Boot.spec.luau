--!strict
-- Boot.spec: ORDER vs available modules, and Init-then-Start phases that survive a broken module.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Boot = require(ReplicatedStorage.Shared.Boot)
local T = require(script.Parent.T)

return function(t: T.Context)
	local missing, unlisted, duplicates = Boot.plan({ "A", "B", "TableKit/TableService", "B" }, { "A", "C", "TableKit/TableService" })
	t.eq(table.concat(missing, ","), "B", "B is in ORDER but missing")
	t.eq(table.concat(unlisted, ","), "C", "C exists but is not in ORDER (would never run)")
	t.eq(table.concat(duplicates, ","), "B", "duplicate ORDER entry reported")

	local calls: { string } = {}
	local function module(name: string, failIn: string?): any
		return {
			Init = function(_self: any)
				table.insert(calls, name .. ".Init")
				if failIn == "Init" then
					error("init broke")
				end
			end,
			Start = function(_self: any)
				table.insert(calls, name .. ".Start")
				if failIn == "Start" then
					error("start broke")
				end
			end,
		}
	end
	local logged: { string } = {}
	local failures = Boot.phases({
		{ name = "One", module = module("One") },
		{ name = "Two", module = module("Two", "Init") },
		{ name = "Three", module = module("Three") },
		{ name = "Plain", module = 42 },
	}, { "Init", "Start" }, function(line: string)
		table.insert(logged, line)
	end)
	t.eq(table.concat(calls, ","), "One.Init,Two.Init,Three.Init,One.Start,Two.Start,Three.Start", "every Init before any Start, in ORDER")
	t.eq(#failures, 1, "one failure")
	t.ok(string.find(failures[1], "Two.Init", 1, true) ~= nil, "failure names module and phase")
	t.eq(#logged, 1, "failure logged")
	local selfSeen: any = nil
	local m: any = {}
	function m.Init(selfArg: any)
		selfSeen = selfArg
	end
	Boot.phases({ { name = "M", module = m } }, { "Init" }, function(_line: string) end)
	t.eq(selfSeen, m, "Init receives the module as self")
end
