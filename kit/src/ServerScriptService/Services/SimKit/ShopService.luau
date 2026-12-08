--!strict
-- SimKit/ShopService: the global restock shop and odds rolls.
--   * Restock (Shared/SimKit/Restock): the stock of cycle floor(serverTime / PeriodSeconds) is a hash of (Seed, cycle),
--     so every server sells the same stock and the countdown never restarts per join. Stock is per player (saved).
--   * Rolls (eggs, crates) cost in-game currency; odds come from Rng.weights with the player's luck (the same table
--     the client's Odds view shows). The server rolls with its own Random; clients send only the table id.
--   * Robux rolls are PAID RANDOM ITEMS: Config/SimKit.RobuxRolls maps a Config/Products key (Kind "SimRoll",
--     PaidRandom = true) to a roll table. PurchaseService.Prompt refuses them where PolicyService
--     ArePaidRandomItemsRestricted is true (fails closed live), and the grant re-checks it here.
-- Boot ORDER: "SimKit/ShopService" (after UnitService).
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Restock = require(ReplicatedStorage.Shared.SimKit.Restock)
local Rng = require(ReplicatedStorage.Shared.SimKit.Rng)
local Conveyor = require(ReplicatedStorage.Shared.SimKit.Conveyor)
local Units = require(ReplicatedStorage.Shared.SimKit.Units)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Products = require(ReplicatedStorage.Shared.Config.Products)
local SimCore = require(script.Parent.SimCore)
local UnitService = require(script.Parent.UnitService)
local EconomyService = require(script.Parent.Parent.EconomyService)
local DataService = require(script.Parent.Parent.DataService)
local PurchaseService = require(script.Parent.Parent.PurchaseService)

local Config = SimCore.Config

local ShopService = {}

local active = false
local random = Random.new()

local function nearShop(player: Player): boolean
	if Config.Shop.BuyDistance <= 0 then
		return true
	end
	for _, stand in CollectionService:GetTagged("SimKitShop") do
		if SimCore.distanceTo(player, stand) <= Config.Shop.BuyDistance then
			return true
		end
	end
	return false
end

-- Buy one of a restock item. (ok, reason)
function ShopService.BuyStock(player: Player, itemId: string): (boolean, string?)
	local sim = SimCore.data(player)
	local item = Restock.item(Config.Shop, itemId)
	if sim == nil or item == nil or not Config.Shop.Enabled then
		return false, "unknown"
	end
	local cycle = Restock.cycle(SimCore.now(), Config.Shop.PeriodSeconds)
	if Restock.left(sim, Config.Shop, cycle, itemId) <= 0 then
		return false, "soldOut"
	end
	if not nearShop(player) then
		return false, "far"
	end
	if item.Grant.Kind == "Unit" and not Units.hasRoom(sim, Config) then
		return false, "full"
	end
	if not EconomyService.SpendMoney(player, item.Price, "Shop:" .. item.Id) then
		return false, "money"
	end
	Restock.record(sim, cycle, itemId)
	if item.Grant.Kind == "Unit" then
		UnitService.Give(player, item.Grant.Id, "", "Stock")
	else
		UnitService.AddItem(player, item.Grant.Id, item.Grant.Count or 1)
	end
	UnitService.CountPurchase(player)
	SimCore.dirty(player)
	return true, nil
end

-- The roll table a player rolls on (luck-adjusted), shared with the Odds view.
function ShopService.RollEntries(tableId: string, luck: number): { Rng.Entry }
	local def = Config.Rolls[tableId]
	local entries: { Rng.Entry } = {}
	if def ~= nil then
		for _, e in def.Odds do
			table.insert(entries, { id = e.Unit, weight = e.Weight })
		end
	end
	return Rng.weights(entries, luck, Config.Conveyor.LuckMaxChance)
end

local function rollFor(player: Player, tableId: string, source: string): (string?, string)
	local unitId = Rng.pick(ShopService.RollEntries(tableId, SimCore.luck(player)), random:NextNumber())
	if unitId == nil then
		return nil, ""
	end
	local mut = Conveyor.mutation(Config, random:NextNumber())
	UnitService.Give(player, unitId, mut, source, true)
	local sim = SimCore.data(player)
	if sim ~= nil then
		sim.Stats.Rolls += 1
	end
	Net.Server.fire(player, "SimRolled", tableId, unitId, mut)
	return unitId, mut
end

-- One in-game-currency roll. (unitId?, reason?)
function ShopService.Roll(player: Player, tableId: string): (string?, string?)
	local def = Config.Rolls[tableId]
	local sim = SimCore.data(player)
	if def == nil or sim == nil then
		return nil, "unknown"
	end
	if not Units.hasRoom(sim, Config) then
		return nil, "full"
	end
	if not EconomyService.SpendMoney(player, def.Price, "Shop:" .. tableId) then
		return nil, "money"
	end
	UnitService.CountPurchase(player)
	local unitId = rollFor(player, tableId, "Roll")
	return unitId, nil
end

function ShopService.Init(_self: any)
	if not SimCore.installed() then
		SimCore.idleNote("ShopService")
		return
	end
	active = true
	Net.Server.on("SimBuyStock", Remotes.SimBuyStock, function(player: Player, itemId: string)
		local ok, reason = ShopService.BuyStock(player, itemId)
		if not ok and reason == "money" then
			SimCore.notify(player, `Not enough {Config.Names.Currency} yet!`, "Bad")
		elseif not ok and reason == "full" then
			SimCore.notify(player, `Your {Config.Names.Base} and backpack are full. Sell a {Config.Names.Unit} first.`, "Bad")
		end
	end)
	Net.Server.on("SimRollUnit", Remotes.SimRollUnit, function(player: Player, tableId: string)
		local unitId, reason = ShopService.Roll(player, tableId)
		if unitId == nil and reason == "money" then
			SimCore.notify(player, `Not enough {Config.Names.Currency} yet!`, "Bad")
		end
	end)
	-- Paid random items (Robux rolls): odds are public (Config/SimKit.Rolls, the Odds view); Prompt is policy-gated.
	-- The grant is synchronous (the unit is in the profile before PurchaseService confirms the save).
	local tableOf: { [Products.Product]: string } = {}
	for productKey, tableId in Config.RobuxRolls do
		local product = Products.Items[productKey]
		if product ~= nil then
			tableOf[product] = tableId
		end
	end
	PurchaseService.RegisterGrant("SimRoll", function(player: Player, _data: DataService.Data, def: Products.Product, _purchaseId: string): boolean
		local tableId = tableOf[def]
		if tableId == nil or Config.Rolls[tableId] == nil then
			error(`SimRoll product {def.Name} has no Config/SimKit.RobuxRolls entry`) -- refuse: Roblox retries after a fix
		end
		if PurchaseService.IsPaidRandomRestricted(player) then
			return false -- ArePaidRandomItemsRestricted: a paid random item is never granted there
		end
		UnitService.CountPurchase(player)
		return (rollFor(player, tableId :: string, "RobuxRoll")) ~= nil
	end)
end

function ShopService.Start(_self: any)
	if not active then
		return
	end
	for productKey, tableId in Config.RobuxRolls do
		assert(Config.Rolls[tableId] ~= nil, `[SimKit] RobuxRolls.{productKey} -> unknown roll table {tableId}`)
	end
end

return ShopService
