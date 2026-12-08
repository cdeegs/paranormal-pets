--!strict
-- 60_test_items: EDIT-TIME BUILDER for Paranormal Pets (Batch 2). Run in Studio EDIT mode after 10_pets_layout, then
-- save. It makes gray-box stand-ins for every creature and relic so grabbing can be tested before the house exists:
--   * ReplicatedStorage.Models.Creatures.<Id> and Models.Relics.<Id>: one placeholder Model per Config id
--     (a box sized by weight class, a GrabPoint attachment on top, tag "Grabbable", attribute ItemId, a name label).
--   * Workspace.Map.TestMap.TestItems: one copy of each, in a row in front of the spawn.
-- Idempotent: it only replaces models with Placeholder = true, so Forma art dropped in later is never overwritten.
-- No scripts, no waits.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

-- The game's config. In a plain fake Studio (the outside-Studio checks) the game code isn't installed, so this skips.
local loaded, Carry: any, Creatures: any, Relics: any = pcall(function(): (any, any, any)
	return require(ReplicatedStorage.Shared.Config.Carry),
		require(ReplicatedStorage.Shared.Config.Creatures),
		require(ReplicatedStorage.Shared.Config.Relics)
end)
if not loaded then
	return "60_test_items: skipped (game code is not installed in this Studio)"
end

local SIZES = {
	Light = Vector3.new(0.8, 0.8, 0.8),
	Medium = Vector3.new(1.1, 1.0, 1.1),
	Heavy = Vector3.new(1.6, 1.2, 1.6),
}
local RELIC_COLOR = Color3.fromRGB(150, 110, 70)
local FREDOKA = "rbxasset://fonts/families/FredokaOne.json"
local created = 0

-- Returns a child by name, or errors with a clear message if builder 10 has not run yet.
local function need(parent: any, name: string): any
	local child = parent:FindFirstChild(name)
	assert(child, `[60_test_items] {parent:GetFullName()}.{name} is missing: run 10_pets_layout first`)
	return child
end

-- Makes one grabbable placeholder Model (unparented). EDIT-TIME ONLY: the result is saved into the place.
-- Looks (Batch 9): the colors of each body, and little blocky extras (ears, eyes, stems) welded on. The Root keeps its box size and
-- the GrabPoint, so grabbing and physics are unchanged. Everything is massless, never collides and can't be hit by raycasts.
local BODY_COLORS: { [string]: Color3 } = {
	SheetPup = Color3.fromRGB(244, 244, 250),
	MothBunny = Color3.fromRGB(150, 190, 255),
	PumpkinHound = Color3.fromRGB(242, 128, 28),
	GlitchKitten = Color3.fromRGB(26, 26, 40),
	Candlestick = Color3.fromRGB(205, 160, 62),
	TeaCup = Color3.fromRGB(232, 240, 250),
	MusicBox = Color3.fromRGB(130, 86, 52),
	Grandfather = Color3.fromRGB(92, 56, 36),
}
local BLACK = Color3.fromRGB(24, 22, 28)
local CYAN = Color3.fromRGB(60, 255, 208)
local MAGENTA = Color3.fromRGB(255, 70, 200)

-- Welds one extra block onto the root, at `offset` from its center. `facing` extras sit on the front (-Z) face.
local function extra(model: any, root: any, name: string, size: Vector3, offset: Vector3, color: Color3, neon: boolean?, transparency: number?)
	local p: any = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	p.Transparency = transparency or 0
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false
	p.CFrame = root.CFrame * CFrame.new(offset)
	p.Parent = model
	local weld: any = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = p
	weld.Parent = p
	created += 2
end

