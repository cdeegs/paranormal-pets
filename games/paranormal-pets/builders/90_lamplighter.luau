--!strict
-- 90_lamplighter: EDIT-TIME BUILDER for Paranormal Pets (Batch 5). Run in Studio EDIT mode after 10_pets_layout, then save.
-- Builds the Lamplighter (an old voxel-style watchman with a white beard, tall hat and a glowing lantern): ServerStorage.Pets.Lamplighter, a Model with a Humanoid, a tall body, a head and a
-- glowing lantern, so he can walk and path. LamplighterService clones it into Workspace.Live at the start of each run.
-- Idempotent: it replaces the empty Lamplighter folder from builder 10, or the model if it has the attribute Placeholder = true, so Forma art is never overwritten.
-- Named parts to keep when art arrives: HumanoidRootPart, Head, Lantern, and the Humanoid. No scripts, no waits.
local ServerStorage = game:GetService("ServerStorage")

local created = 0

-- Makes one Part, welded to the root. EDIT-TIME ONLY: the result is saved into the place.
local function part(model: any, name: string, size: Vector3, offset: Vector3, color: Color3, shape: any?, root: any?): any
	local p: any = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.Parent = model
	created += 1
	if root then
		p.CFrame = root.CFrame * CFrame.new(offset)
		local weld: any = Instance.new("WeldConstraint")
		weld.Part0 = root
		weld.Part1 = p
		weld.Parent = p
		created += 1
		p.CanCollide = false
	end
	return p
end

local storage = ServerStorage:FindFirstChild("Pets")
assert(storage, "[90_lamplighter] ServerStorage.Pets is missing: run 10_pets_layout first")
local old = storage:FindFirstChild("Lamplighter")
if old and old.ClassName ~= "Folder" and old:GetAttribute("Placeholder") ~= true then
	print("[90_lamplighter] ServerStorage.Pets.Lamplighter is real art; left it alone")
	return "90_lamplighter: skipped (real art)"
end
if old then
	old:Destroy()
end

local model: any = Instance.new("Model")
model.Name = "Lamplighter"
model:SetAttribute("Placeholder", true)
created += 1

local root = part(model, "HumanoidRootPart", Vector3.new(3, 6, 2), Vector3.zero, Color3.fromRGB(40, 36, 60))
root.CFrame = CFrame.new(0, 3.2, 0)
root.Transparency = 1 -- the collision box; the body is built from blocks around it
model.PrimaryPart = root

-- An old night watchman in blocky voxel style (like the creatures): stooped coat, white beard, tall hat, and a glowing lantern held out in front.
local TROUSERS = Color3.fromRGB(34, 30, 44)
local COAT = Color3.fromRGB(70, 62, 104)
local COAT_DARK = Color3.fromRGB(44, 38, 70)
local SKIN = Color3.fromRGB(232, 200, 170)
local WHITE_HAIR = Color3.fromRGB(240, 238, 232)
local BROWN = Color3.fromRGB(110, 76, 48)
local GOLD = Color3.fromRGB(230, 180, 70)
part(model, "Leg_L", Vector3.new(1.1, 2.4, 1.2), Vector3.new(-0.8, -1.8, 0), TROUSERS, nil, root)
part(model, "Leg_R", Vector3.new(1.1, 2.4, 1.2), Vector3.new(0.8, -1.8, 0), TROUSERS, nil, root)
part(model, "Boot_L", Vector3.new(1.3, 0.7, 1.9), Vector3.new(-0.8, -2.65, -0.3), Color3.fromRGB(24, 22, 28), nil, root)
part(model, "Boot_R", Vector3.new(1.3, 0.7, 1.9), Vector3.new(0.8, -2.65, -0.3), Color3.fromRGB(24, 22, 28), nil, root)
part(model, "Coat", Vector3.new(3.2, 3.0, 2.0), Vector3.new(0, 0.9, 0), COAT, nil, root)
part(model, "CoatSkirt", Vector3.new(3.4, 1.2, 2.2), Vector3.new(0, -0.9, 0), COAT_DARK, nil, root)
part(model, "Belt", Vector3.new(3.3, 0.4, 2.1), Vector3.new(0, 0.0, 0), BROWN, nil, root)
part(model, "BeltBuckle", Vector3.new(0.6, 0.5, 0.15), Vector3.new(0, 0.0, -1.1), GOLD, nil, root)
for i = 1, 3 do
	part(model, `Button_{i}`, Vector3.new(0.3, 0.3, 0.15), Vector3.new(0.5, 0.6 + i * 0.6, -1.05), GOLD, nil, root)
