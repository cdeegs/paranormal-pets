--!strict
-- FormsController: the Pet Book and the "New in your Book!" pop-up (Batch 7; a grid of picture tiles since overhaul batch 3).
--   Open the Book with the B key or the Book button. Each pet has a tile: dark with a lock until your squad rescues one, then its
--   picture, how many you rescued, and Wear / Take off (your dog wears the pet's colours).
--   The server decides everything: RequestEquipForm only asks, and the saved list comes from the profile (DataController key "Pets").
--   Screen built by builders/55_forms_ui (FormsGui). The cards are clones of the authored CardTemplate.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Creatures = require(ReplicatedStorage.Shared.Config.Creatures)
local FormRules = require(ReplicatedStorage.Shared.Pets.FormRules)
local DataController = require(script.Parent.Parent.DataController)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local VoxelUI = require(ReplicatedStorage.Shared.UI.VoxelUI)
local UISkin = require(ReplicatedStorage.Shared.Config.UISkin)
local OnboardingRules = require(ReplicatedStorage.Shared.Pets.OnboardingRules)

local POPUP_SECONDS = 3

local FormsController = {}

local book: any? = nil
local cards: { [string]: any } = {}
local popup: any? = nil
local popupUntil = 0
local tiles = false -- the Book is the tile grid (the voxel kit is loaded)

-- Redraws the cards, the progress and the coin count from the saved data.
local function refresh()
	local b = book
	local pets: any = DataController.Get("Pets")
	if b == nil or pets == nil then
		return
	end
	local have, total = FormRules.progress(pets.Forms)
	b.Progress.Text = `{have} / {total} pets rescued`
	b.Coins.Text = `Coins: {DataController.Get("Money") or 0}`
	for id, card in cards do
		local unlocked = FormRules.canEquip(pets.Forms, id)
		local banked = pets.Banked[id] or 0
		if tiles then
			-- found: the count is a small badge in the corner; not found: the words sit where the button would be
			local g = UISkin.BookGrid
			card.Status.Text = if unlocked then `x{banked}` else "Not found yet"
			card.Status.TextXAlignment = if unlocked then Enum.TextXAlignment.Right else Enum.TextXAlignment.Center
			card.Status.Position = if unlocked then UDim2.new(0, 6, 0, 6) else UDim2.new(0, 6, 1, -g.ButtonHeight - 8)
			card.Status.Size = if unlocked then UDim2.new(1, -14, 0, 18) else UDim2.new(1, -12, 0, g.ButtonHeight)
		else
			card.Status.Text = if unlocked then `Rescued x{banked}` else "Rescue one to unlock"
		end
		card.Equip.Visible = unlocked
		local creature = Creatures.ById[id]
		card.Visible = unlocked or (creature ~= nil and creature.Variant == nil) -- a Moonlit or Rainbow card shows once you have it
		local pic: any = card:FindFirstChild("VoxPortrait")
		if pic then
			pic.ImageColor3 = if unlocked then Color3.new(1, 1, 1) else Color3.fromRGB(20, 12, 34)
			local lock = pic:FindFirstChild("VoxIcon")
			if lock then
				lock.Visible = not unlocked
			end
		end
		card.Equip.Text = if pets.Equipped == id then "Take off" else "Wear"
	end
end

-- Opens or closes the Book.
local function bookOpen(): boolean
	local pets: any = DataController.Get("Pets") or {}
	return OnboardingRules.unlocked(pets.Runs, "Book")
end

local function toggle()
	if book and (book.Visible or bookOpen()) then
		book.Visible = not book.Visible
		refresh()
	end
end

-- Shows the big "New Form!" pop-up for a few seconds.
local function showNewForm(id: string)
	local p = popup
	local creature = Creatures.ById[id]
	if p == nil or creature == nil or not bookOpen() then
		return
	end
	p.Text = `New in your Book! {creature.DisplayName}`
	p.Visible = true
	popupUntil = os.clock() + POPUP_SECONDS
	task.delay(POPUP_SECONDS, function()
		if os.clock() >= popupUntil and popup then
			popup.Visible = false
		end
	end)
	refresh()
end

-- Init: runs once when the client starts, before any Start. Must not yield.
function FormsController:Init() end

-- Start: finds the screen, builds a card per creature, and listens. May yield.
function FormsController:Start()
	local gui = Players.LocalPlayer:WaitForChild("PlayerGui"):WaitForChild("FormsGui", 15)
	book = if gui then gui:FindFirstChild("Book") else nil
	popup = if gui then gui:FindFirstChild("NewForm") else nil
	local template = if book then book.List:FindFirstChild("CardTemplate") else nil
	if gui == nil or book == nil or template == nil then
		warn("[FormsController] FormsGui is missing: run builder 55_forms_ui")
		return
	end
	tiles = VoxelUI.ready()
	local g = UISkin.BookGrid
	if tiles then
		local list: any = (book :: any).List
		local old = list:FindFirstChildWhichIsA("UIListLayout")
		if old then
			old:Destroy()
		end
		local grid: any = Instance.new("UIGridLayout")
		grid.CellSize = UDim2.new(1 / g.Columns, -g.Gap - 2, 0, g.TileHeight)
		grid.CellPadding = UDim2.fromOffset(g.Gap, g.Gap)
		grid.SortOrder = Enum.SortOrder.LayoutOrder
		grid.Parent = list
		list.CanvasSize = UDim2.new()
		list.AutomaticCanvasSize = Enum.AutomaticSize.Y
		list.ScrollingDirection = Enum.ScrollingDirection.Y
	end
	for i, creature in Creatures.List do
		local card: any = template:Clone()
		card.Name = `Card_{creature.Id}`
		card.LayoutOrder = i
		card.Visible = true
		card.CreatureName.Text = creature.DisplayName
		local rc: Color3 = Creatures.RarityColors[creature.Rarity]
		card.CreatureName.TextColor3 = if rc.R + rc.G + rc.B < 0.9 then rc:Lerp(Color3.new(1, 1, 1), 0.55) else rc -- dark rarity colours stay readable
		if tiles then
			-- a tile: picture on top, name under it, the button (or "Not found yet") at the bottom
			local pic = VoxelUI.portrait(creature.Id, card, g.Portrait, UDim2.new(0.5, 0, 0, 8), Vector2.new(0.5, 0))
			if pic then
				VoxelUI.icon("lock", pic, 36, UDim2.fromScale(0.5, 0.55), Vector2.new(0.5, 0.5))
			end
			local name: any = card.CreatureName
			name.Position = UDim2.new(0, 6, 0, g.Portrait + 10)
			name.Size = UDim2.new(1, -12, 0, g.NameSize + 6)
			name.TextXAlignment = Enum.TextXAlignment.Center
			name.TextScaled = true
			local cap: any = Instance.new("UITextSizeConstraint")
			cap.MaxTextSize = g.NameSize
			cap.MinTextSize = 10
			cap.Parent = name
			card.Status.TextSize = 15
			card.Status.ZIndex = 5
			card.Equip.AnchorPoint = Vector2.new(0.5, 1)
			card.Equip.Position = UDim2.new(0.5, 0, 1, -8)
			card.Equip.Size = UDim2.new(1, -20, 0, g.ButtonHeight)
			card.Equip.TextSize = 20
		end
		card.Equip.Activated:Connect(function()
			Net.Client.fire("RequestEquipForm", creature.Id)
		end)
		card.Parent = book.List
		cards[creature.Id] = card
	end
	book.Close.Activated:Connect(toggle)
	local anyGui: any = gui
	anyGui.BookButton.Activated:Connect(toggle)
	-- New players meet the Book after their first night (Config/Onboarding); the first-bank moment names the Form instead.
	-- During a night the button is put away (the screen is for the rescue); the B key still opens the Book.
	local function syncBook()
		anyGui.BookButton.Visible = bookOpen() and Players.LocalPlayer:GetAttribute("InMap") ~= true
	end
	Players.LocalPlayer:GetAttributeChangedSignal("InMap"):Connect(syncBook)
	DataController.OnChanged("Pets", syncBook)
	DataController.OnLoaded(syncBook)
	syncBook()
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if not processed and input.KeyCode == Enum.KeyCode.B then
			toggle()
		end
	end)
	DataController.OnChanged("Pets", refresh)
	DataController.OnChanged("Money", refresh)
	Net.Client.on("FormUnlocked", showNewForm)
	DataController.OnLoaded(refresh)
	refresh()
end

return FormsController
