--!strict
-- Shared/SimKit/Rng: a stateless 32-bit hash RNG. Pure and identical on every server and client (no Random, no
-- os.clock), so a clock-seeded restock or a seeded conveyor gives the same answer everywhere and specs replay exactly.
-- hash(seed, a, b) -> uint32 (murmur3 fmix32 chain); unit(seed, a, b) -> [0, 1).
-- Luck (pitfall "stale odds": ONE adjusted table feeds both the Odds view and the roll): weights(entries, luck, max)
-- multiplies the weight of every entry whose BASE chance is <= max by `luck`, then renormalizes.
local Rng = {}

local TWO32 = 4294967296

-- a * b mod 2^32 without losing precision (a, b < 2^32; every partial product stays < 2^53).
local function mul32(a: number, b: number): number
	local lo = bit32.band(a, 0xFFFF) * b
	local hi = bit32.band(bit32.rshift(a, 16) * b, 0xFFFF)
	return (lo + hi * 65536) % TWO32
end

local function fmix(h: number): number
	h = bit32.bxor(h, bit32.rshift(h, 16))
	h = mul32(h, 0x85EBCA6B)
	h = bit32.bxor(h, bit32.rshift(h, 13))
	h = mul32(h, 0xC2B2AE35)
	h = bit32.bxor(h, bit32.rshift(h, 16))
	return h
end

local function u32(n: number): number
	return math.floor(n) % TWO32
end

function Rng.hash(seed: number, a: number, b: number?): number
	local h = fmix(bit32.bxor(u32(seed), 0x9E3779B9))
	h = fmix(bit32.bxor(h, u32(a)))
	h = fmix(bit32.bxor(h, u32((b or 0) + 0x632BE5AB)))
	return h
end

function Rng.unit(seed: number, a: number, b: number?): number
	return Rng.hash(seed, a, b) / TWO32
end

-- A stable number from a string (JobId, item ids), for seeds.
function Rng.fromString(text: string): number
	local h = 2166136261
	for i = 1, #text do
		h = mul32(bit32.bxor(h, string.byte(text, i)), 16777619)
	end
	return h
end

export type Entry = { id: string, weight: number }

-- Luck-adjusted copy of `entries` (weights > 0 only). luck <= 1 or maxChance <= 0 leaves the weights unchanged.
function Rng.weights(entries: { Entry }, luck: number, maxChance: number): { Entry }
	local total = 0
	for _, e in entries do
		if e.weight > 0 then
			total += e.weight
		end
	end
	local out: { Entry } = {}
	for _, e in entries do
		if e.weight > 0 then
			local boosted = luck > 1 and maxChance > 0 and total > 0 and e.weight / total <= maxChance
			table.insert(out, { id = e.id, weight = if boosted then e.weight * luck else e.weight })
		end
	end
	return out
end

-- Percent per entry (sums to 100), for the Odds view. Same table the roll uses.
function Rng.percents(entries: { Entry }): { [string]: number }
	local total = 0
	for _, e in entries do
		total += e.weight
	end
	local out: { [string]: number } = {}
	for _, e in entries do
		out[e.id] = if total > 0 then e.weight / total * 100 else 0
	end
	return out
end

-- Weighted pick with r in [0, 1). nil only for an empty table.
function Rng.pick(entries: { Entry }, r: number): string?
	local total = 0
	for _, e in entries do
		total += e.weight
	end
	if total <= 0 then
		return nil
	end
	local target = r * total
	local acc = 0
	for _, e in entries do
		acc += e.weight
		if target < acc then
			return e.id
		end
	end
	return entries[#entries].id
end

return Rng
