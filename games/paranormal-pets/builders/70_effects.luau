--!strict
-- 70_effects: EDIT-TIME BUILDER for Paranormal Pets (Batch 3). Run in Studio EDIT mode after 10_pets_layout, then save.
-- Makes the authored effect templates the client clones (effects run on the client only; runtime code never builds
-- parts from nothing):
--   ReplicatedStorage.Models.Effects.NoiseRing: a thin glowing disc. NoiseController clones it, grows it to the noise
--   radius and fades it out. Slow single expansion: no flashing.
--   ReplicatedStorage.Models.Effects.PingMarker: a glowing ball with a light. GhostController clones it where a ghost pings.
-- Idempotent: replaces an existing NoiseRing / PingMarker only if it is a Placeholder. Never yields (no task.wait).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local created = 0

-- Returns a child by name, or errors with a clear message if an earlier builder has not run.
local function need(parent: any, name: string): any
	local child = parent:FindFirstChild(name)
	assert(child, `[70_effects] {parent:GetFullName()}.{name} is missing: run 10_pets_layout first`)
	return child
end

local effects = need(need(ReplicatedStorage, "Models"), "Effects")

local old = effects:FindFirstChild("NoiseRing")
if old and old:GetAttribute("Placeholder") ~= true then
	warn("[70_effects] Models.Effects.NoiseRing is not a placeholder; left it alone")
else
	if old then
		old:Destroy()
	end
	local ring: any = Instance.new("Part") -- EDIT-TIME ONLY: saved into the place
	ring.Name = "NoiseRing"
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.25, 1, 1)
	ring.Color = Color3.fromRGB(255, 216, 74)
	ring.Material = Enum.Material.Neon
	ring.Transparency = 0.4
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring:SetAttribute("Placeholder", true)
	ring.Parent = effects
	created += 1
end

local oldPing = effects:FindFirstChild("PingMarker")
if oldPing and oldPing:GetAttribute("Placeholder") ~= true then
	print("[70_effects] Models.Effects.PingMarker is not a placeholder; left it alone")
else
	if oldPing then
		oldPing:Destroy()
	end
	local marker: any = Instance.new("Part") -- EDIT-TIME ONLY: saved into the place
	marker.Name = "PingMarker"
	marker.Shape = Enum.PartType.Ball
	marker.Size = Vector3.new(1.6, 1.6, 1.6)
	marker.Color = Color3.fromRGB(120, 220, 255)
	marker.Material = Enum.Material.Neon
	marker.Transparency = 0.2
	marker.Anchored = true
	marker.CanCollide = false
	marker.CanQuery = false
	marker.CanTouch = false
	marker.CastShadow = false
	marker:SetAttribute("Placeholder", true)
	marker.Parent = effects
	local light: any = Instance.new("PointLight")
	light.Color = Color3.fromRGB(120, 220, 255)
	light.Range = 14
	light.Brightness = 1.5
	light.Parent = marker
	created += 2
end

print(`[70_effects] {created} instance(s). Save the place.`)
return `70_effects: {created} instances`
