--!strict
-- ComebackController: the lobby Gifts button and panel (Config/Comeback). Never pops up by itself: a red dot on the button says a
-- gift is waiting.
--   * Daily Gifts: the 7-day ladder (day 7 big), a Claim button (asks the server: RequestClaimGift), and when the next gift comes.
--   * Pet of the Week: its portrait, how many you rescued this week, the 1 / 3 / 5 steps, and when a new pet comes.
--   * Your treats (spent to grow pets in the Doghouse Pets tab).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Comeback = require(ReplicatedStorage.Shared.Config.Comeback)
local Creatures = require(ReplicatedStorage.Shared.Config.Creatures)
local Onboarding = require(ReplicatedStorage.Shared.Config.Onboarding)
local Rules = require(ReplicatedStorage.Shared.Pets.ComebackRules)
local OnboardingRules = require(ReplicatedStorage.Shared.Pets.OnboardingRules)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local DataController = require(script.Parent.Parent.DataController)
local VoxelUI = require(ReplicatedStorage.Shared.UI.VoxelUI)

local ComebackController = {}

local player = Players.LocalPlayer
local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
local GOLD = Color3.fromRGB(255, 214, 90)
local PANEL = Color3.fromRGB(42, 27, 71)
local ROW = Color3.fromRGB(59, 39, 99)
local GREEN = Color3.fromRGB(70, 170, 90)
local GREY = Color3.fromRGB(70, 74, 90)

local button: any = nil
local dot: any = nil
local panel: any = nil
local body: any = nil

local function label(parent: any, text: string, size: number, color: Color3, pos: UDim2, extent: UDim2, align: Enum.TextXAlignment?): any
	local l: any = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.FontFace = FONT
	l.Text = text
	l.TextSize = size
	l.TextColor3 = color
	l.TextWrapped = true
	l.TextXAlignment = align or Enum.TextXAlignment.Center
	l.Position = pos
	l.Size = extent
	l.Parent = parent
	return l
end

local function round(inst: any, radius: number, stroke: Color3?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, math.min(radius, 6))
	c.Parent = inst
	local s: any = Instance.new("UIStroke")
	s.Color = stroke or Color3.fromRGB(20, 12, 36)
	s.Thickness = if stroke then 3 else 2
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
end

local function pets(): any
	return DataController.Get("Pets") or {}
end

local function inLobby(): boolean
	return player:GetAttribute("InMap") ~= true
end

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function gift(): Rules.GiftSave
	local g = pets().Gift
	return if type(g) == "table" then g else { Last = 0, Streak = 0, Forgiven = false }
end

local function canClaim(): boolean
	local can = Rules.status(gift(), Rules.day(now()))
	return can
end

