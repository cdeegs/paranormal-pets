--!strict
-- ComebackService: reasons to come back tomorrow (Config/Comeback).
--   * Daily Gifts: RequestClaimGift claims today's gift on the 7-day ladder (the server checks the day; one missed day is forgiven).
--   * Pet of the Week: eventPet() names it (CreatureService puts one in every night, ExpeditionService pays it EventValue x);
--     onBanked counts rescues and pays the 1 / 3 / 5 steps, the last one its Moonlit version for your Book.
-- Depends only on data and economy services, so Progression and Expedition can call it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Net = require(ReplicatedStorage.Shared.Net.Net)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Comeback = require(ReplicatedStorage.Shared.Config.Comeback)
local Creatures = require(ReplicatedStorage.Shared.Config.Creatures)
local Rules = require(ReplicatedStorage.Shared.Pets.ComebackRules)
local DataService = require(script.Parent.Parent.DataService)
local EconomyService = require(script.Parent.Parent.EconomyService)

local ComebackService = {}

local function petsOf(player: Player): any?
	local data: any = DataService.Get(player)
	return if data then data.Pets else nil
end

local function notify(player: Player, text: string, kind: string)
	Net.Server.fire(player, "Notify", text, kind)
end

-- Older saves: Reconcile fills these, this is only a safety net.
local function ensure(pets: any)
	pets.Gift = pets.Gift or { Last = 0, Streak = 0, Forgiven = false }
	pets.Treats = pets.Treats or 0
	pets.EventWeek = pets.EventWeek or { Week = 0, Count = 0, Got = {} }
	pets.EventWeek.Got = pets.EventWeek.Got or {}
end

-- Adds treats (gifts, the Pet of the Week, the Treat Bag).
function ComebackService.addTreats(player: Player, n: number)
	local pets = petsOf(player)
	if pets == nil or n <= 0 then
		return
	end
	ensure(pets)
	pets.Treats += n
	DataService.Replicate(player, "Pets")
end

-- This week's Pet of the Week (creature id).
function ComebackService.eventPet(): string
	return Rules.eventPet(Rules.week(os.time()))
end

local function onClaim(player: Player)
	local pets = petsOf(player)
	if pets == nil then
		return
	end
	ensure(pets)
	local gift, day, saved = Rules.claim(pets.Gift, Rules.day(os.time()))
	if gift == nil then
		return
	end
	EconomyService.AddMoney(player, gift.Coins, "DailyReward")
	if gift.Treats and gift.Treats > 0 then
		pets.Treats += gift.Treats
	end
	DataService.Replicate(player, "Pets")
	if saved then
		notify(player, "Old Wick saved your streak!", "Good")
	end
	notify(player, `Day {day} gift! +{gift.Coins} coins{if gift.Treats then ` +{gift.Treats} treats` else ""}`, "Reward")
end

-- Something was banked by the squad: a Pet of the Week counts for every dog in the run.
function ComebackService.onBanked(players: { Player }, itemId: string)
	if itemId ~= ComebackService.eventPet() then
		return
	end
	local week = Rules.week(os.time())
	for _, player in players do
		local pets = petsOf(player)
		if pets == nil then
			continue
		end
		ensure(pets)
		Rules.ensureWeek(pets.EventWeek, week)
		for _, step in Rules.addRescue(pets.EventWeek) do
			if step.Coins then
				EconomyService.AddMoney(player, step.Coins, "WeeklyEvent")
				notify(player, `Pet of the Week x{step.Need}! +{step.Coins} coins`, "Reward")
			end
			if step.Treats then
				pets.Treats += step.Treats
				notify(player, `Pet of the Week x{step.Need}! +{step.Treats} treats`, "Reward")
			end
			if step.Variant then
				local variantId = step.Variant .. itemId
				if Creatures.ById[variantId] then
					pets.Book[variantId] = (pets.Book[variantId] or 0) + 1
					notify(player, `You got {Creatures.ById[variantId].DisplayName}!`, "Reward")
				end
			end
		end
		DataService.Replicate(player, "Pets")
	end
end

-- Init: the claim remote, and the week's pet for every screen. Must not yield.
function ComebackService:Init()
	Net.Server.on("RequestClaimGift", Remotes.RequestClaimGift, onClaim)
end

-- Start: keeps Workspace.PetOfWeek current (the lobby panel and the night tag read it).
function ComebackService:Start()
	task.spawn(function()
		while true do
			Workspace:SetAttribute("PetOfWeek", ComebackService.eventPet())
			Workspace:SetAttribute("PetOfWeekEnds", (Rules.week(os.time()) + 1) * 604800)
			task.wait(60)
		end
	end)
end

return ComebackService