-- Adds the looks for one item id. `s` is the Root's size (front = -Z).
local function decorate(model: any, root: any, id: string, s: Vector3)
	local fz = -s.Z / 2 - 0.02 -- the front face
	local ey = s.Y * 0.15
	local ex = s.X * 0.22
	if id == "SheetPup" then
		extra(model, root, "Eye_L", Vector3.new(0.14, 0.2, 0.06), Vector3.new(-ex, ey, fz), BLACK)
		extra(model, root, "Eye_R", Vector3.new(0.14, 0.2, 0.06), Vector3.new(ex, ey, fz), BLACK)
		extra(model, root, "Blush_L", Vector3.new(0.14, 0.08, 0.06), Vector3.new(-ex - 0.08, ey - 0.2, fz), Color3.fromRGB(255, 160, 180))
		extra(model, root, "Blush_R", Vector3.new(0.14, 0.08, 0.06), Vector3.new(ex + 0.08, ey - 0.2, fz), Color3.fromRGB(255, 160, 180))
		extra(model, root, "Ear_L", Vector3.new(0.2, 0.3, 0.2), Vector3.new(-s.X * 0.32, s.Y / 2 + 0.1, 0), Color3.fromRGB(230, 230, 242))
		extra(model, root, "Ear_R", Vector3.new(0.2, 0.3, 0.2), Vector3.new(s.X * 0.32, s.Y / 2 + 0.1, 0), Color3.fromRGB(230, 230, 242))
		extra(model, root, "Hem", Vector3.new(s.X + 0.1, 0.12, s.Z + 0.1), Vector3.new(0, -s.Y / 2 + 0.06, 0), Color3.fromRGB(205, 205, 225))
	elseif id == "MothBunny" then
		extra(model, root, "Ear_L", Vector3.new(0.18, 0.8, 0.14), Vector3.new(-s.X * 0.25, s.Y / 2 + 0.4, 0), Color3.fromRGB(190, 215, 255))
		extra(model, root, "Ear_R", Vector3.new(0.18, 0.8, 0.14), Vector3.new(s.X * 0.25, s.Y / 2 + 0.4, 0), Color3.fromRGB(190, 215, 255))
		extra(model, root, "InnerEar_L", Vector3.new(0.08, 0.5, 0.04), Vector3.new(-s.X * 0.25, s.Y / 2 + 0.4, fz + 0.1), Color3.fromRGB(255, 170, 200))
		extra(model, root, "InnerEar_R", Vector3.new(0.08, 0.5, 0.04), Vector3.new(s.X * 0.25, s.Y / 2 + 0.4, fz + 0.1), Color3.fromRGB(255, 170, 200))
		extra(model, root, "Wing_L", Vector3.new(0.5, 0.7, 0.05), Vector3.new(-s.X / 2 - 0.25, 0.1, 0.1), Color3.fromRGB(210, 190, 255), false, 0.25)
		extra(model, root, "Wing_R", Vector3.new(0.5, 0.7, 0.05), Vector3.new(s.X / 2 + 0.25, 0.1, 0.1), Color3.fromRGB(210, 190, 255), false, 0.25)
		extra(model, root, "Eye_L", Vector3.new(0.14, 0.18, 0.06), Vector3.new(-ex, ey, fz), BLACK)
		extra(model, root, "Eye_R", Vector3.new(0.14, 0.18, 0.06), Vector3.new(ex, ey, fz), BLACK)
		extra(model, root, "Tuft", Vector3.new(0.25, 0.25, 0.25), Vector3.new(0, -0.1, s.Z / 2 + 0.1), Color3.new(1, 1, 1))
	elseif id == "PumpkinHound" then
		extra(model, root, "Stem", Vector3.new(0.3, 0.4, 0.3), Vector3.new(0, s.Y / 2 + 0.2, 0), Color3.fromRGB(80, 130, 60))
		extra(model, root, "Leaf", Vector3.new(0.5, 0.08, 0.3), Vector3.new(0.3, s.Y / 2 + 0.3, 0), Color3.fromRGB(100, 170, 70))
		extra(model, root, "Ear_L", Vector3.new(0.35, 0.45, 0.25), Vector3.new(-s.X * 0.38, s.Y / 2 + 0.15, -0.1), Color3.fromRGB(215, 105, 20))
		extra(model, root, "Ear_R", Vector3.new(0.35, 0.45, 0.25), Vector3.new(s.X * 0.38, s.Y / 2 + 0.15, -0.1), Color3.fromRGB(215, 105, 20))
		extra(model, root, "Eye_L", Vector3.new(0.3, 0.3, 0.06), Vector3.new(-ex * 1.3, ey, fz), Color3.fromRGB(255, 230, 90), true)
		extra(model, root, "Eye_R", Vector3.new(0.3, 0.3, 0.06), Vector3.new(ex * 1.3, ey, fz), Color3.fromRGB(255, 230, 90), true)
		extra(model, root, "Grin", Vector3.new(0.7, 0.14, 0.06), Vector3.new(0, -s.Y * 0.2, fz), Color3.fromRGB(255, 230, 90), true)
		extra(model, root, "Paw_L", Vector3.new(0.4, 0.25, 0.45), Vector3.new(-s.X * 0.28, -s.Y / 2 - 0.05, fz + 0.2), Color3.fromRGB(215, 105, 20))
		extra(model, root, "Paw_R", Vector3.new(0.4, 0.25, 0.45), Vector3.new(s.X * 0.28, -s.Y / 2 - 0.05, fz + 0.2), Color3.fromRGB(215, 105, 20))
	elseif id == "GlitchKitten" then
		extra(model, root, "Ear_L", Vector3.new(0.3, 0.4, 0.2), Vector3.new(-s.X * 0.32, s.Y / 2 + 0.15, 0), Color3.fromRGB(26, 26, 40))
		extra(model, root, "Ear_R", Vector3.new(0.3, 0.4, 0.2), Vector3.new(s.X * 0.32, s.Y / 2 + 0.15, 0), Color3.fromRGB(26, 26, 40))
		extra(model, root, "Eye_L", Vector3.new(0.24, 0.3, 0.06), Vector3.new(-ex, ey, fz), CYAN, true)
		extra(model, root, "Eye_R", Vector3.new(0.24, 0.3, 0.06), Vector3.new(ex, ey, fz), CYAN, true)
		extra(model, root, "Glitch_1", Vector3.new(s.X + 0.06, 0.1, s.Z + 0.06), Vector3.new(0, s.Y * 0.28, 0), MAGENTA, true)
		extra(model, root, "Glitch_2", Vector3.new(s.X + 0.06, 0.08, s.Z + 0.06), Vector3.new(0, -s.Y * 0.1, 0), CYAN, true)
		extra(model, root, "Glitch_3", Vector3.new(s.X + 0.06, 0.1, s.Z + 0.06), Vector3.new(0, -s.Y * 0.35, 0), MAGENTA, true)
		extra(model, root, "Tail", Vector3.new(0.15, 0.15, 0.7), Vector3.new(0, 0.1, s.Z / 2 + 0.35), Color3.fromRGB(26, 26, 40))
	elseif id == "Candlestick" then
		extra(model, root, "Candle", Vector3.new(0.3, 0.35, 0.3), Vector3.new(0, s.Y / 2 + 0.18, 0), Color3.fromRGB(250, 240, 214))
		extra(model, root, "Flame", Vector3.new(0.12, 0.2, 0.12), Vector3.new(0, s.Y / 2 + 0.45, 0), Color3.fromRGB(255, 170, 40), true)
		extra(model, root, "Base", Vector3.new(s.X + 0.3, 0.12, s.Z + 0.3), Vector3.new(0, -s.Y / 2 + 0.06, 0), Color3.fromRGB(170, 130, 45))
	elseif id == "TeaCup" then
		extra(model, root, "Handle", Vector3.new(0.14, 0.4, 0.4), Vector3.new(s.X / 2 + 0.07, 0, 0), Color3.fromRGB(232, 240, 250))
		extra(model, root, "Rim", Vector3.new(s.X + 0.05, 0.1, s.Z + 0.05), Vector3.new(0, s.Y / 2 - 0.05, 0), Color3.fromRGB(70, 110, 190))
		extra(model, root, "Tea", Vector3.new(s.X - 0.2, 0.05, s.Z - 0.2), Vector3.new(0, s.Y / 2 + 0.02, 0), Color3.fromRGB(140, 90, 50))
		extra(model, root, "Wisp", Vector3.new(0.12, 0.35, 0.12), Vector3.new(0, s.Y / 2 + 0.25, 0), Color3.fromRGB(235, 235, 255), false, 0.5)
	elseif id == "MusicBox" then
		extra(model, root, "Lid", Vector3.new(s.X + 0.1, 0.18, s.Z + 0.1), Vector3.new(0, s.Y / 2, 0), Color3.fromRGB(215, 170, 70))
		extra(model, root, "Crank", Vector3.new(0.14, 0.14, 0.4), Vector3.new(s.X / 2 + 0.2, 0, 0.1), Color3.fromRGB(215, 170, 70))
		extra(model, root, "Knob", Vector3.new(0.22, 0.22, 0.22), Vector3.new(s.X / 2 + 0.2, 0, 0.35), Color3.fromRGB(255, 216, 74))
		extra(model, root, "Latch", Vector3.new(0.25, 0.2, 0.06), Vector3.new(0, s.Y / 2 - 0.1, fz), Color3.fromRGB(215, 170, 70))
	elseif id == "Grandfather" then
		extra(model, root, "Face", Vector3.new(s.X * 0.6, s.Y * 0.28, 0.06), Vector3.new(0, s.Y * 0.28, fz), Color3.fromRGB(250, 238, 214))
		extra(model, root, "Hand", Vector3.new(0.06, 0.28, 0.04), Vector3.new(0, s.Y * 0.31, fz - 0.04), BLACK)
		extra(model, root, "Window", Vector3.new(s.X * 0.4, s.Y * 0.32, 0.06), Vector3.new(0, -s.Y * 0.18, fz), Color3.fromRGB(60, 38, 26))
		extra(model, root, "Pendulum", Vector3.new(0.08, s.Y * 0.22, 0.04), Vector3.new(0, -s.Y * 0.16, fz - 0.04), Color3.fromRGB(215, 170, 70))
		extra(model, root, "Cap", Vector3.new(s.X + 0.12, 0.2, s.Z + 0.12), Vector3.new(0, s.Y / 2 + 0.1, 0), Color3.fromRGB(70, 42, 28))
	end
