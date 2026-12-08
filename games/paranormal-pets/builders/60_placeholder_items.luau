--!strict
-- 60_placeholder_items: EDIT-TIME BUILDER for Paranormal Pets (Batch 2). Run in Studio EDIT mode after 10_pets_layout,
-- then save. It builds gray-box stand-ins for the 4 creatures and 4 relics so grabbing and dangling can be tested
-- before the art batch:
--   ReplicatedStorage.Models.Creatures.<Id> and ReplicatedStorage.Models.Relics.<Id> (one Model each), and
--   Workspace.PetsDev.TestItems: a row of loose copies on the test map, 15 studs in front of where you spawn.
-- Each model has: a Body part (the PrimaryPart), a GrabPoint attachment on top, a BallSocketConstraint named Dangle
-- (authored OFF: CarryService only points it at the Jaw and turns it on), attributes ItemId and ItemKind, and the
-- tag Grabbable. Weight class and value are NOT stored here: the server reads them from Config by ItemId.
-- Size shows the weight class. Light 1 x 1 x 1.2, Medium 1.6 cubed, Heavy 2.2 cubed. Colors follow the rarity ladder.
-- The ids and weights below mirror Config/Creatures and Config/Relics. Keep them in sync (the server uses Config, not these).
-- Idempotent: replaces only models with Placeholder = true. Never yields (no task.wait).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local TAG = "Grabbable" -- must match Config/Carry.TagName
local created = 0

type ItemDef = { id: string, kind: string, weight: string, color: Color3 }

local ITEMS: { ItemDef } = {
	{ id = "SheetPup", kind = "Creature", weight = "Light", color = Color3.fromRGB(184, 184, 184) },
	{ id = "MothBunny", kind = "Creature", weight = "Light", color = Color3.fromRGB(47, 155, 255) },
	{ id = "PumpkinHound", kind = "Creature", weight = "Heavy", color = Color3.fromRGB(179, 71, 240) },
	{ id = "GlitchKitten", kind = "Creature", weight = "Medium", color = Color3.fromRGB(20, 20, 31) },
	{ id = "Candlestick", kind = "Relic", weight = "Light", color = Color3.fromRGB(255, 201, 40) },
	{ id = "TeaCup", kind = "Relic", weight = "Light", color = Color3.fromRGB(255, 201, 40) },
	{ id = "MusicBox", kind = "Relic", weight = "Medium", color = Color3.fromRGB(255, 201, 40) },
	{ id = "Grandfather", kind = "Relic", weight = "Heavy", color = Color3.fromRGB(255, 201, 40) },
}

local SIZES: { [string]: Vector3 } = {
	Light = Vector3.new(1, 1, 1.2),
	Medium = Vector3.new(1.6, 1.6, 1.6),
	Heavy = Vector3.new(2.2, 2.2, 2.2),
}

-- Makes one instance with these properties. EDIT-TIME ONLY: the result is saved into the place.
local function make(className: string, props: { [string]: any }, parent: any): any
	local inst: any = Instance.new(className)
	for key, value in props do
		inst[key] = value
	end
	if parent then
		inst.Parent = parent
	end
	created += 1
	return inst
end

-- Returns a child by name, or errors with a clear message if an earlier builder has not run.
local function need(parent: any, name: string): any
	local child = parent:FindFirstChild(name)
	assert(child, `[60_placeholder_items] {parent:GetFullName()}.{name} is missing: run 10_pets_layout first`)
	return child
end

-- Builds one item model at the origin (unparented).
local function buildItem(def: ItemDef): any
	local size = SIZES[def.weight]
	local model = make("Model", { Name = def.id }, nil)
	model:SetAttribute("Placeholder", true)
	model:SetAttribute("ItemId", def.id)
	model:SetAttribute("ItemKind", def.kind)
	local body = make("Part", {
		Name = "Body",
		Size = size,
		Color = def.color,
		Material = Enum.Material.SmoothPlastic,
		Anchored = false,
		CanCollide = true,
		Position = Vector3.new(0, size.Y / 2, 0),
	}, model)
	local grab = make("Attachment", { Name = "GrabPoint", Position = Vector3.new(0, size.Y / 2, 0) }, body)
	make("BallSocketConstraint", { Name = "Dangle", Attachment0 = grab, Enabled = false }, body)
	model.PrimaryPart = body
	CollectionService:AddTag(model, TAG)
	return model
end

-- Replaces a placeholder with the same name in `parent`, or leaves real art alone. Returns true if the slot is free.
local function clearPlaceholder(parent: any, name: string): boolean
	local old = parent:FindFirstChild(name)
	if old == nil then
		return true
	end
	if old:GetAttribute("Placeholder") ~= true then
		warn(`[60_placeholder_items] {old:GetFullName()} is not a placeholder; left it alone`)
		return false
	end
	old:Destroy()
	return true
end

local models = need(ReplicatedStorage, "Models")
local creatures = need(models, "Creatures")
local relics = need(models, "Relics")
local dev = need(Workspace, "PetsDev")

local tests = dev:FindFirstChild("TestItems")
if tests == nil then
	tests = make("Folder", { Name = "TestItems" }, dev)
end

for index, def in ITEMS do
	local home = if def.kind == "Creature" then creatures else relics
	if clearPlaceholder(home, def.id) then
		buildItem(def).Parent = home
	end
	if clearPlaceholder(tests, def.id) then
		local test = buildItem(def)
		test:PivotTo(CFrame.new(-14 + (index - 1) * 4, SIZES[def.weight].Y / 2 + 0.05, -15))
		test.Parent = tests
	end
end

print(`[60_placeholder_items] {#ITEMS} items x 2 built: {created} instances. Save the place.`)
return `60_placeholder_items: {created} instances`
