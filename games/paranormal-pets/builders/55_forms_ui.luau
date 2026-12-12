--!strict
-- 55_forms_ui: EDIT-TIME BUILDER for Paranormal Pets (Batch 7). Run in Studio EDIT mode, then save.
-- Builds StarterGui.FormsGui, the Collection Book and the equip screen. FormsController finds everything by name:
--   BookButton (TextButton): small "Pet Book" button, top-left (below the Roblox menu), opens and closes the Book (also the B key)
--   Book (Frame, hidden): Title, Coins (TextLabel), Progress (TextLabel "2 / 4 Forms"), List (ScrollingFrame with a UIListLayout),
--     Close (TextButton); inside List a hidden CardTemplate (Frame) with CreatureName, Status (TextLabel) and Equip (TextButton)
--   NewForm (TextLabel): the big "New Form!" pop-up, hidden
-- The client clones CardTemplate once per creature (runtime code only binds and clones). House rules: Scale positions, Offset sizes at
-- 1280x720 with a UIScale named AutoScale, 88 px tap targets, Title Case, Fredoka, Ink strokes, no emoji.
-- Idempotent: replaces the old FormsGui. Never yields (no task.wait).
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

-- A Fredoka label with an Ink stroke.
local function label(parent: any, name: string, pos: UDim2, size: UDim2, text: string, textSize: number, color: Color3): any
	local l = make("TextLabel", {
		Name = name,
		BackgroundTransparency = 1,
		Position = pos,
		Size = size,
		Text = text,
		TextSize = textSize,
		TextColor3 = color,
		TextWrapped = true,
		FontFace = Font.new(FREDOKA, Enum.FontWeight.Bold),
	}, parent)
	make("UIStroke", { Color = INK, Thickness = 2 }, l)
	return l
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

local old = StarterGui:FindFirstChild("FormsGui")
if old then
	old:Destroy()
end
local gui = make("ScreenGui", { Name = "FormsGui", ResetOnSpawn = false }, StarterGui)
make("UIScale", { Name = "AutoScale" }, gui)

button(gui, "BookButton", "Pet Book", UDim2.new(0.01, 0, 0.12, 0), UDim2.fromOffset(110, 56), SKY)

local book = make("Frame", {
	Name = "Book",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(560, 460),
	BackgroundColor3 = NIGHT,
	Visible = false,
}, gui)
make("UICorner", { CornerRadius = UDim.new(0, 4) }, book)
make("UIStroke", { Color = GLOW, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, book)
label(book, "Title", UDim2.fromOffset(20, 10), UDim2.fromOffset(300, 44), "Pet Book", 32, SUN)
label(book, "Progress", UDim2.fromOffset(20, 56), UDim2.fromOffset(300, 30), "", 22, Color3.new(1, 1, 1))
label(book, "Coins", UDim2.fromOffset(320, 56), UDim2.fromOffset(220, 30), "", 22, LEAF)
button(book, "Close", "Close", UDim2.new(1, -130, 0, 10), UDim2.fromOffset(110, 44), Color3.fromHex("FF6B6B"))
local list = make("ScrollingFrame", {
	Name = "List",
	Position = UDim2.fromOffset(20, 96),
	Size = UDim2.new(1, -40, 1, -116),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	CanvasSize = UDim2.fromOffset(0, 0),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollBarThickness = 6,
}, book)
make("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }, list)

local card = make("Frame", {
	Name = "CardTemplate",
	Size = UDim2.new(1, -10, 0, 88),
	BackgroundColor3 = Color3.fromHex("3B2763"),
	Visible = false,
}, list)
make("UICorner", { CornerRadius = UDim.new(0, 4) }, card)
make("UIStroke", { Color = GLOW, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, card)
label(card, "CreatureName", UDim2.fromOffset(14, 8), UDim2.fromOffset(300, 36), "Name", 28, Color3.new(1, 1, 1))
label(card, "Status", UDim2.fromOffset(14, 46), UDim2.fromOffset(300, 30), "Locked", 20, Color3.fromHex("BFBFD0"))
button(card, "Equip", "Equip", UDim2.new(1, -150, 0.5, -28), UDim2.fromOffset(130, 56), LEAF)

local popup = label(gui, "NewForm", UDim2.new(0.5, -260, 0.3, 0), UDim2.fromOffset(520, 120), "New Form!", 56, SUN)
popup.AnchorPoint = Vector2.new(0, 0)
popup.Visible = false

print(`[55_forms_ui] FormsGui built: {created} instances. Save the place.`)
return `55_forms_ui: {created} instances`
