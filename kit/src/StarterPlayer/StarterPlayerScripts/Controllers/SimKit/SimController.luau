--!strict
-- SimKit/SimController: the client side of SimKit (kit/SimKit.md). It creates no UI: it binds what was AUTHORED.
--   * Prompts: ProximityPrompts tagged SimKitPrompt carry attribute SimAction (BuyUnit, StealUnit, SellUnit, LockBase,
--     CollectIncome, OpenShop, RollUnit, Rebirth); Triggered sends the matching Sim* remote (the server re-checks
--     everything). Unit models carry a Steal and a Sell prompt: only Steal shows on other plots, only Sell on yours.
--   * GuiButtons with attribute SimAction (the hero widgets' Lock / Roll buttons, Shop rows) do the same.
--   * Hero widgets (kit/builders/ui/40_hero_widgets.luau, attribute Hero = kind) are refreshed 4x a second from the
--     replicated Sim data, player attributes (SimIncome, SimMult, SimProgress, SimProgressText) and plot attributes
--     (LockedUntil, LockTotal): text via Shared/SimKit/HeroText (spec'd).
--   * Shop: registers the "Stock" tab (Config/SimKit.Shop) with ShopController: rows are UITemplates.ShopCard clones.
--   * Feedback: SimTheft (alarm, chase: auto-tags the thief when you catch up), SimRolled, SimOffline (docked card via
--     PopupGate, D8), index milestones are claimed as soon as they are reached.
-- Idle in a place without ReplicatedStorage.SimKit (authored by the world builder), like TableController.
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.SimKit)
local HeroText = require(ReplicatedStorage.Shared.SimKit.HeroText)
local Restock = require(ReplicatedStorage.Shared.SimKit.Restock)
local Units = require(ReplicatedStorage.Shared.SimKit.Units)
local Rebirth = require(ReplicatedStorage.Shared.SimKit.Rebirth)
local Index = require(ReplicatedStorage.Shared.SimKit.Index)
local Conveyor = require(ReplicatedStorage.Shared.SimKit.Conveyor)
local Geometry = require(ReplicatedStorage.Shared.SimKit.Geometry)
local SimTypes = require(ReplicatedStorage.Shared.SimKit.Types)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local DataController = require(script.Parent.Parent.DataController)
local ButtonFx = require(script.Parent.Parent.ButtonFx)
local Screens = require(script.Parent.Parent.Screens)
local Toasts = require(script.Parent.Parent.Toasts)
local SoundController = require(script.Parent.Parent.SoundController)
local PopupGate = require(script.Parent.Parent.PopupGate)
local ShopController = require(script.Parent.Parent.ShopController)

type SimData = SimTypes.SimData

local SimController = {}

local player = Players.LocalPlayer
local active = false
local widgets: { [Instance]: string } = {}
local boundPrompts: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local boundButtons: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local chase: { thief: number, untilAt: number }? = nil
local shownCycle = -1

local function now(): number
	return workspace:GetServerTimeNow()
end

local function sim(): SimData?
	local value: unknown = DataController.Get("Sim")
	return if type(value) == "table" then value :: SimData else nil
end

local function money(): number
	local value: unknown = DataController.Get("Money")
	return if type(value) == "number" then value else 0
end

local function numberAttr(inst: Instance, name: string): number?
	local v: unknown = inst:GetAttribute(name)
	return if type(v) == "number" then v else nil
end

-- The attribute on the instance or its nearest ancestor that has it.
local function findAttr(inst: Instance, name: string): any
	local node: Instance? = inst
	while node ~= nil do
		local v = node:GetAttribute(name)
		if v ~= nil then
			return v
		end
		node = node.Parent
	end
	return nil
end

local function myPlot(): Instance?
	for _, plot in CollectionService:GetTagged(Config.Plots.Tag) do
		if plot:GetAttribute("OwnerUserId") == player.UserId then
			return plot
		end
	end
	return nil
end

local function child(root: Instance, name: string): Instance?
	return root:FindFirstChild(name, true)
end

local function setText(root: Instance, name: string, text: string)
	local label = child(root, name)
	if label ~= nil and label:IsA("TextLabel") then
		(label :: TextLabel).Text = text
	end
end

local function setVisible(root: Instance, name: string, visible: boolean)
	local g = child(root, name)
	if g ~= nil and g:IsA("GuiObject") then
		(g :: GuiObject).Visible = visible
	end
end

local function setFillX(root: Instance, name: string, fraction: number)
	local g = child(root, name)
	if g ~= nil and g:IsA("GuiObject") then
		(g :: GuiObject).Size = UDim2.fromScale(math.clamp(fraction, 0, 1), 1)
	end
end

local function unitName(unitId: string, mut: string?): string
	local def = Config.Units[unitId]
	local m = if mut and mut ~= "" then Units.mutation(Config, mut) else nil
	return (if m then m.Name .. " " else "") .. (if def then def.Name else unitId)
end

-- A modal from UITemplates.ConfirmModal (cloned into the HUD; Confirm/Cancel/Close destroy it).
local function modal(title: string, message: string, confirmText: string?, onConfirm: (() -> ())?)
	local templates = ReplicatedStorage:FindFirstChild("UITemplates")
	local template = templates and templates:FindFirstChild("ConfirmModal")
	local hud = player:WaitForChild("PlayerGui"):FindFirstChild("HUD")
	if template == nil or hud == nil then
		Toasts.show(message, "Info")
		return
	end
	local copy = template:Clone()
	setText(copy, "Title", title)
	setText(copy, "Message", message)
	local confirm = child(copy, "Confirm")
	local cancel = child(copy, "Cancel")
	if confirm ~= nil then
		setText(confirm, "Label", confirmText or "Okay")
	end
	if onConfirm == nil and cancel ~= nil and cancel:IsA("GuiObject") then
		(cancel :: GuiObject).Visible = false
	end
	for _, name in { "Confirm", "Cancel", "Close" } do
		local b = child(copy, name)
		if b ~= nil and b:IsA("GuiButton") then
			(b :: GuiButton).Activated:Connect(function()
				copy:Destroy()
				if name == "Confirm" and onConfirm ~= nil then
					onConfirm()
				end
			end)
		end
	end
	if copy:IsA("GuiObject") then
		(copy :: GuiObject).Visible = true
	end
	copy.Parent = hud
	SoundController.play("Open")
end

local function showRebirth()
	local s = sim()
	if s == nil or not Config.Rebirth.Enabled then
		return
	end
	local owned: { [string]: boolean } = {}
	for key in Config.Income.PassMultipliers do
		owned[key] = player:GetAttribute("Pass_" .. key) == true
	end
	local p = Rebirth.preview(s, money(), Config, Index.bonus(s, Config), Units.passMult(Config, owned))
	local lines = {
		`Cost: {Format.short(p.Cost)} {Config.Names.Currency}`,
		`Income x{math.floor(p.MultNow * 100 + 0.5) / 100} -> x{math.floor(p.MultAfter * 100 + 0.5) / 100}`,
		"Keep: " .. table.concat(p.Keep, ", "),
		"Lose: " .. table.concat(p.Lose, ", "),
	}
	if #p.Missing > 0 then
		local names = {}
		for _, id in p.Missing do
			table.insert(names, unitName(id))
		end
		table.insert(lines, "Needs: " .. table.concat(names, ", "))
	end
	modal(`Rebirth {p.Next}`, table.concat(lines, "\n"), if p.Ready then "Rebirth" else nil, if p.Ready
		then function()
			Net.Client.fire("SimRebirth")
		end
		else nil)
end

local function showStockOdds()
	local lines = {}
	for _, o in Restock.odds(Config.Shop) do
		table.insert(lines, `{o.Name} ({o.Rarity}): {Format.percent(o.Percent / 100)} per restock`)
	end
	modal("Stock Odds", table.concat(lines, "\n"), nil, nil)
end

local ACTIONS: { [string]: (inst: Instance) -> () } = {
	BuyUnit = function(inst: Instance)
		local k: unknown = findAttr(inst, "SpawnIndex")
		if type(k) == "number" then
			Net.Client.fire("SimBuyUnit", k)
		end
	end,
	StealUnit = function(inst: Instance)
		local plotId: unknown, slot: unknown = findAttr(inst, "PlotId"), findAttr(inst, "Slot")
		if type(plotId) == "number" and type(slot) == "number" then
			Net.Client.fire("SimStealUnit", plotId, slot)
		end
	end,
	SellUnit = function(inst: Instance)
		local uid: unknown = findAttr(inst, "Uid")
		if type(uid) == "string" then
			Net.Client.fire("SimSellUnit", uid)
		end
	end,
	LockBase = function()
		Net.Client.fire("SimLockBase")
	end,
	CollectIncome = function()
		Net.Client.fire("SimCollectIncome")
	end,
	OpenShop = function()
		Screens.open("Shop")
		ShopController.select("Stock")
	end,
	BuyStock = function(inst: Instance)
		local item: unknown = findAttr(inst, "Item")
		if type(item) == "string" then
			Net.Client.fire("SimBuyStock", item)
		end
	end,
	RollUnit = function(inst: Instance)
		local tableId: unknown = findAttr(inst, "Table")
		if type(tableId) ~= "string" or tableId == "" then
			tableId = next(Config.Rolls)
		end
		if type(tableId) == "string" and Config.Rolls[tableId] ~= nil then
			Net.Client.fire("SimRollUnit", tableId)
		end
	end,
	Rebirth = function()
		showRebirth()
	end,
}

local function dispatch(inst: Instance)
	local action: unknown = inst:GetAttribute("SimAction")
	local fn = if type(action) == "string" then ACTIONS[action] else nil
	if fn ~= nil then
		fn(inst)
	end
end

local function bindPrompt(inst: Instance)
	if boundPrompts[inst] or not inst:IsA("ProximityPrompt") then
		return
	end
	boundPrompts[inst] = true;
	(inst :: ProximityPrompt).Triggered:Connect(function()
		dispatch(inst)
	end)
end

local function bindButton(inst: Instance)
	if boundButtons[inst] or not inst:IsA("GuiButton") or type(inst:GetAttribute("SimAction")) ~= "string" then
		return
	end
	boundButtons[inst] = true;
	(inst :: GuiButton).Activated:Connect(function()
		if (inst :: GuiButton).Active then
			dispatch(inst)
		end
	end)
end

local function bindWidget(inst: Instance)
	local kind: unknown = inst:GetAttribute("Hero")
	if type(kind) == "string" and widgets[inst] == nil and inst:IsDescendantOf(player:WaitForChild("PlayerGui")) then
		widgets[inst] = kind
	end
	bindButton(inst)
end

-- Steal prompts only on other players' units; Sell only on yours.
local function refreshPrompts()
	for inst in boundPrompts do
		if inst.Parent ~= nil and inst:IsA("ProximityPrompt") then
			local action: unknown = inst:GetAttribute("SimAction")
			local owner: unknown = findAttr(inst, "OwnerUserId")
			if action == "StealUnit" then
				(inst :: ProximityPrompt).Enabled = Config.Steal.Enabled and type(owner) == "number" and owner ~= player.UserId
			elseif action == "SellUnit" then
				(inst :: ProximityPrompt).Enabled = owner == player.UserId
			end
		end
	end
end

local function nextTarget(s: SimData): (string?, number)
	local best: string? = nil
	local bestPrice = math.huge
	for _, e in Conveyor.entries(Config) do
		local def = Config.Units[e.id]
		if def ~= nil and not s.Index[e.id] and def.Price < bestPrice then
			best, bestPrice = e.id, def.Price
		end
	end
	return best, if best then bestPrice else 0
end

local function updateWidget(root: Instance, kind: string, s: SimData?, t: number)
	if root:IsA("GuiObject") and kind == "BaseLockChip" then
		local plot = myPlot()
		local guiRoot = root :: GuiObject
		guiRoot.Visible = plot ~= nil and Config.Steal.Enabled
		if plot ~= nil then
			local text, fill, locked = HeroText.lock(numberAttr(plot, "LockedUntil") or 0, t, numberAttr(plot, "LockTotal") or 0, Config.Names.Base)
			setText(root, "Label", text)
			setFillX(root, "Fill", fill)
			local lock = child(root, "Lock")
			if lock ~= nil and lock:IsA("GuiButton") then
				ButtonFx.setBlocked(lock :: GuiButton, locked)
			end
		end
	elseif root:IsA("GuiObject") and kind == "RestockCountdown" then
		(root :: GuiObject).Visible = Config.Shop.Enabled and #Config.Shop.Items > 0
		setText(root, "Label", HeroText.restock(Restock.endsAt(t, Config.Shop.PeriodSeconds), t))
	elseif kind == "CapacityChip" and s ~= nil then
		local placed = Units.counts(s)
		local text, full = HeroText.capacity(placed, Units.slots(s, Config))
		setText(root, "Label", text)
		setVisible(root, "Full", full)
	elseif kind == "IncomeStack" then
		local inc, mult, show = HeroText.income(numberAttr(player, "SimIncome") or 0, numberAttr(player, "SimMult") or 1)
		setText(root, "Income", inc)
		local chip = child(root, "Mult")
		if chip ~= nil then
			setText(chip, "Label", mult)
			if chip:IsA("GuiObject") then
				(chip :: GuiObject).Visible = show
			end
		end
	elseif kind == "NextBuyBar" and s ~= nil then
		local unitId, price = nextTarget(s)
		local found, total = Index.count(s, Config)
		if unitId == nil and Config.Rebirth.Enabled then
			setText(root, "ItemName", `Rebirth {s.Rebirths + 1}`)
			price = Rebirth.cost(s.Rebirths, Config)
		else
			setText(root, "ItemName", if unitId then unitName(unitId) else "All found")
		end
		local fill, eta = HeroText.nextBuy(money(), price, numberAttr(player, "SimIncome") or 0)
		setText(root, "Price", Format.short(price))
		setText(root, "Eta", eta)
		local bar = child(root, "Progress")
		if bar ~= nil then
			setFillX(bar, "Fill", fill)
			setText(bar, "Label", `{math.floor(fill * 100)}%`)
		end
		setText(root, "Count", `{found} / {total}`)
	elseif kind == "RollButton" then
		local roll = child(root, "Roll")
		local tableId: unknown = if roll then roll:GetAttribute("Table") else nil
		if type(tableId) ~= "string" or tableId == "" then
			tableId = next(Config.Rolls)
		end
		local def = if type(tableId) == "string" then Config.Rolls[tableId] else nil
		setText(root, "Cost", if def then Format.short(def.Price) else "")
		local luckValue = numberAttr(ReplicatedStorage, "SimServerLuck") or 1
		local luckText, showLuck = HeroText.luck(luckValue)
		local chip = child(root, "Luck")
		if chip ~= nil then
			setText(chip, "Label", luckText)
			if chip:IsA("GuiObject") then
				(chip :: GuiObject).Visible = showLuck
			end
		end
	elseif kind == "ProgressRail" then
		local p, label = HeroText.progress(numberAttr(player, "SimProgress") or 0)
		local custom: unknown = player:GetAttribute("SimProgressText")
		local track = child(root, "Track")
		local fillFrame = track and track:FindFirstChild("Fill")
		if fillFrame ~= nil and fillFrame:IsA("GuiObject") then
			(fillFrame :: GuiObject).Size = UDim2.fromScale(1, p)
		end
		local marker = track and track:FindFirstChild("Marker")
		if marker ~= nil and marker:IsA("GuiObject") then
			local m = marker :: GuiObject
			m.Position = UDim2.new(m.Position.X.Scale, m.Position.X.Offset, 1 - p, 0)
		end
		setText(root, "Value", if type(custom) == "string" and custom ~= "" then custom else label)
	end
end

-- The Shop's Stock tab: one ShopCard per restock item (in stock or sold out).
local function fillStock(list: Instance)
	local templates = ReplicatedStorage:FindFirstChild("UITemplates")
	local template = templates and templates:FindFirstChild("ShopCard")
	local s = sim()
	if template == nil then
		return
	end
	local t = now()
	local cycle = Restock.cycle(t, Config.Shop.PeriodSeconds)
	shownCycle = cycle
	for i, item in Config.Shop.Items do
		local left = if s then Restock.left(s, Config.Shop, cycle, item.Id) else 0
		local stocked = (Restock.stock(Config.Shop, cycle)[item.Id] or 0) > 0
		if stocked then
			local row = template:Clone()
			row.Name = "Stock_" .. item.Id
			if row:IsA("GuiObject") then
				(row :: GuiObject).LayoutOrder = i
			end
			setText(row, "ItemName", item.Name)
			local tag = child(row, "RarityTag")
			if tag ~= nil then
				setText(tag, "Label", item.Rarity)
			end
			setText(row, "Price", Format.short(item.Price))
			setText(row, "Stock", `Stock: {left}`)
			setVisible(row, "Stock", left > 0)
			setVisible(row, "SoldOut", left <= 0)
			setVisible(row, "Robux", false)
			setVisible(row, "Gift", false)
			setVisible(row, "Owned", false)
			local buy = child(row, "Buy")
			if buy ~= nil then
				buy:SetAttribute("SimAction", "BuyStock")
				buy:SetAttribute("Item", item.Id)
				if buy:IsA("GuiButton") then
					ButtonFx.setBlocked(buy :: GuiButton, left <= 0)
				end
			end
			row.Parent = list
		end
	end
	ShopController.setHeader(HeroText.restock(Restock.endsAt(t, Config.Shop.PeriodSeconds), t))
	ShopController.setOdds(showStockOdds)
end

local function onTheft(event: string, _plotId: number, unitId: string, thiefId: number, ownerId: number, recoverUntil: number)
	local name = unitName(unitId)
	if ownerId == player.UserId then
		if event == "Started" then
			local canChase = Config.Steal.RecoverSeconds > 0
			Toasts.show(if canChase then `Your {name} was stolen! Catch the thief!` else `Your {name} was stolen!`, "Bad")
			SoundController.play("Error")
			if canChase then
				chase = { thief = thiefId, untilAt = recoverUntil }
			end
		elseif event == "Recovered" or event == "Returned" then
			chase = nil
			Toasts.show(`Your {name} is back home!`, "Good")
		elseif event == "Delivered" then
			chase = nil
			Toasts.show(`Your {name} was taken.`, "Bad")
		end
	elseif thiefId == player.UserId then
		if event == "Started" then
			Toasts.show(`Got the {name}! Run back to your {Config.Names.Base}!`, "Info")
		elseif event == "Delivered" then
			Toasts.show(`The {name} is yours!`, "Reward")
			SoundController.play("Coin")
		elseif event == "Recovered" then
			Toasts.show(`They took the {name} back!`, "Bad")
		elseif event == "Returned" then
			Toasts.show(`The {name} went home.`, "Info")
		end
	end
end

-- The owner chases: when close enough to the thief inside the recover window, tag (the server re-checks).
local function chaseStep()
	local c = chase
	if c == nil then
		return
	end
	if now() >= c.untilAt then
		chase = nil
		return
	end
	local thief = Players:GetPlayerByUserId(c.thief)
	local mine = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local theirs = thief and thief.Character and thief.Character:FindFirstChild("HumanoidRootPart")
	if mine ~= nil and theirs ~= nil and mine:IsA("BasePart") and theirs:IsA("BasePart") then
		if Geometry.flat((mine :: BasePart).Position :: any, (theirs :: BasePart).Position :: any) <= Config.Steal.TagDistance then
			Net.Client.fire("SimTagThief", c.thief)
		end
	end
end

local function claimMilestones()
	local s = sim()
	if s == nil then
		return
	end
	for _, m in Index.claimable(s, Config) do
		Net.Client.fire("SimClaimMilestone", m.Id)
	end
end

function SimController.Init(_self: any)
	if ReplicatedStorage:FindFirstChild("SimKit") == nil then
		return -- not a SimKit place
	end
	active = true
	Net.Client.on("SimTheft", onTheft)
	Net.Client.on("SimRolled", function(_tableId: string, unitId: string, mut: string)
		local def = Config.Units[unitId]
		Toasts.show(`You got {if def then def.Rarity .. " " else ""}{unitName(unitId, mut)}!`, "Reward")
		SoundController.play("Purchase")
	end)
	Net.Client.on("SimOffline", function(amount: number, seconds: number)
		PopupGate.request("OfflineEarnings", function()
			Toasts.show(`While you were away ({Format.timer(seconds)}): +{Format.short(amount)} {Config.Names.Currency}`, "Reward")
		end)
	end)
end

function SimController.Start(_self: any)
	if not active then
		return
	end
	for _, prompt in CollectionService:GetTagged("SimKitPrompt") do
		bindPrompt(prompt)
	end
	CollectionService:GetInstanceAddedSignal("SimKitPrompt"):Connect(bindPrompt)
	local playerGui = player:WaitForChild("PlayerGui")
	for _, inst in playerGui:GetDescendants() do
		bindWidget(inst)
	end
	playerGui.DescendantAdded:Connect(bindWidget)
	if Config.Shop.Enabled and #Config.Shop.Items > 0 then
		ShopController.registerTab("Stock", fillStock, Config.Shop.TabLabel)
	end
	DataController.OnChanged("Sim", function()
		claimMilestones()
		if ShopController.current() == "Stock" then
			ShopController.refresh()
		end
	end)
	task.spawn(function()
		while true do
			local s = sim()
			local t = now()
			for root, kind in widgets do
				if root.Parent == nil then
					widgets[root] = nil
				else
					updateWidget(root, kind, s, t)
				end
			end
			refreshPrompts()
			chaseStep()
			if ShopController.current() == "Stock" then
				ShopController.setHeader(HeroText.restock(Restock.endsAt(t, Config.Shop.PeriodSeconds), t))
				if Restock.cycle(t, Config.Shop.PeriodSeconds) ~= shownCycle then
					ShopController.refresh()
				end
			end
			task.wait(0.25)
		end
	end)
end

return SimController
