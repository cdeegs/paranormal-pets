--!strict
-- ExtrasService: rare night events, the "push your luck" vote, the friend bonus, the collection book, the weekly goal and cosmetics (Config/Extras).
-- It depends only on data/economy services, so Expedition/Progression services can call it without a require cycle.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Net = require(ReplicatedStorage.Shared.Net.Net)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Extras = require(ReplicatedStorage.Shared.Config.Extras)
local Expedition = require(ReplicatedStorage.Shared.Config.Expedition)
local Creatures = require(ReplicatedStorage.Shared.Config.Creatures)
local Badges = require(ReplicatedStorage.Shared.Config.Badges)
local Relics = require(ReplicatedStorage.Shared.Config.Relics)
local DataService = require(script.Parent.Parent.DataService)
local EconomyService = require(script.Parent.Parent.EconomyService)
local PurchaseService = require(script.Parent.Parent.PurchaseService)
local OnboardingRules = require(ReplicatedStorage.Shared.Pets.OnboardingRules)
local RosterRules = require(ReplicatedStorage.Shared.Pets.RosterRules)

local ExtrasService = {}

local activeEvent: Extras.EventDef? = nil
local pushed = false

local function petsOf(player: Player): any?
	local data: any = DataService.Get(player)
	return if data then data.Pets else nil
end

local function notify(player: Player, text: string, kind: string)
	Net.Server.fire(player, "Notify", text, kind)
end

local function weekNumber(): number
	return math.floor(os.time() / 604800)
end

