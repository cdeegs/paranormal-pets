--!strict
-- Shared/Util/Validate: argument validators for client -> server remotes (rungs 2-3 of the ladder: type / finite /
-- length, then range). A Validator returns (ok, reason); the reason only goes to the server log, never to the client.
-- Pure: nothing here creates or reads Instances beyond type checks. Spec: tests/Validate.spec.
-- Merges race-ducks Shared/Util/Validate (plain predicates kept) with the vault's Net/Check validators.
export type Validator = (value: unknown) -> (boolean, string?)

export type NumberOpts = { min: number?, max: number?, integer: boolean? }
export type StringOpts = { maxLen: number, minLen: number? }

local Validate = {}

-- Plain predicates (race-ducks compatible) ---------------------------------------------------------------------

-- A real number: rejects NaN and +/-inf, which pass naive `x > 0` checks.
function Validate.finite(x: unknown): boolean
	return type(x) == "number" and x == x and x ~= math.huge and x ~= -math.huge
end

function Validate.int(x: unknown, min: number, max: number): boolean
	if not Validate.finite(x) then
		return false
	end
	local n = x :: number
	return n % 1 == 0 and n >= min and n <= max
end

function Validate.str(x: unknown, maxLen: number): boolean
	return type(x) == "string" and #(x :: string) > 0 and #(x :: string) <= maxLen and utf8.len(x :: string) ~= nil
end

-- Validator builders ----------------------------------------------------------------------------------------------

function Validate.number(opts: NumberOpts?): Validator
	local o: NumberOpts = opts or {}
	return function(value: unknown): (boolean, string?)
		if type(value) ~= "number" then
			return false, `expected number, got {typeof(value)}`
		end
		local n = value :: number
		if not Validate.finite(n) then
			return false, "number is NaN or inf"
		end
		if o.integer and n % 1 ~= 0 then
			return false, `expected integer, got {n}`
		end
		if o.min ~= nil and n < o.min then
			return false, `{n} below min {o.min}`
		end
		if o.max ~= nil and n > o.max then
			return false, `{n} above max {o.max}`
		end
		return true, nil
	end
end

-- Also rejects invalid UTF-8, which breaks TextService filtering and DataStore JSON.
function Validate.string(opts: StringOpts): Validator
	assert(type(opts) == "table" and type(opts.maxLen) == "number", "[Validate] string needs { maxLen = n }")
	return function(value: unknown): (boolean, string?)
		if type(value) ~= "string" then
			return false, `expected string, got {typeof(value)}`
		end
		local s = value :: string
		if #s > opts.maxLen then
			return false, `string length {#s} above {opts.maxLen}`
		end
		if #s < (opts.minLen or 0) then
			return false, `string length {#s} below {opts.minLen}`
		end
		if utf8.len(s) == nil then
			return false, "invalid utf-8"
		end
		return true, nil
	end
end

-- The value must be one of `list` (strings or numbers).
function Validate.enum(list: { string | number }): Validator
	local set: { [any]: boolean } = {}
	for _, option in list do
		set[option] = true
	end
	return function(value: unknown): (boolean, string?)
		if (type(value) == "string" and #(value :: string) <= 64) or Validate.finite(value) then
			if set[value] then
				return true, nil
			end
		end
		return false, `{tostring(value)} is not an allowed value`
	end
end

function Validate.boolean(): Validator
	return function(value: unknown): (boolean, string?)
		if type(value) == "boolean" then
			return true, nil
		end
		return false, `expected boolean, got {typeof(value)}`
	end
end

-- The value must be a key of `tbl` (usually a Config table such as Products.Items), so clients can only name
-- things the server already knows about.
function Validate.keyOf(tbl: { [any]: any }): Validator
	return function(value: unknown): (boolean, string?)
		if (type(value) == "string" and #(value :: string) <= 64) or Validate.finite(value) then
			if tbl[value] ~= nil then
				return true, nil
			end
		end
		return false, `{tostring(value)} is not a known key`
	end
end

function Validate.optional(inner: Validator): Validator
	return function(value: unknown): (boolean, string?)
		if value == nil then
			return true, nil
		end
		return inner(value)
	end
end

-- A plain array (keys 1..n, no holes, no other keys) of at most maxLen items that all pass `inner`. Stops after
-- maxLen + 1 entries, so a 100k-entry table from an exploiter costs almost nothing.
function Validate.array(inner: Validator, maxLen: number): Validator
	return function(value: unknown): (boolean, string?)
		if type(value) ~= "table" then
			return false, `expected array, got {typeof(value)}`
		end
		local t = value :: { [unknown]: unknown }
		local n = 0
		for key, item in t do
			n += 1
			if n > maxLen then
				return false, `array longer than {maxLen}`
			end
			if type(key) ~= "number" then
				return false, "array has a non-number key"
			end
			local ok, reason = inner(item)
			if not ok then
				return false, `array item: {reason or "rejected"}`
			end
		end
		for i = 1, n do
			if t[i] == nil then
				return false, "array has holes"
			end
		end
		return true, nil
	end
end

-- Instances the server can't see arrive as nil, so passing this also proves the instance exists server-side.
-- Still check ownership/distance in the spec's `check` rung: any replicated instance can be named.
function Validate.instance(className: string): Validator
	return function(value: unknown): (boolean, string?)
		local kind = typeof(value)
		if kind == "Instance" and (value :: Instance):IsA(className) then
			return true, nil
		end
		return false, `expected {className}`
	end
end

function Validate.vector3(maxMagnitude: number): Validator
	return function(value: unknown): (boolean, string?)
		local kind = typeof(value)
		if kind ~= "Vector3" then
			return false, `expected Vector3, got {kind}`
		end
		local v = value :: Vector3
		if not (Validate.finite(v.X) and Validate.finite(v.Y) and Validate.finite(v.Z)) then
			return false, "Vector3 has NaN or inf"
		end
		if v.Magnitude > maxMagnitude then
			return false, `Vector3 longer than {maxMagnitude}`
		end
		return true, nil
	end
end

return Validate
