--!strict
-- FormService: banked creatures unlock Forms for the whole squad; equip a Form; the Collection Book data (Batch 7).
--   * ExpeditionService calls onBanked(itemId) when something banks. A new creature unlocks its Form for every dog IN THE MAP that night (not the lobby),
--     and the "New Form!" pop-up (FormUnlocked) goes to each. Every player's Collection Book count for it goes up.
--   * RequestEquipForm(formId): the server checks you unlocked it (FormRules); asking for the one you wear takes it off.
--   * Saved in the player's profile (PlayerData.Pets, Config/Data) and mirrored to the owner (DataController key "Pets").
--   * The look: until Forma art arrives (Batch 9), a Form tints the dog's Body and Tail the creature's rarity color. The Form is also a
--     player attribute (Form = "MothBunny", "" = none) so everyone's screen can show it.
--   * onRunFinished(player, share): pays the player's even share through EconomyService (the only money path) and counts the run.
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CarryConfig = require(ReplicatedStorage.Shared.Config.Carry)
local Creatures = require(ReplicatedStorage.Shared.Config.Creatures)
local FormRules = require(ReplicatedStorage.Shared.Pets.FormRules)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local DataService = require(script.Parent.Parent.DataService)
local EconomyService = require(script.Parent.Parent.EconomyService)

local FormService = {}


-- Returns this player's saved Pets data, or nil until their profile has loaded.
local function petsOf(player: Player): any?
	local data: any = DataService.Get(player)
	return if data then data.Pets else nil
end

-- Puts the creature's body on the dog (a "costume"): the dog's own art is hidden and a copy of the creature's model is welded on, so the
-- dog really looks like that creature. Taking the Form off brings the dog back. The copy is stripped of everything that makes an item
-- grabbable, so nobody can pick the costume up.
local function setCostume(character: any, id: string)
	local old: any = character:FindFirstChild("FormSkin")
	if old then
		old:Destroy()
	end
	local dogParts: { any } = {}
	for _, d in character:GetDescendants() do
		if d:IsA("MeshPart") then
			table.insert(dogParts, d)
		end
	end
	local models: any = ReplicatedStorage:FindFirstChild("Models")
	local folder: any = if models then models:FindFirstChild("Creatures") else nil
	local template: any = if folder and id ~= "" then folder:FindFirstChild(id) else nil
	local rootPart: any = character:FindFirstChild("HumanoidRootPart")
	local humanoid: any = character:FindFirstChildOfClass("Humanoid")
	if template == nil or rootPart == nil or humanoid == nil then
		-- no costume: show the dog's own art again
		for _, d in dogParts do
			local original = d:GetAttribute("FormOrigTransparency")
			if original ~= nil then
				d.Transparency = original
				d:SetAttribute("FormOrigTransparency", nil)
			end
		end
		return
	end
	local copy: any = template:Clone()
	copy.Name = "FormSkin"
	local parts: { any } = copy:GetDescendants()
	for _, d in parts do
		if d:IsA("Attachment") and d.Name == "GrabPoint" or d:IsA("BillboardGui") or d:IsA("ProximityPrompt") or d:IsA("Script") or d:IsA("LocalScript") then
			d:Destroy()
		end
	end
	local function clean(inst: any)
		CollectionService:RemoveTag(inst, CarryConfig.Tag)
		for name in inst:GetAttributes() do
			inst:SetAttribute(name, nil)
		end
	end
	clean(copy)
	for _, d in parts do
		if d.Parent ~= nil then
			clean(d)
		end
		if d:IsA("BasePart") then
			d.Anchored = false
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			d.Massless = true
		end
	end
	-- Small creatures are scaled up so they fill the dog's body (about 3 studs long), never down.
	local _, rawSize = copy:GetBoundingBox()
	local longest = math.max(rawSize.X, rawSize.Z)
	if longest > 0.1 then
		copy:ScaleTo(math.clamp(3 / longest, 1, 3))
	end
	-- Stand it on the ground under the dog, facing the same way, centered on the dog's body.
	local groundY = rootPart.Position.Y - rootPart.Size.Y / 2 - humanoid.HipHeight
	local rootCf: CFrame = rootPart.CFrame
	-- pet art faces +Z and a dog's front is -Z: turn the skin round so it walks forward (playtest 2026-12-12: the Moon Seal walked backwards)
	copy:PivotTo(CFrame.new(rootCf.Position) * rootCf.Rotation * CFrame.Angles(0, math.pi, 0))
	local cf, size = copy:GetBoundingBox()
	copy:PivotTo(copy:GetPivot() + Vector3.new(rootCf.Position.X - cf.Position.X, groundY + size.Y / 2 - cf.Position.Y, rootCf.Position.Z - cf.Position.Z))
	local primary: any = copy.PrimaryPart
	if primary == nil then
		for _, d in copy:GetDescendants() do
			if d:IsA("BasePart") then
				primary = d
				break
			end
		end
	end
	if primary then
		-- a Motor6D, not a weld: every screen bobs, waddles and tips the skin as the dog walks, runs and jumps (AnimController,
		-- Config/Anim.Skin; playtest 2026-12-12: "each of the skins should have an animation, right now they're just blocks")
		local joint: any = Instance.new("Motor6D")
		joint.Name = "FormJoint"
		joint.Part0 = rootPart
		joint.Part1 = primary
		joint.C0 = rootPart.CFrame:ToObjectSpace(primary.CFrame)
		joint.C1 = CFrame.identity
		joint.Parent = primary
	end
	copy.Parent = character
	for _, d in dogParts do
		if d:GetAttribute("FormOrigTransparency") == nil then
			d:SetAttribute("FormOrigTransparency", d.Transparency)
		end
		d.Transparency = 1
	end
