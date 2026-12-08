--!strict
-- Ladder.spec: the pure rungs of the remote validation ladder (argument count/validators, violation window).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ladder = require(ReplicatedStorage.Shared.Net.Ladder)
local Validate = require(ReplicatedStorage.Shared.Util.Validate)
local T = require(script.Parent.T)

return function(t: T.Context)
	local validators = { Validate.number({ min = 1, max = 4, integer = true }), Validate.optional(Validate.string({ maxLen = 8 })) }
	t.ok((Ladder.checkArgs(validators, table.pack(2, "hi"))), "valid args pass")
	t.ok((Ladder.checkArgs(validators, table.pack(2))), "optional trailing arg may be missing")
	local ok, reason = Ladder.checkArgs(validators, table.pack(2, "hi", "junk"))
	t.ok(not ok and string.find(reason or "", "3 args", 1, true) ~= nil, "extra args rejected")
	local bad, why = Ladder.checkArgs(validators, table.pack(0 / 0))
	t.ok(not bad and string.find(why or "", "arg #1", 1, true) ~= nil, "NaN rejected with the arg index")
	t.ok(not (Ladder.checkArgs(validators, table.pack())), "missing required arg rejected")
	t.ok((Ladder.checkArgs({}, table.pack())), "no-arg remote with no args")
	local s, count, kick = Ladder.strike(nil, 0, 60, 3)
	t.ok(count == 1 and not kick, "first strike")
	s, count, kick = Ladder.strike(s, 10, 60, 3)
	s, count, kick = Ladder.strike(s, 20, 60, 3)
	t.ok(count == 3 and kick, "third strike in the window kicks")
	local _, reset = Ladder.strike(s, 200, 60, 3)
	t.eq(reset, 1, "window expired: count restarts")
end
