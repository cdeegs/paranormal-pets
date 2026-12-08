--!strict
-- ShopController: the generic Shop screen (kit/builders/ui/30_screens.luau), bound by the name contract. It never
-- builds UI: rows are Clones of the authored ReplicatedStorage.UITemplates.ShopCard.
--   Tabs     buttons under Panel.Body.Content.Tabs with attribute Tab="<Name>" and a `Selected` bar
--   List     the ScrollingFrame the selected tab fills (Preview rows from the builder are deleted first)
--   Restock  header label, hidden unless a tab sets it (setHeader); Odds header button, hidden unless setOdds
-- Product tabs (Shared/UI/ShopRules): Featured, Passes, Currency (label = Config/Economy.Currency). A genre kit adds
-- its own tab with registerTab("Stock", fill): the button appears and fill(List) renders it (SimKit restock stock).
-- Robux rows carry Product=/Pass= on Buttons.Robux, so PurchaseController binds the price and the prompt.
-- Opening: a button with Opens="Shop" + ShopTab="<Tab>" opens on that tab, otherwise the default tab.
-- No Shop authored (a game without one): warns once and every call is a no-op.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Products = require(ReplicatedStorage.Shared.Config.Products)
local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local ShopRules = require(ReplicatedStorage.Shared.UI.ShopRules)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local DataController = require(script.Parent.DataController)
local Screens = require(script.Parent.Screens)

export type Fill = (list: Instance) -> ()

local SCREEN = "Shop"
-- Card fill per product tab (palette tokens: data-driven colors are allowed at runtime, Studio Build Rules).
local TAB_COLOR: { [string]: Color3 } = {
	Featured = Theme.Colors.Sun,
	Passes = Theme.Colors.Grape,
	Currency = Theme.Colors.Money,
}

local ShopController = {}

local gui: ScreenGui? = nil
local list: Instance? = nil
local tabs: Instance? = nil
local template: Instance? = nil
local restock: TextLabel? = nil
local odds: GuiButton? = nil
local registered: { [string]: Fill } = {}
local currentTab: string? = nil
local pendingTab: string? = nil
local oddsHandler: (() -> ())? = nil
local tabChanged = Signal.new() -- (tab)

local function tabButton(tab: string): GuiButton?
	local t = tabs
	local b = if t then t:FindFirstChild(tab) else nil
	if b ~= nil and b:IsA("GuiButton") and b:GetAttribute("Tab") == tab then
		return b :: GuiButton
	end
	return nil
end

local function child(parent: Instance, path: { string }): Instance?
	local node: Instance? = parent
	for _, name in path do
		node = if node then node:FindFirstChild(name) else nil
	end
	return node
end

local function setVisible(parent: Instance, path: { string }, visible: boolean)
	local node = child(parent, path)
	if node ~= nil and node:IsA("GuiObject") then
		(node :: GuiObject).Visible = visible
	end
end

local function setText(parent: Instance, path: { string }, text: string)
	local node = child(parent, path)
	if node ~= nil and node:IsA("TextLabel") then
		(node :: TextLabel).Text = text
	end
end

local function clearList()
	local l = list
	if l == nil then
		return
	end
	for _, row in l:GetChildren() do
		if row:IsA("GuiObject") then -- rows (and builder Preview rows); the layout and padding stay
			row:Destroy()
		end
	end
end

local function context(): ShopRules.Context
	local player = Players.LocalPlayer
	local oneTime: unknown = DataController.Get("OneTime")
	return {
		ownedOneTime = if type(oneTime) == "table" then oneTime :: { [string]: boolean } else {},
		ownsPass = function(key: string): boolean
			return player:GetAttribute("Pass_" .. key) == true
		end,
		restricted = player:GetAttribute("PaidRandomRestricted") == true,
	}
end

