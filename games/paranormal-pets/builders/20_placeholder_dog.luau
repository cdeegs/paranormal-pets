--!strict
-- 20_placeholder_dog: EDIT-TIME BUILDER for Paranormal Pets (Batch 0; Batch 9 gave the dog its looks: tan fur, ears, snout, eyes, collar). Run in Studio EDIT mode after
-- 10_pets_layout, then save. It builds the gray placeholder Dog rig the art rules ask for (build prompt 3.3):
--   * separate named parts: Body, Head, Jaw, Leg_FL, Leg_FR, Leg_BL, Leg_BR, Tail (+ HumanoidRootPart)
--   * Motor6D joints made in Studio (not Blender), with every pivot at its joint (PivotOffset), so the Forma
--     meshes can drop in later by swapping parts with the same names and sizes
--   * the Jaw is its own part with a MouthAttachment at the front tip (carried items hang from it in Batch 2)
-- Template: ReplicatedStorage.Models.Animals.Dog. Test copy: Workspace.PetsDev.TestDog (anchored, standing on the
-- baseplate so you can check the pivots with the Rotate tool).
-- Idempotent: it replaces a Dog only if that Dog has the attribute Placeholder = true, so it never deletes real art.
-- The dog faces -Z (LookVector). Left is -X. Ground is y = 0. Sizes are in studs.

local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HIP_HEIGHT = 1.2 -- must match Config/Dog.HipHeight (the legs are this tall)
local GRAY = Color3.fromRGB(214, 164, 104) -- warm tan fur (was gray before the art batch)
local DARK = Color3.fromRGB(122, 82, 52) -- darker brown: jaw, tail
local CREAM = Color3.fromRGB(250, 238, 214)
local INK = Color3.fromRGB(28, 24, 30)
local PINK = Color3.fromRGB(255, 150, 170)
local created = 0

type PartDef = {
	name: string,
	size: Vector3,
	center: Vector3, -- world center with the dog at the origin
	color: Color3,
	parent: string?, -- the part this one hangs from (Motor6D Part0)
	joint: Vector3?, -- where the Motor6D joint sits (world, dog at the origin)
}

