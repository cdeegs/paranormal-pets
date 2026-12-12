--!strict
-- ProgressionService: the reason to keep playing (Config/Progression).
--   * stars: at the end of a run the squad pool is turned into 0..3 stars for the map; every dog that was in the run keeps its best.
--   * perks: the Doghouse (lobby) sells permanent dog perks for coins (EconomyService is the only money path). The server owns every level.
--   * the other services ask here: perksOf(player) for the multipliers (Shared/Pets/ProgressionRules).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net.Net)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Progression = require(ReplicatedStorage.Shared.Config.Progression)
local Rules = require(ReplicatedStorage.Shared.Pets.ProgressionRules)
local Creatures = require(ReplicatedStorage.Shared.Config.Creatures)
local Relics = require(ReplicatedStorage.Shared.Config.Relics)
local DataService = require(script.Parent.Parent.DataService)
local EconomyService = require(script.Parent.Parent.EconomyService)
local PurchaseService = require(script.Parent.Parent.PurchaseService)
local PassService = require(script.Parent.Parent.PassService)
local ExtrasService = require(script.Parent.ExtrasService)
local ComebackService = require(script.Parent.ComebackService)
local OnboardingRules = require(ReplicatedStorage.Shared.Pets.OnboardingRules)

local ProgressionService = {}

local function petsOf(player: Player): any?
	local data: any = DataService.Get(player)
	return if data then data.Pets else nil
end

-- Returns this player's perk levels (perk id -> level). Empty before their data loads.
function ProgressionService.perksOf(player: Player): { [string]: number }
	local pets = petsOf(player)
	if pets == nil or pets.Perks == nil then
		return {}
	end
	-- shop levels + the equipped pet's levels + your squad role
	return Rules.merge(pets.Perks, Rules.bonusLevels(pets.Book or {}, pets.Pet or "", pets.Role or "", pets.Grow))
end

-- The squad role this player chose in the lobby ("Carrier", "Scout" or "Decoy").
function ProgressionService.roleOf(player: Player): string
	local pets = petsOf(player)
	return if pets and pets.Role and pets.Role ~= "" then pets.Role else "Carrier"
end

local function today(): number
	return math.floor(os.time() / 86400)
end

local function notify(player: Player, text: string, kind: string)
	Net.Server.fire(player, "Notify", text, kind)
end

local goalCoins: { [Player]: number } = {} -- daily goal coins paid since the last results card (the card adds them up for you)

-- Returns the daily goal coins this player earned since the last call, and starts the count again.
function ProgressionService.takeGoalCoins(player: Player): number
	local n = goalCoins[player] or 0
	goalCoins[player] = nil
	return n
end

-- Adds progress to today's contracts and pays any that finish.
local function progress(player: Player, event: string, amount: number)
	local pets = petsOf(player)
	if pets == nil or amount <= 0 then
		return
	end
	ExtrasService.weeklyProgress(player, event, amount)
	for _, c in Rules.addProgress(pets.Daily, event, amount) do
		EconomyService.AddMoney(player, c.Reward, "Contract")
		goalCoins[player] = (goalCoins[player] or 0) + c.Reward
		if OnboardingRules.unlocked(pets.Runs, "Today") then -- new players don't hear about jobs they can't see yet (Config/Onboarding)
			notify(player, `Daily goal done! +{c.Reward} coins`, "Reward")
		end
	end
	DataService.Replicate(player, "Pets")
end

-- The squad's streak level for a run that is about to start (the lowest streak among the dogs going in).
function ProgressionService.levelFor(players: { Player }): number
	local streaks: { number } = {}
	for _, player in players do
		local pets = petsOf(player)
		table.insert(streaks, if pets then pets.Streak or 0 else 0)
	end
	return Rules.squadLevel(streaks)
end

-- Something banked: counts toward everyone's daily contracts in the run.
function ProgressionService.onBanked(players: { Player }, itemId: string, value: number)
	ExtrasService.onBanked(players, itemId)
	ComebackService.onBanked(players, itemId) -- the Pet of the Week (Config/Comeback)
	for _, player in players do
		if Creatures.ById[itemId] then
			progress(player, "creature", 1)
		elseif Relics.ById[itemId] then
			progress(player, "relic", 1)
		end
		if itemId == "GoldenBone" then
			progress(player, "golden", 1)
		end
		progress(player, "coins", value)
	end
end

