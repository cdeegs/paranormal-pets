--!strict
-- Shared/UI/HudLine: the ONE message line of the night HUD (overhaul batch 3, "one message at a time").
-- Before this, eight controllers each drew their own line of words at a fixed spot (state hint, guide, tip, rescue banner, alert,
-- event, freeze countdown, boat rush) and on a phone they piled up on the timer. Now every controller hands its words to a
-- channel here, and the single plate under the top bar shows the most important channel that has words:
--     HudLine.set("Guide", "Free the pet")                  -- stays until set again or cleared
--     HudLine.flash("Rescue", "+60 Moth Bunny", gold, 3)     -- shows for 3 seconds
--     HudLine.clear("Guide")
-- Channels, their order and their look are in Config/HudLayout.Lines. A channel that is not listed there is ignored (with a
-- warning once). Nothing shows while a big moment plays (the player attribute BigMoment) or a results card is up.
-- Client only. Never yields.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Layout = require(ReplicatedStorage.Shared.Config.HudLayout)
local VoxelUI = require(script.Parent.VoxelUI)

local HudLine = {}

type Entry = { text: string, color: Color3?, expires: number? }

local entries: { [string]: Entry } = {}
local warned: { [string]: boolean } = {}
local plate: any = nil
local label: any = nil
local pop: any = nil
local sizer: any = nil
local shownKey = ""
local started = false

local function style(channel: string): Layout.Line?
	local s = Layout.Lines[channel]
	if s == nil and not warned[channel] then
		warned[channel] = true
		warn(`[HudLine] unknown channel "{channel}": add it to Config/HudLayout.Lines`)
	end
	return s
end

-- Sets a channel's words. nil or "" clears it. The words stay until the channel is set again.
function HudLine.set(channel: string, text: string?, color: Color3?)
	if style(channel) == nil then
		return
	end
	if text == nil or text == "" then
		entries[channel] = nil
		return
	end
	local e = entries[channel]
	if e and e.expires == nil then
		e.text, e.color = text, color
	else
		entries[channel] = { text = text, color = color }
	end
end

-- Shows words on a channel for `seconds`, then clears them.
function HudLine.flash(channel: string, text: string, color: Color3?, seconds: number)
	if style(channel) == nil or text == "" then
		return
	end
	entries[channel] = { text = text, color = color, expires = os.clock() + seconds }
end

function HudLine.clear(channel: string)
	entries[channel] = nil
end

-- True while `channel` is the one on screen (a controller can skip its own extra effects when it is not).
function HudLine.showing(channel: string): boolean
	return string.sub(shownKey, 1, #channel + 1) == channel .. "|"
end

-- The channel that should show right now.
local function best(): (string?, Entry?)
	local now = os.clock()
	local top: string? = nil
	local topEntry: Entry? = nil
	local topPriority = -math.huge
	for channel, e in entries do
		if e.expires and now > e.expires then
			entries[channel] = nil
		else
			local s = Layout.Lines[channel]
			if s and s.Priority > topPriority then
				top, topEntry, topPriority = channel, e, s.Priority
			end
		end
	end
	return top, topEntry
end

local function build()
	local gui: any = Instance.new("ScreenGui")
	gui.Name = "HudLine"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.DisplayOrder = 6
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local p: any = Instance.new("Frame")
	p.Name = "Plate"
	p:SetAttribute("Vox", "none") -- skinned here, once
	p.AnchorPoint = Vector2.new(0.5, 0)
	p.Position = UDim2.new(0.5, 0, 0, 70)
	p.Size = UDim2.fromOffset(0, Layout.Line.Height)
	p.AutomaticSize = Enum.AutomaticSize.X
	p.BackgroundColor3 = Color3.fromRGB(20, 12, 36)
	p.BackgroundTransparency = 0.2
	p.BorderSizePixel = 0
	p.Visible = false
	local pad: any = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, Layout.Line.PadX)
	pad.PaddingRight = UDim.new(0, Layout.Line.PadX)
	pad.Parent = p
	local s: any = Instance.new("UIScale")
	s.Name = "Pop"
	s.Parent = p
	local l: any = Instance.new("TextLabel")
	l.Name = "Words"
	l:SetAttribute("Vox", "none")
	l.BackgroundTransparency = 1
	l.Size = UDim2.new(0, 0, 1, 0)
	l.AutomaticSize = Enum.AutomaticSize.X
	l.FontFace = VoxelUI.BodyFont
	l.TextSize = Layout.Line.TextSize
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextStrokeTransparency = 0.3
	l.TextStrokeColor3 = Color3.fromRGB(20, 12, 36)
	l.Text = ""
	l.ZIndex = 2
	l.Parent = p
	p.Parent = gui
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	-- the dark voxel plate behind the words (the padding insets children, so the image is stretched back out over it)
	if VoxelUI.ready() then
		local img = VoxelUI.image("chip", p, 0.5)
		if img then
			p.BackgroundTransparency = 1
			img.Position = UDim2.fromOffset(-Layout.Line.PadX, 0)
			img.Size = UDim2.new(1, 2 * Layout.Line.PadX, 1, 0)
		end
	end
	plate, label, pop, sizer = p, l, s, gui
