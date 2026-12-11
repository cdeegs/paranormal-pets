--!strict
-- OnboardingController: how a brand-new player meets the game, one thing at a time (Config/Onboarding, TizzyRBLX12's advice).
--   * Unlock cards: when a finished night opens a side system (Doghouse, Book, Daily Jobs...), a "New!" card shows back in the
--     lobby and the matching button pulses. The buttons themselves hide until then (DoghouseController, FormsController, GuideController).
--   * Just-in-time tips: the first time something matters (a heavy item, being chased, being caught), one short line says what to do,
--     in the words for your device (keys, phone buttons or gamepad). Once per play session, first few nights only.
--   * First catch: the very first time your squad banks something, a big moment (portrait, title, confetti, coins).
-- Client only: it reads your data and the server's attributes and never asks the server for anything.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Onboarding = require(ReplicatedStorage.Shared.Config.Onboarding)
local OnboardingRules = require(ReplicatedStorage.Shared.Pets.OnboardingRules)
local CarryConfig = require(ReplicatedStorage.Shared.Config.Carry)
local Creatures = require(ReplicatedStorage.Shared.Config.Creatures)
local Relics = require(ReplicatedStorage.Shared.Config.Relics)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local VoxelUI = require(ReplicatedStorage.Shared.UI.VoxelUI)
local DataController = require(script.Parent.Parent.DataController)

local OnboardingController = {}

local player = Players.LocalPlayer
local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
local GOLD = Color3.fromRGB(255, 214, 90)
local PANEL = Color3.fromRGB(42, 27, 71)
local CONFETTI = {
	Color3.fromRGB(255, 214, 90),
	Color3.fromRGB(60, 255, 208),
	Color3.fromRGB(245, 70, 230),
	Color3.fromRGB(120, 200, 255),
	Color3.fromRGB(255, 138, 43),
}
-- Which lobby button each unlock card points at (names from DoghouseController / builder 55_forms_ui).
local BUTTON_OF: { [string]: string } = {
	Doghouse = "OpenDoghouse",
	Shop = "OpenDoghouse",
	Today = "OpenDoghouse",
	Pets = "OpenDoghouse",
	Wardrobe = "OpenDoghouse",
	Book = "BookButton",
	Gifts = "GiftsButton",
	PushLuck = "PushLuck",
	Role = "Role",
}

local gui: any = nil
local tipLabel: any = nil
local tipUntil = 0
local shownTips: { [string]: boolean } = {}
local cardQueue: { string } = {}
local cardBusy = false
local lastRuns: number? = nil
local firstCatchPending = false

local function pets(): any
	return DataController.Get("Pets") or {}
end

local function reduceFlashing(): boolean
	local s: any = DataController.Get("Settings")
	return s ~= nil and s.ReduceFlashing == true
end

local function nameOf(id: string): string
	local c = Creatures.ById[id]
	if c then
		return c.DisplayName
	end
	local r = Relics.ById[id]
	return if r then r.DisplayName else id
end

-- A plain frame/label maker (the voxel skin restyles it when the images are uploaded).
local function text(parent: any, value: string, size: number, color: Color3, pos: UDim2, extent: UDim2): any
	local l: any = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Position = pos
	l.Size = extent
	l.FontFace = FONT
	l.TextSize = size
	l.TextColor3 = color
	l.TextStrokeTransparency = 0.2
	l.TextWrapped = true
	l.Text = value
	l:SetAttribute("Vox", "none")
	l.Parent = parent
	return l
end

-- Makes a button pulse for a few seconds so a new player sees where the new thing lives.
local function pulse(buttonName: string)
	local pg = player:FindFirstChild("PlayerGui")
	if pg == nil then
		return
	end
	local btn: any = pg:FindFirstChild(buttonName, true)
	if btn == nil or not btn:IsA("GuiObject") then
		return
	end
	-- one UIScale per button (a second is ignored): pulse the one HudLayoutController shrinks it with, if any
	local scale: any = btn:FindFirstChildOfClass("UIScale")
	if scale == nil then
		scale = Instance.new("UIScale")
		scale.Name = "OnboardPulse"
		scale.Parent = btn
	end
	if btn:GetAttribute("Pulsing") == true then
		return
	end
	local base = scale.Scale
	btn:SetAttribute("Pulsing", true)
	local info = TweenInfo.new(0.45, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 6, true)
	local tw = TweenService:Create(scale, info, { Scale = base * 1.15 })
	tw.Completed:Connect(function()
		scale.Scale = base
		btn:SetAttribute("Pulsing", nil)
	end)
	tw:Play()
end

-- ===== Tips =====

local function showTip(tipId: string)
	if shownTips[tipId] or tipLabel == nil or not OnboardingRules.tipsOn(pets().Runs) then
		return
	end
	local line = OnboardingRules.tipText(tipId, OnboardingRules.deviceOf((UserInputService :: any).PreferredInput.Name))
	if line == nil then
		return
	end
	shownTips[tipId] = true
	tipLabel.Text = line
	tipLabel.Visible = true
	tipUntil = os.clock() + Onboarding.TipSeconds
	local s: any = tipLabel:FindFirstChildOfClass("UIScale")
	if s then
		s.Scale = 0.6
		TweenService:Create(s, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end
end

local function watchTips()
	if player:GetAttribute("InMap") ~= true or Workspace:GetAttribute("RunState") ~= "Running" then
		return
	end
	if player:GetAttribute(CarryConfig.WeightAttribute) == "Heavy" then
		showTip("Heavy")
	end
	if Workspace:GetAttribute("LamplighterState") == "Chase" and player:GetAttribute("Ghost") ~= true then
		showTip("Chase")
	end
	if player:GetAttribute("Ghost") == true then
		showTip("Caught")
	end
	if player:GetAttribute("Unlocking") == true then
		showTip("Shh") -- CageController sets these two (your screen only)
	elseif player:GetAttribute("NearCage") == true and player:GetAttribute(CarryConfig.MouthAttribute) == nil then
		showTip("Cage")
	end
end

-- ===== Unlock cards =====

local function showCard(id: string)
	local u = Onboarding.ById[id]
	if u == nil or gui == nil then
		return
	end
	cardBusy = true
	local card: any = Instance.new("Frame")
	card.Name = "UnlockCard"
	card.AnchorPoint = Vector2.new(0.5, 0)
	card.Position = UDim2.new(0.5, 0, 0.3, 0) -- below the top bar, never over it
	card.Size = UDim2.fromOffset(440, 120)
	card.BackgroundColor3 = PANEL
	card:SetAttribute("Vox", "card")
	card.ZIndex = 2
	card.Parent = gui
	local s: any = Instance.new("UIScale")
	s.Scale = 0.3
	s.Parent = card
	if VoxelUI.icon(u.Icon, card, 72, UDim2.new(0, 22, 0.5, 0), Vector2.new(0, 0.5)) == nil then
		text(card, "!", 48, GOLD, UDim2.fromOffset(22, 24), UDim2.fromOffset(72, 72))
	end
	local newTag = text(card, "NEW", 18, Color3.fromRGB(60, 255, 208), UDim2.fromOffset(110, 14), UDim2.new(1, -124, 0, 22))
	newTag.TextXAlignment = Enum.TextXAlignment.Left
	newTag.ZIndex = 4
	local title = text(card, u.Title, 30, GOLD, UDim2.fromOffset(110, 36), UDim2.new(1, -124, 0, 36))
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.ZIndex = 4
	if VoxelUI.ready() then
		title.FontFace = VoxelUI.PixelFont
		title.TextSize = 22
	end
	local line = text(card, u.Line, 20, Color3.new(1, 1, 1), UDim2.fromOffset(110, 76), UDim2.new(1, -124, 0, 28))
	line.TextXAlignment = Enum.TextXAlignment.Left
	line.ZIndex = 4
	TweenService:Create(s, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	local btn = BUTTON_OF[id]
	if btn then
		pulse(btn)
	end
	task.delay(3.6, function()
		local out = TweenService:Create(s, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0 })
		out:Play()
		out.Completed:Wait()
		card:Destroy()
		cardBusy = false
	end)
end

local function watchCards()
	local runs = pets().Runs
	if runs == nil then
		return
	end
	if lastRuns == nil then
		lastRuns = runs
	elseif runs > (lastRuns :: number) then
		for _, id in OnboardingRules.newlyUnlocked(lastRuns :: number, runs) do
			table.insert(cardQueue, id)
		end
		lastRuns = runs
	end
	-- cards show back in the lobby, after the results screen
	local inLobby = player:GetAttribute("InMap") ~= true
	local state = Workspace:GetAttribute("RunState")
	if not cardBusy and #cardQueue > 0 and inLobby and state ~= "Results" then
		showCard(table.remove(cardQueue, 1) :: string)
	end
end

-- ===== First catch =====

local function confetti(layer: any)
	local view = Workspace.CurrentCamera and Workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
	for i = 1, 48 do
		local bit: any = Instance.new("Frame")
		bit.BorderSizePixel = 0
		bit.BackgroundColor3 = CONFETTI[(i % #CONFETTI) + 1]
		bit.Size = UDim2.fromOffset(10, 10) -- square bits: voxel look
		bit.AnchorPoint = Vector2.new(0.5, 0.5)
		local x = math.random() * view.X
		bit.Position = UDim2.fromOffset(x, -20 - math.random() * 120)
		bit.Rotation = math.random(0, 90)
		bit:SetAttribute("Vox", "none")
		bit.Parent = layer
		local fall = 1.6 + math.random() * 1.2
		TweenService:Create(bit, TweenInfo.new(fall, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Position = UDim2.fromOffset(x + math.random(-80, 80), view.Y + 30),
			Rotation = bit.Rotation + math.random(180, 540),
		}):Play()
		task.delay(fall, function()
			bit:Destroy()
		end)
	end
end

-- The bigger coin burst from the juice work, if it is installed (no hard dependency).
local function juiceBurst(count: number)
	local mod = script.Parent:FindFirstChild("JuiceController")
	if mod == nil or not mod:IsA("ModuleScript") then
		return
	end
	local ok, juice = pcall(require, mod :: any)
	local j: any = juice
	if ok and type(j) == "table" and type(j.coinBurst) == "function" then
		pcall(j.coinBurst, count)
	end
end

local function firstCatch(itemId: string, delta: number)
	if gui == nil then
		return
	end
	-- everything else waits (toasts, guide line, hints, bank banner) while this plays: one message at a time
	player:SetAttribute("BigMoment", true)
	task.delay(Onboarding.FirstBank.Seconds + 0.4, function()
		player:SetAttribute("BigMoment", nil)
	end)
	local layer: any = Instance.new("Frame")
	layer.Name = "FirstCatch"
	layer.BackgroundTransparency = 1
	layer.Size = UDim2.fromScale(1, 1)
	layer:SetAttribute("Vox", "none")
	layer.ZIndex = 10
	layer.Parent = gui
	-- a soft gold glow (no white flash when Reduce Flashing is on)
	local glow: any = Instance.new("Frame")
	glow.BorderSizePixel = 0
	glow.Size = UDim2.fromScale(1, 1)
	glow.BackgroundColor3 = GOLD
	glow.BackgroundTransparency = if reduceFlashing() then 0.9 else 0.55
	glow:SetAttribute("Vox", "none")
	glow.Parent = layer
	TweenService:Create(glow, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 }):Play()

	local box: any = Instance.new("Frame")
	box.BackgroundTransparency = 1
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	box.Position = UDim2.fromScale(0.5, 0.4)
	box.Size = UDim2.fromOffset(520, 300)
	box:SetAttribute("Vox", "none")
	box.Parent = layer
	local s: any = Instance.new("UIScale")
	s.Scale = 0.2
	s.Parent = box
	local pic = VoxelUI.portrait(itemId, box, 150, UDim2.new(0.5, 0, 0, 0), Vector2.new(0.5, 0))
	if pic then
		TweenService:Create(pic, TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Rotation = 6 }):Play()
	end
	local title = text(box, Onboarding.FirstBank.Title, 54, GOLD, UDim2.fromOffset(0, 150), UDim2.new(1, 0, 0, 64))
	if VoxelUI.ready() then
		title.FontFace = VoxelUI.PixelFont
		title.TextSize = 40
	end
	-- the pet first, the coins second, and honest about when they come (v135 review F5 + change 2)
	local saved = if Creatures.ById[itemId] then `{nameOf(itemId)} is safe! Added to your Book` else `{nameOf(itemId)} saved!`
	text(box, saved, 28, Color3.new(1, 1, 1), UDim2.fromOffset(0, 216), UDim2.new(1, 0, 0, 34))
	text(box, `+{delta} coins at sunrise`, 22, GOLD, UDim2.fromOffset(0, 252), UDim2.new(1, 0, 0, 28))
	-- one sub line only: the New Form note comes as its own toast after this moment
	TweenService:Create(s, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	if not reduceFlashing() then
		confetti(layer)
	end
	juiceBurst(Onboarding.FirstBank.Coins)
	-- a small camera punch (field of view in and out)
	local cam = Workspace.CurrentCamera
	if cam then
		local fov = cam.FieldOfView
		local punch = TweenService:Create(cam, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { FieldOfView = fov - 8 })
		punch.Completed:Connect(function()
			TweenService:Create(cam, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { FieldOfView = fov }):Play()
		end)
		punch:Play()
	end
	task.delay(Onboarding.FirstBank.Seconds, function()
		TweenService:Create(s, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0 }):Play()
		task.wait(0.35)
		layer:Destroy()
	end)
end

-- ===== Setup =====

local function build()
	local g: any = Instance.new("ScreenGui")
	g.Name = "Onboarding"
	g.ResetOnSpawn = false
	g.IgnoreGuiInset = true
	g.DisplayOrder = 30
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	g.Parent = player:WaitForChild("PlayerGui")
	gui = g
	local tip: any = Instance.new("TextLabel")
	tip.Name = "Tip"
	tip.AnchorPoint = Vector2.new(0.5, 1)
	tip.Position = UDim2.fromScale(0.5, 0.74)
	tip.Size = UDim2.fromOffset(460, 52)
	tip.BackgroundColor3 = PANEL
	tip.FontFace = FONT
	tip.TextSize = 24
	tip.TextColor3 = GOLD
	tip.TextStrokeTransparency = 0.3
	tip.Visible = false
	tip:SetAttribute("Vox", "chip")
	local corner: any = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = tip
	local sc: any = Instance.new("UIScale")
	sc.Parent = tip
	tip.Parent = g
	tipLabel = tip
end

-- Init: nothing to set up. Must not yield.
function OnboardingController:Init() end

-- Start: builds the tip line and the card layer, and watches your data and the night. May yield.
function OnboardingController:Start()
	build()
	local function checkFirst()
		local p = pets()
		if p.Banked ~= nil and lastRuns == nil then
			firstCatchPending = OnboardingRules.neverBanked(p.Banked)
		end
	end
	DataController.OnLoaded(checkFirst)
	checkFirst()
	Net.Client.on("SquadPoolChanged", function(_total: number, delta: number, itemId: string)
		if firstCatchPending and delta > 0 and player:GetAttribute("InMap") == true then
			firstCatchPending = false
			firstCatch(itemId, delta)
		end
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < 0.25 then
			return
		end
		acc = 0
		watchCards()
		watchTips()
		if tipLabel and tipLabel.Visible and os.clock() > tipUntil then
			tipLabel.Visible = false
		end
	end)
end

return OnboardingController
