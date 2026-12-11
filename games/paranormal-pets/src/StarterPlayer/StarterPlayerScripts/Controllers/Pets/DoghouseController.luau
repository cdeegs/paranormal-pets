--!strict
-- DoghouseController: the lobby shop and progress screen (Config/Progression), built here in code (no builder needed).
--   * A "Doghouse" button (key H) shows while you are in the lobby. The panel lists your coins and stars, the dog perks you can buy, and the maps
--     (locked ones show how many stars they need).
--   * The client only ASKS (RequestBuyPerk); ProgressionService checks the level cap, your coins and that you are in the lobby.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local MarketplaceService = game:GetService("MarketplaceService")

local Progression = require(ReplicatedStorage.Shared.Config.Progression)
local ProgressionRules = require(ReplicatedStorage.Shared.Pets.ProgressionRules)
local Products = require(ReplicatedStorage.Shared.Config.Products)
local Creatures = require(ReplicatedStorage.Shared.Config.Creatures)
local Relics = require(ReplicatedStorage.Shared.Config.Relics)
local Extras = require(ReplicatedStorage.Shared.Config.Extras)
local PetGrow = require(ReplicatedStorage.Shared.Config.PetGrow)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local DataController = require(script.Parent.Parent.DataController)
local VoxelUI = require(ReplicatedStorage.Shared.UI.VoxelUI)
local UISkin = require(ReplicatedStorage.Shared.Config.UISkin)
local Onboarding = require(ReplicatedStorage.Shared.Config.Onboarding)
local OnboardingRules = require(ReplicatedStorage.Shared.Pets.OnboardingRules)

local DoghouseController = {}

local player = Players.LocalPlayer
local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
local GOLD = Color3.fromRGB(255, 214, 90)
local PANEL = Color3.fromRGB(42, 27, 71) -- spooky purple
local ROW = Color3.fromRGB(59, 39, 99)
local GLOW = Color3.fromRGB(60, 255, 208) -- teal glow border
local TABS = { "Upgrades", "Today", "Pets", "Wardrobe", "Shop" }
local tab = "Upgrades"
local tabButtons: { [string]: any } = {}

local openButton: any = nil
local panel: any = nil
local content: any = nil

local function label(parent: any, text: string, size: number, color: Color3, pos: UDim2, extent: UDim2, align: Enum.TextXAlignment?): any
	local l: any = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.FontFace = FONT
	l.Text = text
	l.TextSize = size
	l.TextColor3 = color
	l.TextWrapped = true
	l.TextXAlignment = align or Enum.TextXAlignment.Left
	l.Position = pos
	l.Size = extent
	l.Parent = parent
	return l
end

local function round(inst: any, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, math.min(radius, 6)) -- chunky, nearly square like the voxel art
	c.Parent = inst
	if inst:IsA("Frame") or inst:IsA("TextButton") then
		local s: any = Instance.new("UIStroke")
		s.Color = if radius >= 10 then GLOW else Color3.fromRGB(20, 12, 36)
		s.Thickness = if radius >= 10 then 3 else 2
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		s.Parent = inst
	end
end

local function inLobby(): boolean
	return player:GetAttribute("InMap") ~= true
end

-- New players see the side systems one at a time (Config/Onboarding). Upgrades is the Doghouse itself.
local function isOpen(id: string): boolean
	local pets: any = DataController.Get("Pets") or {}
	return OnboardingRules.unlocked(pets.Runs, id)
end

-- Hides the tabs a new player hasn't unlocked yet, and leaves a locked tab.
local function syncTabs()
	for name, tb in tabButtons do
		tb.Visible = name == "Upgrades" or isOpen(name)
	end
	if tab ~= "Upgrades" and not isOpen(tab) then
		tab = "Upgrades"
	end
end

-- Phones: lobby buttons stack down the left edge, clear of the thumbstick, and get bigger (Config/Onboarding.PhoneButtonScale).
local function phoneLayout(btn: any, slot: number)
	if not UserInputService.TouchEnabled then
		return
	end
	local s = Onboarding.PhoneButtonScale
	btn.AnchorPoint = Vector2.new(0, 0)
	btn.Size = UDim2.fromOffset(math.floor(200 * s), math.floor(60 * s))
	btn.Position = UDim2.new(0, 12, 0.2, slot * math.floor(60 * s + 10))
end

-- Voxel look: an icon (or a creature portrait) at the left of a row. Returns the x where the row's text starts.
local function rowIcon(row: any, name: string?, portrait: string?, size: number?): number
	if not VoxelUI.ready() then
		return 12
	end
	local px = size or 48
	local made: any = nil
	if portrait then
		made = VoxelUI.portrait(portrait, row, px, UDim2.new(0, 8, 0.5, 0), Vector2.new(0, 0.5))
	end
	if made == nil and name then
		made = VoxelUI.icon(name, row, px, UDim2.new(0, 8, 0.5, 0), Vector2.new(0, 0.5))
	end
	return if made then px + 16 else 12
end

-- A shop button label: "Soon" for a product with no dashboard id on a live server, else the price.
local function priceText(id: number, robux: number): string
	if id == 0 then
		return if RunService:IsStudio() then "Free" else "Soon"
	end
	return `R$ {robux}`
end

local function smallButton(parent: any, text: string, color: Color3, onClick: () -> ()): any
	local b: any = Instance.new("TextButton")
	b.AnchorPoint = Vector2.new(1, 0.5)
	b.Position = UDim2.new(1, -10, 0.5, 0)
	b.Size = UDim2.fromOffset(120, 40)
	b.FontFace = FONT
	b.TextSize = 18
	b.Text = text
	b.BackgroundColor3 = color
	b.TextColor3 = Color3.new(1, 1, 1)
	round(b, 8)
	b.Activated:Connect(onClick)
	b.Parent = parent
	return b
