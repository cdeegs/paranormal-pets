--!strict
-- PurchaseService: the ONLY place developer products are granted. One MarketplaceService.ProcessReceipt for the game
-- (Roblox allows exactly one). Order (Roblox docs + ProfileStore docs, Tech - Monetization Code):
--   1. buyer in this server with a loaded profile, else NotProcessedYet (Roblox retries on a later join)
--   2. a Mock profile on a live server: NotProcessedYet (LiveGuard: never grant into a throwaway profile)
--   3. PurchaseId already granted: if its save was confirmed -> PurchaseGranted; else confirm the save first
--   4. grant (pcall, synchronous), remember the PurchaseId in the SAME profile (receipt ring), count RobuxSpent
--   5. DataService.SaveNow until the SAVED copy holds the PurchaseId -> only then PurchaseGranted, and only then the
--      buyer gets the PurchaseGranted remote (clients celebrate after the server confirms, never before)
-- Grants: (player, data, def, purchaseId) -> boolean. No yields, validate before mutating, money only through
-- EconomyService. Return false for "nothing to apply" (purchase kept, buyer told); error() to refuse (Roblox retries).
-- Port of race-ducks MonetizationService (receipt ring, unsaved re-confirm, inFlight guard, Studio Id-0 grants).
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Products = require(ReplicatedStorage.Shared.Config.Products)
local FlagsConfig = require(ReplicatedStorage.Shared.Config.Flags)
local ReceiptRing = require(ReplicatedStorage.Shared.ReceiptRing)
local LiveGuardRules = require(ReplicatedStorage.Shared.LiveGuardRules)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local FlagService = require(script.Parent.FlagService)

export type Grant = (player: Player, data: DataService.Data, def: Products.Product, purchaseId: string) -> boolean
type Decision = Enum.ProductPurchaseDecision

local PROFILE_WAIT_SECONDS = 10

local PurchaseService = {}

local grants: { [string]: Grant } = {}
-- Optional per-Kind check before the Robux prompt: returns a message to refuse with (shown to the buyer), or nil to allow.
export type Precheck = (player: Player, data: DataService.Data, def: Products.Product) -> string?
local prechecks: { [string]: Precheck } = {}
local keyById: { [number]: string } = {}
local keyOfDef: { [Products.Product]: string } = {}
local inFlight: { [string]: boolean } = {}
-- Granted here but the save holding the PurchaseId isn't confirmed yet: confirm (and tell the buyer) on the retry.
-- Pruned when the buyer leaves (the receipt ring in their saved profile already makes any later retry safe).
type Pending = { player: Player, key: string, applied: boolean }
local unsaved: { [string]: Pending } = {}
local restricted: { [Player]: boolean } = {}

local function notify(player: Player, text: string, kind: string)
	Net.Server.fire(player, "Notify", text, kind)
end

-- A game can refuse a purchase before the prompt (e.g. a Revive when there is nobody to revive), so no Robux is taken for nothing.
function PurchaseService.RegisterPrecheck(kind: string, check: Precheck)
	prechecks[kind] = check
end

function PurchaseService.RegisterGrant(kind: string, grant: Grant)
	assert(grants[kind] == nil, `[Purchase] grant for {kind} registered twice`)
	grants[kind] = grant
end

local function holds(purchaseId: string): (saved: any) -> boolean
	return function(saved: any): boolean
		return type(saved) == "table" and ReceiptRing.has(saved.Receipts, purchaseId)
	end
end

-- Paid random items are blocked where PolicyService restricts them (ArePaidRandomItemsRestricted); fails CLOSED on
-- live, open in Studio. Cached per player for the session.
local function isRestricted(player: Player): boolean
	local cached = restricted[player]
	if cached ~= nil then
		return cached
	end
	local ok, info = pcall(function(): { [string]: any }
		return PolicyService:GetPolicyInfoForPlayerAsync(player)
	end)
	if ok and type(info) == "table" then
		local value = info.ArePaidRandomItemsRestricted == true
		restricted[player] = value
		return value
	end
	return not RunService:IsStudio()
end