end

-- Shows the dog as its Form (a plain dog when id is ""). `forced` is the Studio admin preview; otherwise the saved equipped Form.
local function applyLook(player: Player, forced: string?)
	local character = player.Character
	if character == nil then
		return
	end
	local id: string
	if forced ~= nil then
		id = forced
	else
		local pets = petsOf(player)
		if pets == nil then
			return
		end
		id = pets.Equipped
	end
	player:SetAttribute("Form", id)
	setCostume(character, if Creatures.ById[id] then id else "")
end

-- Something banked: unlock its Form for the squad (the dogs in the map this night, not the lobby) and count it in their Books.
-- `players` is the in-run list the caller already built; nil means "every dog with InMap set".
function FormService.onBanked(itemId: string, players: { Player }?)
	if Creatures.ById[itemId] == nil then
		return
	end
	local squad: { Player } = players or {}
	if players == nil then
		for _, player in Players:GetPlayers() do
			if player:GetAttribute("InMap") == true then
				table.insert(squad, player)
			end
		end
	end
	for _, player in squad do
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
-- How many nights this player has finished (0 before the first, or if the save is not loaded).
function FormService.runsOf(player: Player): number
	local pets = petsOf(player)
	return if pets and type(pets.Runs) == "number" then pets.Runs else 0
end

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
		-- In Studio (testing) the Admin bar (AdminController) can show ANY Form on your dog without unlocking it and without saving it.
		-- This never happens on a live server.
		if RunService:IsStudio() and Creatures.ById[formId] ~= nil and not FormRules.canEquip((petsOf(player) or { Forms = {} }).Forms, formId) then
			local wearing = player:GetAttribute("Form")
			applyLook(player, if wearing == formId then "" else formId)
			return
		end
		local pets = petsOf(player)
		if pets == nil or not FormRules.canEquip(pets.Forms, formId) then
			return
		end
		pets.Equipped = FormRules.nextEquipped(pets.Equipped, formId)
		DataService.Replicate(player, "Pets")
		applyLook(player)
	end)
	local function track(player: Player)
		player.CharacterAdded:Connect(function()
			task.delay(0.5, function()
				applyLook(player) -- after DogService has built the dog
			end)
		end)
		if RunService:IsStudio() then
			-- Studio testing only (never on a live server): set these attributes on your Player from the server side to skip ahead,
			-- e.g. to look at the lobby menus that open after a few nights. StudioNights = finished nights, StudioCoins = coins to add.
			-- Only the server can set an attribute the server reads, so a player cannot do this.
			player:GetAttributeChangedSignal("StudioNights"):Connect(function()
				local pets = petsOf(player)
				local n = player:GetAttribute("StudioNights")
				if pets and type(n) == "number" then
					pets.Runs = math.clamp(math.floor(n), 0, 999)
					DataService.Replicate(player, "Pets")
				end
			end)
			-- StudioWeekNight = which night of the Moon Week to play next (1..5), to look at each kind of night.
			player:GetAttributeChangedSignal("StudioWeekNight"):Connect(function()
				local pets = petsOf(player)
				local n = player:GetAttribute("StudioWeekNight")
				if pets and type(n) == "number" then
					pets.Streak = math.clamp(math.floor(n) - 1, 0, 999)
					DataService.Replicate(player, "Pets")
				end
			end)
			-- StudioPets = "SheetPup,MothBunny": marks those pets as rescued (the first one follows you), to look at the pet home.
			player:GetAttributeChangedSignal("StudioPets"):Connect(function()
				local pets = petsOf(player)
				local list = player:GetAttribute("StudioPets")
				if pets and type(list) == "string" then
					for _, id in string.split(list, ",") do
						if Creatures.ById[id] then
							pets.Book[id] = math.max(pets.Book[id] or 0, 1)
							if (pets.Pet or "") == "" then
								pets.Pet = id
								player:SetAttribute("PetId", id)
							end
						end
					end
					DataService.Replicate(player, "Pets")
				end
			end)
			player:GetAttributeChangedSignal("StudioCoins"):Connect(function()
				local n = player:GetAttribute("StudioCoins")
				if type(n) == "number" and n > 0 then
					EconomyService.AddMoney(player, math.floor(n), "StudioTest")
				end
			end)
		end
	end
	Players.PlayerAdded:Connect(track)
	for _, player in Players:GetPlayers() do
		track(player)
	end
	DataService.OnLoaded(function(player: Player)
		task.delay(0.5, function()
			applyLook(player)
		end)
	end)
end

-- Start: nothing to start.
function FormService:Start() end

return FormService
