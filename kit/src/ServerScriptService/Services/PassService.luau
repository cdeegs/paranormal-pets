--!strict
-- PassService: Roblox is the only judge of game-pass ownership (Game Bible 45).
--   * on join every pass in Config/Products.Passes is checked with UserOwnsGamePassAsync (TRIES attempts with
--     backoff). Yes -> owned. An API failure changes NOTHING (never revoke on an error).
--   * results are cached for the session in the Player attribute `Pass_<Key>` that server effects and client UI read
--   * PromptGamePassPurchaseFinished is only a CLAIM (it starts in the buyer's client): it starts a verification poll
--     and only Roblox's "yes" grants. Studio test purchases grant at once (they never become real ownership).
--   * free trials (live 2026-12-02, opt-in per pass): during a one-session trial UserOwnsGamePassAsync is true, so the
--     pass works as usual, but GetPassOwnershipAsync says Owned = false. PassService.IsTrial / the `PassTrial_<Key>`
--     attribute / OnGranted's `trial` argument let game code skip PERMANENT grants (currency, saved items) for trials.
--     Docs: production/monetization/passes#free-trials.
-- Compact port of race-ducks PassService + PassVerify (Tech - Monetization Code §4).
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Products = require(ReplicatedStorage.Shared.Config.Products)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local Net = require(ReplicatedStorage.Shared.Net.Net)

local TRIES = 3
local RETRY_SECONDS = 2
local VERIFY_SECONDS = 60
local VERIFY_EVERY = 5

local PassService = {}

local grantedSignal = Signal.new() -- (player, key)
local keyById: { [number]: string } = {}
local verifying: { [Player]: { [string]: boolean } } = {}

function PassService.Owns(player: Player, key: string): boolean
	local value: unknown = player:GetAttribute("Pass_" .. key)
	return value == true
end

-- true while the player only has the pass through a free trial (benefits on, permanent grants off).
function PassService.IsTrial(player: Player, key: string): boolean
	local value: unknown = player:GetAttribute("PassTrial_" .. key)
	return value == true
end

-- fn(player, key, trial) when a pass becomes owned this session (bought now, found on join, or a free trial started).
-- Grant permanent rewards (currency, saved items) only when trial is false.
function PassService.OnGranted(fn: (player: Player, key: string, trial: boolean) -> ()): Signal.Connection
	return grantedSignal:Connect(fn)
end

-- true / false = Roblox answered; nil = the API failed every try, so change nothing.
local function ownsAsync(player: Player, passId: number): boolean?
	for attempt = 1, TRIES do
		local ok, result = pcall(function(): boolean
			return MarketplaceService:UserOwnsGamePassAsync(player.UserId, passId)
		end)
		if ok then
			return result == true
		end
		if attempt < TRIES then
			task.wait(RETRY_SECONDS * attempt)
		end
		if player.Parent ~= Players then
			return nil
		end
	end
	return nil
end

-- "owned" = bought (GetPassOwnershipAsync Owned), "trial" = free-trial access only (Active, not Owned),
-- nil = unknown (the API failed every try). Studio test purchases and id 0 count as owned.
local function purchaseStateAsync(player: Player, passId: number): string?
	if RunService:IsStudio() or passId == 0 then
		return "owned"
	end
	for attempt = 1, TRIES do
		local ok, ownership = pcall(function(): { [string]: any }
			return MarketplaceService:GetPassOwnershipAsync(player, passId)
		end)
		if ok and type(ownership) == "table" then
			return if ownership.Owned == true then "owned" else "trial"
		end
		if player.Parent ~= Players then
			return nil
		end
		if attempt < TRIES then
			task.wait(RETRY_SECONDS * attempt)
		end
	end
	return nil
end

local function isPurchased(player: Player, key: string): boolean
	return PassService.Owns(player, key) and not PassService.IsTrial(player, key)
end

local confirmLater: (player: Player, key: string) -> ()

-- Grants access, and tells listeners whether it is a confirmed purchase. Unknown ownership is treated like a
-- trial (benefits on, permanent grants off) and re-checked in the background, so a paid pass is never reported
-- as bought without Roblox's Owned = true. A trial that converts to a purchase fires OnGranted again with false.
local function grant(player: Player, key: string, bought: boolean)
	if player.Parent ~= Players or isPurchased(player, key) then
		return
	end
	local def = Products.Passes[key]
	local state = purchaseStateAsync(player, if def then def.Id else 0)
	if player.Parent ~= Players or isPurchased(player, key) then
		return
	end
	local trial = state ~= "owned"
	if trial and PassService.Owns(player, key) then
		return -- still trial access: nothing new to announce
	end
	player:SetAttribute("PassTrial_" .. key, if trial then true else nil)
	player:SetAttribute("Pass_" .. key, true)
	grantedSignal:Fire(player, key, trial)
	if state == nil then
		task.spawn(confirmLater, player, key)
	end
	if bought and not trial then
		Net.Server.fire(player, "PurchaseGranted", key, if def then def.Name else key)
		print(`[Purchase] {player.Name} pass {key}`)
	end
end

local confirming: { [Player]: { [string]: boolean } } = {}

-- Ownership was unknown at grant time: keep asking for a while; Owned = true upgrades the trial-like grant.
confirmLater = function(player: Player, key: string)
	local mine = confirming[player] or {}
	confirming[player] = mine
	if mine[key] then
		return
	end
	mine[key] = true
	local def = Products.Passes[key]
	local deadline = os.clock() + VERIFY_SECONDS
	while player.Parent == Players and os.clock() < deadline and PassService.IsTrial(player, key) do
		task.wait(VERIFY_EVERY)
		if purchaseStateAsync(player, if def then def.Id else 0) == "owned" then
			grant(player, key, false)
		end
	end
	mine[key] = nil
end

local function checkAll(player: Player)
	for key, def in Products.Passes do
		if def.Id ~= 0 and ownsAsync(player, def.Id) == true then
			grant(player, key, false)
		end
	end
end

-- Poll Roblox for a while after a purchase claim (ownership can take seconds to show up). One loop per pass.
local function verifyClaim(player: Player, key: string, passId: number)
	local mine = verifying[player] or {}
	verifying[player] = mine
	if mine[key] then
		return
	end
	mine[key] = true
	local deadline = os.clock() + VERIFY_SECONDS
	-- Also runs when a free trial starts (Roblox fires PromptGamePassPurchaseFinished with success for it) and when
	-- a trial converts to a purchase: it stops once the pass is a confirmed purchase or the window ends.
	while player.Parent == Players and os.clock() < deadline and not isPurchased(player, key) do
		if ownsAsync(player, passId) == true then
			grant(player, key, true)
			if isPurchased(player, key) then
				break
			end
		end
		task.wait(VERIFY_EVERY)
	end
	mine[key] = nil
	if player.Parent == Players and not PassService.Owns(player, key) then
		warn(`[Pass] {player.Name} ({player.UserId}) claimed {key} but Roblox says not owned`)
	end
end

function PassService.Init(_self: any)
	for key, def in Products.Passes do
		if def.Id ~= 0 then
			assert(keyById[def.Id] == nil, `[Pass] pass id {def.Id} used twice`)
			keyById[def.Id] = key
		end
	end
end

function PassService.Start(_self: any)
	Players.PlayerAdded:Connect(checkAll)
	for _, player in Players:GetPlayers() do
		task.spawn(checkAll, player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		verifying[player] = nil
		confirming[player] = nil
	end)
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, passId: number, purchased: boolean)
		local key = keyById[passId]
		if not purchased or key == nil then
			return
		end
		if RunService:IsStudio() then
			grant(player, key, true)
		else
			task.spawn(verifyClaim, player, key, passId)
		end
	end)
end

return PassService
