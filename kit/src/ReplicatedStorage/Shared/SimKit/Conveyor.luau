--!strict
-- Shared/SimKit/Conveyor: the seeded unit stream of Steal-a formats (the carpet). Spawn k appears at
-- k * SpawnSeconds (server clock) and walks the authored waypoints for WalkSeconds. What spawn k is = a hash of
-- (seed, k), luck-adjusted by Rng.weights (the SAME table the Odds view shows), then one exclusive mutation roll,
-- rarest first. Pure: the shell (ConveyorService) clones pooled authored templates and moves them. Spec: SimWorld.
local Types = require(script.Parent.Types)
local Rng = require(script.Parent.Rng)

type Config = Types.Config

local Conveyor = {}

-- Conveyor entries (units with a Weight and a Price), sorted by id so every machine sees the same order.
function Conveyor.entries(cfg: Config): { Rng.Entry }
	local out: { Rng.Entry } = {}
	for id, def in cfg.Units do
		local w = def.Weight or 0
		if w > 0 and def.Price > 0 then
			table.insert(out, { id = id, weight = w })
		end
	end
	table.sort(out, function(a: Rng.Entry, b: Rng.Entry): boolean
		return a.id < b.id
	end)
	return out
end

function Conveyor.index(now: number, spawnSeconds: number): number
	return math.floor(now / spawnSeconds)
end

function Conveyor.spawnAt(index: number, spawnSeconds: number): number
	return index * spawnSeconds
end

-- 0..1 along the path; > 1 = walked off the end.
function Conveyor.progress(index: number, now: number, spawnSeconds: number, walkSeconds: number): number
	return (now - Conveyor.spawnAt(index, spawnSeconds)) / walkSeconds
end

-- Spawn indices on the belt right now, oldest first (at most maxOnBelt).
function Conveyor.active(now: number, spawnSeconds: number, walkSeconds: number, maxOnBelt: number): { number }
	local newest = Conveyor.index(now, spawnSeconds)
	local oldest = math.max(newest - maxOnBelt + 1, math.floor((now - walkSeconds) / spawnSeconds) + 1)
	local out = {}
	for k = oldest, newest do
		if Conveyor.progress(k, now, spawnSeconds, walkSeconds) <= 1 then
			table.insert(out, k)
		end
	end
	return out
end

-- Mutation for a roll r2 in [0, 1): exclusive, rarest first (Config order). "" = none.
function Conveyor.mutation(cfg: Config, r: number): string
	local acc = 0
	for _, m in cfg.Mutations do
		acc += m.Chance
		if r < acc then
			return m.Id
		end
	end
	return ""
end

-- (unitId, mutation) of spawn `index`. luck = the server luck (1 = none).
function Conveyor.roll(cfg: Config, seed: number, index: number, luck: number): (string?, string)
	local entries = Rng.weights(Conveyor.entries(cfg), luck, cfg.Conveyor.LuckMaxChance)
	local unitId = Rng.pick(entries, Rng.unit(seed, index, 1))
	return unitId, Conveyor.mutation(cfg, Rng.unit(seed, index, 2))
end

-- Percent per unit for the Odds view at this luck.
function Conveyor.odds(cfg: Config, luck: number): { [string]: number }
	return Rng.percents(Rng.weights(Conveyor.entries(cfg), luck, cfg.Conveyor.LuckMaxChance))
end

return Conveyor