local function productRow(row: ShopRules.Row, tab: string, order: number)
	local l, tpl = list, template
	if l == nil or tpl == nil then
		return
	end
	local card = tpl:Clone()
	card.Name = row.key
	if card:IsA("GuiObject") then
		local frame = card :: GuiObject
		frame.LayoutOrder = order
		frame.BackgroundColor3 = TAB_COLOR[tab] or frame.BackgroundColor3
	end
	setText(card, { "ItemName" }, row.name)
	setVisible(card, { "RarityTag" }, false)
	if row.amount ~= nil then
		setText(card, { "PriceTag", "Price" }, Format.plus(row.amount))
	else
		setVisible(card, { "PriceTag" }, false)
	end
	setVisible(card, { "Stock" }, false)
	setVisible(card, { "SoldOut" }, false)
	setVisible(card, { "Owned" }, row.owned)
	setVisible(card, { "Buttons", "Buy" }, false)
	setVisible(card, { "Buttons", "Gift" }, false)
	local robux = child(card, { "Buttons", "Robux" })
	if robux ~= nil then
		-- Attributes before parenting: PurchaseController binds on DescendantAdded.
		robux:SetAttribute("Product", if row.kind == "Product" then row.key else nil)
		robux:SetAttribute("Pass", if row.kind == "Pass" then row.key else nil)
		if robux:IsA("GuiObject") then
			(robux :: GuiObject).Visible = not row.owned
		end
	end
	card.Parent = l
end

local function render(tab: string)
	local l = list
	if l == nil then
		return
	end
	clearList()
	ShopController.setHeader(nil)
	ShopController.setOdds(nil)
	local fill = registered[tab]
	if fill ~= nil then
		local ok, err = pcall(function()
			fill(l)
		end)
		if not ok then
			warn(`[Shop] tab {tab} failed to render: {err}`)
		end
		return
	end
	for i, row in ShopRules.rows(tab, Products.Items, Products.Passes, context()) do
		productRow(row, tab, i)
	end
end

-- Selects a tab and renders it (a hidden or unknown tab falls back to the default tab).
function ShopController.select(tab: string)
	if gui == nil then
		return
	end
	local button = tabButton(tab)
	if button == nil or not button.Visible then
		tab = ShopRules.defaultTab(registered)
	end
	currentTab = tab
	for _, name in ShopRules.TABS do
		local b = tabButton(name)
		if b then
			setVisible(b, { "Selected" }, name == tab)
		end
	end
	render(tab)
	tabChanged:Fire(tab)
end

function ShopController.current(): string?
	return currentTab
end

-- Re-renders the selected tab (stock changed, a pass was bought, ...). Cheap no-op while the Shop is closed.
function ShopController.refresh()
	local tab = currentTab
	if tab ~= nil and Screens.isOpen(SCREEN) then
		render(tab)
	end
end

-- A genre kit's tab: shows the authored Tab="<tab>" button (optionally relabelled) and renders it with fill(List).
function ShopController.registerTab(tab: string, fill: Fill, label: string?)
	registered[tab] = fill
	local button = tabButton(tab)
	if button == nil then
		if gui ~= nil then
			warn(`[Shop] no tab button with Tab="{tab}" under Shop Tabs: author it (kit/builders/ui/30_screens.luau)`)
		end
		return
	end
	button.Visible = true
	if label ~= nil then
		setText(button, { "Label" }, label)
	end
	if currentTab == tab then
		ShopController.refresh()
	end
end

-- The header line (e.g. "Restock in 4m 12s"); nil hides it. Reset to hidden on every tab change.
function ShopController.setHeader(text: string?)
	local label = restock
	if label then
		label.Visible = text ~= nil
		label.Text = text or ""
	end
end

-- The Odds header button (Bible 46, 48b: odds before any random item); nil hides it. Reset on every tab change.
function ShopController.setOdds(onOpen: (() -> ())?)
	oddsHandler = onOpen
	local button = odds
	if button then
		button.Visible = onOpen ~= nil
	end
end

function ShopController.OnTabChanged(fn: (tab: string) -> ()): Signal.Connection
	return tabChanged:Connect(fn)
