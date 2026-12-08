--!strict
-- TableKit/Rng: a tiny deterministic random generator in pure Luau (Park-Miller "minimal standard", 31-bit).
-- Modes, bots and specs use it instead of Roblox `Random`, so a match replays identically in Studio and under
-- luau.exe from the same seed. All products stay below 2^53, so the math is exact in doubles.
-- Usage: local rng = Rng.new(seed); rng.int(1, 6); rng.number(); rng.range(1.5, 4); rng.chance(0.65);
-- rng.pick(list) :: string (pick is untyped so both Luau solvers accept it)

export type Rng = {
	seed: number,
	int: (min: number, max: number) -> number, -- uniform integer in [min, max]
	number: () -> number, -- uniform in [0, 1)
	range: (min: number, max: number) -> number, -- uniform real in [min, max)
	chance: (p: number) -> boolean, -- true with probability p
	pick: (list: { any }) -> any, -- uniform element; errors on an empty list (cast the result)
}

local MODULUS = 2147483647 -- 2^31 - 1
local MULTIPLIER = 48271

local Rng = {}

function Rng.new(seed: number): Rng
	-- Fold any number (os.clock fractions, negative ids, UserIds) into 1..MODULUS-1, mix it, then warm up: the first
	-- outputs of a Park-Miller generator seeded with a small number are tiny, which would bias chance() on seed 1.
	local state = (math.floor(math.abs(seed)) % MODULUS * 16807 + 1013904223) % MODULUS
	if state == 0 then
		state = 1
	end
	local function nextRaw(): number
		state = (state * MULTIPLIER) % MODULUS
		return state
	end
	local function number(): number
		return (nextRaw() - 1) / (MODULUS - 1)
	end
	local function int(min: number, max: number): number
		assert(max >= min, "Rng.int: max < min")
		return min + math.floor(number() * (max - min + 1))
	end
	local function range(min: number, max: number): number
		return min + number() * (max - min)
	end
	local function chance(p: number): boolean
		return number() < p
	end
	local function pick(list: { any }): any
		assert(#list > 0, "Rng.pick: empty list")
		return list[int(1, #list)]
	end
	for _ = 1, 8 do
		nextRaw()
	end
	return {
		seed = seed,
		int = int,
		number = number,
		range = range,
		chance = chance,
		pick = pick,
	}
end

return Rng