end

local function buildItem(id: string, displayName: string, weight: string, color: Color3): Model
	local size = (SIZES :: any)[weight] :: Vector3
	local model = Instance.new("Model")
	model.Name = id
	model:SetAttribute("Placeholder", true)
	model:SetAttribute(Carry.ItemIdAttribute, id)
	CollectionService:AddTag(model, Carry.Tag)

	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = size
	root.CFrame = CFrame.new(0, size.Y / 2, 0)
	root.Color = BODY_COLORS[id] or color
	root.Material = Enum.Material.SmoothPlastic
	root.TopSurface = Enum.SurfaceType.Smooth
	root.BottomSurface = Enum.SurfaceType.Smooth
	root.Parent = model

	-- Where the mouth bites: the middle of the top face.
	local grab = Instance.new("Attachment")
	grab.Name = "GrabPoint"
	grab.Position = Vector3.new(0, size.Y / 2, 0)
	grab.Parent = root

	-- A floating name so testers know which item is which (placeholder only; art replaces it).
	local board = Instance.new("BillboardGui")
	board.Name = "Label"
	board.Size = UDim2.fromOffset(140, 30)
	board.StudsOffset = Vector3.new(0, size.Y / 2 + 1, 0)
	board.MaxDistance = 40
	board.Parent = root
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Size = UDim2.fromScale(1, 1)
	text.Text = `{displayName} ({weight})`
	text.TextScaled = true
	text.TextColor3 = Color3.new(1, 1, 1)
	text.TextStrokeTransparency = 0.3
	text.FontFace = Font.new(FREDOKA, Enum.FontWeight.Bold)
	text.Parent = board

	model.PrimaryPart = root
	decorate(model, root, id, size)
	created += 5
	return model
