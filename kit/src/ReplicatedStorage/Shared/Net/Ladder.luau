--!strict
-- Shared/Net/Ladder: the pure rungs of the remote validation ladder, so they can be spec'd outside Studio.
--   argument count -> each validator (type / finite / length / range)   (checkArgs)
--   violation window -> kick decision                                    (strike)
-- The rate-limit rung is Util/RateLimiter.take; ownership/state is the spec's `check`. Net wires them in order.
-- Spec: tests/Ladder.spec.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Validate = require(ReplicatedStorage.Shared.Util.Validate)

export type Args = { n: number, [number]: any }
export type Strikes = { count: number, windowStart: number }

local Ladder = {}

-- (ok, reason). More arguments than validators is a failure (exploiters append junk); fewer is fine only when the
-- missing ones validate nil (Validate.optional).
function Ladder.checkArgs(validators: { Validate.Validator }, args: Args): (boolean, string?)
	if args.n > #validators then
		return false, `{args.n} args, expected at most {#validators}`
	end
	for i, validator in validators do
		local ok, reason = validator(args[i])
		if not ok then
			return false, `arg #{i}: {reason or "rejected"}`
		end
	end
	return true, nil
end

-- Counts one violation inside a sliding window. Returns (strikes, countInWindow, shouldKick).
function Ladder.strike(state: Strikes?, now: number, windowSeconds: number, kickAfter: number): (Strikes, number, boolean)
	local s: Strikes = state or { count = 0, windowStart = now }
	if now - s.windowStart > windowSeconds then
		s.count = 0
		s.windowStart = now
	end
	s.count += 1
	return s, s.count, s.count >= kickAfter
end

return Ladder
