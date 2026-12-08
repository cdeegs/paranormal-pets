--!strict
-- Shared/SimKit/Restock: the global restock shop (Grow a Garden seed shop, Steal a X gear stand). Pure and clock-seeded:
-- cycle = floor(serverTime / PeriodSeconds) with workspace:GetServerTimeNow(), and the stock of a cycle is a hash of
-- (Seed, cycle, item) -> EVERY server and every client compute the same stock and the same countdown, and a timer
-- never restarts per join (Bible 46: real timers, no fake urgency). Stock is per player (bought counts are saved in
-- SimData.Shop and reset when the cycle changes). Spec: SimWorld.
local Types = require(script.Parent.Types)
local Rng = require(script.Parent.Rng)

type SimData = Types.SimData
type ShopItem = Types.ShopItem
type ShopConfig = Types.ShopConfig

local Restock = {}

function Restock.cycle(now: number, period: number): number
	return math.floor(now / period)
end

-- Server time when the current stock is replaced.
function Restock.endsAt(now: number, period: number): number
	return (Restock.cycle(now, period) + 1) * period
end

function Restock.item(shop: ShopConfig, id: string): ShopItem?
	for _, item in shop.Items do
		if item.Id == id then
			return item
		end
	end
	return nil
end

-- Stock of one item in a cycle (0 = not in stock this time).
function Restock.stockOf(shop: ShopConfig, cycle: number, index: number): number
	local item = shop.Items[index]
	if item == nil then
		return 0
	end
	if Rng.unit(shop.Seed, cycle, index * 2) >= item.Chance then
		return 0
	end
	local span = math.max(0, item.Max - item.Min)
	return item.Min + math.floor(Rng.unit(shop.Seed, cycle, index * 2 + 1) * (span + 1))
end

-- { [itemId] = stock } for every item in stock this cycle.
function Restock.stock(shop: ShopConfig, cycle: number): { [string]: number }
	local out: { [string]: number } = {}
	for i, item in shop.Items do
		local n = Restock.stockOf(shop, cycle, i)
		if n > 0 then
			out[item.Id] = n
		end
	end
	return out
end

-- Units still buyable by this player this cycle.
function Restock.left(sim: SimData, shop: ShopConfig, cycle: number, id: string): number
	local stock = Restock.stock(shop, cycle)[id] or 0
	local bought = if sim.Shop.Cycle == cycle then sim.Shop.Bought[id] or 0 else 0
	return math.max(0, stock - bought)
end

-- Records one purchase (call only after Restock.left > 0 and the money was spent).
function Restock.record(sim: SimData, cycle: number, id: string)
	if sim.Shop.Cycle ~= cycle then
		sim.Shop.Cycle = cycle
		table.clear(sim.Shop.Bought)
	end
	sim.Shop.Bought[id] = (sim.Shop.Bought[id] or 0) + 1
end

-- Appearance chance per item in percent, for the shop's Odds view (Bible 48b style transparency).
function Restock.odds(shop: ShopConfig): { { Id: string, Name: string, Rarity: string, Percent: number } }
	local out = {}
	for _, item in shop.Items do
		table.insert(out, { Id = item.Id, Name = item.Name, Rarity = item.Rarity, Percent = math.clamp(item.Chance, 0, 1) * 100 })
	end
	return out
end

return Restock
