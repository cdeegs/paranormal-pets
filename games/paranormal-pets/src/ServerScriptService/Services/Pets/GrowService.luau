--!strict
-- GrowService: things to spend coins on between nights (Config/PetGrow, Config/Extras.Cosmetics). Lobby only.
--   * RequestGrowPet(id): grows a rescued pet one stage (Big, Glowing, Mega) for coins + treats, once its pet level is high
--     enough. Each stage adds a perk level while it follows you (ProgressionRules.bonusLevels) and makes it bigger.
--   * RequestBuySnack(id): a Lucky Bone (+25% coins on your next night, up to 3 saved) or a Treat Bag (3 treats).
--   * RequestBuyCosmetic(id): a coin cosmetic from the Wardrobe (the ones with Coins).
--   * RequestNamePet(id): gives a rescued pet a new name from Config/PetNames (free; nothing is typed).
-- useLucky is called by ExpeditionService when it pays a dog for a night.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net.Net)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local PetGrow = require(ReplicatedStorage.Shared.Config.PetGrow)
local Extras = require(ReplicatedStorage.Shared.Config.Extras)
local Creatures = require(ReplicatedStorage.Shared.Config.Creatures)
local Rules = require(ReplicatedStorage.Shared.Pets.ProgressionRules)
local DataService = require(script.Parent.Parent.DataService)
local EconomyService = require(script.Parent.Parent.EconomyService)
local ExtrasService = require(script.Parent.ExtrasService)
local PetFollowService = require(script.Parent.PetFollowService)

local GrowService = {}

local function petsOf(player: Player): any?
	local data: any = DataService.Get(player)
	return if data then data.Pets else nil
end

local function notify(player: Player, text: string, kind: string)
	Net.Server.fire(player, "Notify", text, kind)
end

-- Shopping is for the lobby (not during a night).
local function inLobby(player: Player): boolean
	return player:GetAttribute("InMap") ~= true
end

local function ensure(pets: any)
	pets.Grow = pets.Grow or {}
	pets.Treats = pets.Treats or 0
	pets.Lucky = pets.Lucky or 0
end

local function onGrow(player: Player, id: string)
	local pets = petsOf(player)
	local creature = Creatures.ById[id]
	if pets == nil or creature == nil or not inLobby(player) or (pets.Book[id] or 0) < 1 then
		return
	end
	ensure(pets)
	local stage, ready = Rules.nextGrow(pets.Book, pets.Grow, id)
	if stage == nil then
		return -- fully grown
	end
	if not ready then
		notify(player, `Rescue more {creature.DisplayName} to grow it!`, "Info")
		return
	end
	if pets.Treats < stage.Treats then
		notify(player, `You need {stage.Treats} treats. Get them from Daily Gifts!`, "Info")
		return
	end
	if not EconomyService.SpendMoney(player, stage.Coins, "GrowPet") then
		notify(player, "Not enough coins yet!", "Info")
		return
	end
	pets.Treats -= stage.Treats
	pets.Grow[id] = Rules.growStage(pets.Grow, id) + 1
	DataService.Replicate(player, "Pets")
	notify(player, `{creature.DisplayName} grew {stage.Name}!`, "Reward")
	if pets.Pet == id then
		PetFollowService.refresh(player)
	end
end

local function onSnack(player: Player, id: string)
	local pets = petsOf(player)
	local snack = PetGrow.SnackById[id]
	if pets == nil or snack == nil or not inLobby(player) then
		return
	end
	ensure(pets)
	if id == "LuckyBone" and pets.Lucky >= PetGrow.Lucky.Max then
		notify(player, `You already have {PetGrow.Lucky.Max} Lucky Bones!`, "Info")
		return
	end
	if not EconomyService.SpendMoney(player, snack.Coins, "Snack") then
		notify(player, "Not enough coins yet!", "Info")
		return
	end
	if id == "LuckyBone" then
		pets.Lucky += 1
		notify(player, "Lucky Bone! More coins on your next night.", "Reward")
	else
		pets.Treats += snack.Treats or 0
		notify(player, `+{snack.Treats or 0} treats!`, "Reward")
	end
	DataService.Replicate(player, "Pets")
end

local function onCosmetic(player: Player, id: string)
	local pets = petsOf(player)
	local def = Extras.CosmeticById[id]
	if pets == nil or def == nil or def.Coins == nil or not inLobby(player) or pets.Owned[id] == true then
		return
	end
	if not EconomyService.SpendMoney(player, def.Coins, "Cosmetic") then
		notify(player, "Not enough coins yet!", "Info")
		return
	end
	ExtrasService.grantCosmetic(player, id)
end

-- A new name for a rescued pet: the server picks it from Config/PetNames (the player taps until they like one). Free.
local function onName(player: Player, id: string)
	local pets = petsOf(player)
	local creature = Creatures.ById[id]
	if pets == nil or creature == nil or not inLobby(player) or (pets.Book[id] or 0) < 1 then
		return
	end
	pets.Names = pets.Names or {}
	pets.Names[id] = Rules.rollName(pets.Names[id], math.random())
	DataService.Replicate(player, "Pets")
	if pets.Pet == id then
		PetFollowService.refresh(player)
	end
end

-- Paying a dog for a night: uses one saved Lucky Bone, if any. Returns the coin multiplier (1 = none). Sets the player
-- attribute LuckyNight so the results screen can say so.
function GrowService.useLucky(player: Player): number
	local pets = petsOf(player)
	if pets == nil or (pets.Lucky or 0) <= 0 then
		player:SetAttribute("LuckyNight", false)
		return 1
	end
	pets.Lucky -= 1
	DataService.Replicate(player, "Pets")
	player:SetAttribute("LuckyNight", true)
	return 1 + PetGrow.Lucky.Bonus
end

-- Init: the three shop remotes. Must not yield.
function GrowService:Init()
	Net.Server.on("RequestGrowPet", Remotes.RequestGrowPet, onGrow)
	Net.Server.on("RequestBuySnack", Remotes.RequestBuySnack, onSnack)
	Net.Server.on("RequestNamePet", Remotes.RequestNamePet, onName)
	Net.Server.on("RequestBuyCosmetic", Remotes.RequestBuyCosmetic, onCosmetic)
end

function GrowService:Start() end

return GrowService
