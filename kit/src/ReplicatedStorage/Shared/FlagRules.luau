--!strict
-- Shared/FlagRules: pure rules for live kill switches. Overrides come from a DataStore or a MessagingService message,
-- so they are untrusted input: only known flag names with boolean values survive. Spec: tests/FlagRules.spec.
local FlagRules = {}

export type Overrides = { [string]: boolean }

function FlagRules.sanitize(raw: unknown, defaults: { [string]: boolean }): Overrides
	local out: Overrides = {}
	if type(raw) == "table" then
		for name, value in raw :: { [any]: any } do
			if type(name) == "string" and defaults[name] ~= nil and type(value) == "boolean" then
				out[name] = value
			end
		end
	end
	return out
end

-- Effective value: the override when there is one, else the default. Unknown flags are OFF (fail closed).
function FlagRules.effective(name: string, defaults: { [string]: boolean }, overrides: Overrides): boolean
	local override = overrides[name]
	if override ~= nil then
		return override
	end
	return defaults[name] == true
end

-- Overrides after setting one flag: a value equal to its default is stored as "no override".
function FlagRules.with(overrides: Overrides, defaults: { [string]: boolean }, name: string, on: boolean): Overrides
	local out = table.clone(overrides)
	if on == defaults[name] then
		out[name] = nil
	else
		out[name] = on
	end
	return out
end

return FlagRules
