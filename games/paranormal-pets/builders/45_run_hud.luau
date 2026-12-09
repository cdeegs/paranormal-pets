--!strict
-- 45_run_hud: EDIT-TIME BUILDER for Paranormal Pets (Batch 4). Run in Studio EDIT mode, then save.
-- Builds StarterGui.RunHUD, the run info at the top of the screen. ExpeditionController finds it by name.
--   Bar (Frame): State (TextLabel, e.g. "Dawn in"), Timer (TextLabel, "9:41"), Pool (TextLabel, "Squad pool: 120")
--   Alert (TextLabel): "RUN! The Lamplighter sees you!" etc., shown while he is not on patrol
--   Results (Frame): Title, Pool, Share, Banked, Next (TextLabels), hidden until the run ends (ResultsController)
--   GlitchFx (Frame): a full-screen tint that flickers during the GL1TCH event (GlitchController; Reduce Flashing makes it steady)
--   Glitch (TextLabel): the GL1TCH countdown and result banner
--   Banner (TextLabel): "+60 Moth Bunny banked", hidden until something banks
-- House rules: Scale positions, Offset sizes at 1280x720 with a UIScale named AutoScale, Fredoka, Ink strokes, no emoji.
-- Top center is clear of the phone thumb zones. Idempotent: replaces the old RunHUD. Never yields.
local StarterGui = game:GetService("StarterGui")

local FREDOKA = "rbxasset://fonts/families/FredokaOne.json"
local INK = Color3.fromHex("0C0C0C")
local NIGHT = Color3.fromHex("2A1B47") -- spooky purple (house theme: purple panels, teal glow borders, square pixel corners)
local GLOW = Color3.fromHex("3CFFD0")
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
make("UICorner", { CornerRadius = UDim.new(0, 4) }, bar)
make("UIStroke", { Color = GLOW, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, bar)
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

local results = make("Frame", {
	Name = "Results",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.45),
	Size = UDim2.fromOffset(460, 330),
	BackgroundColor3 = NIGHT,
	BackgroundTransparency = 0.1,
	Visible = false,
}, gui)
make("UICorner", { CornerRadius = UDim.new(0, 4) }, results)
make("UIStroke", { Color = GLOW, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, results)
local function row(name: string, y: number, h: number, size: number, color: Color3)
	local l = make("TextLabel", {
		Name = name,
		BackgroundTransparency = 1,
		Position = UDim2.new(0.05, 0, 0, y),
		Size = UDim2.new(0.9, 0, 0, h),
		Text = "",
		TextSize = size,
		TextColor3 = color,
		TextWrapped = true,
		FontFace = Font.new(FREDOKA, Enum.FontWeight.Bold),
	}, results)
	make("UIStroke", { Color = INK, Thickness = 2 }, l)
end
row("Title", 16, 50, 38, SUN)
row("Pool", 80, 40, 28, Color3.new(1, 1, 1))
row("Share", 124, 50, 34, Color3.fromHex("5BCB5B"))
row("Banked", 182, 90, 22, Color3.new(1, 1, 1))
row("Next", 282, 34, 20, Color3.fromHex("BFBFD0"))

local fx = make("Frame", {
	Name = "GlitchFx",
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.fromHex("B347F0"),
	BackgroundTransparency = 0.9,
	BorderSizePixel = 0,
	Active = false,
	Visible = false,
	ZIndex = 0,
}, gui)
make("UIGradient", { Rotation = 90 }, fx)

local glitchBanner = make("TextLabel", {
	Name = "Glitch",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0.26, 0),
	Size = UDim2.fromOffset(640, 52),
	BackgroundTransparency = 1,
	Text = "",
	TextSize = 34,
	TextColor3 = Color3.fromHex("3CFFD0"),
	FontFace = Font.new(FREDOKA, Enum.FontWeight.Bold),
	Visible = false,
}, gui)
make("UIStroke", { Color = INK, Thickness = 3 }, glitchBanner)

print(`[45_run_hud] RunHUD built: {created} instances. Save the place.`)
return `45_run_hud: {created} instances`
