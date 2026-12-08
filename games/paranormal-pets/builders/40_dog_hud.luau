--!strict
-- 40_dog_hud: EDIT-TIME BUILDER for Paranormal Pets (Batch 1). Run in Studio EDIT mode, then save.
-- Builds StarterGui.DogHUD: the stamina bar, the charge bar and the four phone buttons (Sprint, Bark, Grab, Toss). DogController finds them by name.
--   Stamina (Frame) > Fill      bottom, left of the buttons
--   Charge  (Frame) > Fill      toss charge, above the stamina bar, hidden until you hold toss
--   Sprint  (TextButton) > Label  phone button, left of the Jump button (D6: nothing inside the right 15% x bottom 30%)
--   Bark    (TextButton) > Label  phone button
--   Grab    (TextButton) > Label  phone button; CarryController turns its text into Drop while your mouth is full
--   Toss    (TextButton) > Label  phone button: HOLD to charge, LET GO to throw
-- Two rows of buttons, both left of the Jump zone (right 15% x bottom 30%): Sprint and Bark below, Grab and Toss above.
-- House rules: positions in Scale, sizes in Offset at 1280x720 scaled by a UIScale named AutoScale (UIController),
-- tap targets 88 px (D4: 72 minimum), Title Case labels (D12), Ink text strokes (D10), no emoji (D13).
-- DogController turns the whole gui on only for touch devices. Idempotent: replaces the old DogHUD.
-- Never yields (no task.wait).

local StarterGui = game:GetService("StarterGui")

local FREDOKA = "rbxasset://fonts/families/FredokaOne.json"
local INK = Color3.fromHex("0C0C0C")
local NIGHT = Color3.fromHex("1C1D33")
local SUN = Color3.fromHex("FFD84A")
local SKY = Color3.fromHex("3CBEFF")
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

-- Adds a rounded corner and an Ink outline to a frame or button.
local function rounded(parent: any, radius: number, thickness: number)
	make("UICorner", { CornerRadius = UDim.new(0, radius) }, parent)
	make("UIStroke", { Color = INK, Thickness = thickness, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, parent)
end

-- Makes a big phone button with a Title Case label inside.
local function button(gui: any, name: string, label: string, fill: Color3, x: number, y: number): any
	local b = make("TextButton", {
		Name = name,
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(x, 0, y, 0),
		Size = UDim2.fromOffset(150, 88),
		BackgroundColor3 = fill,
		Text = "",
		AutoButtonColor = true,
	}, gui)
	rounded(b, 12, 3)
	make("UIScale", { Name = "AutoScale" }, b)
	local l = make("TextLabel", {
		Name = "Label",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Text = label,
		TextSize = 32,
		TextColor3 = Color3.new(1, 1, 1),
		FontFace = Font.new(FREDOKA, Enum.FontWeight.Bold),
		Active = false,
	}, b)
	make("UIStroke", { Color = INK, Thickness = 3 }, l)
	return b
end

local old = StarterGui:FindFirstChild("DogHUD")
if old then
	old:Destroy()
end

local gui = make("ScreenGui", {
	Name = "DogHUD",
	ResetOnSpawn = false,
	DisplayOrder = 0,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
}, StarterGui)

-- A thin bar: stamina (yellow) or toss charge (green).
local function bar(name: string, y: number, fillColor: Color3): any
	local frame = make("Frame", {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.46, y),
		Size = UDim2.fromOffset(320, 24),
		BackgroundColor3 = NIGHT,
		BackgroundTransparency = 0.15,
	}, gui)
	rounded(frame, 12, 3)
	make("UIScale", { Name = "AutoScale" }, frame)
	local fill = make("Frame", { Name = "Fill", Size = UDim2.fromScale(1, 1), BackgroundColor3 = fillColor, BorderSizePixel = 0 }, frame)
	make("UICorner", { CornerRadius = UDim.new(0, 12) }, fill)
	return frame
end

bar("Stamina", 0.97, SUN)
local charge = bar("Charge", 0.91, Color3.fromHex("96F546"))
charge.Visible = false
charge.Fill.Size = UDim2.fromScale(0, 1)

button(gui, "Sprint", "Sprint", SUN, 0.835, 0.95)
button(gui, "Bark", "Bark", SKY, 0.70, 0.95)
button(gui, "Grab", "Grab", Color3.fromHex("96F546"), 0.835, 0.80)
button(gui, "Toss", "Toss", Color3.fromHex("F546E6"), 0.70, 0.80)

print(`[40_dog_hud] DogHUD built: {created} instances. Save the place.`)
return `40_dog_hud: {created} instances`
