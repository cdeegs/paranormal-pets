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
	root.Color = color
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
