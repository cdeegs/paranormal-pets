--!strict
-- FormsController: the Collection Book, the equip screen and the "New Form!" pop-up (Batch 7).
--   Open the Book with the B key or the Book button. Each creature has a card: Locked until your squad banks it, then Equip / Unequip.
--   The server decides everything: RequestEquipForm only asks, and the saved list comes from the profile (DataController key "Pets").
--   Screen built by builders/55_forms_ui (FormsGui). The cards are clones of the authored CardTemplate.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Creatures = require(ReplicatedStorage.Shared.Config.Creatures)
local FormRules = require(ReplicatedStorage.Shared.Pets.FormRules)
local DataController = require(script.Parent.Parent.DataController)
local Net = require(ReplicatedStorage.Shared.Net.Net)

local POPUP_SECONDS = 3

local FormsController = {}

local book: any? = nil
local cards: { [string]: any } = {}
local popup: any? = nil
local popupUntil = 0

-- Redraws the cards, the progress and the coin count from the saved data.
local function refresh()
	local b = book
	local pets: any = DataController.Get("Pets")
	if b == nil or pets == nil then
		return
	end
	local have, total = FormRules.progress(pets.Forms)
	b.Progress.Text = `{have} / {total} Forms`
	b.Coins.Text = `Coins: {DataController.Get("Money") or 0}`
	for id, card in cards do
		local unlocked = FormRules.canEquip(pets.Forms, id)
		local banked = pets.Banked[id] or 0
		card.Status.Text = if unlocked then `Unlocked. Banked {banked}` else "Locked. Bank one to unlock"
		card.Equip.Visible = unlocked
		card.Equip.Text = if pets.Equipped == id then "Unequip" else "Equip"
	end
end

-- Opens or closes the Book.
local function toggle()
	if book then
		book.Visible = not book.Visible
		refresh()
	end
end

-- Shows the big "New Form!" pop-up for a few seconds.
local function showNewForm(id: string)
	local p = popup
	local creature = Creatures.ById[id]
	if p == nil or creature == nil then
		return
	end
	p.Text = `New Form! {creature.DisplayName}`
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
	for i, creature in Creatures.List do
		local card: any = template:Clone()
		card.Name = `Card_{creature.Id}`
		card.LayoutOrder = i
		card.Visible = true
		card.CreatureName.Text = creature.DisplayName
		card.CreatureName.TextColor3 = Creatures.RarityColors[creature.Rarity]
		card.Equip.Activated:Connect(function()
			Net.Client.fire("RequestEquipForm", creature.Id)
		end)
		card.Parent = book.List
		cards[creature.Id] = card
	end
	book.Close.Activated:Connect(toggle)
	local anyGui: any = gui
	anyGui.BookButton.Activated:Connect(toggle)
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