end

local function step()
	local player = Players.LocalPlayer
	local pg = player:FindFirstChild("PlayerGui")
	if plate == nil or pg == nil then
		return
	end
	local channel, e = best()
	local quiet = player:GetAttribute("BigMoment") == true or Workspace:GetAttribute("RunState") == "Results"
	if channel == nil or e == nil or quiet then
		plate.Visible = false
		shownKey = ""
		return
	end
	local s = Layout.Lines[channel]
	local big = s.Big == true
	-- under the top bar (and whatever hangs under it), in this screen's own pixels
	local y = Layout.Edge
	local run: any = pg:FindFirstChild("RunHUD")
	local bar: any = if run and run.Enabled then run:FindFirstChild("Bar") else nil
	if bar and bar.Visible then
		local lowest = bar.AbsolutePosition.Y + bar.AbsoluteSize.Y
		for _, d in bar:GetChildren() do
			if d:IsA("GuiObject") and d.Visible then
				lowest = math.max(lowest, d.AbsolutePosition.Y + d.AbsoluteSize.Y)
			end
		end
		y = lowest + Layout.Gap - sizer.AbsolutePosition.Y
	end
	-- phones: the plate keeps a readable size (it is not shrunk with the rest of the HUD)
	local screen: Vector2 = sizer.AbsoluteSize
	local k = math.clamp(screen.Y / Layout.Line.DesignHeight, Layout.Line.MinScale, Layout.Line.MaxScale)
	local textSize = math.floor((if big then Layout.Line.BigTextSize else Layout.Line.TextSize) * k)
	local height = math.floor((if big then Layout.Line.BigHeight else Layout.Line.Height) * k)
	plate.Position = UDim2.new(0.5, 0, 0, y)
	plate.Size = UDim2.fromOffset(0, height)
	label.TextSize = textSize
	label.TextColor3 = e.color or s.Color
	if label.Text ~= e.text then
		label.Text = e.text
	end
	plate.Visible = true
	local key = `{channel}|{e.text}`
	if key ~= shownKey then
		-- a small pop when the words change, a bigger one for the loud channels
		local changedChannel = string.sub(shownKey, 1, #channel + 1) ~= channel .. "|"
		shownKey = key
		if big or changedChannel then
			pop.Scale = if big then 1.25 else 1.12
			TweenService:Create(pop, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		end
	end
end

-- Builds the plate and starts drawing. Safe to call more than once (the first controller to start calls it).
function HudLine.start()
	if started or not RunService:IsClient() then
		return
	end
	started = true
	build()
	RunService.RenderStepped:Connect(step)
end

return HudLine
