--!strict
-- Tunables.spec: live config values are untrusted; defaults always win on bad input; one fetch per player per key.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.Tunables)
local Tunables = require(ReplicatedStorage.Shared.Tunables)
local T = require(script.Parent.T)

return function(t: T.Context)
	-- The shipped Config is valid.
	t.eq(#Tunables.validateDefs(Config.Defs), 0, "shipped Config/Tunables has no problems")

	-- validateDefs catches bad Defs.
	local bad: { [string]: Tunables.Def } = {
		Low = { Default = 5, Min = 10 },
		Flip = { Default = 1, Min = 5, Max = 2 },
		Frac = { Default = 1.5, Integer = true },
		Mode = { Default = "hard", Options = { "easy", "normal" } },
		Flag = { Default = true, Min = 0 },
		Name = { Default = "abcdef", MaxLen = 3 },
		[""] = { Default = 1 },
	}
	local problems = Tunables.validateDefs(bad)
	local text = table.concat(problems, "\n")
	t.eq(#problems, 8, "every bad Def is reported")
	t.ok(string.find(text, "Low: Default is outside Min..Max", 1, true) ~= nil, "default below Min")
	t.ok(string.find(text, "Flip: Min is above Max", 1, true) ~= nil, "Min above Max")
	t.ok(string.find(text, "Frac: Default must be an integer", 1, true) ~= nil, "integer default")
	t.ok(string.find(text, "Mode: Default is not one of Options", 1, true) ~= nil, "default in Options")
	t.ok(string.find(text, "Flag: Min/Max/Integer only apply to numbers", 1, true) ~= nil, "number fields on a boolean")
	t.ok(string.find(text, "Name: Default is longer than MaxLen", 1, true) ~= nil, "MaxLen")
	t.ok(string.find(text, "key must be 1-256 characters", 1, true) ~= nil, "empty key")
	local many: { [string]: Tunables.Def } = {}
	for i = 1, 101 do
		many["K" .. i] = { Default = i }
	end
	t.ok(string.find(table.concat(Tunables.validateDefs(many), "\n"), "at most 100", 1, true) ~= nil, "100-key repository limit")

	-- coerce: numbers are clamped/rounded, other bad values fall back to Default.
	local price: Tunables.Def = { Default = 25, Min = 1, Max = 1000, Integer = true }
	t.eq(Tunables.coerce(price, 40), 40, "valid number kept")
	local v, p = Tunables.coerce(price, 0)
	t.eq(v, 1, "below Min clamps up")
	t.ok(p ~= nil, "clamping is reported")
	t.eq(Tunables.coerce(price, 5000), 1000, "above Max clamps down")
	t.eq(Tunables.coerce(price, 12.6), 13, "Integer rounds")
	t.eq(Tunables.coerce(price, 0 / 0), 25, "NaN -> Default")
	t.eq(Tunables.coerce(price, math.huge), 25, "inf -> Default")
	local d, why = Tunables.coerce(price, "40")
	t.eq(d, 25, "wrong type -> Default")
	t.eq(why, "expected number, got string", "wrong type is reported")
	local mode: Tunables.Def = { Default = "normal", Options = { "easy", "normal", "hard" }, MaxLen = 8 }
	t.eq(Tunables.coerce(mode, "hard"), "hard", "allowed option kept")
	t.eq(Tunables.coerce(mode, "insane"), "normal", "unknown option -> Default")
	t.eq(Tunables.coerce(mode, "averyveryverylongvalue"), "normal", "too long -> Default")
	local flag: Tunables.Def = { Default = true }
	t.eq(Tunables.coerce(flag, false), false, "boolean false kept")
	t.eq(Tunables.coerce(flag, 0), true, "number for a boolean -> Default")

	-- resolve: one fetch per (player, key); bad or missing values give the Default; failures back off.
	local defs: { [string]: Tunables.Def } = { Price = price, Flag = flag, Mode = mode }
	local store = Tunables.newStore()
	local calls = 0
	local live: { [string]: any } = { Price = 40, Flag = false, Mode = "insane" }
	local function fetch(key: string): (boolean, any)
		calls += 1
		return true, live[key]
	end
	local value, source = Tunables.resolve(store, defs, "ana", "Price", fetch, 0, 30)
	t.eq(value, 40, "live value used")
	t.eq(source, "config", "source config")
	live.Price = 99
	value, source = Tunables.resolve(store, defs, "ana", "Price", fetch, 1, 30)
	t.eq(value, 40, "a player keeps one value for the session")
	t.eq(source, "cache", "second read is cached")
	t.eq(calls, 1, "second read does not fetch (no re-enrollment)")
	value, source = Tunables.resolve(store, defs, "ana", "Flag", fetch, 2, 30)
	t.eq(value, false, "false is a real value")
	value, source = Tunables.resolve(store, defs, "ana", "Flag", fetch, 3, 30)
	t.eq(source, "cache", "false is cached too")
	value, source = Tunables.resolve(store, defs, "ana", "Mode", fetch, 4, 30)
	t.eq(value, "normal", "rejected live value -> Default")
	t.eq(source, "invalid", "source invalid")
	value, source = Tunables.resolve(store, defs, "bo", "Price", fetch, 5, 30)
	t.eq(value, 99, "each player resolves separately")
	live.Price = nil
	value, source = Tunables.resolve(store, defs, "cy", "Price", fetch, 6, 30)
	t.eq(value, 25, "missing key -> Default")
	t.eq(source, "missing", "source missing")

	local fails = 0
	local function broken(_key: string): (boolean, any)
		fails += 1
		return false, "ConfigService unavailable"
	end
	value, source = Tunables.resolve(store, defs, "dee", "Price", broken, 100, 30)
	t.eq(value, 25, "failed load -> Default")
	t.eq(source, "error", "source error")
	value, source = Tunables.resolve(store, defs, "dee", "Price", broken, 110, 30)
	t.eq(fails, 1, "no retry inside RetrySeconds")
	t.eq(source, "error", "still default while backing off")
	live.Price = 70
	value, source = Tunables.resolve(store, defs, "dee", "Price", fetch, 131, 30)
	t.eq(value, 70, "retries after RetrySeconds and recovers")
	t.eq(source, "config", "recovered from live config")

	Tunables.forget(store, "ana")
	live.Price = 55
	value, source = Tunables.resolve(store, defs, "ana", "Price", fetch, 200, 30)
	t.eq(value, 55, "forget clears the player's cache")
	t.throws(function()
		Tunables.resolve(store, defs, "ana", "Nope", fetch, 0, 30)
	end, "unknown key raises")

	-- Names and defaults.
	t.eq(Tunables.attributeName("ShopOfferDelaySeconds"), "Tunable_ShopOfferDelaySeconds", "attribute name")
	t.eq(Tunables.exposureName("FirstUpgradePrice"), "Exposure_FirstUpgradePrice", "exposure event name")
	t.eq(Tunables.Default("FirstUpgradePrice"), Config.Defs.FirstUpgradePrice.Default, "Default reads Config")
	t.throws(function()
		Tunables.Default("Nope")
	end, "Default of an unknown key raises")
	t.throws(function()
		Tunables.ClientGet("FirstUpgradePrice")
	end, "ClientGet refuses keys without Replicate")
end
