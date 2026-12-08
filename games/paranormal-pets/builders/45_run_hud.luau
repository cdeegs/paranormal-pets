--!strict
-- 45_run_hud: EDIT-TIME BUILDER for Paranormal Pets (Batch 4). Run in Studio EDIT mode, then save.
-- Builds StarterGui.RunHUD, the run info at the top of the screen. ExpeditionController finds it by name.
--   Bar (Frame): State (TextLabel, e.g. "Dawn in"), Timer (TextLabel, "9:41"), Pool (TextLabel, "Squad pool: 120")
--   Alert (TextLabel): "RUN! The Lamplighter sees you!" etc., shown while he is not on patrol
--   Banner (TextLabel): "+60 Moth Bunny banked", hidden until something banks
-- House rules: Scale positions, Offset sizes at 1280x720 with a UIScale named AutoScale, Fredoka, Ink strokes, no emoji.
-- Top center is clear of the phone thumb zones. Idempotent: replaces the old RunHUD. Never yields.
local StarterGui = game:GetService("StarterGui")

local FREDOKA = "rbxasset://fonts/families/FredokaOne.json"
local INK = Color3.fromHex("0C0C0C")
local NIGHT = Color3.fromHex("1C1D33")
local SUN = Color3.fromHex("FFD84A")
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

-- A white Fredoka label with an Ink stroke.
local function label(parent: any, name: string, x: number, w: number, size: number, color: Color3): any
	local l = make("TextLabel", {
		Name = name,
		BackgroundTransparency = 1,
		Position = UDim2.fromScale(x, 0),
		Size = UDim2.fromScale(w, 1),
		Text = "",
		TextSize = size,
		TextColor3 = color,
		FontFace = Font.new(FREDOKA, Enum.FontWeight.Bold),
	}, parent)
	make("UIStroke", { Color = INK, Thickness = 2 }, l)
	return l
end

local old = StarterGui:FindFirstChild("RunHUD")
if old then
	old:Destroy()
end

local gui = make("ScreenGui", { Name = "RunHUD", ResetOnSpawn = false, IgnoreGuiInset = false }, StarterGui)
make("UIScale", { Name = "AutoScale" }, gui)

local bar = make("Frame", {
	Name = "Bar",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0.02, 0),
	Size = UDim2.fromOffset(520, 52),
	BackgroundColor3 = NIGHT,
	BackgroundTransparency = 0.2,
}, gui)
make("UICorner", { CornerRadius = UDim.new(0, 12) }, bar)
make("UIStroke", { Color = INK, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, bar)
label(bar, "State", 0.02, 0.3, 22, Color3.new(1, 1, 1))
label(bar, "Timer", 0.32, 0.2, 28, SUN)
label(bar, "Pool", 0.54, 0.44, 24, Color3.new(1, 1, 1))

local banner = make("TextLabel", {
	Name = "Banner",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0.12, 0),
	Size = UDim2.fromOffset(420, 44),
	BackgroundTransparency = 1,
	Text = "",
	TextSize = 30,
	TextColor3 = SUN,
	FontFace = Font.new(FREDOKA, Enum.FontWeight.Bold),
	Visible = false,
}, gui)
make("UIStroke", { Color = INK, Thickness = 2.5 }, banner)

local alert = make("TextLabel", {
	Name = "Alert",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0.19, 0),
	Size = UDim2.fromOffset(520, 40),
	BackgroundTransparency = 1,
	Text = "",
	TextSize = 28,
	TextColor3 = Color3.fromHex("FF6B6B"),
	FontFace = Font.new(FREDOKA, Enum.FontWeight.Bold),
	Visible = false,
}, gui)
make("UIStroke", { Color = INK, Thickness = 2.5 }, alert)

print(`[45_run_hud] RunHUD built: {created} instances. Save the place.`)
return `45_run_hud: {created} instances`
