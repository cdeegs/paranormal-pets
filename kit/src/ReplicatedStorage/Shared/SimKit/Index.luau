--!strict
-- Shared/SimKit/Index: the collection book. Every unit id a player ever owned is marked; milestones (found count) pay
-- money once and/or add a permanent income bonus (Steal a X: 75% of an index gives +0.5x). Pure; spec: SimEconomy.
local Types = require(script.Parent.Types)

type SimData = Types.SimData
type Config = Types.Config
type Milestone = Types.Milestone

local Index = {}

-- True when this unit id is new to the book.
function Index.discover(sim: SimData, unitId: string): boolean
	if sim.Index[unitId] then
		return false
	end
	sim.Index[unitId] = true
	return true
end

-- (found, total): only ids that exist in Config count, so a removed unit never inflates the book.
function Index.count(sim: SimData, cfg: Config): (number, number)
	local found, total = 0, 0
	for id in cfg.Units do
		total += 1
		if sim.Index[id] then
			found += 1
		end
	end
	return found, total
end

-- Permanent additive income bonus from claimed milestones.
function Index.bonus(sim: SimData, cfg: Config): number
	local sum = 0
	for _, m in cfg.Index.Milestones do
		if sim.Milestones[m.Id] and m.Mult then
			sum += m.Mult
		end
	end
	return sum
end

function Index.find(cfg: Config, id: string): Milestone?
	for _, m in cfg.Index.Milestones do
		if m.Id == id then
			return m
		end
	end
	return nil
end

-- Milestones reached but not claimed, in Config order.
function Index.claimable(sim: SimData, cfg: Config): { Milestone }
	local found = Index.count(sim, cfg)
	local out: { Milestone } = {}
	for _, m in cfg.Index.Milestones do
		if not sim.Milestones[m.Id] and found >= m.Count then
			table.insert(out, m)
		end
	end
	return out
end

-- The next milestone not reached yet (for the HUD goal), or nil when every one is reached.
function Index.nextGoal(sim: SimData, cfg: Config): Milestone?
	local found = Index.count(sim, cfg)
	local best: Milestone? = nil
	for _, m in cfg.Index.Milestones do
		if found < m.Count and (best == nil or m.Count < (best :: Milestone).Count) then
			best = m
		end
	end
	return best
end

-- Marks a reached milestone claimed; returns it (the shell pays Money through EconomyService), or nil + reason.
function Index.claim(sim: SimData, cfg: Config, id: string): (Milestone?, string?)
	local m = Index.find(cfg, id)
	if m == nil then
		return nil, "unknown"
	end
	if sim.Milestones[id] then
		return nil, "claimed"
	end
	if (Index.count(sim, cfg)) < m.Count then
		return nil, "notYet"
	end
	sim.Milestones[id] = true
	return m, nil
end

return Index