end

-- Which creature id a Form product unlocks (matched by name, like the server's grant).
local function formIdOf(def: any): string?
	for id, c in Creatures.ById do
		if def.Name == `{c.DisplayName} Form` then
			return id
		end
	end
	return nil
end

-- Rebuilds the panel's rows from the saved data.
local function refresh()
	if content == nil then
		return
	end
	for _, child in content:GetChildren() do
		if not child:IsA("UIListLayout") then
			child:Destroy()
		end
	end
	syncTabs()
	local pets: any = DataController.Get("Pets") or {}
	local perks: { [string]: number } = pets.Perks or {}
	local stars: { [string]: number } = pets.Stars or {}
	local money: number = DataController.Get("Money") or 0
	local total = ProgressionRules.totalStars(stars)
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end

	if VoxelUI.ready() then
		local head: any = Instance.new("Frame")
		head.Size = UDim2.new(1, -8, 0, 46)
		head.LayoutOrder = nextOrder()
		head:SetAttribute("Vox", "chip")
		head.Parent = content
		local stats = { { "coin", tostring(money) }, { "star", `{total} stars` }, { "moon", `{pets.Streak or 0} nights in a row` } }
		for i, st in stats do
			local x = 10 + (i - 1) * 180
			VoxelUI.icon(st[1], head, 34, UDim2.new(0, x, 0.5, 0), Vector2.new(0, 0.5))
			label(head, st[2], 20, if i == 3 then Color3.new(1, 1, 1) else GOLD, UDim2.new(0, x + 40, 0, 0), UDim2.new(0, 140, 1, 0))
		end
	else
		local head: any = label(content, `Coins: {money}     Stars: {total}     Nights in a row: {pets.Streak or 0}`, 22, GOLD, UDim2.new(), UDim2.new(1, 0, 0, 30))
		head.LayoutOrder = nextOrder()
	end
	for name, b in tabButtons do
		b.BackgroundColor3 = if name == tab then Color3.fromRGB(255, 138, 43) else Color3.fromRGB(59, 39, 99)
	end
	if tab == "Upgrades" then
	local perkTitle: any = label(content, "Dog perks", 20, Color3.new(1, 1, 1), UDim2.new(), UDim2.new(1, 0, 0, 26))
	perkTitle.LayoutOrder = nextOrder()
	for _, perk in Progression.Perks do
		local level = perks[perk.Id] or 0
		local row: any = Instance.new("Frame")
		row.BackgroundColor3 = ROW
		row.Size = UDim2.new(1, -8, 0, 76)
		row.LayoutOrder = nextOrder()
		round(row, 8)
		row.Parent = content
		local pad = rowIcon(row, UISkin.PerkIcons[perk.Id], nil, 56)
		label(row, `{perk.Name}   Lv {level}/{perk.MaxLevel}`, 20, Color3.new(1, 1, 1), UDim2.fromOffset(pad, 6), UDim2.new(1, -150 - pad, 0, 24))
		label(row, perk.Blurb, 16, Color3.fromRGB(210, 214, 232), UDim2.fromOffset(pad, 30), UDim2.new(1, -150 - pad, 0, 38))
		local cost = ProgressionRules.perkCost(perk.Id, level)
		local buy: any = Instance.new("TextButton")
		buy.AnchorPoint = Vector2.new(1, 0.5)
		buy.Position = UDim2.new(1, -10, 0.5, 0)
		buy.Size = UDim2.fromOffset(130, 40)
		buy.FontFace = FONT
		buy.TextSize = 18
		round(buy, 8)
		if cost == nil then
			buy.Text = "Maxed"
			buy.BackgroundColor3 = Color3.fromRGB(70, 74, 90)
			buy.TextColor3 = Color3.fromRGB(200, 200, 210)
			buy.AutoButtonColor = false
		else
			local canAfford = money >= cost
			buy.Text = if money >= cost then `Buy {cost}` else `Need {cost - money} more`
			buy:SetAttribute("VoxIcon", "coin")
			buy.BackgroundColor3 = if canAfford then Color3.fromRGB(70, 170, 90) else Color3.fromRGB(90, 70, 70)
			buy.TextColor3 = Color3.new(1, 1, 1)
			buy.Activated:Connect(function()
				if inLobby() and canAfford then
					Net.Client.fire("RequestBuyPerk", perk.Id)
				end
			end)
		end
		buy.Parent = row
	end
	local mapTitle: any = label(content, "Maps", 20, Color3.new(1, 1, 1), UDim2.new(), UDim2.new(1, 0, 0, 30))
	mapTitle.LayoutOrder = nextOrder()
	for _, map in Progression.Maps do
		local row: any = Instance.new("Frame")
		row.BackgroundColor3 = ROW
		row.Size = UDim2.new(1, -8, 0, 58)
		row.LayoutOrder = nextOrder()
		round(row, 8)
		row.Parent = content
		local best = stars[map.Id] or 0
		local open = ProgressionRules.mapOpen(map.Id, stars)
		local pad = rowIcon(row, if not open then "lock" elseif map.Id == "Lighthouse" then "lantern" else "star", nil, 44)
		local status = if open then `Best: {string.rep("*", best)}{string.rep("-", 3 - best)}   {map.Quota} coins for a star`
			elseif not map.Available then `Coming soon. Needs {map.StarsToUnlock} stars ({math.min(total, map.StarsToUnlock)}/{map.StarsToUnlock})`
			else `Locked: needs {map.StarsToUnlock} stars`
		label(row, map.Name, 20, if open then Color3.new(1, 1, 1) else Color3.fromRGB(150, 150, 165), UDim2.fromOffset(pad, 6), UDim2.new(1, -12 - pad, 0, 24))
		label(row, status, 14, Color3.fromRGB(190, 196, 215), UDim2.fromOffset(pad, 30), UDim2.new(1, -12 - pad, 0, 22))
	end
	end

	if tab == "Today" then
	-- Today: login streak and three daily contracts.
	local daily: any = pets.Daily
	if daily ~= nil then
		local t: any = label(content, `Today   (login streak: {daily.LoginStreak or 0} days)`, 20, Color3.new(1, 1, 1), UDim2.new(), UDim2.new(1, 0, 0, 28))
		t.LayoutOrder = nextOrder()
		for _, c in ProgressionRules.todaysContracts(daily.Day or 0) do
			local row: any = Instance.new("Frame")
			row.BackgroundColor3 = ROW
			row.Size = UDim2.new(1, -8, 0, 46)
			row.LayoutOrder = nextOrder()
			round(row, 8)
			row.Parent = content
			local done = daily.Done ~= nil and daily.Done[c.Id] == true
			local have = math.min((daily.Progress and daily.Progress[c.Id]) or 0, c.Target)
			local pad = rowIcon(row, if done then "check" else "hourglass", nil, 34)
			label(row, c.Name, 17, if done then Color3.fromRGB(120, 220, 130) else Color3.new(1, 1, 1), UDim2.fromOffset(pad, 0), UDim2.new(1, -150 - pad, 1, 0))
			label(row, if done then `Done  +{c.Reward}` else `{have}/{c.Target}   +{c.Reward}`, 17, GOLD, UDim2.new(1, -150, 0, 0), UDim2.fromOffset(140, 46), Enum.TextXAlignment.Right)
		end
	end
	local streak = pets.Streak or 0
	local sline: any = label(content, `Nights cleared in a row: {streak}   (best {pets.BestStreak or 0}). Each star night makes the next one harder and pay more. A failed night resets it.`, 14, Color3.fromRGB(190, 196, 215), UDim2.new(), UDim2.new(1, -8, 0, 40))
	sline.LayoutOrder = nextOrder()

	-- Weekly goal.
	local wk: any = pets.Weekly
	if wk ~= nil then
		local goal = Extras.Weekly[(math.floor(os.time() / 604800) % #Extras.Weekly) + 1]
		local same = wk.Week == math.floor(os.time() / 604800)
		local have = if same then wk.Progress or 0 else 0
		local done = same and wk.Done == true
		local wrow: any = Instance.new("Frame")
		wrow.BackgroundColor3 = ROW
		wrow.Size = UDim2.new(1, -8, 0, 46)
		wrow.LayoutOrder = nextOrder()
		round(wrow, 8)
		wrow.Parent = content
		local wpad = rowIcon(wrow, "trophy", nil, 34)
		label(wrow, `Weekly: {goal.Name}`, 17, if done then Color3.fromRGB(120, 220, 130) else Color3.fromRGB(190, 150, 255), UDim2.fromOffset(wpad, 0), UDim2.new(1, -170 - wpad, 1, 0))
		label(wrow, if done then `Done  +{goal.Coins} + medal` else `{have}/{goal.Target}   +{goal.Coins} + medal`, 17, GOLD, UDim2.new(1, -170, 0, 0), UDim2.fromOffset(160, 46), Enum.TextXAlignment.Right)
	end

	end
	if tab == "Pets" then
	-- Snacks (Config/PetGrow): a Lucky Bone for your next night, and treats to grow pets.
	local snackTitle: any = label(content, `Snacks     Treats: {pets.Treats or 0}     Lucky Bones: {pets.Lucky or 0}/{PetGrow.Lucky.Max}`, 20, Color3.new(1, 1, 1), UDim2.new(), UDim2.new(1, 0, 0, 28))
	snackTitle.LayoutOrder = nextOrder()
	for _, snack in PetGrow.Snacks do
		local row: any = Instance.new("Frame")
		row.BackgroundColor3 = ROW
		row.Size = UDim2.new(1, -8, 0, 56)
		row.LayoutOrder = nextOrder()
		round(row, 8)
		row.Parent = content
		local pad = rowIcon(row, snack.Icon, nil, 44)
		label(row, snack.Name, 19, Color3.new(1, 1, 1), UDim2.fromOffset(pad, 4), UDim2.new(1, -150 - pad, 0, 24))
		label(row, snack.Blurb, 14, Color3.fromRGB(210, 214, 232), UDim2.fromOffset(pad, 28), UDim2.new(1, -150 - pad, 0, 22))
		local full = snack.Id == "LuckyBone" and (pets.Lucky or 0) >= PetGrow.Lucky.Max
		smallButton(row, if full then "Full" else `{snack.Coins} coins`, if full then Color3.fromRGB(70, 74, 90) else Color3.fromRGB(190, 140, 40), function()
			if inLobby() and not full then
				Net.Client.fire("RequestBuySnack", snack.Id)
			end
		end)
	end
	-- Squad role: pick one before a night (lobby only). An outer-ring extra: hidden until the "Role" unlock (Config/Onboarding).
	local showRoles = isOpen("Role")
	if showRoles then
		local roleTitle: any = label(content, "Pick a role", 20, Color3.new(1, 1, 1), UDim2.new(), UDim2.new(1, 0, 0, 28))
		roleTitle.LayoutOrder = nextOrder()
	end
	local myRole: string = pets.Role or "Carrier"
	for _, r in (if showRoles then Extras.Roles else {}) :: { any } do
		local row: any = Instance.new("Frame")
		row.BackgroundColor3 = ROW
		row.Size = UDim2.new(1, -8, 0, 60)
		row.LayoutOrder = nextOrder()
		round(row, 8)
		row.Parent = content
		local pad = rowIcon(row, UISkin.PerkIcons[r.Id], nil, 44)
		label(row, r.Name, 19, Color3.new(1, 1, 1), UDim2.fromOffset(pad, 4), UDim2.new(1, -150 - pad, 0, 24))
		label(row, r.Blurb, 14, Color3.fromRGB(210, 214, 232), UDim2.fromOffset(pad, 28), UDim2.new(1, -150 - pad, 0, 28))
		smallButton(row, if myRole == r.Id then "Chosen" else "Pick", if myRole == r.Id then Color3.fromRGB(70, 150, 90) else Color3.fromRGB(70, 110, 170), function()
			if inLobby() then
				Net.Client.fire("RequestRole", r.Id)
			end
		end)
	end
	-- Pets: a creature you have banked can trot beside you and add perk levels (more banked = higher pet level).
	local petTitle: any = label(content, "Pick a pet", 20, Color3.new(1, 1, 1), UDim2.new(), UDim2.new(1, 0, 0, 28))
	petTitle.LayoutOrder = nextOrder()
	local bookForPets: { [string]: number } = pets.Book or {}
	for _, c in Creatures.List do
		local n = bookForPets[c.Id] or 0
		if c.Variant ~= nil and n == 0 then
			continue -- rare variants only show once you have rescued one
		end
		local bonus = Extras.PetBonus[c.Id]
		local lv = ProgressionRules.petLevel(bookForPets, c.Id)
		local row: any = Instance.new("Frame")
		row.BackgroundColor3 = ROW
		row.Size = UDim2.new(1, -8, 0, if VoxelUI.ready() then 84 else 56)
		row.LayoutOrder = nextOrder()
		round(row, 8)
		row.Parent = content
		local pad = rowIcon(row, nil, c.Id, 76)
		local pic: any = row:FindFirstChild("VoxPortrait")
		if pic and n == 0 then
			pic.ImageColor3 = Color3.fromRGB(20, 12, 34) -- not found yet: a dark silhouette with a lock
			VoxelUI.icon("lock", pic, 34, UDim2.fromScale(0.5, 0.55), Vector2.new(0.5, 0.5))
		end
		local grown = ProgressionRules.growStage(pets.Grow, c.Id)
		local grownName = if grown > 0 then `{PetGrow.Stages[grown].Name}!  ` else "" -- shown first on the second line
		local textW = if n > 0 then 290 else 150
		label(row, if n > 0 then `{c.DisplayName}  Lv {lv}/{#Extras.PetLevels}` else "???", 19, if n > 0 then Color3.new(1, 1, 1) else Color3.fromRGB(110, 100, 140), UDim2.fromOffset(pad, 8), UDim2.new(1, -textW - pad, 0, 24))
		local nextNeed = Extras.PetLevels[lv + 1]
		label(row, if n == 0 then "Rescue one to unlock!" elseif bonus then `{grownName}{bonus.Blurb}{if nextNeed then `   Next: {nextNeed} rescued ({n})` else "   MAX"}` else `{grownName}Grow it for more coins!`, 13, Color3.fromRGB(210, 214, 232), UDim2.fromOffset(pad, 34), UDim2.new(1, -textW - pad, 0, 40))
		if n > 0 then
			local on = pets.Pet == c.Id
			smallButton(row, if on then "Equipped" else "Equip", if on then Color3.fromRGB(70, 150, 90) else Color3.fromRGB(70, 110, 170), function()
				Net.Client.fire("RequestPet", c.Id)
			end)
			-- Grow (Config/PetGrow): coins + treats, once the pet level is high enough
			local stage, ready = ProgressionRules.nextGrow(bookForPets, pets.Grow, c.Id)
			local afford = stage ~= nil and ready and (pets.Treats or 0) >= stage.Treats
			local growText = if stage == nil then "MEGA!"
				elseif not ready then `Grow at Lv {stage.NeedLevel}`
				else `Grow {stage.Name}\n{stage.Coins} coins, {stage.Treats} treat{if stage.Treats == 1 then "" else "s"}`
			local grow = smallButton(row, growText, if afford then Color3.fromRGB(190, 140, 40) elseif stage == nil then Color3.fromRGB(150, 90, 190) else Color3.fromRGB(70, 74, 90), function()
				if stage and ready and inLobby() then
					Net.Client.fire("RequestGrowPet", c.Id)
				end
			end)
			grow.Position = UDim2.new(1, -140, 0.5, 0)
			grow.Size = UDim2.fromOffset(140, 48)
			grow.TextSize = 14
			grow.TextWrapped = true
		end
	end
	-- Collection book: every creature and relic you bank is a page.
	local book: { [string]: number } = pets.Book or {}
	local found, totalPages, rareFound = 0, #Relics.List, 0
	local names: { string } = {}
	local pageIds: { string } = {}
	for _, c in Creatures.List do
		local n = book[c.Id] or 0
		if c.Variant ~= nil then
			if n > 0 then -- Moonlit and Rainbow pages are bonus pages: shown once found, not counted in the total
				rareFound += 1
				table.insert(names, `{c.DisplayName} x{n}`)
				table.insert(pageIds, c.Id)
			end
			continue
		end
		totalPages += 1
		found += if n > 0 then 1 else 0
		table.insert(names, if n > 0 then `{c.DisplayName} x{n}` else "???")
		table.insert(pageIds, c.Id)
	end
	for _, r in Relics.List do
		local n = book[r.Id] or 0
		found += if n > 0 then 1 else 0
		table.insert(names, if n > 0 then `{r.DisplayName} x{n}` else "???")
		table.insert(pageIds, r.Id)
	end
	local nextMs = ""
	for _, m in Extras.Milestones do
		if not (pets.BookClaimed and pets.BookClaimed[tostring(m.Percent)]) then
			nextMs = `   Next reward at {m.Percent}%: {m.Coins} coins{if m.Cosmetic then " + a collar" else ""}`
			break
		end
	end
	local rareText = if rareFound > 0 then `  +{rareFound} rare` else ""
	local bookTitle: any = label(content, `Collection book  {found}/{totalPages}{rareText}{nextMs}`, 18, Color3.new(1, 1, 1), UDim2.new(), UDim2.new(1, -8, 0, 44))
	bookTitle.LayoutOrder = nextOrder()
	local grid: any = Instance.new("Frame")
	grid.BackgroundTransparency = 1
	local cellH = if VoxelUI.ready() then 128 else 58
	grid.Size = UDim2.new(1, -8, 0, 20 + math.ceil(#names / 4) * (cellH + 8))
	grid.LayoutOrder = nextOrder()
	grid.Parent = content
	local gl: any = Instance.new("UIGridLayout")
	gl.CellSize = UDim2.fromOffset(128, cellH)
	gl.CellPadding = UDim2.fromOffset(6, 6)
	gl.Parent = grid
	for idx, nm in names do
		local card: any = Instance.new("Frame")
		card.BackgroundColor3 = if nm == "???" then Color3.fromRGB(32, 20, 54) else ROW
		round(card, 6)
		card.Parent = grid
		local pic: any = if VoxelUI.ready() then VoxelUI.portrait(pageIds[idx], card, 84, UDim2.new(0.5, 0, 0, 4), Vector2.new(0.5, 0)) else nil
		if pic then
			if nm == "???" then
				pic.ImageColor3 = Color3.fromRGB(20, 12, 34)
				VoxelUI.icon("lock", pic, 30, UDim2.fromScale(0.5, 0.55), Vector2.new(0.5, 0.5))
			end
			label(card, nm, 14, if nm == "???" then Color3.fromRGB(110, 100, 140) else Color3.new(1, 1, 1), UDim2.new(0, 6, 1, -40), UDim2.new(1, -12, 0, 36), Enum.TextXAlignment.Center)
		else
			label(card, nm, 15, if nm == "???" then Color3.fromRGB(110, 100, 140) else Color3.new(1, 1, 1), UDim2.fromOffset(6, 0), UDim2.new(1, -12, 1, 0), Enum.TextXAlignment.Center)
		end
	end

	end
	if tab == "Wardrobe" then
	-- Wardrobe: collars, hats and trails. Owned ones can be worn; sold ones show a price; earned ones show how.
	local wardTitle: any = label(content, "Wardrobe", 20, Color3.new(1, 1, 1), UDim2.new(), UDim2.new(1, 0, 0, 30))
	wardTitle.LayoutOrder = nextOrder()
	local owned: { [string]: boolean } = pets.Owned or {}
	local wear: { [string]: string } = pets.Wear or {}
	for _, cos in Extras.Cosmetics do
		local row: any = Instance.new("Frame")
		row.BackgroundColor3 = ROW
		row.Size = UDim2.new(1, -8, 0, 52)
		row.LayoutOrder = nextOrder()
		round(row, 8)
		row.Parent = content
		local pad = rowIcon(row, if cos.Slot == "Hat" then "hat" elseif cos.Slot == "Trail" then "star" else "paw", nil, 40)
		local slotIcon: any = row:FindFirstChild("VoxIcon")
		if slotIcon then
			slotIcon.ImageColor3 = cos.Color:Lerp(Color3.new(1, 1, 1), 0.35)
		end
		label(row, `{cos.Name}  ({cos.Slot})`, 18, cos.Color:Lerp(Color3.new(1, 1, 1), 0.55), UDim2.fromOffset(pad, 0), UDim2.new(1, -150 - pad, 1, 0))
		if owned[cos.Id] then
			local on = wear[cos.Slot] == cos.Id
			smallButton(row, if on then "Wearing" else "Wear", if on then Color3.fromRGB(70, 150, 90) else Color3.fromRGB(70, 110, 170), function()
				Net.Client.fire("RequestEquip", cos.Id)
			end)
		elseif cos.Earn then
			label(row, cos.Earn, 13, Color3.fromRGB(190, 196, 215), UDim2.new(1, -230, 0, 0), UDim2.fromOffset(220, 44), Enum.TextXAlignment.Right)
		elseif cos.Coins then
			local coins: number = cos.Coins
			smallButton(row, `{coins} coins`, Color3.fromRGB(190, 140, 40), function()
				if inLobby() then
					Net.Client.fire("RequestBuyCosmetic", cos.Id)
				end
			end)
		else
			for key, def in Products.Items do
				if def.Kind == "Cosmetic" and def.Name == cos.Name then
					smallButton(row, priceText(def.Id, def.Price), Color3.fromRGB(150, 90, 190), function()
						Net.Client.fire("RequestPurchase", key)
					end)
				end
			end
		end
	end

	end
	if tab == "Shop" then
	-- Shop: boost, VIP and Forms. Revive is offered in the run itself.
	local shopTitle: any = label(content, "Shop", 20, Color3.new(1, 1, 1), UDim2.new(), UDim2.new(1, 0, 0, 30))
	shopTitle.LayoutOrder = nextOrder()
	local function shopRow(title: string, blurb: string, buttonText: string, color: Color3, onClick: () -> (), iconName: string?, portrait: string?)
		local row: any = Instance.new("Frame")
		row.BackgroundColor3 = ROW
		row.Size = UDim2.new(1, -8, 0, 64)
		row.LayoutOrder = nextOrder()
		round(row, 8)
		row.Parent = content
		local pad = rowIcon(row, iconName, portrait, 52)
		label(row, title, 19, Color3.new(1, 1, 1), UDim2.fromOffset(pad, 6), UDim2.new(1, -150 - pad, 0, 24))
		label(row, blurb, 14, Color3.fromRGB(190, 196, 215), UDim2.fromOffset(pad, 32), UDim2.new(1, -150 - pad, 0, 24))
		smallButton(row, buttonText, color, onClick)
	end
	local boostLeft = (pets.BoostUntil or 0) - os.time()
	local boost = Products.Items.Boost2x
	shopRow("2x Coins (30 min)", if boostLeft > 0 then `{boostLeft // 60} min left` else "Double coins for 30 min!", priceText(boost.Id, boost.Price), Color3.fromRGB(70, 130, 200), function()
		Net.Client.fire("RequestPurchase", "Boost2x")
	end, "bolt")
	local vip = Products.Passes.VIP
	if not (player:GetAttribute("Pass_VIP") == true) then
		shopRow("VIP", "+25% coins. Forever!", priceText(vip.Id, vip.Price), Color3.fromRGB(190, 140, 40), function()
			if vip.Id ~= 0 then
				MarketplaceService:PromptGamePassPurchase(player, vip.Id)
			end
		end, "trophy")
	end
	local forms: { [string]: boolean } = pets.Forms or {}
	for key, def in Products.Items do
		if def.Kind == "Form" then
			local fid = formIdOf(def)
			if fid ~= nil and not forms[fid] then
				shopRow(def.Name, "Wear it on runs!", priceText(def.Id, def.Price), Color3.fromRGB(150, 90, 190), function()
					Net.Client.fire("RequestPurchase", key)
				end, "ghost", fid)
			end
		end
	end
	end
	if tab == "Upgrades" then
	local hint: any = label(content, "Rescue pets to earn stars!", 14, Color3.fromRGB(150, 156, 175), UDim2.new(), UDim2.new(1, -8, 0, 40))
	hint.LayoutOrder = nextOrder()
	end
end

local function setOpen(open: boolean)
	if panel == nil then
		return
	end
	panel.Visible = open and inLobby() and OnboardingRules.unlocked(((DataController.Get("Pets") or {}) :: any).Runs, "Doghouse")
	if panel.Visible then
		refresh()
	end
end

local function updateButton()
	if openButton then
		openButton.Visible = inLobby() and isOpen("Doghouse")
	end
	if panel and panel.Visible and not inLobby() then
		panel.Visible = false
	end
end

-- Start: builds the button and panel, and keeps them in step with your data and where you are. May yield.
function DoghouseController:Start()
	local gui: any = Instance.new("ScreenGui")
	gui.Name = "Doghouse"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 20
	gui.Parent = player:WaitForChild("PlayerGui")

	local button: any = Instance.new("TextButton")
	button.Name = "OpenDoghouse"
	button.AnchorPoint = Vector2.new(0, 1)
	button.Position = UDim2.new(0, 12, 1, -80)
	button.Size = UDim2.fromOffset(200, 52)
	button.BackgroundColor3 = PANEL
	button.FontFace = FONT
	button.Text = "Doghouse"
	button:SetAttribute("VoxColor", "purple")
	button.TextSize = 18
	button.TextColor3 = GOLD
	round(button, 10)
	button.Parent = gui
	openButton = button
	phoneLayout(button, 0)

	local p: any = Instance.new("Frame")
	p.Name = "Panel"
	p.AnchorPoint = Vector2.new(0.5, 0.5)
	p.Position = UDim2.fromScale(0.5, 0.5)
	p.Size = UDim2.fromOffset(600, 540)
	p.BackgroundColor3 = PANEL
	p.Visible = false
	p.Parent = gui
	panel = p
	round(p, 14)
	local vox = VoxelUI.ready()
	if vox then
		p:SetAttribute("Vox", "panel")
		p.Size = UDim2.fromOffset(640, 560)
		VoxelUI.titlePlate(p, "THE DOGHOUSE", "house", 360)
	else
		label(p, "THE DOGHOUSE", 30, GOLD, UDim2.fromOffset(18, 8), UDim2.new(1, -80, 0, 36))
	end
	local tabBar: any = Instance.new("Frame")
	tabBar.BackgroundTransparency = 1
	tabBar.Position = UDim2.fromOffset(if vox then 26 else 14, if vox then 44 else 50)
	tabBar.Size = UDim2.new(1, if vox then -52 else -28, 0, if vox then 44 else 36)
	tabBar.Parent = p
	local tl: any = Instance.new("UIListLayout")
	tl.FillDirection = Enum.FillDirection.Horizontal
	tl.Padding = UDim.new(0, 6)
	tl.Parent = tabBar
	for _, name in TABS do
		local tb: any = Instance.new("TextButton")
		tb.Size = if vox then UDim2.fromOffset(112, 44) else UDim2.fromOffset(100, 36)
		tb.FontFace = FONT
		tb.TextSize = 17
		tb.Text = name
		tb.TextColor3 = Color3.new(1, 1, 1)
		tb.BackgroundColor3 = ROW
		round(tb, 6)
		tb.Parent = tabBar
		tabButtons[name] = tb
		tb.Activated:Connect(function()
			tab = name
			if content then
				content.CanvasPosition = Vector2.new(0, 0) -- each tab starts at its top
			end
			refresh()
		end)
	end
	local close: any = Instance.new("TextButton")
	close.Text = "X"
	close.FontFace = FONT
	close.TextSize = 20
	close.TextColor3 = Color3.new(1, 1, 1)
	close.BackgroundColor3 = Color3.fromRGB(120, 60, 60)
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -12, 0, 12)
	close.Size = UDim2.fromOffset(40, 32)
	round(close, 8)
	if vox then
		close.Name = "Close"
		close.Text = ""
		close:SetAttribute("VoxColor", "red")
		close.AnchorPoint = Vector2.new(1, 0)
		close.Position = UDim2.new(1, -14, 0, -6)
		close.Size = UDim2.fromOffset(56, 50)
		close.ZIndex = 6
	end
	close.Parent = p
	local scroll: any = Instance.new("ScrollingFrame")
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.Position = if vox then UDim2.fromOffset(28, 96) else UDim2.fromOffset(14, 94)
	scroll.Size = if vox then UDim2.new(1, -52, 1, -122) else UDim2.new(1, -28, 1, -108)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new()
	scroll.ScrollBarThickness = 6
	scroll.Parent = p
	local list: any = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 6)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = scroll
	content = scroll

	button.Activated:Connect(function()
		setOpen(not p.Visible)
	end)
	close.Activated:Connect(function()
		p.Visible = false
	end)
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if not processed and input.KeyCode == Enum.KeyCode.H then
			setOpen(not p.Visible)
		end
	end)
	local function later()
		task.defer(function() -- after the data mirror has the new value
			if p.Visible then
				refresh()
			end
		end)
	end
	DataController.OnChanged("Pets", later)
	DataController.OnChanged("Money", later)
	DataController.OnChanged("Settings", later)
	DataController.OnChanged("Pets", function()
		task.defer(updateButton)
	end)
	player:GetAttributeChangedSignal("InMap"):Connect(updateButton)
	updateButton()

	-- A small coin counter (the kit HUD that showed money is off).
	local coinChip: any = Instance.new("TextLabel")
	coinChip.Name = "CoinChip"
	coinChip.AnchorPoint = Vector2.new(1, 0)
	coinChip.Position = UDim2.new(1, -12, 0, 60)
	coinChip.Size = UDim2.fromOffset(150, 34)
	coinChip.BackgroundColor3 = PANEL
	coinChip.FontFace = FONT
	coinChip.TextSize = 20
	coinChip.TextColor3 = GOLD
	round(coinChip, 6)
	if vox then
		-- voxel chip: a coin icon and the number
		coinChip:SetAttribute("Vox", "none")
		coinChip.BackgroundTransparency = 1
		coinChip.Size = UDim2.fromOffset(170, 52)
		coinChip.TextXAlignment = Enum.TextXAlignment.Center
		coinChip.FontFace = VoxelUI.PixelFont
		coinChip.TextSize = 24
		for _, c in coinChip:GetChildren() do
			c:Destroy()
		end
		local pad: any = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, 52)
		pad.PaddingRight = UDim.new(0, 12)
		pad.Parent = coinChip
		local st: any = Instance.new("UIStroke")
		st.Color = UISkin.Ink
		st.Thickness = 2
		st.Parent = coinChip
		VoxelUI.chip(coinChip)
		coinChip.BackgroundTransparency = 1
		VoxelUI.icon("coin", coinChip, 40, UDim2.new(0, 8, 0.5, 0), Vector2.new(0, 0.5))
		-- the number sits in its own label: the chip's skin image is a child, so it would cover the chip's own text
		coinChip.Text = ""
		local amount: any = Instance.new("TextLabel")
		amount.Name = "Amount"
		amount.BackgroundTransparency = 1
		amount.Size = UDim2.fromScale(1, 1)
		amount.FontFace = VoxelUI.PixelFont
		amount.TextSize = 24
		amount.TextColor3 = GOLD
		amount.TextXAlignment = Enum.TextXAlignment.Center
		amount.ZIndex = 3
		local ast: any = Instance.new("UIStroke")
		ast.Color = UISkin.Ink
		ast.Thickness = 2
		ast.Parent = amount
		amount.Parent = coinChip
	end
	coinChip.Parent = gui
	local function syncCoins()
		local amount: any = coinChip:FindFirstChild("Amount")
		if amount then
			amount.Text = tostring(DataController.Get("Money") or 0)
		else
			coinChip.Text = `Coins {DataController.Get("Money") or 0}`
		end
	end
	DataController.OnChanged("Money", syncCoins)
	syncCoins()

	-- This game has its own screens: switch off the kit's leftovers (chairs, income, Items, shop, daily gift, codes, tutorial) and keep them off.
	local playerGui = player:WaitForChild("PlayerGui")
	local function hideKit(inst: Instance)
		if inst:IsA("ScreenGui") and (inst.Name == "HUD" or inst.Name == "Shop" or inst.Name == "Inventory" or inst.Name == "DailyRewards" or inst.Name == "Codes" or inst.Name == "Tutorial") then
			local g: any = inst
			g.Enabled = false
			g:GetPropertyChangedSignal("Enabled"):Connect(function()
				if g.Enabled then
					g.Enabled = false
				end
			end)
		end
	end
	for _, child in playerGui:GetChildren() do
		hideKit(child)
	end
	playerGui.ChildAdded:Connect(hideKit)

	-- Invite friends (lobby only) and a paid Revive for a caught dog (in a run only). Both are small, and only show when they matter.
	local invite: any = Instance.new("TextButton")
	invite.Name = "Invite"
	invite.AnchorPoint = Vector2.new(0, 1)
	invite.Position = UDim2.new(0, 12, 1, -138)
	invite.Size = UDim2.fromOffset(200, 52)
	invite.BackgroundColor3 = Color3.fromRGB(60, 110, 190)
	invite.FontFace = FONT
	invite.Text = "Invite"
	invite.TextSize = 17
	invite.TextColor3 = Color3.new(1, 1, 1)
	round(invite, 10)
	invite.Parent = gui
	phoneLayout(invite, 1)
	invite.Activated:Connect(function()
		pcall(function()
			local SocialService: any = (game :: any):GetService("SocialService")
			if SocialService:CanSendGameInviteAsync(player) then
				SocialService:PromptGameInvite(player)
			end
		end)
	end)
	local push: any = Instance.new("TextButton")
	push.Name = "PushLuck"
	push:SetAttribute("VoxIcon", "pumpkin")
	push.AnchorPoint = Vector2.new(0, 1)
	push.Position = UDim2.new(0, 12, 1, -196)
	push.Size = UDim2.fromOffset(200, 52)
	push.FontFace = FONT
	push.TextSize = 16
	push.TextColor3 = Color3.new(1, 1, 1)
	round(push, 10)
	push.Parent = gui
	phoneLayout(push, 2)
	local function syncPush()
		local on = player:GetAttribute("PushLuck") == true
		push.Text = if on then "Push your luck: ON" else "Push your luck: off"
		push.BackgroundColor3 = if on then Color3.fromRGB(190, 90, 40) else Color3.fromRGB(60, 64, 90)
		local st = workspace:GetAttribute("RunState")
		push.Visible = inLobby() and (st == "Lobby" or st == "Countdown") and isOpen("PushLuck")
	end
	push.Activated:Connect(function()
		Net.Client.fire("RequestPushLuck", player:GetAttribute("PushLuck") ~= true)
	end)
	player:GetAttributeChangedSignal("PushLuck"):Connect(syncPush)
	DataController.OnChanged("Pets", function()
		task.defer(syncPush)
	end)
	player:GetAttributeChangedSignal("InMap"):Connect(syncPush)
	workspace:GetAttributeChangedSignal("RunState"):Connect(syncPush)
	syncPush()
	local roleBtn: any = Instance.new("TextButton")
	roleBtn.Name = "Role"
	roleBtn:SetAttribute("VoxIcon", "paw")
	roleBtn.AnchorPoint = Vector2.new(0, 1)
	roleBtn.Position = UDim2.new(0, 12, 1, -254)
	roleBtn.Size = UDim2.fromOffset(200, 52)
	roleBtn.FontFace = FONT
	roleBtn.TextSize = 16
	roleBtn.TextColor3 = Color3.new(1, 1, 1)
	roleBtn.BackgroundColor3 = Color3.fromRGB(60, 64, 90)
	round(roleBtn, 6)
	roleBtn.Parent = gui
	phoneLayout(roleBtn, 3)
	local function syncRole()
		local pd: any = DataController.Get("Pets") or {}
		roleBtn.Text = `Role: {pd.Role or "Carrier"}`
		local st = workspace:GetAttribute("RunState")
		roleBtn.Visible = inLobby() and (st == "Lobby" or st == "Countdown") and isOpen("Role")
	end
	roleBtn.Activated:Connect(function()
		local pd: any = DataController.Get("Pets") or {}
		local order = Extras.Roles
		local idx = 1
		for i, r in order do
			if r.Id == (pd.Role or "Carrier") then
				idx = i
			end
		end
		Net.Client.fire("RequestRole", order[idx % #order + 1].Id)
	end)
	DataController.OnChanged("Pets", syncRole)
	player:GetAttributeChangedSignal("InMap"):Connect(syncRole)
	workspace:GetAttributeChangedSignal("RunState"):Connect(syncRole)
	syncRole()
	local revive: any = Instance.new("TextButton")
	revive.Name = "Revive"
	revive.AnchorPoint = Vector2.new(0.5, 1)
	revive.Position = UDim2.new(0.5, 0, 1, -90)
	revive.Size = UDim2.fromOffset(240, 44)
	revive.BackgroundColor3 = Color3.fromRGB(190, 70, 90)
	revive.FontFace = FONT
	revive.TextSize = 19
	revive.TextColor3 = Color3.new(1, 1, 1)
	round(revive, 10)
	revive.Visible = false
	revive.Parent = gui
	local rv = Products.Items.Revive
	revive.Text = `Revive me ({priceText(rv.Id, rv.Price)})`
	revive.Activated:Connect(function()
		Net.Client.fire("RequestPurchase", "Revive")
	end)
	-- Revive shows only when it can be used: you are caught, the night is on, and another dog is in the map (a lone dog is revived
	-- for free after a few seconds, so it never pays for nothing). The server checks the same before the Robux prompt.
	local function dogsInMap(): number
		local n = 0
		for _, p in Players:GetPlayers() do
			if p:GetAttribute("InMap") == true then
				n += 1
			end
		end
		return n
	end
	local function syncExtras()
		invite.Visible = false -- the lobby Friends button (PackController) has Invite now
		revive.Visible = player:GetAttribute("Ghost") == true
			and player:GetAttribute("ReviveSoon") ~= true
			and workspace:GetAttribute("RunState") == "Running"
			and dogsInMap() > 1
	end
	local function watch(p: Player)
		p:GetAttributeChangedSignal("InMap"):Connect(syncExtras)
	end
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(function()
		task.defer(syncExtras)
	end)
	player:GetAttributeChangedSignal("Ghost"):Connect(syncExtras)
	player:GetAttributeChangedSignal("ReviveSoon"):Connect(syncExtras)
	workspace:GetAttributeChangedSignal("RunState"):Connect(syncExtras)
	syncExtras()
end

return DoghouseController
