--!strict
-- FormService: banked creatures unlock Forms for the whole squad; equip a Form; the Collection Book data (Batch 7).
--   * ExpeditionService calls onBanked(itemId) when something banks. A new creature unlocks its Form for EVERY player in the run,
--     and the "New Form!" pop-up (FormUnlocked) goes to each. Every player's Collection Book count for it goes up.
--   * RequestEquipForm(formId): the server checks you unlocked it (FormRules); asking for the one you wear takes it off.
--   * Saved in the player's profile (PlayerData.Pets, Config/Data) and mirrored to the owner (DataController key "Pets").
--   * The look: until Forma art arrives (Batch 9), a Form tints the dog's Body and Tail the creature's rarity color. The Form is also a
--     player attribute (Form = "MothBunny", "" = none) so everyone's screen can show it.
--   * onRunFinished(player, share): pays the player's even share through EconomyService (the only money path) and counts the run.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Creatures = require(ReplicatedStorage.Shared.Config.Creatures)
local FormRules = require(ReplicatedStorage.Shared.Pets.FormRules)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local DataService = require(script.Parent.Parent.DataService)
local EconomyService = require(script.Parent.Parent.EconomyService)

local FormService = {}

local TINTED = { "Body", "Tail" } -- the placeholder dog's parts that take the Form's color

-- Returns this player's saved Pets data, or nil until their profile has loaded.
local function petsOf(player: Player): any?
	local data: any = DataService.Get(player)
	return if data then data.Pets else nil
end

-- Paints the dog the equipped Form's color (a plain dog keeps its own color). Art replaces this in Batch 9.
local function applyLook(player: Player)
	local character = player.Character
	local pets = petsOf(player)
	if character == nil or pets == nil then
		return
	end
	local id: string = pets.Equipped
	player:SetAttribute("Form", id)
	local creature = Creatures.ById[id]
	-- The Blender dog is MeshParts with a texture, so a Form tints it with a see-through Highlight over the whole dog.
	local tint: any = character:FindFirstChild("FormTint")
	if tint == nil then
		tint = Instance.new("Highlight")
		tint.Name = "FormTint"
		tint.OutlineTransparency = 1
		tint.FillTransparency = 0.5
		tint.DepthMode = Enum.HighlightDepthMode.Occluded
		tint.Adornee = character
		tint.Parent = character
	end
	tint.Enabled = creature ~= nil
	if creature then
		tint.FillColor = Creatures.RarityColors[creature.Rarity]
	end
	for _, name in TINTED do
		local part: any = character:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			if creature then
				if part:GetAttribute("PlainColor") == nil then
					part:SetAttribute("PlainColor", part.Color)
				end
				part.Color = Creatures.RarityColors[creature.Rarity]
			elseif part:GetAttribute("PlainColor") ~= nil then
				part.Color = part:GetAttribute("PlainColor")
			end
		end
	end
end

-- Something banked: unlock its Form for the whole squad and count it in everyone's Book.
function FormService.onBanked(itemId: string)
	if Creatures.ById[itemId] == nil then
		return
	end
	for _, player in Players:GetPlayers() do
		local pets = petsOf(player)
		if pets then
			pets.Banked[itemId] = (pets.Banked[itemId] or 0) + 1
			if FormRules.unlocksOnBank(pets.Forms, itemId) then
				pets.Forms[itemId] = true
				Net.Server.fire(player, "FormUnlocked", itemId)
			end
			DataService.Replicate(player, "Pets")
		end
	end
end

-- The run is over: pay this player's even share (coins) and count the run. Returns the coins actually added.
function FormService.onRunFinished(player: Player, share: number): number
	local pets = petsOf(player)
	if pets == nil then
		return 0
	end
	pets.Runs += 1
	DataService.Replicate(player, "Pets")
	if share > 0 then
		return EconomyService.AddMoney(player, share, "RunShare")
	end
	return 0
end

-- Init: the equip request, and putting your Form back on after every respawn. Must not yield.
function FormService:Init()
	Net.Server.on("RequestEquipForm", Remotes.RequestEquipForm, function(player: Player, formId: string)
		local pets = petsOf(player)
		-- In Studio (testing) any Form can be worn: the Admin bar (AdminController) uses this to preview every skin. Never in a live server.
		local studioPreview = RunService:IsStudio() and Creatures.ById[formId] ~= nil
		if pets == nil or not (studioPreview or FormRules.canEquip(pets.Forms, formId)) then
			return
		end
		pets.Equipped = FormRules.nextEquipped(pets.Equipped, formId)
		DataService.Replicate(player, "Pets")
		applyLook(player)
	end)
	local function track(player: Player)
		player.CharacterAdded:Connect(function()
			task.delay(0.5, applyLook, player) -- after DogService has built the dog
		end)
	end
	Players.PlayerAdded:Connect(track)
	for _, player in Players:GetPlayers() do
		track(player)
	end
	DataService.OnLoaded(function(player: Player)
		task.delay(0.5, applyLook, player)
	end)
end

-- Start: nothing to start.
function FormService:Start() end

return FormService