local function waitForData(player: Player): DataService.Data?
	local deadline = os.clock() + PROFILE_WAIT_SECONDS
	while player.Parent == Players and os.clock() < deadline do
		local data = DataService.Get(player)
		if data ~= nil then
			return data
		end
		task.wait(0.5)
	end
	return nil
end

-- Only after a confirmed save: the buyer's client may celebrate now (pending data deltas go first, so the client
-- already shows what was granted).
local function celebrate(player: Player, key: string, applied: boolean)
	DataService.Flush(player)
	if applied then
		Net.Server.fire(player, "PurchaseGranted", key, Products.Items[key].Name)
	else
		notify(player, "Your purchase went through, but there was nothing left to apply it to.", "Info")
	end
end

-- Steps 4-5 for one purchase. Shared by real receipts and Studio test grants.
local function fulfil(player: Player, data: DataService.Data, key: string, purchaseId: string, robux: number): Decision
	local def = Products.Items[key]
	local grant = grants[def.Kind]
	if grant == nil then
		warn(`[Purchase] no grant registered for kind {def.Kind} ({key}); left unprocessed`)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local applied = false
	if def.OneTime and data.OneTime[key] then
		applied = false -- already owned: keep the purchase, tell the buyer (the shop should have hidden it)
	else
		local ok, result = pcall(grant, player, data, def, purchaseId)
		if not ok then
			warn(`[Purchase] grant {key} failed for {player.Name}: {result}`)
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		applied = result ~= false
		if applied and def.OneTime then
			data.OneTime[key] = true
			DataService.Replicate(player, "OneTime")
		end
	end
	ReceiptRing.remember(data.Receipts, purchaseId, Products.ReceiptMemory)
	data.Stats.RobuxSpent += robux
	print(`[Purchase] {player.Name} {key} R${robux} ({purchaseId})`)
	if not DataService.SaveNow(player, holds(purchaseId)) then
		unsaved[purchaseId] = { player = player, key = key, applied = applied }
		warn(`[Purchase] save not confirmed yet for {key} ({purchaseId}); Roblox will retry`)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	celebrate(player, key, applied)
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

local function processReceipt(receiptInfo: { [string]: any }): Decision
	local userId: unknown = receiptInfo.PlayerId
	local productId: unknown = receiptInfo.ProductId
	if type(userId) ~= "number" or type(productId) ~= "number" then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local purchaseId = tostring(receiptInfo.PurchaseId)
	local spent: unknown = receiptInfo.CurrencySpent
	local robux = if type(spent) == "number" and spent == spent then spent else 0
	local player = Players:GetPlayerByUserId(userId)
	if player == nil then
		return Enum.ProductPurchaseDecision.NotProcessedYet -- bought outside the game or left: retried on a later join
	end
	local data = waitForData(player)
	if data == nil then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	if LiveGuardRules.holdReceipt(RunService:IsStudio(), DataService.IsMock(player)) then
		warn(`[Purchase] receipt {purchaseId} held: Mock profile on a live server`)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	if inFlight[purchaseId] then
		return Enum.ProductPurchaseDecision.NotProcessedYet -- Roblox retried while the first call is still saving
	end
	if ReceiptRing.has(data.Receipts, purchaseId) then
		if unsaved[purchaseId] == nil then
			return Enum.ProductPurchaseDecision.PurchaseGranted -- granted and saved before: never grant twice
		end
		inFlight[purchaseId] = true
		local saved = DataService.SaveNow(player, holds(purchaseId))
		inFlight[purchaseId] = nil
		if saved then
			local pending = unsaved[purchaseId]
			unsaved[purchaseId] = nil
			if pending then
				celebrate(pending.player, pending.key, pending.applied)
			end
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local key = keyById[productId]
	if key == nil then
		warn(`[Purchase] receipt for unknown product id {productId}; left unprocessed`)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	inFlight[purchaseId] = true
	local ok, decision = pcall(fulfil, player, data, key, purchaseId, robux)
	inFlight[purchaseId] = nil
	if not ok then
		warn(`[Purchase] ProcessReceipt failed for {key}: {decision}`)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	return decision
end

