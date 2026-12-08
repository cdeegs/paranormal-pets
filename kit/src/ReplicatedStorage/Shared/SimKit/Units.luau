--!strict
-- Shared/SimKit/Units: owned units, slots, the backpack, stackable items and income. Pure: operates on the saved
-- SimData (Shared/Types) with Config/SimKit; the shell (UnitService) replicates and pays.
--   income/s = sum(placed unit Income x mutation Mult) x (1 + rebirth bonus + index bonus) x pass multiplier
-- (additive bonuses as in Steal a Brainrot; the x2 pass multiplies the total, matching tools/econ "mult income x2").
-- Spec: SimEconomy.
local Types = require(script.Parent.Types)
local Rebirth = require(script.Parent.Rebirth)
local Index = require(script.Parent.Index)

type SimData = Types.SimData
type SimUnit = Types.SimUnit
type Config = Types.Config

local Units = {}

function Units.def(cfg: Config, unitId: string): Types.UnitDef?
	return cfg.Units[unitId]
end

function Units.slots(sim: SimData, cfg: Config): number
	return Rebirth.slots(sim.Rebirths, cfg)
end

function Units.mutation(cfg: Config, mut: string): Types.Mutation?
	for _, m in cfg.Mutations do
		if m.Id == mut then
			return m
		end
	end
	return nil
end

function Units.mutMult(cfg: Config, mut: string): number
	local m = Units.mutation(cfg, mut)
	return if m then m.Mult else 1
end

-- (uid, unit) in a placed slot, or nil.
function Units.atSlot(sim: SimData, slot: number): (string?, SimUnit?)
	for uid, u in sim.Units do
		if u.Slot == slot then
			return uid, u
		end
	end
	return nil, nil
end

-- (placed, backpack) counts.
function Units.counts(sim: SimData): (number, number)
	local placed, packed = 0, 0
	for _, u in sim.Units do
		if u.Slot > 0 then
			placed += 1
		else
			packed += 1
		end
	end
	return placed, packed
end

function Units.freeSlot(sim: SimData, cfg: Config): number?
	local used: { [number]: boolean } = {}
	for _, u in sim.Units do
		if u.Slot > 0 then
			used[u.Slot] = true
		end
	end
	for slot = 1, Units.slots(sim, cfg) do
		if not used[slot] then
			return slot
		end
	end
	return nil
end

-- Can this player take one more unit (a free slot, or room in the backpack)?
function Units.hasRoom(sim: SimData, cfg: Config): boolean
	if Units.freeSlot(sim, cfg) ~= nil then
		return true
	end
	local _, packed = Units.counts(sim)
	return packed < cfg.Slots.Backpack
end

-- Adds a unit: first free slot, else the backpack. (uid, slot) or (nil, "full" | "unknown").
function Units.add(sim: SimData, cfg: Config, unitId: string, mut: string, now: number): (string?, number | string)
	if cfg.Units[unitId] == nil then
		return nil, "unknown"
	end
	local slot = Units.freeSlot(sim, cfg)
	if slot == nil then
		local _, packed = Units.counts(sim)
		if packed >= cfg.Slots.Backpack then
			return nil, "full"
		end
		slot = 0
	end
	local uid = "u" .. sim.NextUid
	sim.NextUid += 1
	sim.Units[uid] = { Id = unitId, Slot = slot :: number, Mut = mut, At = now }
	return uid, slot :: number
end

function Units.remove(sim: SimData, uid: string): SimUnit?
	local u = sim.Units[uid]
	sim.Units[uid] = nil
	return u
end

-- Moves a unit to a slot (0 = backpack). A unit already in that slot swaps into the mover's old place.
function Units.place(sim: SimData, cfg: Config, uid: string, slot: number): (boolean, string?)
	local u = sim.Units[uid]
	if u == nil then
		return false, "unknown"
	end
	if slot < 0 or slot > Units.slots(sim, cfg) or slot ~= math.floor(slot) then
		return false, "slot"
	end
	if slot == u.Slot then
		return true, nil
	end
	if slot == 0 then
		local _, packed = Units.counts(sim)
		if packed >= cfg.Slots.Backpack then
			return false, "full"
		end
		u.Slot = 0
		return true, nil
	end
	local otherUid, other = Units.atSlot(sim, slot)
	if other ~= nil and otherUid ~= uid then
		other.Slot = u.Slot
	end
	u.Slot = slot
	return true, nil
end

function Units.unitIncome(cfg: Config, u: SimUnit): number
	local d = cfg.Units[u.Id]
	return if d then d.Income * Units.mutMult(cfg, u.Mut) else 0
end

-- Income before multipliers: placed units only (backpack units earn nothing).
function Units.baseIncome(sim: SimData, cfg: Config): number
	local sum = 0
	for _, u in sim.Units do
		if u.Slot > 0 then
			sum += Units.unitIncome(cfg, u)
		end
	end
	return sum
end

function Units.passMult(cfg: Config, owned: { [string]: boolean }): number
	local m = 1
	for key, mult in cfg.Income.PassMultipliers do
		if owned[key] then
			m *= mult
		end
	end
	return m
end

function Units.multiplier(sim: SimData, cfg: Config, owned: { [string]: boolean }): number
	return (1 + Rebirth.bonus(sim.Rebirths, cfg) + Index.bonus(sim, cfg)) * Units.passMult(cfg, owned)
end

function Units.income(sim: SimData, cfg: Config, owned: { [string]: boolean }): number
	return Units.baseIncome(sim, cfg) * Units.multiplier(sim, cfg, owned)
end

function Units.sellValue(cfg: Config, u: SimUnit): number
	local d = cfg.Units[u.Id]
	if d == nil then
		return 0
	end
	local base = d.Sell or d.Price * cfg.Slots.SellShare
	return math.floor(base * Units.mutMult(cfg, u.Mut))
end

-- The lowest-income placed unit (the one a "sell weakest" or "replace" flow targets).
function Units.weakest(sim: SimData, cfg: Config): string?
	local best: string? = nil
	local bestIncome = math.huge
	for uid, u in sim.Units do
		local inc = Units.unitIncome(cfg, u)
		if u.Slot > 0 and inc < bestIncome then
			best, bestIncome = uid, inc
		end
	end
	return best
end

-- Stackable items (seeds, eggs, gear) ------------------------------------------------------------------------------
function Units.itemCount(sim: SimData, id: string): number
	return sim.Items[id] or 0
end

function Units.addItem(sim: SimData, id: string, n: number)
	if n > 0 and n == math.floor(n) then
		sim.Items[id] = (sim.Items[id] or 0) + n
	end
end

function Units.removeItem(sim: SimData, id: string, n: number): boolean
	local have = sim.Items[id] or 0
	if n <= 0 or n ~= math.floor(n) or have < n then
		return false
	end
	(sim.Items :: any)[id] = if have == n then nil else (have :: number) - n -- nil removes the entry (old solver can't type a nil write)
	return true
end

-- Money waiting on the collect pad after `seconds` of income, with the optional cap (Income.BankCapSeconds).
function Units.bankAfter(bank: number, perSecond: number, seconds: number, cfg: Config): number
	local next = bank + perSecond * seconds
	local cap = cfg.Income.BankCapSeconds
	if cap > 0 then
		next = math.min(next, math.max(bank, perSecond * cap))
	end
	return next
end

return Units
