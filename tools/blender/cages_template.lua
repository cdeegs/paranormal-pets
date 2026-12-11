-- cages_template.lua: command bar, Edit mode. The pets-pass cages (make_cages.py): import art/glb/cages/cages_all.glb with the 3D Importer
-- into ServerStorage and name it CageArtStyles, then run this. It makes ReplicatedStorage.Models.Cage_Crate, Cage_Circus, Cage_Crystal and
-- Cage_Golden, each built exactly like the first cage (tools/blender/cage_template.lua makes ReplicatedStorage.Models.Cage, which stays
-- the Rare cage), plus Neon Glow_<hex> parts for each style's glowing bits. CageService picks one per pet (Config/Cages.Styles) and
-- falls back to Models.Cage when a style is missing. Safe to run again (it replaces the old templates).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local art = ServerStorage:FindFirstChild("CageArtStyles")
assert(art, "import art/glb/cages/cages_all.glb as ServerStorage.CageArtStyles first")
pcall(function()
	game:GetService("PhysicsService"):RegisterCollisionGroup("Prop")
end)
local function mesh(style, name)
	local m = art:FindFirstChild(style .. "_" .. name, true)
	if m and not m:IsA("BasePart") then
		m = m:FindFirstChildWhichIsA("BasePart", true) -- the importer may wrap a MeshPart in a Model of the same name
	end
	assert(m and m:IsA("BasePart"), "CageArtStyles has no MeshPart named " .. style .. "_" .. name)
	return m
end

local function build(style)
	local frame, door, lock, dial, gem = mesh(style, "CageFrame"), mesh(style, "CageDoor"), mesh(style, "CageLock"), mesh(style, "CageDial"), mesh(style, "CageGem")

	-- Blender proportions (make_cage.py): outer width 6 = 2 * (W 2.5 + 0.5), inner 5 x 5, plinth 0.5.
	local k = math.max(frame.Size.X, frame.Size.Z) / 6
	local frameBottom = frame.Position.Y - frame.Size.Y / 2
	local floorCentre = Vector3.new(frame.Position.X, frameBottom, frame.Position.Z)
	local out = Vector3.new(door.Position.X - frame.Position.X, 0, door.Position.Z - frame.Position.Z)
	assert(out.Magnitude > 0.5 * k, "can't tell which side the door is on")
	local pivot = CFrame.lookAt(floorCentre, floorCentre + out.Unit)

	local models = ReplicatedStorage:FindFirstChild("Models")
	assert(models, "ReplicatedStorage.Models is missing")
	local old = models:FindFirstChild("Cage_" .. style)
	if old then
		old:Destroy()
	end
	local model = Instance.new("Model")
	model.Name = "Cage_" .. style

	local function box(name, cf, size, solid)
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.Transparency = 1
		p.CanCollide = solid
		p.CanQuery = solid
		p.CanTouch = false
		p.CastShadow = false
		p.Size = size
		p.CFrame = cf
		p.CollisionGroup = "Prop"
		p.Parent = model
		return p
	end
	local W, H, B = 2.5 * k, 5 * k, 0.5 * k
	local base = box("Base", pivot * CFrame.new(0, B / 2, 0), Vector3.new(2 * W + k, B, 2 * W + k), true)
	model.PrimaryPart = base
	box("WallBack", pivot * CFrame.new(0, B + H / 2, W + 0.125 * k), Vector3.new(2 * W + k, H, 0.4 * k), true)
	box("WallLeft", pivot * CFrame.new(-W - 0.125 * k, B + H / 2, 0), Vector3.new(0.4 * k, H, 2 * W + k), true)
	box("WallRight", pivot * CFrame.new(W + 0.125 * k, B + H / 2, 0), Vector3.new(0.4 * k, H, 2 * W + k), true)
	box("Roof", pivot * CFrame.new(0, B + H + 0.25 * k, 0), Vector3.new(2 * W + k, 0.5 * k, 2 * W + k), true)
	box("DoorBlock", pivot * CFrame.new(0, B + H / 2, -W - 0.125 * k), Vector3.new(2 * W, H, 0.4 * k), true)

	local function copy(src, name, material)
		local c = src:Clone()
		c.Name = name
		c.Anchored = true
		c.CanCollide = false
		c.CanQuery = false
		c.CanTouch = false
		if material then
			c.Material = material
		end
		c.Parent = model
		return c
	end
	copy(frame, "Frame")
	copy(door, "Door")
	copy(lock, "Lock")
	copy(dial, "Dial")
	copy(gem, "Gem", Enum.Material.Neon)
	for _, d in art:GetDescendants() do -- extra glowing bits (bulbs, crystal bars, gems): Neon, one colour each
		local hex = if d:IsA("BasePart") then d.Name:match("^" .. style .. "_CageGlow_(%x%x%x%x%x%x)$") else nil
		if hex then
			local g = copy(d, "Glow_" .. hex, Enum.Material.Neon)
			g.Color = Color3.fromHex(hex)
		end
	end

	-- the hinge: the door's left edge (seen from outside, looking in) at floor level
	local doorLocal = pivot:ToObjectSpace(door.CFrame)
	local hinge = Instance.new("Attachment")
	hinge.Name = "Hinge"
	hinge.CFrame = base.CFrame:ToObjectSpace(pivot * CFrame.new(-W, 0, doorLocal.Position.Z))
	hinge.Parent = base

	local spot = box("LockSpot", CFrame.new(lock.Position), Vector3.new(0.5, 0.5, 0.5), false)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "UnlockPrompt"
	prompt.ActionText = "Unlock"
	prompt.ObjectText = "Cage"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonR1 -- same button as grab (X barks)
	prompt.HoldDuration = 600 -- CageService tracks the hold itself; this only keeps the prompt from ever "finishing"
	prompt.RequiresLineOfSight = false
	prompt.MaxActivationDistance = 8
	prompt.Parent = spot

	model:SetAttribute("InnerWidth", 2 * W)
	model:SetAttribute("InnerHeight", H)
	model:SetAttribute("Plinth", B)
	model.WorldPivot = pivot
	model:PivotTo(CFrame.new(0, -500, 0)) -- out of sight in the template folder
	model.Parent = models
	print(string.format("[cage] ReplicatedStorage.Models.Cage_" .. style .. " ready (inner %.1f wide, %.1f tall)", 2 * W, H))
end

for _, style in { "Crate", "Circus", "Crystal", "Golden" } do
	build(style)
end