-- The client asked to buy: server-side checks first (flags, one-time, policy, Id), then the Robux prompt. The grant
-- happens only in processReceipt; PromptProductPurchaseFinished is never trusted.
function PurchaseService.Prompt(player: Player, key: string)
	local def = Products.Items[key]
	if def == nil then
		return
	end
	if not FlagService.On("Purchases") then
		notify(player, FlagsConfig.OffMessage, "Info")
		return
	end
	local data = DataService.Get(player)
	if data == nil then
		return
	end
	if def.OneTime and data.OneTime[key] then
		notify(player, "You already own that!", "Info")
		return
	end
	local precheck = prechecks[def.Kind]
	if precheck then
		local ok, refusal = pcall(precheck, player, data, def)
		if not ok or refusal ~= nil then
			notify(player, if ok and type(refusal) == "string" then refusal else "You can't buy that right now.", "Info")
			return
		end
	end
	if def.PaidRandom and isRestricted(player) then
		notify(player, "That item isn't available for your account.", "Info")
		return
	end
	if def.Id == 0 then
		if LiveGuardRules.mayGrantFree(RunService:IsStudio(), def.Id) then
			notify(player, `[Studio] {key} has no product id yet, so it's free here. Live servers hide it.`, "Info")
			task.spawn(fulfil, player, data, key, "Studio-" .. HttpService:GenerateGUID(false), 0)
		else
			notify(player, "That purchase is coming soon!", "Info")
		end
		return
	end
	MarketplaceService:PromptProductPurchase(player, def.Id)
end

-- True when this player may not buy paid random items (PolicyService ArePaidRandomItemsRestricted; fails closed on a
-- live server when the policy call errors). Shops hide such items; Prompt refuses them.
function PurchaseService.IsPaidRandomRestricted(player: Player): boolean
	return isRestricted(player)
end

local function forget(player: Player)
	restricted[player] = nil
	for purchaseId, pending in unsaved do
		if pending.player == player then
			unsaved[purchaseId] = nil
		end
	end
end

function PurchaseService.Init(_self: any)
	for key, def in Products.Items do
		keyOfDef[def] = key
		if def.Id ~= 0 then
			assert(keyById[def.Id] == nil, `[Purchase] product id {def.Id} used twice ({keyById[def.Id]}, {key})`)
			keyById[def.Id] = key
		end
	end
	-- Kind "Currency": coins through the one money path. Reason "Robux:<Key>" -> analytics IAP with the key as SKU.
	PurchaseService.RegisterGrant("Currency", function(player: Player, _data: DataService.Data, def: Products.Product, _purchaseId: string): boolean
		local amount = def.Amount
		if amount == nil or amount <= 0 then
			error(`Currency product {def.Name} has no Amount`) -- refuse: stays unprocessed until Config is fixed
		end
		return EconomyService.AddMoney(player, amount, "Robux:" .. (keyOfDef[def] or def.Name)) > 0
	end)
	Net.Server.on("RequestPurchase", Remotes.RequestPurchase, function(player: Player, key: string)
		PurchaseService.Prompt(player, key)
	end)
end

function PurchaseService.Start(_self: any)
	for key, def in Products.Items do
		if grants[def.Kind] == nil then
			warn(`[Purchase] {key}: kind {def.Kind} has no grant (PurchaseService.RegisterGrant), so it can never be granted`)
		end
	end
	MarketplaceService.ProcessReceipt = processReceipt
	Players.PlayerRemoving:Connect(forget)
	-- Clients hide paid random items with this attribute (the server still refuses them in Prompt).
	DataService.OnLoaded(function(player: Player)
		task.spawn(function()
			local value = isRestricted(player) -- yields (PolicyService)
			if player.Parent == Players then
				player:SetAttribute("PaidRandomRestricted", value)
			else
				restricted[player] = nil -- left during the policy call: keep no reference
			end
		end)
	end)
end

-- Exposed for specs/sims and the Studio admin "receipt" command: runs the whole paid path with a fake receipt.
PurchaseService._processReceipt = processReceipt
-- Specs: receipts granted here whose save is still unconfirmed (pruned when the buyer leaves).
function PurchaseService._unsavedCount(): number
	local n = 0
	for _ in unsaved do
		n += 1
	end
	return n
end

return PurchaseService
