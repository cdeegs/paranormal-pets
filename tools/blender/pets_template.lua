-- pets_template.lua: command bar, Edit mode. Turns the imported Blender pets (art/glb/pets/pets_all.glb, imported with the 3D Importer and
-- renamed ServerStorage.PetArt) into grabbable templates ReplicatedStorage.Models.Creatures.<Id> for every id in Config/Creatures.
-- Safe to run again. It never touches a template made by hand (the first four pets' rigged art): it only replaces a template that is
-- missing, a gray-box placeholder (attribute Placeholder) or one it made before (attribute PetArt).
-- Each template: Root (invisible box around the art, PrimaryPart, GrabPoint attachment on top), Art_Body and Art_Glow_<hex> MeshParts
-- (massless, no collisions, Glow = Neon) joined to Root by Motor6Ds named after them (Pets/AnimController bobs them), tag Grabbable,
-- attribute ItemId. Pets face -Z. If they come out backwards in Studio, set FLIP = true and run again.
local FLIP = false
-- The first four pets were made by make_creatures.py as one solid block each; make_pets.py now rebuilds them with separate legs
-- (report card 2026-12-13), so their old templates may be replaced too.
local REPLACE = { SheetPup = true, MothBunny = true, PumpkinHound = true, GlitchKitten = true }
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Creatures = require(ReplicatedStorage.Shared.Config.Creatures)
local Carry = require(ReplicatedStorage.Shared.Config.Carry)
local art = ServerStorage:FindFirstChild("PetArt")
assert(art, "import art/glb/pets/pets_all.glb with the 3D Importer into ServerStorage and name it PetArt first")
local folder = ReplicatedStorage:FindFirstChild("Models") and ReplicatedStorage.Models:FindFirstChild("Creatures")
assert(folder, "ReplicatedStorage.Models.Creatures is missing (run builder 10_pets_layout)")

-- mesh name "<Id>_<Part>" (the importer may put each MeshPart in a Model of that name)
local groups = {}
for _, d in art:GetDescendants() do
	if d:IsA("MeshPart") then
		local name = d.Name
		if not name:find("_") and d.Parent and d.Parent:IsA("Model") then
			name = d.Parent.Name
		end
		local id, part = name:match("^([%w]+)_(.+)$")
		if id and Creatures.ById[id] then
			groups[id] = groups[id] or {}
			table.insert(groups[id], { mesh = d, part = part })
		end
	end
end

local function worldBox(list)
	local lo = Vector3.new(math.huge, math.huge, math.huge)
	local hi = -lo
	for _, e in list do
		local cf, s = e.mesh.CFrame, e.mesh.Size / 2
		for _, x in { -1, 1 } do
			for _, y in { -1, 1 } do
				for _, z in { -1, 1 } do
					local p = cf * Vector3.new(x * s.X, y * s.Y, z * s.Z)
					lo, hi = lo:Min(p), hi:Max(p)
				end
			end
		end
	end
	return lo, hi
end

local made, kept, missing = 0, 0, {}
for _, c in Creatures.List do
	local list = groups[c.Id]
	local old = folder:FindFirstChild(c.Id)
	if old and old:GetAttribute("Placeholder") ~= true and old:GetAttribute("PetArt") ~= true and not (REPLACE[c.Id] and list) then
		kept += 1 -- hand-made art: leave it
	elseif list == nil then
		if old == nil then
			table.insert(missing, c.Id)
		end
	else
		local lo, hi = worldBox(list)
		local size = (hi - lo):Max(Vector3.new(0.5, 0.5, 0.5))
		local centre = (lo + hi) / 2
		local model = Instance.new("Model")
		model.Name = c.Id
		model:SetAttribute("PetArt", true)
		model:SetAttribute(Carry.ItemIdAttribute, c.Id)
		CollectionService:AddTag(model, Carry.Tag)
		local root = Instance.new("Part")
		root.Name = "Root"
		root.Size = size
		root.CFrame = CFrame.new(centre)
		root.Transparency = 1
		root.CastShadow = false
		root.TopSurface = Enum.SurfaceType.Smooth
		root.BottomSurface = Enum.SurfaceType.Smooth
		root.Parent = model
		local grab = Instance.new("Attachment")
		grab.Name = "GrabPoint"
		grab.Position = Vector3.new(0, size.Y / 2, 0)
		grab.Parent = root
		for _, e in list do
			local m = e.mesh:Clone()
			m.Name = "Art_" .. e.part
			m.Anchored = false
			m.CanCollide = false
			m.CanQuery = false
			m.CanTouch = false
			m.Massless = true
			local hex = e.part:match("^Glow_(%x%x%x%x%x%x)$")
			if hex then
				m.Material = Enum.Material.Neon
				m.Color = Color3.fromHex(hex)
			end
			for _, k in m:GetChildren() do
				if not k:IsA("SurfaceAppearance") then
					k:Destroy()
				end
			end
			m.Parent = model
			local j = Instance.new("Motor6D")
			j.Name = m.Name
			j.Part0 = root
			j.Part1 = m
			j.C0 = root.CFrame:ToObjectSpace(m.CFrame)
			j.Parent = root
		end
		model.PrimaryPart = root
		local turn = if FLIP then CFrame.Angles(0, math.pi, 0) else CFrame.new()
		model:PivotTo(CFrame.new(0, size.Y / 2, 0) * turn)
		if old then
			old:Destroy()
		end
		model.Parent = folder
		made += 1
	end
end
print(string.format("[pets] %d pet templates made, %d hand-made kept, missing art: %s", made, kept, if #missing > 0 then table.concat(missing, ", ") else "none"))