end
part(model, "Collar", Vector3.new(3.6, 0.8, 2.3), Vector3.new(0, 2.5, 0), COAT_DARK, nil, root)
part(model, "Head", Vector3.new(2.2, 2.2, 2.2), Vector3.new(0, 3.7, 0), SKIN, nil, root)
part(model, "Nose", Vector3.new(0.5, 0.6, 0.5), Vector3.new(0, 3.55, -1.35), Color3.fromRGB(222, 170, 140), nil, root)
local eyeL = part(model, "Eye_L", Vector3.new(0.45, 0.5, 0.15), Vector3.new(-0.55, 3.95, -1.12), Color3.fromRGB(255, 230, 90), nil, root)
local eyeR = part(model, "Eye_R", Vector3.new(0.45, 0.5, 0.15), Vector3.new(0.55, 3.95, -1.12), Color3.fromRGB(255, 230, 90), nil, root)
eyeL.Material = Enum.Material.Neon
eyeR.Material = Enum.Material.Neon
part(model, "Brow_L", Vector3.new(0.8, 0.25, 0.2), Vector3.new(-0.55, 4.35, -1.12), WHITE_HAIR, nil, root)
part(model, "Brow_R", Vector3.new(0.8, 0.25, 0.2), Vector3.new(0.55, 4.35, -1.12), WHITE_HAIR, nil, root)
part(model, "Beard", Vector3.new(2.0, 1.5, 0.7), Vector3.new(0, 2.85, -1.0), WHITE_HAIR, nil, root)
part(model, "BeardTip", Vector3.new(1.2, 0.8, 0.6), Vector3.new(0, 1.9, -0.95), WHITE_HAIR, nil, root)
part(model, "Mustache", Vector3.new(1.7, 0.4, 0.4), Vector3.new(0, 3.3, -1.3), WHITE_HAIR, nil, root)
part(model, "Hair_L", Vector3.new(0.4, 1.0, 1.8), Vector3.new(-1.2, 3.9, 0.1), WHITE_HAIR, nil, root)
part(model, "Hair_R", Vector3.new(0.4, 1.0, 1.8), Vector3.new(1.2, 3.9, 0.1), WHITE_HAIR, nil, root)
local brim = part(model, "HatBrim", Vector3.new(3.8, 0.3, 3.8), Vector3.new(0, 4.95, 0), COAT_DARK, nil, root)
local crown = part(model, "HatCrown", Vector3.new(2.5, 1.9, 2.5), Vector3.new(0, 5.95, 0), COAT_DARK, nil, root)
part(model, "HatBand", Vector3.new(2.6, 0.4, 2.6), Vector3.new(0, 5.35, 0), Color3.fromRGB(200, 70, 70), nil, root)
brim.CanQuery = false
crown.CanQuery = false
-- Arms: the left hangs down, the right is held out in front with the lantern.
part(model, "Arm_L", Vector3.new(0.9, 2.6, 1.0), Vector3.new(-2.05, 1.1, 0), COAT, nil, root)
part(model, "Hand_L", Vector3.new(0.8, 0.7, 0.9), Vector3.new(-2.05, -0.4, 0), SKIN, nil, root)
part(model, "Arm_R", Vector3.new(0.9, 1.6, 1.0), Vector3.new(2.05, 1.6, 0), COAT, nil, root)
part(model, "ForeArm_R", Vector3.new(0.9, 0.9, 2.0), Vector3.new(2.05, 1.95, -1.4), COAT, nil, root)
part(model, "Hand_R", Vector3.new(0.8, 0.8, 0.8), Vector3.new(2.05, 1.95, -2.7), SKIN, nil, root)
-- The lantern hangs from the right hand: a handle, a black frame, and a glowing core (the part the Lamplighter's light comes from).
part(model, "LanternHandle", Vector3.new(0.2, 0.9, 0.2), Vector3.new(2.05, 2.75, -2.7), Color3.fromRGB(30, 30, 34), nil, root)
part(model, "LanternCapTop", Vector3.new(1.5, 0.3, 1.5), Vector3.new(2.05, 0.9, -2.7), Color3.fromRGB(30, 30, 34), nil, root)
part(model, "LanternBase", Vector3.new(1.5, 0.3, 1.5), Vector3.new(2.05, -0.8, -2.7), Color3.fromRGB(30, 30, 34), nil, root)
local lantern = part(model, "Lantern", Vector3.new(1.2, 1.4, 1.2), Vector3.new(2.05, 0.05, -2.7), Color3.fromRGB(255, 200, 80), nil, root)
lantern.Material = Enum.Material.Neon
local light: any = Instance.new("PointLight")
light.Brightness = 2
light.Range = 24
light.Color = Color3.fromRGB(255, 200, 80)
light.Parent = lantern
created += 1

local humanoid: any = Instance.new("Humanoid")
humanoid.HipHeight = 0
humanoid.WalkSpeed = 8
humanoid.MaxHealth = 100
humanoid.Health = 100
humanoid.DisplayName = ""
humanoid.Parent = model
created += 1

model.Parent = storage
print(`[90_lamplighter] Lamplighter built: {created} instances. Save the place.`)
return `90_lamplighter: {created} instances`
