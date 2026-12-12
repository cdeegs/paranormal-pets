--!strict
-- SettingsController: the Settings panel. Open it with the Settings button (the last button of the left rail, HudLayoutController).
--   * Reduce Flashing: a switch (RequestSetReduceFlashing).
--   * Music and Sounds: sliders, 0 to 100 percent (playtest 2026-12-12: "music volume slider"; the old on/off switches only
--     reached the music loop, so barks, steps and clicks never went quiet). Drag or tap the bar; the level is sent when you let go
--     (RequestSetVolume) and the saved value comes back through DataController.
-- The volumes themselves are applied by SoundMix (every Sound in the game sits in its Music or Sfx SoundGroup).
-- Screen built by builders/56_settings_ui (SettingsGui). The Music and Sounds switches it makes are replaced here by sliders.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Mix = require(ReplicatedStorage.Shared.Config.Mix)
local DogConfig = require(ReplicatedStorage.Shared.Config.Dog)
local DataController = require(script.Parent.Parent.DataController)
local Net = require(ReplicatedStorage.Shared.Net.Net)

local SettingsController = {}

local panel: any? = nil
local sliders: { [string]: { row: any, fill: any, knob: any, label: any, title: string, dragging: boolean, value: number } } = {}

-- True if the saved setting is on.
local function isOn(): boolean
	local settings: any = DataController.Get("Settings")
	return settings ~= nil and settings.ReduceFlashing == true
end

-- The saved slider level (0..1) for "Music" or "Sfx".
local function level(key: string): number
	local settings: any = DataController.Get("Settings")
	local v = if settings then settings[key] else nil
	return if type(v) == "number" then math.clamp(v, 0, 1) else (Mix.Default :: any)[key]
end

local function drawSlider(key: string, v: number)
	local s = sliders[key]
	if s == nil then
		return
	end
	s.value = v
	s.fill.Size = UDim2.new(v, 0, 1, 0)
	s.knob.Position = UDim2.new(v, 0, 0.5, 0)
	local pct = math.floor(v * 100 + 0.5)
	s.label.Text = if pct <= 0 then `{s.title}: Off` else `{s.title}: {pct}%`
end

-- Updates the switch text and the sliders from the saved settings.
local function refresh()
	local p = panel
	if p then
		p.Reduce.Text = if isOn() then "Reduce Flashing: On" else "Reduce Flashing: Off"
		local cam = p:FindFirstChild("Camera")
		if cam then
			local settings: any = DataController.Get("Settings")
			local on = settings ~= nil and settings.MouseTurn == true
			cam.Text = if on then DogConfig.Camera.MouseTurn.OnText else DogConfig.Camera.MouseTurn.OffText
		end
	end
	for key, s in sliders do
		if not s.dragging then
			drawSlider(key, level(key))
		end
	end
end