local BODY_CENTER = Vector3.new(0, HIP_HEIGHT + 0.8, 0)
local PARTS: { PartDef } = {
	{ name = "Body", size = Vector3.new(2, 1.6, 3.2), center = BODY_CENTER, color = GRAY, parent = "HumanoidRootPart", joint = BODY_CENTER },
	{ name = "Head", size = Vector3.new(1.6, 1.5, 1.6), center = Vector3.new(0, 2.9, -1.9), color = GRAY, parent = "Body", joint = Vector3.new(0, 2.4, -1.6) },
	{ name = "Jaw", size = Vector3.new(1.2, 0.4, 1.0), center = Vector3.new(0, 1.95, -2.2), color = DARK, parent = "Head", joint = Vector3.new(0, 2.15, -1.7) },
	{ name = "Leg_FL", size = Vector3.new(0.5, HIP_HEIGHT, 0.5), center = Vector3.new(-0.7, HIP_HEIGHT / 2, -1.2), color = GRAY, parent = "Body", joint = Vector3.new(-0.7, HIP_HEIGHT, -1.2) },
	{ name = "Leg_FR", size = Vector3.new(0.5, HIP_HEIGHT, 0.5), center = Vector3.new(0.7, HIP_HEIGHT / 2, -1.2), color = GRAY, parent = "Body", joint = Vector3.new(0.7, HIP_HEIGHT, -1.2) },
	{ name = "Leg_BL", size = Vector3.new(0.5, HIP_HEIGHT, 0.5), center = Vector3.new(-0.7, HIP_HEIGHT / 2, 1.2), color = GRAY, parent = "Body", joint = Vector3.new(-0.7, HIP_HEIGHT, 1.2) },
	{ name = "Leg_BR", size = Vector3.new(0.5, HIP_HEIGHT, 0.5), center = Vector3.new(0.7, HIP_HEIGHT / 2, 1.2), color = GRAY, parent = "Body", joint = Vector3.new(0.7, HIP_HEIGHT, 1.2) },
	{ name = "Tail", size = Vector3.new(0.3, 0.3, 1.0), center = Vector3.new(0, 2.5, 2.1), color = DARK, parent = "Body", joint = Vector3.new(0, 2.5, 1.6) },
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

-- Returns a child by name, or errors with a clear message if builder 10 has not run yet.
local function need(parent: any, name: string): any
	local child = parent:FindFirstChild(name)
	assert(child, `[20_placeholder_dog] {parent:GetFullName()}.{name} is missing: run 10_pets_layout first`)
	return child
end

-- Builds the whole Dog model at the origin (unparented) and returns it.
local function buildDog(): any
	local dog = make("Model", { Name = "Dog" }, nil)
	dog:SetAttribute("Placeholder", true)
	dog:SetAttribute("Animal", "Dog")

	-- The root is invisible and the same box as the Body; the Humanoid moves it.
	local root = make("Part", {
		Name = "HumanoidRootPart",
		Size = Vector3.new(2, 1.6, 3.2),
		CFrame = CFrame.new(BODY_CENTER),
		Transparency = 1,
		CanCollide = true,
		Anchored = false,
		Material = Enum.Material.SmoothPlastic,
	}, dog)
	local parts: { [string]: any } = { HumanoidRootPart = root }

	for _, def in PARTS do
		local part = make("Part", {
			Name = def.name,
			Size = def.size,
			CFrame = CFrame.new(def.center),
			Color = def.color,
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			Massless = true,
			Anchored = false,
		}, dog)
		parts[def.name] = part
		if def.joint then
			-- The pivot sits on the joint, so the Rotate tool turns the part the way the Motor6D will.
			part.PivotOffset = CFrame.new(def.joint - def.center)
		end
	end

	-- Motor6Ds: C0 is the joint seen from the parent part, C1 the joint seen from the child part.
	for _, def in PARTS do
		if def.parent and def.joint then
			local parentDef = if def.parent == "HumanoidRootPart" then BODY_CENTER else nil
			for _, other in PARTS do
				if other.name == def.parent then
					parentDef = other.center
				end
			end
			assert(parentDef, `no parent part {def.parent}`)
			local jointName = if def.name == "Body" then "Root" elseif def.name == "Head" then "Neck" else def.name
			make("Motor6D", {
				Name = jointName,
				Part0 = parts[def.parent],
				Part1 = parts[def.name],
				C0 = CFrame.new(def.joint - parentDef),
				C1 = CFrame.new(def.joint - def.center),
			}, parts[def.parent])
		end
	end

	-- Looks (Batch 9): small blocky extras welded to the named parts, so the rig contract (the parts above) is untouched.
	-- They are massless and never collide. Forma art can replace the whole dog later by keeping the named parts.
	local function decor(name: string, parentName: string, size: Vector3, center: Vector3, color: Color3, material: any?)
		local d = make("Part", {
			Name = name,
			Size = size,
			CFrame = CFrame.new(center),
			Color = color,
			Material = material or Enum.Material.SmoothPlastic,
			CanCollide = false,
			CanQuery = false,
			Massless = true,
			Anchored = false,
		}, dog)
		make("WeldConstraint", { Part0 = parts[parentName], Part1 = d }, d)
	end
	local H = Vector3.new(0, 2.9, -1.9) -- head center
	decor("Ear_L", "Head", Vector3.new(0.4, 0.8, 0.5), H + Vector3.new(-0.55, 1.0, 0.1), DARK)
	decor("Ear_R", "Head", Vector3.new(0.4, 0.8, 0.5), H + Vector3.new(0.55, 1.0, 0.1), DARK)
	decor("Snout", "Head", Vector3.new(0.9, 0.7, 0.5), H + Vector3.new(0, -0.3, -1.0), CREAM)
	decor("Nose", "Head", Vector3.new(0.4, 0.3, 0.2), H + Vector3.new(0, -0.05, -1.3), INK)
	decor("Eye_L", "Head", Vector3.new(0.25, 0.3, 0.1), H + Vector3.new(-0.45, 0.3, -0.83), INK)
	decor("Eye_R", "Head", Vector3.new(0.25, 0.3, 0.1), H + Vector3.new(0.45, 0.3, -0.83), INK)
	decor("Cheek_L", "Head", Vector3.new(0.3, 0.2, 0.1), H + Vector3.new(-0.62, -0.1, -0.83), PINK)
	decor("Cheek_R", "Head", Vector3.new(0.3, 0.2, 0.1), H + Vector3.new(0.62, -0.1, -0.83), PINK)
	decor("Chest", "Body", Vector3.new(1.2, 0.9, 0.5), BODY_CENTER + Vector3.new(0, -0.2, -1.45), CREAM)
	decor("Collar", "Body", Vector3.new(2.1, 0.3, 0.5), BODY_CENTER + Vector3.new(0, 0.55, -1.4), Color3.fromRGB(230, 70, 70))
	decor("Tag", "Body", Vector3.new(0.3, 0.3, 0.1), BODY_CENTER + Vector3.new(0, 0.2, -1.7), Color3.fromRGB(255, 216, 74), Enum.Material.Neon)
	decor("TailTip", "Tail", Vector3.new(0.34, 0.34, 0.35), Vector3.new(0, 2.5, 2.55), CREAM)
	for _, leg in { "Leg_FL", "Leg_FR", "Leg_BL", "Leg_BR" } do
		local def: PartDef = PARTS[1]
		for _, d in PARTS do
			if d.name == leg then
				def = d
			end
		end
		decor("Paw_" .. string.sub(leg, 5), leg, Vector3.new(0.56, 0.3, 0.6), Vector3.new(def.center.X, 0.15, def.center.Z - 0.03), CREAM)
	end

	-- Carried items hang from here (Batch 2). Front tip of the jaw, a little below it.
	make("Attachment", { Name = "MouthAttachment", Position = Vector3.new(0, -0.2, -0.5) }, parts.Jaw)

	make("Humanoid", {
		HipHeight = HIP_HEIGHT,
		RigType = Enum.HumanoidRigType.R15, -- R15 = "use my Motor6D rig and HipHeight" for custom rigs
	}, dog)
	dog.PrimaryPart = root
	return dog
end

-- Removes an old copy only if this builder made it (Placeholder = true). Returns false if real art is there.
local function clearPlaceholder(parent: any, name: string): boolean
	local old = parent:FindFirstChild(name)
	if old == nil then
		return true
	end
	if old:GetAttribute("Placeholder") ~= true then
		warn(`[20_placeholder_dog] {old:GetFullName()} is not a placeholder; left it alone`)
		return false
	end
	old:Destroy()
	return true
end

local animals = need(need(ReplicatedStorage, "Models"), "Animals")
local dev = need(Workspace, "PetsDev")

if clearPlaceholder(animals, "Dog") then
	buildDog().Parent = animals
end
if clearPlaceholder(dev, "TestDog") then
	local test = buildDog()
	test.Name = "TestDog"
	test.HumanoidRootPart.Anchored = true -- stays put in edit mode for checking pivots
	test:PivotTo(CFrame.new(0, HIP_HEIGHT + 0.8, 12)) -- standing on the baseplate (top at y = 0)
	test.Parent = dev
end

print(`[20_placeholder_dog] Dog + TestDog built: {created} instances. Save the place.`)
return `20_placeholder_dog: {created} instances`