end

local function bindOpener(inst: Instance)
	if not inst:IsA("GuiButton") or inst:GetAttribute("Opens") ~= SCREEN then
		return
	end
	local tab: unknown = inst:GetAttribute("ShopTab")
	if type(tab) ~= "string" then
		return
	end
	(inst :: GuiButton).Activated:Connect(function()
		pendingTab = tab
		if Screens.isOpen(SCREEN) then -- Screens may already have opened it from the same click
			pendingTab = nil
			ShopController.select(tab)
		end
	end)
end

function ShopController.Init(_self: any) end

function ShopController.Start(_self: any)
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local found = playerGui:FindFirstChild(SCREEN)
	if found == nil or not found:IsA("ScreenGui") then
		warn("[Shop] PlayerGui.Shop is not authored: ShopController idle (run kit/builders/ui/30_screens.luau)")
		return
	end
	local screen = found :: ScreenGui
	local content = child(screen, { "Holder", "Panel", "Body", "Content" }) or screen:FindFirstChild("Content", true)
	local header = screen:FindFirstChild("Header", true)
	local templates = ReplicatedStorage:FindFirstChild("UITemplates")
	local card = if templates then templates:FindFirstChild("ShopCard") else nil
	local problems: { string } = {}
	local foundList = if content then content:FindFirstChild("List") else nil
	local foundTabs = if content then content:FindFirstChild("Tabs") else nil
	if foundList == nil then
		table.insert(problems, "Shop ... Body.Content.List (ScrollingFrame)")
	end
	if foundTabs == nil then
		table.insert(problems, "Shop ... Body.Content.Tabs (Tab buttons)")
	end
	if card == nil then
		table.insert(problems, "ReplicatedStorage.UITemplates.ShopCard (kit/builders/ui/20_templates.luau)")
	end
	if #problems > 0 then
		error(`[Shop] author in Studio: {table.concat(problems, "; ")}`)
	end
	gui = screen
	list = foundList
	tabs = foundTabs
	template = card
	local label = if header then header:FindFirstChild("Restock") else nil
	if label ~= nil and label:IsA("TextLabel") then
		restock = label :: TextLabel
	end
	local oddsButton = if header then header:FindFirstChild("Odds", true) else nil
	if oddsButton ~= nil and oddsButton:IsA("GuiButton") then
		odds = oddsButton :: GuiButton
		(oddsButton :: GuiButton).Activated:Connect(function()
			local fn = oddsHandler
			if fn then
				fn()
			end
		end)
	end
	local currencyTab = tabButton("Currency")
	if currencyTab then
		setText(currencyTab, { "Label" }, Economy.Currency)
	end
	for tab in registered do -- registered before Start (a genre controller's Init)
		local b = tabButton(tab)
		if b then
			b.Visible = true
		end
	end
	for _, name in ShopRules.TABS do
		local b = tabButton(name)
		if b then
			b.Activated:Connect(function()
				ShopController.select(name)
			end)
		end
	end
	for _, inst in playerGui:GetDescendants() do
		bindOpener(inst)
	end
	playerGui.DescendantAdded:Connect(bindOpener)
	Screens.OnOpened(function(name: string)
		if name ~= SCREEN then
			return
		end
		task.defer(function() -- after the opener's own Activated handler has set pendingTab
			local tab = pendingTab or currentTab or ShopRules.defaultTab(registered)
			pendingTab = nil
			ShopController.select(tab)
		end)
	end)
	-- Ownership changes re-render the open tab (Owned chips, hidden paid random items).
	Players.LocalPlayer.AttributeChanged:Connect(function(attr: string)
		if string.sub(attr, 1, 5) == "Pass_" or attr == "PaidRandomRestricted" then
			ShopController.refresh()
		end
	end)
	DataController.OnChanged("OneTime", function()
		ShopController.refresh()
	end)
	clearList() -- the builder's Preview rows never show at runtime
end

return ShopController
