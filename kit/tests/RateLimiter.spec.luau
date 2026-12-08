--!strict
-- RateLimiter.spec: token bucket refill, burst, per-key isolation (the clock is injected, no waiting).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RateLimiter = require(ReplicatedStorage.Shared.Util.RateLimiter)
local T = require(script.Parent.T)

return function(t: T.Context)
	local now = 0
	local limiter = RateLimiter.new(2, 3, function(): number
		return now
	end)
	local first, second, third = limiter:check("a"), limiter:check("a"), limiter:check("a")
	t.ok(first and second and third, "burst of 3 allowed")
	t.ok(not limiter:check("a"), "4th in the same instant refused")
	t.ok(limiter:check("b"), "other keys have their own bucket")
	now = 0.5
	t.ok(limiter:check("a"), "0.5 s at 2/s refills one token")
	t.ok(not limiter:check("a"), "and only one")
	now = 100
	local r1, r2, r3 = limiter:check("a"), limiter:check("a"), limiter:check("a")
	t.ok(r1 and r2 and r3, "refill caps at burst")
	t.ok(not limiter:check("a"), "never above burst")
	limiter:remove("a")
	t.ok(limiter:check("a"), "removed key starts full")
	local allowed, bucket = RateLimiter.take(nil, 10, 1, 1)
	t.ok(allowed and bucket.tokens == 0, "take creates a full bucket and spends one")
	local again = RateLimiter.take(bucket, 10.5, 1, 1)
	t.ok(not again, "half a token is not enough")
	local back = RateLimiter.take(bucket, 9, 1, 1)
	t.ok(not back, "a clock going backwards never refills")
	t.throws(function()
		RateLimiter.new(0, 1)
	end, "rate 0 rejected")
end
