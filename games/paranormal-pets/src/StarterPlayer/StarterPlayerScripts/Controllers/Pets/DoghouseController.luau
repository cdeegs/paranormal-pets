--!strict
-- DoghouseController: the lobby shop and progress screen (Config/Progression), built here in code (no builder needed).
--   * A "Doghouse" button (key H) shows while you are in the lobby. The panel lists your coins and stars, the dog perks you can buy, and the maps
--     (locked ones show how many stars they need).
--   * The client only ASKS (RequestBuyPerk); ProgressionService checks the level cap, your coins and that you are in the lobby.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Progression = require(ReplicatedStorage.Shared.Config.Progression)
local ProgressionRules = require(ReplicatedStorage.Shared.Pets.ProgressionRules)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local DataController = require(script.Parent.Parent.DataController)

local DoghouseController = {}

local player = Players.LocalPlayer
local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
local GOLD = Color3.fromRGB(255, 214, 90)
local PANEL = Color3.fromRGB(24, 28, 44)
local ROW = Color3.fromRGB(38, 44, 66)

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
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = inst
end

local function inLobby(): boolean
	return player:GetAttribute("InMap") ~= true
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

	local head: any = label(content, `Coins: {money}     Stars: {total}`, 24, GOLD, UDim2.new(), UDim2.new(1, 0, 0, 34))
	head.LayoutOrder = nextOrder()
	local perkTitle: any = label(content, "Dog perks (permanent)", 20, Color3.new(1, 1, 1), UDim2.new(), UDim2.new(1, 0, 0, 26))
	perkTitle.LayoutOrder = nextOrder()
	for _, perk in Progression.Perks do
		local level = perks[perk.Id] or 0
		local row: any = Instance.new("Frame")
		row.BackgroundColor3 = ROW
		row.Size = UDim2.new(1, -8, 0, 64)
		row.LayoutOrder = nextOrder()
		round(row, 8)
		row.Parent = content
		label(row, `{perk.Name}   Lv {level}/{perk.MaxLevel}`, 20, Color3.new(1, 1, 1), UDim2.fromOffset(12, 4), UDim2.new(1, -150, 0, 24))
		label(row, perk.Blurb, 14, Color3.fromRGB(190, 196, 215), UDim2.fromOffset(12, 28), UDim2.new(1, -150, 0, 32))
		local cost = ProgressionRules.perkCost(perk.Id, level)
		local buy: any = Instance.new("TextButton")
		buy.AnchorPoint = Vector2.new(1, 0.5)
		buy.Position = UDim2.new(1, -10, 0.5, 0)
		buy.Size = UDim2.fromOffset(120, 40)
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
			buy.Text = `Buy {cost}`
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
		row.Size = UDim2.new(1, -8, 0, 54)
		row.LayoutOrder = nextOrder()
		round(row, 8)
		row.Parent = content
		local best = stars[map.Id] or 0
		local open = ProgressionRules.mapOpen(map.Id, stars)
		local status = if open then `Best: {string.rep("*", best)}{string.rep("-", 3 - best)}   Quota {map.Quota}`
			elseif not map.Available then `Coming soon. Needs {map.StarsToUnlock} stars ({math.min(total, map.StarsToUnlock)}/{map.StarsToUnlock})`
			else `Locked: needs {map.StarsToUnlock} stars`
		label(row, map.Name, 20, if open then Color3.new(1, 1, 1) else Color3.fromRGB(150, 150, 165), UDim2.fromOffset(12, 4), UDim2.new(1, -24, 0, 24))
		label(row, status, 14, Color3.fromRGB(190, 196, 215), UDim2.fromOffset(12, 28), UDim2.new(1, -24, 0, 22))
	end
	local hint: any = label(content, "Bank coins in a run to earn stars: your squad pool reaching the quota is 1 star, 1.5x is 2 stars, 2x is 3 stars.", 14, Color3.fromRGB(150, 156, 175), UDim2.new(), UDim2.new(1, -8, 0, 40))
	hint.LayoutOrder = nextOrder()
end

local function setOpen(open: boolean)
	if panel == nil then
		return
	end
	panel.Visible = open and inLobby()
	if panel.Visible then
		refresh()
	end
end

local function updateButton()
	if openButton then
		openButton.Visible = inLobby()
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
	button.Size = UDim2.fromOffset(130, 44)
	button.BackgroundColor3 = PANEL
	button.FontFace = FONT
	button.Text = "Doghouse (H)"
	button.TextSize = 18
	button.TextColor3 = GOLD
	round(button, 10)
	button.Parent = gui
	openButton = button

	local p: any = Instance.new("Frame")
	p.Name = "Panel"
	p.AnchorPoint = Vector2.new(0.5, 0.5)
	p.Position = UDim2.fromScale(0.5, 0.5)
	p.Size = UDim2.fromOffset(560, 520)
	p.BackgroundColor3 = PANEL
	p.Visible = false
	round(p, 14)
	p.Parent = gui
	panel = p
	label(p, "The Doghouse", 28, GOLD, UDim2.fromOffset(18, 10), UDim2.new(1, -80, 0, 36))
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
	close.Parent = p
	local scroll: any = Instance.new("ScrollingFrame")
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.Position = UDim2.fromOffset(14, 56)
	scroll.Size = UDim2.new(1, -28, 1, -70)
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
	player:GetAttributeChangedSignal("InMap"):Connect(updateButton)
	updateButton()
end

return DoghouseController