-- Replaces a builder switch (Music / Sounds) with a slider row in the same place.
local function makeSlider(p: any, switchName: string, key: string, title: string)
	local old = p:FindFirstChild(switchName)
	local row: any = Instance.new("Frame")
	row.Name = switchName .. "Slider"
	row.BackgroundTransparency = 1
	row:SetAttribute("Vox", "none")
	if old then
		row.Position = old.Position
		row.Size = old.Size
		row.AnchorPoint = old.AnchorPoint
		row.LayoutOrder = old.LayoutOrder
		old.Visible = false
	else
		row.Size = UDim2.new(1, -40, 0, 70)
	end
	local label: any = Instance.new("TextLabel")
	label.Name = "Words"
	label.BackgroundTransparency = 1
	label.Size = UDim2.new(1, 0, 0.45, 0)
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextScaled = true
	label.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.3
	label:SetAttribute("Vox", "none")
	label.Parent = row
	-- the bar: a wide touch area with the groove inside it
	local hit: any = Instance.new("TextButton")
	hit.Name = "Hit"
	hit.Text = ""
	hit.AutoButtonColor = false
	hit.BackgroundTransparency = 1
	hit.Position = UDim2.new(0, 0, 0.45, 0)
	hit.Size = UDim2.new(1, 0, 0.55, 0)
	hit:SetAttribute("Vox", "none")
	hit.Parent = row
	local track: any = Instance.new("Frame")
	track.Name = "Track"
	track.AnchorPoint = Vector2.new(0, 0.5)
	track.Position = UDim2.new(0, 0, 0.5, 0)
	track.Size = UDim2.new(1, 0, 0.55, 0)
	track.BackgroundColor3 = Color3.fromRGB(28, 20, 44)
	track.BorderSizePixel = 0
	track.Parent = hit
	local fill: any = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BackgroundColor3 = Mix.SliderColor
	fill.BorderSizePixel = 0
	fill.Size = UDim2.new(0.5, 0, 1, 0)
	fill.Parent = track
	local knob: any = Instance.new("Frame")
	knob.Name = "Knob"
	knob:SetAttribute("Vox", "none")
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.SizeConstraint = Enum.SizeConstraint.RelativeYY
	knob.Size = UDim2.fromScale(1.5, 1.5)
	knob.BackgroundColor3 = Color3.fromRGB(255, 246, 210)
	knob.BorderSizePixel = 0
	knob.ZIndex = 3
	local stroke: any = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(20, 12, 36)
	stroke.Thickness = 3
	stroke.Parent = knob
	knob.Parent = track
	row.Parent = p

	local s = { row = row, fill = fill, knob = knob, label = label, title = title, dragging = false, value = level(key) }
	sliders[key] = s
	local function at(x: number): number
		local v = (x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1)
		v = math.clamp(v, 0, 1)
		return math.floor(v / Mix.Step + 0.5) * Mix.Step
	end
	local function send()
		Net.Client.fire("RequestSetVolume", key, s.value)
	end
	hit.InputBegan:Connect(function(input: InputObject)
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
			s.dragging = true
			drawSlider(key, at(input.Position.X))
		end
	end)
	UserInputService.InputChanged:Connect(function(input: InputObject)
		if not s.dragging then
			return
		end
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseMovement or t == Enum.UserInputType.Touch then
			drawSlider(key, at(input.Position.X))
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if not s.dragging then
			return
		end
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
			s.dragging = false
			send()
		end
	end)
	drawSlider(key, s.value)
end

-- The slider level being dragged right now (SoundMix previews it live), or nil.
function SettingsController.preview(key: string): number?
	local s = sliders[key]
	return if s and s.dragging then s.value else nil
end

-- Init: runs once when the client starts, before any Start. Must not yield.
function SettingsController:Init() end

-- Start: finds the screen and wires the buttons. May yield.
function SettingsController:Start()
	local gui: any = Players.LocalPlayer:WaitForChild("PlayerGui"):WaitForChild("SettingsGui", 15)
	panel = if gui then gui:FindFirstChild("Panel") else nil
	local p: any = panel
	if gui == nil or p == nil then
		warn("[SettingsController] SettingsGui is missing: run builder 56_settings_ui")
		return
	end
	gui.SettingsButton.Activated:Connect(function()
		p.Visible = not p.Visible
		refresh()
	end)
	p.Close.Activated:Connect(function()
		p.Visible = false
	end)
	p.Reduce.Activated:Connect(function()
		Net.Client.fire("RequestSetReduceFlashing", not isOn())
	end)
	makeSlider(p, "Music", "Music", "Music")
	makeSlider(p, "Sounds", "Sfx", "Sounds")
	-- PC: the camera mode switch, under the sliders (playtest 2026-12-12). The panel grows to fit it.
	if UserInputService.MouseEnabled and not UserInputService.TouchEnabled then
		local cam: any = p.Reduce:Clone()
		cam.Name = "Camera"
		cam.Position = UDim2.fromOffset(20, 328)
		cam.TextScaled = true
		cam.Parent = p
		p.Size = UDim2.new(p.Size.X.Scale, p.Size.X.Offset, p.Size.Y.Scale, p.Size.Y.Offset + 84)
		cam.Activated:Connect(function()
			local settings: any = DataController.Get("Settings")
			Net.Client.fire("RequestSetMouseTurn", not (settings ~= nil and settings.MouseTurn == true))
		end)
	end
	DataController.OnChanged("Settings", refresh)
	DataController.OnLoaded(refresh)
	refresh()
end

return SettingsController
