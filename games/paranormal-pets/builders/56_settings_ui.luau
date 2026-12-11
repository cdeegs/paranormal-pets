--!strict
-- 56_settings_ui: EDIT-TIME BUILDER for Paranormal Pets (Batch 8). Run in Studio EDIT mode, then save.
-- Builds StarterGui.SettingsGui: SettingsButton (top-left, under the Book button) and Panel (hidden) with Title, Reduce (the
-- Reduce Flashing switch), Music and Sounds (on/off) and Close. SettingsController finds them by name. House rules: Scale positions, Offset sizes at 1280x720
-- with a UIScale named AutoScale, 88 px tap targets for the switch, Fredoka, Ink strokes, no emoji. Idempotent. Never yields.
local StarterGui = game:GetService("StarterGui")

local FREDOKA = "rbxasset://fonts/families/FredokaOne.json"
local INK = Color3.fromHex("0C0C0C")
local NIGHT = Color3.fromHex("2A1B47") -- spooky purple (house theme: purple panels, teal glow borders, square pixel corners)
local GLOW = Color3.fromHex("3CFFD0")
local SUN = Color3.fromHex("FFD84A")
local SKY = Color3.fromHex("3CBEFF")
local LEAF = Color3.fromHex("5BCB5B")
local created = 0

-- Makes one instance with these properties. EDIT-TIME ONLY: the result is saved into the place.
local function make(className: string, props: { [string]: any }, parent: any): any
	local inst: any = Instance.new(className)
	for key, value in props do
		inst[key] = value
	end
	inst.Parent = parent
	created += 1
	return inst
end

-- A rounded button with a label.
local function button(parent: any, name: string, text: string, pos: UDim2, size: UDim2, fill: Color3): any
	local b = make("TextButton", {
		Name = name,
		Position = pos,
		Size = size,
		BackgroundColor3 = fill,
		Text = text,
		TextSize = 26,
		TextColor3 = Color3.new(1, 1, 1),
		FontFace = Font.new(FREDOKA, Enum.FontWeight.Bold),
		AutoButtonColor = true,
	}, parent)
	make("UICorner", { CornerRadius = UDim.new(0, 4) }, b)
	make("UIStroke", { Color = GLOW, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
	return b
end

local old = StarterGui:FindFirstChild("SettingsGui")
if old then
	old:Destroy()
end
local gui = make("ScreenGui", { Name = "SettingsGui", ResetOnSpawn = false }, StarterGui)
make("UIScale", { Name = "AutoScale" }, gui)

button(gui, "SettingsButton", "Settings", UDim2.new(0.01, 0, 0.2, 0), UDim2.fromOffset(110, 56), SKY)

local panel = make("Frame", {
	Name = "Panel",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(440, 330),
	BackgroundColor3 = NIGHT,
	Visible = false,
}, gui)
make("UICorner", { CornerRadius = UDim.new(0, 4) }, panel)
make("UIStroke", { Color = GLOW, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, panel)
local title = make("TextLabel", {
	Name = "Title",
	BackgroundTransparency = 1,
	Position = UDim2.fromOffset(20, 12),
	Size = UDim2.fromOffset(260, 44),
	Text = "Settings",
	TextSize = 32,
	TextColor3 = SUN,
	FontFace = Font.new(FREDOKA, Enum.FontWeight.Bold),
}, panel)
make("UIStroke", { Color = INK, Thickness = 2 }, title)
button(panel, "Close", "Close", UDim2.new(1, -130, 0, 12), UDim2.fromOffset(110, 44), Color3.fromHex("FF6B6B"))
button(panel, "Reduce", "Reduce Flashing: Off", UDim2.fromOffset(20, 76), UDim2.new(1, -40, 0, 70), LEAF)
button(panel, "Music", "Music: On", UDim2.fromOffset(20, 160), UDim2.new(1, -40, 0, 70), SKY)
button(panel, "Sounds", "Sounds: On", UDim2.fromOffset(20, 244), UDim2.new(1, -40, 0, 70), SKY)

print(`[56_settings_ui] SettingsGui built: {created} instances. Save the place.`)
return `56_settings_ui: {created} instances`
