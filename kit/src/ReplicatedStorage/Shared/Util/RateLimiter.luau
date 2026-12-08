--!strict
-- Shared/Util/RateLimiter: token bucket. `rate` tokens refill per second up to `burst`; each call spends one.
-- Pure: the clock is passed in (defaults to os.clock), so specs can drive time. Keys are anything (Player, userId).
-- Net uses RateLimiter.take directly for its per-player, per-remote buckets. Spec: tests/RateLimiter.spec.
-- Adapted from race-ducks Shared/Util/RateLimiter (PlayerRemoving cleanup moved to the owner: call :remove(key)).
local RateLimiter = {}
RateLimiter.__index = RateLimiter

export type Bucket = { tokens: number, last: number }

export type RateLimiter = typeof(setmetatable(
	{} :: { _rate: number, _burst: number, _clock: () -> number, _buckets: { [any]: Bucket } },
	RateLimiter
))

-- Refill `bucket` up to `now`, then spend one token. Creates the bucket full when nil. Returns (allowed, bucket).
function RateLimiter.take(bucket: Bucket?, now: number, rate: number, burst: number): (boolean, Bucket)
	local b: Bucket = bucket or { tokens = burst, last = now }
	local elapsed = math.max(0, now - b.last)
	b.tokens = math.min(burst, b.tokens + elapsed * rate)
	b.last = now
	if b.tokens >= 1 then
		b.tokens -= 1
		return true, b
	end
	return false, b
end

function RateLimiter.new(ratePerSecond: number, burst: number, clock: (() -> number)?): RateLimiter
	assert(ratePerSecond > 0 and burst >= 1, "[RateLimiter] rate must be > 0 and burst >= 1")
	return setmetatable({ _rate = ratePerSecond, _burst = burst, _clock = clock or os.clock, _buckets = {} }, RateLimiter)
end

-- True when `key` may act now (and spends a token).
function RateLimiter.check(self: RateLimiter, key: any): boolean
	local allowed, bucket = RateLimiter.take(self._buckets[key], self._clock(), self._rate, self._burst)
	self._buckets[key] = bucket
	return allowed
end

-- Forget a key (call on PlayerRemoving).
function RateLimiter.remove(self: RateLimiter, key: any)
	self._buckets[key] = nil
end

return RateLimiter
