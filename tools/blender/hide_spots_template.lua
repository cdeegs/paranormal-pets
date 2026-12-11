-- hide_spots_template.lua: command bar, Edit mode. Places hiding barrels (fun pass 2026-12-11). Safe to run again (rebuilds the folder).
-- Needs ServerStorage.HideBarrelArt: art/glb/hide_barrel.glb imported with the 3D Importer (meshes HideBarrel + HideBarrelLid).
-- Fill SPOTS with floor points inside the lighthouse where the Lamplighter walks past (each a CFrame on the floor; the open end faces the
-- CFrame's LookVector). Rules: against a wall or in a corner, at least 5 studs from any Spawns.Lamplighter marker, not on a ramp or stairs,
-- not blocking a doorway, 2 to 4 barrels per story. Each barrel gets invisible walls (so you enter only from the open end) and a HideZone
-- part inside (LamplighterService and MarkerController find every part named HideZone under Workspace.Map).
local SPOTS = {
	-- CFrame.new(x, floorY, z) * CFrame.Angles(0, math.rad(yaw), 0),
}
local R, HALF, CY = 3.0, 3.75, 2.4 -- same numbers as make_hide_barrel.py
local art = game:GetService("ServerStorage"):FindFirstChild("HideBarrelArt")
assert(art, "import art/glb/hide_barrel.glb as ServerStorage.HideBarrelArt first")
pcall(function()
	game:GetService("PhysicsService"):RegisterCollisionGroup("Prop")
end)
local map = workspace:FindFirstChild("Map")
assert(map, "Workspace.Map is missing")
local old = map:FindFirstChild("HideSpots")
if old then
	old:Destroy()
end
local folder = Instance.new("Folder")
folder.Name = "HideSpots"
folder.Parent = map
-- the barrel mesh's bounding box: its floor centre (x, z centre, bottom at the ground) is where a spot's CFrame goes
local body = art:FindFirstChild("HideBarrel", true)
assert(body and body:IsA("BasePart"), "HideBarrelArt has no MeshPart named HideBarrel")
local floorCf = body.CFrame * CFrame.new(0, -body.Size.Y / 2, 0)
local function wall(parent, name, cf, size, solid)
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
	if solid then
		p.CollisionGroup = "Prop" -- the Lamplighter walks through props (LamplighterService)
	end
	p.Parent = parent
	return p
end
for i, spot in SPOTS do
	local model = Instance.new("Model")
	model.Name = `Barrel_Hide{i}`
	-- the barrel lies along its local X: turn it so the open end (+X) faces the spot's LookVector
	local base = spot * CFrame.Angles(0, math.rad(90), 0)
	for _, d in art:GetDescendants() do
		if d:IsA("BasePart") then
			local c = d:Clone()
			c.Anchored = true
			c.CanCollide = false
			c.CanQuery = false
			c.CanTouch = false
			local rel = floorCf:ToObjectSpace(d.CFrame)
			c.CFrame = base * rel
			c.Parent = model
		end
	end
	wall(model, "BarrelTop", base * CFrame.new(0, CY + R - 0.3, 0), Vector3.new(HALF * 2, 0.6, R * 2), true)
	wall(model, "BarrelSideA", base * CFrame.new(0, CY, R - 0.3), Vector3.new(HALF * 2, R * 2, 0.6), true)
	wall(model, "BarrelSideB", base * CFrame.new(0, CY, -R + 0.3), Vector3.new(HALF * 2, R * 2, 0.6), true)
	wall(model, "BarrelBack", base * CFrame.new(-HALF + 0.3, CY, 0), Vector3.new(0.6, R * 2, R * 2), true)
	wall(model, "HideZone", base * CFrame.new(0, CY - 0.5, 0), Vector3.new(HALF * 2 - 0.8, R * 2 - 1, R * 2 - 1.4), false)
	model.Parent = folder
end
print(`[hide spots] {#SPOTS} barrels in Workspace.Map.HideSpots`)
