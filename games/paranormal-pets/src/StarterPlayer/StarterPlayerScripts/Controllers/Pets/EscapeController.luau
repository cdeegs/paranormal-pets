--!strict
-- EscapeController: the two extraction beats of a night (2026-12-11). Your screen only; the server decides everything.
--   * Rare-grab alarm: when someone grabs a rare spook (or the jackpot) for the first time tonight, the server sets the Workspace
--     attributes AlarmBy / AlarmItem / AlarmJackpot / AlarmStamp (CarryService). Here: a big "RUN!" with who grabbed what, a
--     ringing bell (Config/Audio.Sfx.Alarm) and the red screen edges pulsing twice (a single soft fade with Reduce Flashing).
--   * Dawn escape: for the last Config/Expedition.RushSeconds a horn blows, "The boat leaves at dawn!" pops up, a big
--     "Boat leaves 0:59" counts down under the top bar (green "On the boat!" once you're aboard), a glowing line runs from your dog to
--     the boat, and a "Boat 42m" tag floats over it. At dawn, anything still in your mouth off the boat goes back in its cage
--     (ExpeditionService); banked coins are always safe.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Creatures = require(ReplicatedStorage.Shared.Config.Creatures)
local Expedition = require(ReplicatedStorage.Shared.Config.Expedition)
local Safety = require(ReplicatedStorage.Shared.Config.Safety)
local MapPlaces = require(ReplicatedStorage.Shared.Pets.MapPlaces)
local DataController = require(script.Parent.Parent.DataController)
local AudioController = require(script.Parent.AudioController)

local EscapeController = {}

local player = Players.LocalPlayer
local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
local RED = Color3.fromRGB(255, 80, 80)
local GREEN = Color3.fromRGB(110, 235, 130)
local ORANGE = Color3.fromRGB(255, 170, 70)

local banner: any = nil
local bannerSub: any = nil
local bannerScale: any = nil
local countdown: any = nil
local edges: any = nil
local beam: any = nil
local dogEnd: any = nil
local boatEnd: any = nil
local boatTag: any = nil
local boatTagText: any = nil
local bannerUntil = 0
local hornFor = -1
local flashing = false

local function reduceFlashing(): boolean
	local settings: any = DataController.Get("Settings")
	if settings and settings.ReduceFlashing ~= nil then
		return settings.ReduceFlashing == true
	end
	return Safety.ReduceFlashingDefault
end

local function clock(seconds: number): string
	local s = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", s // 60, s % 60)
end

local function label(parent: any, name: string, pos: UDim2, size: UDim2, textSize: number, color: Color3): any
	local l: any = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.AnchorPoint = Vector2.new(0.5, 0)
	l.Position = pos
	l.Size = size
	l.FontFace = FONT
	l.TextSize = textSize
	l.TextColor3 = color
	l.TextStrokeTransparency = 0.15
	l.Text = ""
	l.Visible = false
	l:SetAttribute("Vox", "none")
	l.Parent = parent
	return l
end

-- The big centre line ("RUN!", "The boat leaves at dawn!") with a smaller line under it.
local function showBanner(title: string, line: string, color: Color3, seconds: number)
	if banner == nil then
		return
	end
	banner.Text = title
	banner.TextColor3 = color
	banner.Visible = true
	bannerSub.Text = line
	bannerSub.Visible = line ~= ""
	bannerUntil = os.clock() + seconds
	bannerScale.Scale = 1.4
	TweenService:Create(bannerScale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

-- Red screen edges: two quick pulses (well under Config/Safety.MaxFlashesPerSecond), or one slow fade with Reduce Flashing.
local function pulseEdges(times: number)
	local e = edges
	if e == nil or flashing then
		return
	end
	flashing = true
	task.spawn(function()
		if reduceFlashing() then
			e.Visible = true
			task.wait(1)
			e.Visible = false
		else
			local period = 1 / math.min(2, Safety.MaxFlashesPerSecond)
			for _ = 1, times do
				e.Visible = true
				task.wait(period * 0.45)
				e.Visible = false
				task.wait(period * 0.55)
			end
		end
		flashing = false
	end)
end

-- A rare spook was just grabbed (CarryService sets the Alarm attributes).
local function onAlarm()
	if player:GetAttribute("InMap") ~= true or Workspace:GetAttribute("RunState") ~= "Running" then
		return
	end
	local stamp = Workspace:GetAttribute("AlarmStamp")
	if type(stamp) ~= "number" or Workspace:GetServerTimeNow() - stamp > 2 then
		return -- an old alarm (you just joined)
	end
	local itemId = Workspace:GetAttribute("AlarmItem")
	local creature = if type(itemId) == "string" then Creatures.ById[itemId] else nil
	local name = if creature then creature.DisplayName else "spook"
	if Workspace:GetAttribute("AlarmJackpot") == true then
		name = "Jackpot " .. name
	end
	local by = Workspace:GetAttribute("AlarmBy")
	if by == player.UserId then
		showBanner("RUN!", `Get the {name} to the boat!`, RED, Expedition.Alarm.BannerSeconds)
	else
		local who = if type(by) == "number" then Players:GetPlayerByUserId(by) else nil
		showBanner("RUN!", `{if who then who.DisplayName else "A friend"} grabbed a {name}!`, RED, Expedition.Alarm.BannerSeconds)
	end
	AudioController.play("Alarm")
	pulseEdges(2)
end

-- True if your dog is on the boat (or the train) by the server's rule (ExpeditionService.escapeCheck).
local function onBoat(root: any, humanoid: any, zone: BasePart): boolean
	local seat: any = if humanoid then humanoid.SeatPart else nil
	if seat and seat.Name == "HelmSeat" then
		return true
	end
	local d = root.Position - zone.Position
	return Vector3.new(d.X, 0, d.Z).Magnitude <= Expedition.Escape.HomeRadius and math.abs(d.Y) <= Expedition.Bank.VerticalReach
end

local function hideEscape()
	if countdown then
		countdown.Visible = false
	end
	if beam then
		beam.Enabled = false
	end
	if boatTag then
		boatTag.Enabled = false
	end
end

local function onFrame()
	if banner and banner.Visible and os.clock() > bannerUntil then
		banner.Visible = false
		bannerSub.Visible = false
	end
	local state = Workspace:GetAttribute("RunState")
	local endsAt = Workspace:GetAttribute("RunEndsAt")
	if state ~= "Running" or player:GetAttribute("InMap") ~= true or type(endsAt) ~= "number" then
		hideEscape()
		return
	end
	local left = endsAt - Workspace:GetServerTimeNow()
	if left > Expedition.RushSeconds or left <= 0 then
		hideEscape()
		return
	end
	local carnival = MapPlaces.runMap() == "Carnival"
	local ride = if carnival then "Train" else "Boat"
	if hornFor ~= endsAt then
		hornFor = endsAt
		AudioController.play("Horn")
		showBanner(`The {string.lower(ride)} leaves at dawn!`, "Get back aboard!", ORANGE, Expedition.Escape.BannerSeconds)
	end
	local character = player.Character
	local root: any = if character then character:FindFirstChild("HumanoidRootPart") else nil
	local humanoid: any = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local zone = MapPlaces.bankZone()
	local ghost = player:GetAttribute("Ghost") == true
	local home = root ~= nil and zone ~= nil and not ghost and onBoat(root, humanoid, zone :: BasePart)
	if countdown then
		countdown.Visible = true
		if home then
			countdown.Text = `On the {string.lower(ride)}!  {clock(left)}`
			countdown.TextColor3 = GREEN
			countdown.TextTransparency = 0
		else
			countdown.Text = `{ride} leaves {clock(left)}`
			countdown.TextColor3 = RED
			-- a gentle pulse that speeds up in the last 15 s (text only, never the screen)
			local speed = if left < 15 then 6 else 3
			countdown.TextTransparency = 0.25 + 0.25 * math.sin(os.clock() * speed)
		end
	end
	local showWay = not home and not ghost and root ~= nil and zone ~= nil
	if beam and dogEnd and boatEnd then
		if showWay then
			if dogEnd.Parent ~= root then
				dogEnd.Parent = root
			end
			if boatEnd.Parent ~= zone then
				boatEnd.Parent = zone
				boatEnd.Position = Vector3.new(0, 2, 0)
			end
		end
		beam.Enabled = showWay
	end
	if boatTag then
		boatTag.Enabled = showWay
		if showWay then
			boatTag.Adornee = zone
			local d = (root :: any).Position - (zone :: BasePart).Position
			boatTagText.Text = `{ride}  {math.floor(Vector3.new(d.X, 0, d.Z).Magnitude)}m`
		end
	end
end

-- Init: runs once when the client starts, before any Start. Must not yield.
function EscapeController:Init() end

-- Start: makes the screen pieces and the line home, then listens. May yield.
function EscapeController:Start()
	local playerGui = player:WaitForChild("PlayerGui")
	local gui: any = Instance.new("ScreenGui")
	gui.Name = "Escape"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5
	gui.IgnoreGuiInset = false
	gui.Parent = playerGui

	local e: any = Instance.new("Frame")
	e.Name = "AlarmEdges"
	e.BackgroundTransparency = 1
	e.Size = UDim2.fromScale(1, 1)
	e.Visible = false
	e:SetAttribute("Vox", "none")
	e.Parent = gui
	for _, spec in { { 0, 0, 1, 0.2, 90 }, { 0, 0.8, 1, 0.2, 270 }, { 0, 0, 0.14, 1, 0 }, { 0.86, 0, 0.14, 1, 180 } } do
		local f: any = Instance.new("Frame")
		f:SetAttribute("Vox", "none")
		f.BackgroundColor3 = Color3.fromRGB(230, 30, 30)
		f.BorderSizePixel = 0
		f.Position = UDim2.fromScale(spec[1], spec[2])
		f.Size = UDim2.fromScale(spec[3], spec[4])
		local g: any = Instance.new("UIGradient")
		g.Rotation = spec[5]
		g.Transparency = NumberSequence.new(0.1, 1)
		g.Parent = f
		f.Parent = e
	end
	edges = e

	banner = label(gui, "Banner", UDim2.new(0.5, 0, 0.3, 0), UDim2.new(0.9, 0, 0, 70), 64, RED)
	local stroke: any = Instance.new("UIStroke")
	stroke.Thickness = 4
	stroke.Color = Color3.fromRGB(30, 10, 30)
	stroke.Parent = banner
	bannerScale = Instance.new("UIScale")
	bannerScale.Parent = banner
	bannerSub = label(gui, "BannerLine", UDim2.new(0.5, 0, 0.3, 74), UDim2.new(0.9, 0, 0, 34), 28, Color3.fromRGB(255, 240, 200))
	countdown = label(gui, "Countdown", UDim2.new(0.5, 0, 0.19, 44), UDim2.new(0.8, 0, 0, 44), 38, RED)
	local cstroke: any = Instance.new("UIStroke")
	cstroke.Thickness = 3
	cstroke.Color = Color3.fromRGB(30, 10, 30)
	cstroke.Parent = countdown

	-- the glowing line from your dog to the boat (both ends are made here; they are parented while the escape runs)
	local a0: any = Instance.new("Attachment")
	a0.Name = "EscapeFrom"
	local a1: any = Instance.new("Attachment")
	a1.Name = "EscapeTo"
	local b: any = Instance.new("Beam")
	b.Name = "EscapeLine"
	b.Attachment0 = a0
	b.Attachment1 = a1
	b.Width0 = 0.5
	b.Width1 = 1.2
	b.FaceCamera = true
	b.LightEmission = 1
	b.Color = ColorSequence.new(Color3.fromRGB(255, 220, 120), Color3.fromRGB(120, 255, 210))
	b.Transparency = NumberSequence.new(0.2, 0.45)
	b.Segments = 1
	b.Enabled = false
	b.Parent = Workspace.Terrain
	beam, dogEnd, boatEnd = b, a0, a1

	local tag: any = Instance.new("BillboardGui")
	tag.Name = "EscapeBoatTag"
	tag.AlwaysOnTop = true
	tag.Size = UDim2.fromOffset(180, 44)
	tag.StudsOffsetWorldSpace = Vector3.new(0, 9, 0)
	tag.LightInfluence = 0
	tag.Enabled = false
	tag.ResetOnSpawn = false
	tag:SetAttribute("Vox", "none")
	tag.Parent = playerGui
	local tl: any = Instance.new("TextLabel")
	tl.BackgroundTransparency = 1
	tl.Size = UDim2.fromScale(1, 1)
	tl.FontFace = FONT
	tl.TextSize = 30
	tl.TextColor3 = Color3.fromRGB(255, 230, 140)
	tl.TextStrokeTransparency = 0.1
	tl:SetAttribute("Vox", "none")
	tl.Parent = tag
	boatTag, boatTagText = tag, tl

	Workspace:GetAttributeChangedSignal("AlarmStamp"):Connect(onAlarm)
	RunService.RenderStepped:Connect(onFrame)
end

return EscapeController