-- The weekly goal for this week (rotates through Config/Extras.Weekly).
function ExtrasService.weeklyGoal(): Extras.WeeklyGoal
	return Extras.Weekly[(weekNumber() % #Extras.Weekly) + 1]
end

-- Starts a fresh week for this player if the saved one is old.
local function ensureWeek(pets: any)
	local week = weekNumber()
	if pets.Weekly.Week ~= week then
		pets.Weekly = { Week = week, Progress = 0, Done = false }
	end
end

-- Builds one cosmetic piece on the dog. `part` is any BasePart of the character to attach to.
local function piece(character: any, host: any, name: string, size: Vector3, offset: CFrame, color: Color3, neon: boolean?): any
	local p: any = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CFrame = host.CFrame * offset
	local weld: any = Instance.new("WeldConstraint")
	weld.Part0 = host
	weld.Part1 = p
	weld.Parent = p
	p.Parent = character
	return p
end

-- Rebuilds the worn collar, hat and trail on a character from the saved Wear table.
local function applyWear(player: Player)
	local character: any = player.Character
	local pets = petsOf(player)
	if character == nil or pets == nil then
		return
	end
	for _, d in character:GetDescendants() do
		if string.sub(d.Name, 1, 4) == "Cos_" then
			d:Destroy()
		end
	end
	local head: any = character:FindFirstChild("Head", true) or character:FindFirstChild("HumanoidRootPart")
	local body: any = character:FindFirstChild("Body", true) or character:FindFirstChild("HumanoidRootPart")
	if head == nil or not head:IsA("BasePart") or body == nil or not body:IsA("BasePart") then
		return
	end
	local collar = Extras.CosmeticById[pets.Wear.Collar]
	if collar then
		piece(character, head, "Cos_Collar", Vector3.new(1.8, 0.35, 1.8), CFrame.new(0, -0.8, 0.35), collar.Color, false)
		piece(character, head, "Cos_Tag", Vector3.new(0.35, 0.35, 0.2), CFrame.new(0, -1.1, -0.55), Color3.fromRGB(255, 220, 90), true)
	end
	local hat = Extras.CosmeticById[pets.Wear.Hat]
	if hat then
		if hat.Id == "Crown" then
			piece(character, head, "Cos_HatBase", Vector3.new(1.4, 0.4, 1.4), CFrame.new(0, 0.95, 0), hat.Color, true)
			for _, x in { -0.5, 0, 0.5 } do
				piece(character, head, "Cos_HatSpike", Vector3.new(0.3, 0.45, 0.3), CFrame.new(x, 1.35, 0), hat.Color, true)
			end
		else
			piece(character, head, "Cos_HatBrim", Vector3.new(1.9, 0.15, 1.9), CFrame.new(0, 0.8, 0), hat.Color, false)
			piece(character, head, "Cos_HatTop", Vector3.new(1.2, 1.0, 1.2), CFrame.new(0, 1.35, 0), hat.Color, false)
		end
	end
	local trail = Extras.CosmeticById[pets.Wear.Trail]
	if trail then
		local a0: any = Instance.new("Attachment")
		a0.Name = "Cos_TrailA0"
		a0.Position = Vector3.new(0, 0.6, 1.6)
		a0.Parent = body
		local a1: any = Instance.new("Attachment")
		a1.Name = "Cos_TrailA1"
		a1.Position = Vector3.new(0, -0.5, 1.6)
		a1.Parent = body
		local t: any = Instance.new("Trail")
		t.Name = "Cos_Trail"
		t.Attachment0 = a0
		t.Attachment1 = a1
		t.Lifetime = 0.7
		t.LightEmission = 1
		t.Color = ColorSequence.new(trail.Color)
		t.Transparency = NumberSequence.new(0.1, 1)
		t.Parent = body
	end
end

-- Gives a cosmetic (earned or bought) and wears it. Returns false when the player already owns it.
function ExtrasService.grantCosmetic(player: Player, id: string): boolean
	local pets = petsOf(player)
	local def = Extras.CosmeticById[id]
	if pets == nil or def == nil or pets.Owned[id] == true then
		return false
	end
	pets.Owned[id] = true
	pets.Wear[def.Slot] = id
	DataService.Replicate(player, "Pets")
	notify(player, `New: {def.Name}!`, "Reward")
	applyWear(player)
	return true
end

-- Sets tonight's kind of night from the Moon Week (Config/Expedition.Week.Themes; nil = a plain night).
-- Push your luck is switched off (overhaul batch 5: the week now has its own harder nights), so this always returns 0 extra levels.
function ExtrasService.startNight(going: { Player }, weekNight: number): number
	activeEvent = nil
	-- Rookies (anyone who hasn't unlocked Rare Nights yet, Config/Onboarding) get calm nights: no rare event, and the Lamplighter waits longer.
	local rookie = false
	for _, player in going do
		local pets = petsOf(player)
		if pets == nil or not OnboardingRules.unlocked(pets.Runs, "RareNights") then
			rookie = true
		end
	end
	Workspace:SetAttribute("RunRookie", rookie)
	local themed = #going > 0
	for _, player in going do
		local pets = petsOf(player)
		if pets == nil or (pets.Runs or 0) < Expedition.Week.ThemesFromNights then
			themed = false
		end
		player:SetAttribute("PushLuck", nil)
	end
	if themed then
		activeEvent = Extras.EventById[Expedition.Week.Themes[weekNight] or ""]
	end
	pushed = false
	Workspace:SetAttribute("RunEvent", if activeEvent then activeEvent.Id else "")
	Workspace:SetAttribute("RunPush", pushed)
	Workspace:SetAttribute("RunSpeedMult", if activeEvent then activeEvent.LampSpeed else 1)
	return if pushed then Extras.PushLuck.ExtraLevels else 0
end

-- Clears the night's modifiers (the run is over).
function ExtrasService.endNight()
	Workspace:SetAttribute("RunEvent", "")
	Workspace:SetAttribute("RunPush", false)
	Workspace:SetAttribute("RunSpeedMult", 1)
end

-- The payout multiplier for the night: event x push your luck x friend bonus (+10% per extra dog, max +30%).
function ExtrasService.nightMultiplier(squadSize: number): number
	local m = 1
	if activeEvent then
		m *= activeEvent.Payout
	end
	if pushed then
		m *= Extras.PushLuck.Payout
	end
	local friends = math.clamp(squadSize - 1, 0, Extras.Friends.MaxExtraDogs)
	return m * (1 + friends * Extras.Friends.PerExtraDog)
end

-- Adds weekly progress and pays the goal once (coins + the free Weekly Medal).
function ExtrasService.weeklyProgress(player: Player, event: string, amount: number)
	local pets = petsOf(player)
	if pets == nil or amount <= 0 then
		return
	end
	ensureWeek(pets)
	local goal = ExtrasService.weeklyGoal()
	if goal.Event ~= event or pets.Weekly.Done then
		return
	end
	pets.Weekly.Progress = math.min(goal.Target, pets.Weekly.Progress + amount)
	if pets.Weekly.Progress >= goal.Target then
		pets.Weekly.Done = true
		EconomyService.AddMoney(player, goal.Coins, "WeeklyGoal")
		if OnboardingRules.unlocked(pets.Runs, "Today") then
			notify(player, `Weekly goal done! +{goal.Coins} coins`, "Reward")
		end
		ExtrasService.grantCosmetic(player, Extras.WeeklyCosmetic)
	end
	DataService.Replicate(player, "Pets")
end

-- Gives a Roblox badge (Config/Badges) once. A badge with Id 0 is not made yet: nothing happens. Never yields.
local badgeAsked: { [string]: boolean } = {}
function ExtrasService.awardBadge(player: Player, key: string)
	local badge = Badges[key]
	local tag = `{player.UserId}:{key}`
	if badge == nil or badge.Id == 0 or badgeAsked[tag] then
		return
	end
	badgeAsked[tag] = true
	task.spawn(function()
		local BadgeService: any = game:GetService("BadgeService")
		local ok, has = pcall(BadgeService.UserHasBadgeAsync, BadgeService, player.UserId, badge.Id)
		if ok and not has then
			pcall(BadgeService.AwardBadge, BadgeService, player.UserId, badge.Id)
		end
	end)
end

-- Something was banked: it fills a page of every squad member's collection book and may pay a milestone.
function ExtrasService.onBanked(players: { Player }, itemId: string)
	-- Moonlit and Rainbow pages are bonus pages: milestones count the normal pets and relics only, so they stay reachable.
	local total = #Relics.List
	for _, c in Creatures.List do
		if c.Variant == nil then
			total += 1
		end
	end
	for _, player in players do
		local pets = petsOf(player)
		if pets then
			-- Your first rescued pet follows you straight away, from night 1 (v135 review add 2: the show-off moment). Later you
			-- pick which one in the Doghouse Pets tab.
			local creature = Creatures.ById[itemId]
			local firstPet = creature ~= nil and (pets.Pet or "") == ""
			if firstPet then
				for pageId, n in pets.Book do
					if n > 0 and Creatures.ById[pageId] then
						firstPet = false -- not your first pet: you chose to have none following
						break
					end
				end
			end
			pets.Book[itemId] = (pets.Book[itemId] or 0) + 1
			if firstPet and creature then
				pets.Pet = itemId
				player:SetAttribute("PetId", itemId)
				notify(player, `{creature.DisplayName} is following you!`, "Reward")
			end
			if creature then
				ExtrasService.awardBadge(player, "FirstRescue")
			end
			local found = 0
			for pageId in pets.Book do
				if not RosterRules.isBonusPage(pageId) then
					found += 1
				end
			end
			for _, m in Extras.Milestones do
				local key = tostring(m.Percent)
				if not pets.BookClaimed[key] and found * 100 >= m.Percent * total then
					pets.BookClaimed[key] = true
					EconomyService.AddMoney(player, m.Coins, "BookMilestone")
					if OnboardingRules.unlocked(pets.Runs, "Book") then
						notify(player, `Book {m.Percent}% done! +{m.Coins} coins`, "Reward")
					end
					if m.Cosmetic then
						ExtrasService.grantCosmetic(player, m.Cosmetic)
					end
					if m.Percent >= 100 then
						ExtrasService.awardBadge(player, "BookComplete")
					end
				end
			end
			DataService.Replicate(player, "Pets")
		end
	end
end

local function track(player: Player)
	player.CharacterAdded:Connect(function()
		task.defer(applyWear, player)
	end)
	task.spawn(function()
		for _ = 1, 100 do
			local pets = petsOf(player)
			if pets then
				ensureWeek(pets)
				player:SetAttribute("PetId", if pets.Pet ~= "" then pets.Pet else nil)
				player:SetAttribute("Role", if pets.Role ~= "" then pets.Role else "Carrier")
				DataService.Replicate(player, "Pets")
				break
			end
			task.wait(0.2)
		end
		applyWear(player)
	end)
end

-- Init: remotes and the cosmetic purchase grant. Must not yield.
function ExtrasService:Init()
	Net.Server.on("RequestPushLuck", Remotes.RequestPushLuck, function(player: Player, want: boolean)
		local state = Workspace:GetAttribute("RunState")
		if player:GetAttribute("InMap") == true or (state ~= "Lobby" and state ~= "Countdown") then
			return
		end
		player:SetAttribute("PushLuck", if want then true else nil)
	end)
	Net.Server.on("RequestEquip", Remotes.RequestEquip, function(player: Player, id: string)
		local pets = petsOf(player)
		local def = Extras.CosmeticById[id]
		if pets == nil or def == nil or pets.Owned[id] ~= true then
			return
		end
		pets.Wear[def.Slot] = if pets.Wear[def.Slot] == id then "" else id
		DataService.Replicate(player, "Pets")
		applyWear(player)
	end)
	Net.Server.on("RequestPet", Remotes.RequestPet, function(player: Player, id: string)
		local pets = petsOf(player)
		if pets == nil or (pets.Book[id] or 0) < 1 then
			return
		end
		pets.Pet = if pets.Pet == id then "" else id
		player:SetAttribute("PetId", if pets.Pet == "" then nil else pets.Pet)
		DataService.Replicate(player, "Pets")
	end)
	Net.Server.on("RequestRole", Remotes.RequestRole, function(player: Player, id: string)
		local pets = petsOf(player)
		local state = Workspace:GetAttribute("RunState")
		if pets == nil or player:GetAttribute("InMap") == true or (state ~= "Lobby" and state ~= "Countdown") then
			return
		end
		pets.Role = id
		player:SetAttribute("Role", id)
		DataService.Replicate(player, "Pets")
	end)
	Net.Server.on("RequestNextNight", Remotes.RequestNextNight, function(player: Player, want: boolean)
		player:SetAttribute("NextNight", if want then true else nil)
	end)
	PurchaseService.RegisterGrant("Cosmetic", function(player: Player, _data: any, def: any, _purchaseId: string): boolean
		for _, c in Extras.Cosmetics do
			if c.Name == def.Name then
				return ExtrasService.grantCosmetic(player, c.Id)
			end
		end
		return false
	end)
end

-- Start: tracks players (weekly rollover, worn cosmetics). May yield.
function ExtrasService:Start()
	Players.PlayerAdded:Connect(track)
	for _, player in Players:GetPlayers() do
		track(player)
	end
end

return ExtrasService
