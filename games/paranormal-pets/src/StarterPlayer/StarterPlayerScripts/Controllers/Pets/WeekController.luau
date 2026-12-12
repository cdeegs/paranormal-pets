--!strict
-- WeekController: the Moon Week on screen (Config/Expedition.Week). Each night that earns a star is one night further into the week;
-- the last night is the Full Moon finale (two gold jackpot pets and a big bonus).
--   * During a night: a small chip at the top left, "Night 3 of 5", with one moon per night (done ones lit, the Full Moon bigger).
--   * At the start of a night: a few seconds on the one message line ("Night 3 of 5. Full Moon in 2!", or "FULL MOON!" with what it pays).
-- Reads the Workspace attributes ExpeditionService sets (RunWeekNight, RunWeekNights, RunFinale). Client only.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Expedition = require(ReplicatedStorage.Shared.Config.Expedition)
local Extras = require(ReplicatedStorage.Shared.Config.Extras)
local HudLine = require(ReplicatedStorage.Shared.UI.HudLine)

local WeekController = {}

local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
local GOLD = Color3.fromRGB(255, 214, 90)
local DIM = Color3.fromRGB(90, 80, 130)
local MOON = Color3.fromRGB(255, 246, 210)

local chip: Frame? = nil
local chipText: TextLabel? = nil
local moons: { Frame } = {}

local function label(parent: Instance, name: string, size: number, color: Color3): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.FontFace = FONT
	t.TextSize = size
	t.TextColor3 = color
	t.TextStrokeTransparency = 0.3
	t.TextStrokeColor3 = Color3.fromRGB(30, 20, 50)
	t.Parent = parent
	return t
end

local function build()
	local gui = Instance.new("ScreenGui")
	gui.Name = "MoonWeek"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.DisplayOrder = 4
	local f = Instance.new("Frame")
	f.Name = "WeekChip"
	f.AnchorPoint = Vector2.new(0, 0)
	f.Position = UDim2.new(0, 12, 0, 12)
	f.Size = UDim2.fromOffset(170, 58)
	f.BackgroundColor3 = Color3.fromRGB(35, 26, 60)
	f.BackgroundTransparency = 0.25
	f.Visible = false
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = f
	local stroke = Instance.new("UIStroke")
	stroke.Color = GOLD
	stroke.Thickness = 2
	stroke.Transparency = 0.3
	stroke.Parent = f
	local t = label(f, "NightText", 18, MOON)
	t.Position = UDim2.fromOffset(0, 4)
	t.Size = UDim2.new(1, 0, 0, 22)
	local row = Instance.new("Frame")
	row.Name = "Moons"
	row.BackgroundTransparency = 1
	row.Position = UDim2.fromOffset(0, 28)
	row.Size = UDim2.new(1, 0, 0, 24)
	row.Parent = f
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Padding = UDim.new(0, 8)
	list.Parent = row
	for i = 1, Expedition.Week.Nights do
		local big = i == Expedition.Week.Nights
		local m = Instance.new("Frame")
		m.Name = `Moon{i}`
		m.Size = if big then UDim2.fromOffset(22, 22) else UDim2.fromOffset(14, 14)
		m.BackgroundColor3 = DIM
		m.LayoutOrder = i
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(1, 0)
		c.Parent = m
		m.Parent = row
		table.insert(moons, m)
	end
	f.Parent = gui
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	chip, chipText = f, t
end

-- Says it on the one message line for a few seconds (it was a 56 px banner over the top bar).
local function showBanner(title: string, line: string, color: Color3)
	HudLine.flash("Week", `{title} {line}`, color, 5)
end

-- Tonight's kind of night (Config/Expedition.Week.Themes), or nil on a plain night.
local function theme(): Extras.EventDef?
	return Extras.EventById[(Workspace:GetAttribute("RunEvent") :: string?) or ""]
end

-- Fills the chip from the Workspace attributes.
local function refresh()
	local f, t = chip, chipText
	if f == nil or t == nil then
		return
	end
	local inNight = Workspace:GetAttribute("RunState") == "Running" and Players.LocalPlayer:GetAttribute("InMap") == true
	local night = (Workspace:GetAttribute("RunWeekNight") :: number?) or 1
	local nights = (Workspace:GetAttribute("RunWeekNights") :: number?) or Expedition.Week.Nights
	local finale = Workspace:GetAttribute("RunFinale") == true
	f.Visible = inNight
	local ev = theme()
	t.Text = if finale then "FULL MOON!" elseif ev then ev.Name else `Night {night} of {nights}`
	t.TextColor3 = if finale then GOLD elseif ev then ev.Tint else MOON
	for i, m in moons do
		m.BackgroundColor3 = if i < night then GOLD elseif i == night then MOON else DIM
	end
end

function WeekController:Init() end

function WeekController:Start()
	build()
	local lastState = Workspace:GetAttribute("RunState")
	Workspace:GetAttributeChangedSignal("RunState"):Connect(function()
		local state = Workspace:GetAttribute("RunState")
		refresh()
		if state == "Running" and lastState ~= "Running" and Players.LocalPlayer:GetAttribute("InMap") == true then
			task.delay(0.2, function() -- the week attributes arrive with the state change
				refresh()
				local night = (Workspace:GetAttribute("RunWeekNight") :: number?) or 1
				local nights = (Workspace:GetAttribute("RunWeekNights") :: number?) or Expedition.Week.Nights
				if Workspace:GetAttribute("RunFinale") == true then
					showBanner("FULL MOON!", `{Expedition.Week.FinaleJackpots} gold pets tonight!`, GOLD)
				else
					local ev = theme()
					if ev then
						showBanner(`Night {night} of {nights}: {ev.Name}!`, ev.Blurb, ev.Tint)
					elseif night > 1 then
						showBanner(`Night {night} of {nights}.`, `Full Moon in {nights - night}!`, MOON)
					end
				end
			end)
		end
		lastState = state
	end)
	for _, name in { "RunWeekNight", "RunFinale", "RunEvent" } do
		Workspace:GetAttributeChangedSignal(name):Connect(refresh)
	end
	Players.LocalPlayer:GetAttributeChangedSignal("InMap"):Connect(refresh)
	refresh()
end

return WeekController
