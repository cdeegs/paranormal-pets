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
local DataService = require(script.Parent.Parent.DataService)
local EconomyService = require(script.Parent.Parent.EconomyService)

local ProgressionService = {}

local function petsOf(player: Player): any?
	local data: any = DataService.Get(player)
	return if data then data.Pets else nil
end

-- Returns this player's perk levels (perk id -> level). Empty before their data loads.
function ProgressionService.perksOf(player: Player): { [string]: number }
	local pets = petsOf(player)
	return if pets and pets.Perks then pets.Perks else {}
end

-- The run is over: turn the pool into stars and keep each in-run player's best. Returns the stars earned this run.
function ProgressionService.recordRun(players: { Player }, mapId: string, pool: number): number
	local earned = Rules.starsFor(mapId, pool)
	for _, player in players do
		local pets = petsOf(player)
		if pets then
			local best, improved = Rules.recordStars(pets.Stars, mapId, earned)
			player:SetAttribute("StarsTotal", Rules.totalStars(pets.Stars))
			if improved then
				DataService.Replicate(player, "Pets")
			end
			player:SetAttribute(`BestStars_{mapId}`, best)
		end
	end
	return earned
end

-- The coins a player earns for a run share, with their Golden Collar level.
function ProgressionService.boostedShare(player: Player, share: number): number
	return math.floor(share * Rules.coins(ProgressionService.perksOf(player)))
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
end

-- Start: tracks everyone's saved stars.
function ProgressionService:Start()
	Players.PlayerAdded:Connect(track)
	for _, player in Players:GetPlayers() do
		track(player)
	end
end

-- The map every lobby portal currently leads to.
function ProgressionService.currentMap(): string
	return Progression.CurrentMap
end

return ProgressionService