-- "5h 12m", "3d 4h", "40m".
local function timeText(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	if s >= 86400 then
		return `{s // 86400}d {(s % 86400) // 3600}h`
	elseif s >= 3600 then
		return `{s // 3600}h {(s % 3600) // 60}m`
	end
	return `{math.max(1, s // 60)}m`
end

local function refresh()
	if body == nil then
		return
	end
	for _, child in body:GetChildren() do
		child:Destroy()
	end
	local g = gift()
	local today = Rules.day(now())
	local can, nextStreak = Rules.status(g, today)
	local current = Rules.ladderDay(if can then nextStreak else g.Streak)
	local vox = VoxelUI.ready()

	-- the 7-day ladder
	local ladder = Comeback.Ladder
	local tileW, gap = 74, 8
	local rowW = #ladder * tileW + (#ladder - 1) * gap + 20
	local x0 = math.floor((600 - rowW) / 2)
	for i, gf in ladder do
		local big = i == #ladder
		local got = i < current or (i == current and not can)
		local tile: any = Instance.new("Frame")
		tile.Position = UDim2.fromOffset(x0 + (i - 1) * (tileW + gap), if big then 0 else 8)
		tile.Size = UDim2.fromOffset(if big then tileW + 20 else tileW, if big then 112 else 96)
		tile.BackgroundColor3 = if i == current and can then Color3.fromRGB(110, 70, 30) elseif big then Color3.fromRGB(90, 60, 30) else ROW
		round(tile, 6, if i == current and can then GOLD else nil)
		tile.Parent = body
		label(tile, `Day {i}`, 15, Color3.new(1, 1, 1), UDim2.fromOffset(0, 2), UDim2.new(1, 0, 0, 18))
		if vox then
			VoxelUI.icon(if gf.Treats then "gift" else "coin", tile, if big then 44 else 34, UDim2.new(0.5, 0, 0, 22), Vector2.new(0.5, 0))
		end
		label(tile, `+{gf.Coins}{if gf.Treats then `\n+{gf.Treats} treats` else ""}`, 13, GOLD, UDim2.new(0, 0, 1, -38), UDim2.new(1, 0, 0, 36))
		if got then
			tile.BackgroundTransparency = 0.45
			if vox then
				VoxelUI.icon("check", tile, 30, UDim2.new(1, -4, 0, 4), Vector2.new(1, 0))
			end
		end
	end

	-- claim button and streak line
	local claim: any = Instance.new("TextButton")
	claim.Name = "Claim"
	claim.AnchorPoint = Vector2.new(0.5, 0)
	claim.Position = UDim2.new(0.5, 0, 0, 124)
	claim.Size = UDim2.fromOffset(280, 54)
	claim.FontFace = FONT
	claim.TextSize = 22
	claim.TextColor3 = Color3.new(1, 1, 1)
	claim.BackgroundColor3 = if can then GREEN else GREY
	claim.AutoButtonColor = can
	claim.Text = if can then `Claim day {current}!` else `Next gift in {timeText(Rules.untilNextDay(now()))}`
	claim:SetAttribute("VoxIcon", if can then "gift" else "hourglass")
	round(claim, 8)
	claim.Parent = body
	claim.Activated:Connect(function()
		if canClaim() then
			Net.Client.fire("RequestClaimGift")
		end
	end)
	local streak = if can and nextStreak == 1 then 0 else g.Streak
	label(body, `{streak}-day streak!   Treats: {pets().Treats or 0}`, 17, Color3.new(1, 1, 1), UDim2.fromOffset(0, 184), UDim2.new(1, 0, 0, 22))
	label(body, if g.Forgiven then "Come back every day!" else "Miss a day? Old Wick saves your streak once.", 13, Color3.fromRGB(190, 196, 215), UDim2.fromOffset(0, 206), UDim2.new(1, 0, 0, 18))

	-- Pet of the Week
	local petId = Rules.eventPet(Rules.week(now()))
	local creature = Creatures.ById[petId]
	local card: any = Instance.new("Frame")
	card.Position = UDim2.fromOffset(10, 236)
	card.Size = UDim2.new(1, -20, 0, 150)
	card.BackgroundColor3 = ROW
	round(card, 8, GOLD)
	card.Parent = body
	local pad = 14
	if vox then
		VoxelUI.portrait(petId, card, 120, UDim2.new(0, 10, 0.5, 0), Vector2.new(0, 0.5))
		pad = 140
	end
	label(card, "PET OF THE WEEK", 15, GOLD, UDim2.fromOffset(pad, 6), UDim2.new(1, -pad - 10, 0, 20), Enum.TextXAlignment.Left)
	label(card, if creature then creature.DisplayName else petId, 22, Color3.new(1, 1, 1), UDim2.fromOffset(pad, 26), UDim2.new(1, -pad - 10, 0, 28), Enum.TextXAlignment.Left)
	local ev: any = pets().EventWeek
	local count = if type(ev) == "table" and ev.Week == Rules.week(now()) then ev.Count or 0 else 0
	label(card, `Rescue it in any night! Worth {Comeback.EventValue}x coins.   Rescued: {count}`, 13, Color3.fromRGB(210, 214, 232), UDim2.fromOffset(pad, 54), UDim2.new(1, -pad - 10, 0, 34), Enum.TextXAlignment.Left)
	for i, step in Comeback.EventSteps do
		local done = count >= step.Need
		local chip: any = Instance.new("Frame")
		chip.Position = UDim2.fromOffset(pad + (i - 1) * 140, 94)
		chip.Size = UDim2.fromOffset(132, 44)
		chip.BackgroundColor3 = if done then Color3.fromRGB(50, 120, 70) else PANEL
		round(chip, 6)
		chip.Parent = card
		local reward = if step.Coins then `+{step.Coins} coins` elseif step.Treats then `+{step.Treats} treats` else `{step.Variant} pet!`
		label(chip, `{if done then "Done! " else ""}x{step.Need}: {reward}`, 13, if done then Color3.new(1, 1, 1) else GOLD, UDim2.fromOffset(4, 0), UDim2.new(1, -8, 1, 0))
	end
	label(body, `New Pet of the Week in {timeText(Rules.untilNextWeek(now()))}`, 13, Color3.fromRGB(190, 196, 215), UDim2.fromOffset(0, 392), UDim2.new(1, 0, 0, 18))
end

local function sync()
	if button == nil then
		return
	end
	local open = OnboardingRules.unlocked(pets().Runs, "Gifts")
	button.Visible = inLobby() and open
	dot.Visible = canClaim()
	if panel.Visible and not button.Visible then
		panel.Visible = false
	end
end

local function setOpen(open: boolean)
	panel.Visible = open and inLobby()
	if panel.Visible then
		refresh()
	end
end

-- Start: builds the button and panel. May yield.
function ComebackController:Start()
	local gui: any = Instance.new("ScreenGui")
	gui.Name = "Comeback"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 21
	gui.Parent = player:WaitForChild("PlayerGui")

	local b: any = Instance.new("TextButton")
	b.Name = "GiftsButton"
	b.AnchorPoint = Vector2.new(0, 1)
	b.Position = UDim2.new(0, 12, 1, -312)
	b.Size = UDim2.fromOffset(200, 52)
	b.BackgroundColor3 = Color3.fromRGB(190, 90, 150)
	b.FontFace = FONT
	b.Text = "Gifts"
	b.TextSize = 18
	b.TextColor3 = Color3.new(1, 1, 1)
	b:SetAttribute("VoxIcon", "gift")
	round(b, 10)
	b.Parent = gui
	button = b
	if UserInputService.TouchEnabled then
		local s = Onboarding.PhoneButtonScale
		b.AnchorPoint = Vector2.new(0, 0)
		b.Size = UDim2.fromOffset(math.floor(200 * s), math.floor(60 * s))
		b.Position = UDim2.new(0, 12, 0.2, 4 * math.floor(60 * s + 10))
	end
	local d: any = Instance.new("Frame")
	d.Name = "Dot"
	d.AnchorPoint = Vector2.new(0.5, 0.5)
	d.Position = UDim2.new(1, -6, 0, 6)
	d.Size = UDim2.fromOffset(20, 20)
	d.BackgroundColor3 = Color3.fromRGB(240, 50, 60)
	d.ZIndex = 10
	local dc = Instance.new("UICorner")
	dc.CornerRadius = UDim.new(1, 0)
	dc.Parent = d
	d:SetAttribute("Vox", "none")
	d.Parent = b
	dot = d

	local p: any = Instance.new("Frame")
	p.Name = "Panel"
	p.AnchorPoint = Vector2.new(0.5, 0.5)
	p.Position = UDim2.fromScale(0.5, 0.5)
	p.Size = UDim2.fromOffset(640, 500)
	p.BackgroundColor3 = PANEL
	p.Visible = false
	p.Parent = gui
	round(p, 14, Color3.fromRGB(60, 255, 208))
	panel = p
	if VoxelUI.ready() then
		p:SetAttribute("Vox", "panel")
		VoxelUI.titlePlate(p, "DAILY GIFTS", "gift", 340)
	else
		label(p, "DAILY GIFTS", 30, GOLD, UDim2.fromOffset(18, 8), UDim2.new(1, -80, 0, 36), Enum.TextXAlignment.Left)
	end
	local close: any = Instance.new("TextButton")
	close.Name = "Close"
	close.Text = if VoxelUI.ready() then "" else "X"
	close.FontFace = FONT
	close.TextSize = 20
	close.TextColor3 = Color3.new(1, 1, 1)
	close.BackgroundColor3 = Color3.fromRGB(120, 60, 60)
	close:SetAttribute("VoxColor", "red")
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -14, 0, -6)
	close.Size = UDim2.fromOffset(56, 50)
	close.ZIndex = 6
	close.Parent = p
	local holder: any = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.Position = UDim2.fromOffset(20, 64)
	holder.Size = UDim2.new(1, -40, 1, -76)
	holder.Parent = p
	body = holder
	-- phones: the panel shrinks to fit the screen
	local scale = Instance.new("UIScale")
	scale.Parent = p
	local function fit()
		local cam = Workspace.CurrentCamera
		local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
		scale.Scale = math.min(1, (vp.X - 20) / 640, (vp.Y - 40) / 500)
	end
	fit()
	if Workspace.CurrentCamera then
		Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	end

	b.Activated:Connect(function()
		setOpen(not p.Visible)
	end)
	close.Activated:Connect(function()
		p.Visible = false
	end)
	DataController.OnChanged("Pets", function()
		task.defer(function()
			sync()
			if p.Visible then
				refresh()
			end
		end)
	end)
	player:GetAttributeChangedSignal("InMap"):Connect(sync)
	task.spawn(function()
		while true do
			sync() -- the day rolls over while you play
			if p.Visible then
				refresh()
			end
			task.wait(30)
		end
	end)
end

return ComebackController
