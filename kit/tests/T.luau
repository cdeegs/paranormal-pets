--!strict
-- tests/T: a tiny assertion helper for specs. No dependencies, so the same spec runs in Studio edit mode
-- (ReplicatedStorage/Tests, Julian's race-ducks pattern) and in standalone luau.exe (kit/tools/check.py test).
-- A spec module returns `function(t: T.Context)`; checks never stop the spec, failures are collected.
export type Context = {
	name: string,
	count: number,
	failures: { string },
	ok: (cond: any, label: string) -> (),
	eq: (actual: any, expected: any, label: string) -> (),
	near: (actual: number, expected: number, epsilon: number, label: string) -> (),
	throws: (fn: () -> (), label: string) -> (),
}
export type Spec = (t: Context) -> ()

local T = {}

local function show(value: any): string
	if type(value) == "string" then
		return string.format("%q", value)
	end
	return tostring(value)
end

function T.context(name: string): Context
	local ctx: Context
	ctx = {
		name = name,
		count = 0,
		failures = {},
		ok = function(cond: any, label: string)
			ctx.count += 1
			if not cond then
				table.insert(ctx.failures, label)
			end
		end,
		eq = function(actual: any, expected: any, label: string)
			ctx.count += 1
			if actual ~= expected then
				table.insert(ctx.failures, `{label}: expected {show(expected)}, got {show(actual)}`)
			end
		end,
		near = function(actual: number, expected: number, epsilon: number, label: string)
			ctx.count += 1
			if type(actual) ~= "number" or math.abs(actual - expected) > epsilon then
				table.insert(ctx.failures, `{label}: expected ~{expected}, got {show(actual)}`)
			end
		end,
		throws = function(fn: () -> (), label: string)
			ctx.count += 1
			if pcall(fn) then
				table.insert(ctx.failures, `{label}: expected an error`)
			end
		end,
	}
	return ctx
end

-- Adapts a TableKit-style spec (`return function(): string`, errors on failure, returns "... (N checks ...)") to a
-- T.Spec, so tests/run.luau can list every spec of the kit in one place.
function T.plain(fn: () -> string): Spec
	return function(t: Context)
		local summary = fn()
		local n = tonumber(string.match(summary, "%((%d+) checks"))
		t.count += n or 1
	end
end

-- Runs specs in order; prints one line each. Returns (passedChecks, failedSpecs).
function T.runAll(specs: { { name: string, spec: Spec } }): (number, number)
	local passed, failedSpecs = 0, 0
	for _, entry in specs do
		local ctx = T.context(entry.name)
		local ran, err = pcall(function(): any
			entry.spec(ctx)
			return nil
		end)
		if not ran then
			table.insert(ctx.failures, `spec errored: {err}`)
		end
		if #ctx.failures == 0 then
			passed += ctx.count
			print(string.format("PASS %-22s %3d checks", entry.name, ctx.count))
		else
			failedSpecs += 1
			print(string.format("FAIL %-22s %d/%d failed", entry.name, #ctx.failures, ctx.count))
			for _, line in ctx.failures do
				print("     - " .. line)
			end
		end
	end
	return passed, failedSpecs
end

return T
