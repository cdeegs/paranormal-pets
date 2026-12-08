--!strict
-- 90_lamplighter: EDIT-TIME BUILDER for Paranormal Pets (Batch 5). Run in Studio EDIT mode after 10_pets_layout, then save.
-- Builds the Lamplighter's gray-box stand-in: ServerStorage.Pets.Lamplighter, a Model with a Humanoid, a tall body, a head and a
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
model.PrimaryPart = root
part(model, "Head", Vector3.new(2.4, 2.4, 2.4), Vector3.new(0, 4.2, 0), Color3.fromRGB(230, 215, 190), Enum.PartType.Ball, root)
local lantern = part(model, "Lantern", Vector3.new(1.2, 1.6, 1.2), Vector3.new(2.2, 0.5, -0.6), Color3.fromRGB(255, 200, 80), nil, root)
lantern.Material = Enum.Material.Neon
local light: any = Instance.new("PointLight")
light.Brightness = 2
light.Range = 20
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