-- The run is over: turn the pool into stars, keep each in-run player's best, and move their streak (a star extends it, none resets it).
-- Returns the stars earned this run.
function ProgressionService.recordRun(players: { Player }, mapId: string, pool: number, level: number, squad: number?, freeStar: boolean?): number
	local earned = Rules.nightStars(mapId, pool, level, squad, freeStar)
	for _, player in players do
		local pets = petsOf(player)
		if pets then
			local best = Rules.recordStars(pets.Stars, mapId, earned)
			pets.Streak = Rules.nextStreak(pets.Streak or 0, earned)
			pets.BestStreak = math.max(pets.BestStreak or 0, pets.Streak)
			player:SetAttribute("StarsTotal", Rules.totalStars(pets.Stars))
			player:SetAttribute(`BestStars_{mapId}`, best)
			if earned >= 1 then
				progress(player, "clear", 1)
				if player:GetAttribute("Ghost") ~= true then
					progress(player, "survive", 1)
				end
			end
			DataService.Replicate(player, "Pets")
		end
	end
	return earned
end

-- The coins a player earns for a run share: Golden Collar + streak bonus + VIP added together, doubled while the boost runs.
function ProgressionService.boostedShare(player: Player, share: number, level: number): number
	local pets = petsOf(player)
	local boosted = pets ~= nil and (pets.BoostUntil or 0) > os.time()
	local vip = PassService.Owns(player, "VIP")
	return math.floor(share * Rules.payoutMultiplier(ProgressionService.perksOf(player), level, vip, boosted))
end

-- First join of the day: new contracts. (The login coins moved to the Daily Gifts ladder you claim yourself: ComebackService.)
local function dailyLogin(player: Player, pets: any)
	if Rules.loginUpdate(pets.Daily, today()) > 0 then
		DataService.Replicate(player, "Pets")
	end
end

-- Keeps the StarsTotal attribute (for any screen) in step with the saved stars.
local function track(player: Player)
	task.spawn(function()
		local pets: any = nil
		for _ = 1, 100 do
			pets = petsOf(player)
			if pets then
				break
			end
			task.wait(0.2)
		end
		if pets and player.Parent then
			player:SetAttribute("StarsTotal", Rules.totalStars(pets.Stars))
			dailyLogin(player, pets)
		end
	end)
end

-- Doghouse purchase: the next level of one perk. Only from the lobby (not mid-run), checked against the saved level and your coins.
local function onBuy(player: Player, perkId: string)
	local pets = petsOf(player)
	if pets == nil or player:GetAttribute("InMap") == true then
		return
	end
	local level = pets.Perks[perkId] or 0
	local cost = Rules.perkCost(perkId, level)
	if cost == nil then
		return
	end
	if EconomyService.SpendMoney(player, cost, `Shop:{perkId}`) then
		pets.Perks[perkId] = level + 1
		DataService.Replicate(player, "Pets")
	end
end

-- Init: the buy request. Must not yield.
function ProgressionService:Init()
	Net.Server.on("RequestBuyPerk", Remotes.RequestBuyPerk, onBuy)
	-- Paid products (Config/Products; id 0 = free in Studio, "Soon" live until the dashboard id is pasted in).
	PurchaseService.RegisterGrant("Boost", function(player: Player, _data: any, def: any, _purchaseId: string): boolean
		local pets = petsOf(player)
		if pets == nil then
			return false
		end
		pets.BoostUntil = math.max(os.time(), pets.BoostUntil or 0) + (def.Amount or 1800)
		DataService.Replicate(player, "Pets")
		return true
	end)
	PurchaseService.RegisterGrant("Form", function(player: Player, _data: any, def: any, _purchaseId: string): boolean
		local pets = petsOf(player)
		local formId: string? = nil
		for _, c in Creatures.List do
			if def.Name == `{c.DisplayName} Form` then
				formId = c.Id
			end
		end
		if pets == nil or formId == nil or pets.Forms[formId] == true then
			return false
		end
		pets.Forms[formId] = true
		DataService.Replicate(player, "Pets")
		Net.Server.fire(player, "FormUnlocked", formId)
		return true
	end)
end

-- Start: tracks everyone's saved stars.
function ProgressionService:Start()
	Players.PlayerAdded:Connect(track)
	for _, player in Players:GetPlayers() do
		track(player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		goalCoins[player] = nil
	end)
	-- A perk that left the shop (Config/Progression.RetiredPerks) pays back every coin spent on it, once.
	DataService.OnLoaded(function(player: Player)
		local pets = petsOf(player)
		if pets == nil or pets.Perks == nil then
			return
		end
		for perkId, costs in Progression.RetiredPerks do
			local level = pets.Perks[perkId]
			if type(level) == "number" and level > 0 then
				local back = 0
				for i = 1, math.min(math.floor(level), #costs) do
					back += costs[i]
				end
				pets.Perks[perkId] = nil
				EconomyService.AddMoney(player, back, "PerkRefund")
				DataService.Replicate(player, "Pets")
				notify(player, `An old upgrade was retired: +{back} coins back!`, "Reward")
			end
		end
	end)
end

-- The map every lobby portal currently leads to.
function ProgressionService.currentMap(): string
	return Progression.CurrentMap
end

return ProgressionService
