--!strict
-- Pets/BankRules: when something counts as banked at the van, as plain math (Batch 4). ExpeditionService decides with it;
-- no Instances here so the spec can test every rule outside Studio.
local Expedition = require(script.Parent.Parent.Config.Expedition)
local Creatures = require(script.Parent.Parent.Config.Creatures)
local Relics = require(script.Parent.Parent.Config.Relics)

export type BankCheck = {
	running: boolean, -- a run is on (nothing banks in the yard before it starts or after dawn)
	carried: boolean, -- the item is in someone's mouth
	thrown: boolean, -- the item is still flying
	distance: number, -- studs from the center of the bank zone (flat)
	restSeconds: number, -- how long the item has sat loose inside the zone
}

local BankRules = {}

-- Returns the coins an item is worth when banked (creature or relic), or nil for anything unknown.
function BankRules.valueOf(itemId: string): number?
	local creature = Creatures.ById[itemId]
	if creature then
		return creature.BankValue
	end
	local relic = Relics.ById[itemId]
	if relic then
		return relic.Value
	end
	return nil
end

-- True if this item banks right now. Auto: carried into the zone. Drop: loose and settled in the zone.
function BankRules.shouldBank(c: BankCheck): boolean
	if not c.running or c.distance > Expedition.BankZoneRadius then
		return false
	end
	if Expedition.Bank.Mode == "Auto" then
		return c.carried
	end
	return not c.carried and not c.thrown and c.restSeconds >= Expedition.Bank.DropSettleSeconds
end

-- Auto mode: a loose or flying item (not in a mouth) banks the moment it is this close to the bank disc, so a throw that hits
-- the boat is collected instead of bouncing away. `vertical` is how far above or below the disc it is.
function BankRules.looseItemBanks(running: boolean, carried: boolean, distance: number, vertical: number): boolean
	if not running or carried or Expedition.Bank.Mode ~= "Auto" then
		return false
	end
	return distance <= Expedition.Bank.ThrownBankRadius and math.abs(vertical) <= Expedition.Bank.VerticalReach
end

-- The "R" button: true if you can send your mouthful to the boat from this far (flat studs from the disc's center).
function BankRules.canSendFromRange(running: boolean, carrying: boolean, distance: number): boolean
	return running and carrying and distance <= Expedition.BankZoneRadius + Expedition.Bank.RemoteBankRange
end

-- Each player's share of the pool (rounded down). Every dog keeps Expedition.Bank.EachDogKeeps of the pool, never less than an even
-- split, so bringing friends never lowers your pay.
function BankRules.share(total: number, squadSize: number): number
	local even = total / math.max(1, squadSize)
	return math.floor(math.max(even, total * (Expedition.Bank.EachDogKeeps or 0)))
end

-- Picks an index from a list of weights. `roll` is 0 up to (not including) 1. Weight 0 is never picked; nil if all are 0.
function BankRules.pickWeighted(weights: { number }, roll: number): number?
	local sum = 0
	for _, w in weights do
		sum += math.max(0, w)
	end
	if sum <= 0 then
		return nil
	end
	local target = math.clamp(roll, 0, 0.999999) * sum
	for i, w in weights do
		target -= math.max(0, w)
		if target < 0 then
			return i
		end
	end
	return nil
end

return BankRules