end

-- Puts `model` in `parent`, replacing an old copy only if that copy is a placeholder. Returns the model now there.
local function place(parent: any, model: Model): Model
	local old = parent:FindFirstChild(model.Name)
	if old and old:GetAttribute("Placeholder") ~= true then
		warn(`[60_test_items] {old:GetFullName()} is real art; left it alone`)
		return old
	end
	if old then
		old:Destroy()
	end
	model.Parent = parent
	return model
end

local models = need(ReplicatedStorage, "Models")
local creatureFolder = need(models, "Creatures")
local relicFolder = need(models, "Relics")
local testMap = need(need(Workspace, "Map"), "TestMap")

local templates: { Model } = {}
for _, c in Creatures.List do
	table.insert(templates, place(creatureFolder, buildItem(c.Id, c.DisplayName, c.Weight, Creatures.RarityColors[c.Rarity])))
end
for _, r in Relics.List do
	table.insert(templates, place(relicFolder, buildItem(r.Id, r.DisplayName, r.Weight, RELIC_COLOR)))
end

-- The test row: rebuilt every run, since it only ever holds placeholder copies.
local oldRow = testMap:FindFirstChild("TestItems")
if oldRow then
	oldRow:Destroy()
end
local row = Instance.new("Folder")
row.Name = "TestItems"
row.Parent = testMap
created += 1
for i, template in templates do
	local copy = template:Clone() :: Model
	local x = (i - (#templates + 1) / 2) * 4
	copy:PivotTo(CFrame.new(x, 0, -12) * template:GetPivot())
	copy.Parent = row
	created += #copy:GetDescendants() + 1
end

print(`[60_test_items] {#templates} item models + a test row: {created} instances. Save the place.`)
return `60_test_items: {created} instances`
