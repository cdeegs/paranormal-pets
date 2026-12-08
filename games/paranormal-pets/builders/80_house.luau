--!strict
-- 80_house: EDIT-TIME BUILDER for Paranormal Pets (Batch 4, rebuilt as the Lighthouse Island map). Run in Studio EDIT mode after
-- 10_pets_layout, then save. All parts are blocky Roblox parts (no scripts, no waits, about 600 instances).
--   * Workspace.Map.Yard: the island (grass, sand ring, sea, rocks, an invisible edge wall), a stone path with lamp posts,
--     a pier, the player SpawnLocation, and the Van (a beached supply boat) with its green BankZone disc. The server banks
--     things carried into the disc; its radius is Config/Expedition.BankZoneRadius, the disc is 10 studs radius to match.
--   * Workspace.Map.House: the Keeper's Cottage (6 rooms: Parlor, Hall, Kitchen / Library, Bedroom, Nursery, one front door on
--     the yard side, no roof so the camera can see in), a covered walkway out of the Bedroom, and Map.House.Lighthouse: the
--     red and white tower with a ring-shaped Lamp Room around its column and a glowing lantern on top.
--   * Map.House.Portal (a see-through disc in the Library, hidden until the GL1TCH event) and Map.House.ExitBlocker (an invisible
--     barrier across the front door that turns solid during the event). Spawns.Glitch: one marker in the Nursery for the Kitten.
--   * Workspace.Spawns.Creature / Relic: small see-through markers (2 and 3 per room, plus the Lamp Room).
--   * Workspace.Spawns.Lamplighter: patrol markers Patrol_1 .. Patrol_9 (six rooms, then three in the Lamp Room), walked in order.
-- Layout (studs): island centered x 0, z 170, radius 130. Yard x -50..50, z 70..170; cottage x -45..45, z 170..230;
-- tower centered x 0, z 262, wall radius 18, column radius 8. Ground top is y = 0.2.
-- Idempotent: it empties Map.Yard, Map.House and the spawn folders (builder-owned) and rebuilds them.
-- It also switches OFF any other SpawnLocation in Workspace so everyone spawns in the yard.
local Workspace = game:GetService("Workspace")

local GROUND = 0.2
local WALL_HEIGHT = 12
local WALL_THICK = 1
local DOOR_WIDTH = 8
local created = 0

-- Makes one anchored Part. EDIT-TIME ONLY: the result is saved into the place.
local function part(parent: any, name: string, size: Vector3, position: Vector3, color: Color3): any
	local p: any = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Position = position
	p.Color = color
	p.Anchored = true
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	created += 1
	return p
end

-- Returns Workspace.Map.<name> (or Spawns.<name>) emptied, or errors if builder 10 has not run.
local function fresh(root: string, name: string): any
	local top = Workspace:FindFirstChild(root)
	assert(top, `[80_house] Workspace.{root} is missing: run 10_pets_layout first`)
	local folder = top:FindFirstChild(name)
	assert(folder, `[80_house] Workspace.{root}.{name} is missing: run 10_pets_layout first`)
	folder:ClearAllChildren()
	return folder
end

-- A wall along X (alongX = true: runs from `a` to `b` at z = fixed) or along Z (x = fixed), with door gaps centered at `gaps`.
local function wall(parent: any, name: string, alongX: boolean, fixed: number, a: number, b: number, gaps: { number })
	local cuts: { { number } } = {}
	local cursor = a
	table.sort(gaps)
	for _, g in gaps do
		table.insert(cuts, { cursor, g - DOOR_WIDTH / 2 })
		cursor = g + DOOR_WIDTH / 2
	end
	table.insert(cuts, { cursor, b })
	for i, c in cuts do
		local length = c[2] - c[1]
		if length > 0.01 then
			local mid = (c[1] + c[2]) / 2
			local size = if alongX then Vector3.new(length, WALL_HEIGHT, WALL_THICK) else Vector3.new(WALL_THICK, WALL_HEIGHT, length)
			local pos = if alongX then Vector3.new(mid, GROUND + WALL_HEIGHT / 2, fixed) else Vector3.new(fixed, GROUND + WALL_HEIGHT / 2, mid)
			part(parent, `{name}_{i}`, size, pos, Color3.fromRGB(236, 232, 222))
		end
	end
end


-- A flat/standing cylinder: `height` along Y, `diameter` across, centered at (x, y, z).
local function cylinder(parent: any, name: string, diameter: number, height: number, x: number, y: number, z: number, color: Color3, material: any?): any
	local p = part(parent, name, Vector3.new(height, diameter, diameter), Vector3.new(x, y, z), color)
	p.Shape = Enum.PartType.Cylinder
	p.CFrame = CFrame.new(x, y, z) * CFrame.Angles(0, 0, math.pi / 2) -- a Cylinder's axis is X: stand it up on end
	if material then
		p.Material = material
	end
	return p
end

-- A ring of wall blocks around (cx, cz). Segment i sits at angle (i + 0.5) * 360 / count, measured from +Z toward +X.
-- `skip` lists segment numbers to leave out (a door). thick/height/color as given.
local function ring(parent: any, name: string, cx: number, cz: number, radius: number, count: number, height: number, thick: number, color: Color3, skip: { number }, baseY: number?, noCollide: boolean?)
	local length = 2 * radius * math.tan(math.pi / count) * 1.04
	for i = 0, count - 1 do
		if not table.find(skip, i) then
			local theta = (i + 0.5) * 2 * math.pi / count
			local px, pz = cx + radius * math.sin(theta), cz + radius * math.cos(theta)
			local py = if baseY then baseY + height / 2 else GROUND + height / 2
			local p = part(parent, `{name}_{i}`, Vector3.new(length, height, thick), Vector3.new(px, py, pz), color)
			p.CFrame = CFrame.new(px, py, pz) * CFrame.Angles(0, theta, 0)
			if noCollide then
				p.CanCollide = false
			end
		end
	end
end

local function light(p: any, range: number, brightness: number, color: Color3)
	local l: any = Instance.new("PointLight")
	l.Range = range
	l.Brightness = brightness
	l.Color = color
	l.Parent = p
	created += 1
end

local function invisible(p: any)
	p.Transparency = 1
	p.CanQuery = false
	p.CanTouch = false
end

local WHITE = Color3.fromRGB(240, 238, 230)
local RED = Color3.fromRGB(200, 60, 56)
local STONE = Color3.fromRGB(128, 128, 134)
local DARK_STONE = Color3.fromRGB(92, 92, 100)
local WOOD = Color3.fromRGB(150, 110, 70)
local LAMP_GLOW = Color3.fromRGB(255, 214, 120)
local CENTER_X, CENTER_Z = 0, 170

-- Yard (the island) ----------------------------------------------------------------------------------------------------
local yard = fresh("Map", "Yard")
part(yard, "Sea", Vector3.new(900, 1, 900), Vector3.new(0, -2, CENTER_Z), Color3.fromRGB(40, 110, 170)).Transparency = 0.25
cylinder(yard, "SandRing", 290, 0.2, CENTER_X, 0, CENTER_Z, Color3.fromRGB(226, 208, 150), Enum.Material.Sand)
cylinder(yard, "Floor", 260, 0.4, CENTER_X, 0.0, CENTER_Z, Color3.fromRGB(86, 130, 82), Enum.Material.Grass) -- top at y = 0.2
-- An invisible wall around the island so nobody walks into the sea.
ring(yard, "EdgeWall", CENTER_X, CENTER_Z, 142, 28, 30, 2, Color3.new(1, 1, 1), {})
for _, w in yard:GetChildren() do
	if string.sub(w.Name, 1, 8) == "EdgeWall" then
		invisible(w)
	end
end
-- Boulders along the shore (fixed positions so the builder is the same every run).
for i = 0, 23 do
	local theta = (i + 0.5) * 2 * math.pi / 24
	local r = 134 + (i % 3) * 3
	local size = 6 + (i % 4) * 2
	local rock = part(yard, `Rock_{i}`, Vector3.new(size, size * 0.7, size * 0.9), Vector3.new(CENTER_X + r * math.sin(theta), GROUND + size * 0.25, CENTER_Z + r * math.cos(theta)), if i % 2 == 0 then STONE else DARK_STONE)
	rock.CFrame = CFrame.new(CENTER_X + r * math.sin(theta), GROUND + size * 0.25, CENTER_Z + r * math.cos(theta)) * CFrame.Angles(0, theta + i, 0)
	rock.Material = Enum.Material.Slate
end

-- Stone path from the pier to the cottage door, and the pier.
local path = part(yard, "Path", Vector3.new(8, 0.5, 100), Vector3.new(0, 0, 120), Color3.fromRGB(150, 148, 150))
path.Material = Enum.Material.Cobblestone
local pier = part(yard, "Pier", Vector3.new(10, 0.6, 56), Vector3.new(30, 0.0, 14), WOOD)
pier.Material = Enum.Material.WoodPlanks
pier.Position = Vector3.new(30, 0.0, 14)
for i = 0, 5 do
	local side = if i % 2 == 0 then -5 else 5
	local post = part(yard, `PierPost_{i}`, Vector3.new(1.2, 5, 1.2), Vector3.new(30 + side, 2.5, -6 + math.floor(i / 2) * 22), Color3.fromRGB(100, 70, 45))
	post.Material = Enum.Material.Wood
end

-- Lamp posts for the Lamplighter's own lamps: two rows along the path.
for i = 0, 6 do
	local z = 76 + i * 14
	for _, x in { -7, 7 } do
		part(yard, `LampPole_{i}_{x}`, Vector3.new(0.8, 8, 0.8), Vector3.new(x, GROUND + 4, z), Color3.fromRGB(40, 40, 46))
		local bulb = part(yard, `LampBulb_{i}_{x}`, Vector3.new(2, 2, 2), Vector3.new(x, GROUND + 8.8, z), LAMP_GLOW)
		bulb.Material = Enum.Material.Neon
		bulb.CanCollide = false
		if i % 2 == 0 then
			light(bulb, 22, 1.4, LAMP_GLOW)
		end
	end
end

local spawn: any = Instance.new("SpawnLocation")
spawn.Name = "YardSpawn"
spawn.Size = Vector3.new(8, 0.4, 8)
spawn.Position = Vector3.new(-25, GROUND, 100)
spawn.Anchored = true
spawn.Neutral = true
spawn.Duration = 0
spawn.Transparency = 0.5
spawn.Color = Color3.fromRGB(255, 216, 74)
spawn.Parent = yard
created += 1

-- The Van: a beached supply boat (the server only looks for Map.Yard.Van.BankZone).
local van: any = Instance.new("Model")
van.Name = "Van"
van.Parent = yard
created += 1
local body = part(van, "Body", Vector3.new(8, 4, 18), Vector3.new(30, GROUND + 2, 97), Color3.fromRGB(70, 110, 160))
part(van, "Stripe", Vector3.new(8.2, 1, 18.2), Vector3.new(30, GROUND + 3.6, 97), WHITE)
part(van, "Bow", Vector3.new(4, 4, 4), Vector3.new(30, GROUND + 2, 107.5), Color3.fromRGB(70, 110, 160)).Orientation = Vector3.new(0, 45, 0)
part(van, "Cabin", Vector3.new(6, 4, 6), Vector3.new(30, GROUND + 6, 92), WHITE)
part(van, "CabinRoof", Vector3.new(7, 0.8, 7), Vector3.new(30, GROUND + 8.4, 92), RED)
part(van, "Mast", Vector3.new(0.6, 12, 0.6), Vector3.new(30, GROUND + 10, 101), Color3.fromRGB(100, 70, 45))
van.PrimaryPart = body
local zone = part(van, "BankZone", Vector3.new(0.3, 20, 20), Vector3.new(30, GROUND + 0.25, 70 + 8), Color3.fromRGB(91, 203, 91))
zone.Shape = Enum.PartType.Cylinder
zone.CFrame = CFrame.new(30, GROUND + 0.25, 78) * CFrame.Angles(0, 0, math.pi / 2) -- a Cylinder's axis is X: stand it on end, lying flat
zone.Transparency = 0.6
zone.CanCollide = false
zone.CanQuery = false
zone.CanTouch = false
zone.Material = Enum.Material.Neon

local board: any = Instance.new("BillboardGui")
board.Name = "Label"
board.Size = UDim2.fromOffset(180, 40)
board.StudsOffset = Vector3.new(0, 6, 0)
board.AlwaysOnTop = true
board.Parent = zone
created += 1
local text: any = Instance.new("TextLabel")
text.BackgroundTransparency = 1
text.Size = UDim2.fromScale(1, 1)
text.Text = "Bank Here"
text.TextScaled = true
text.TextColor3 = Color3.new(1, 1, 1)
text.TextStrokeTransparency = 0.3
text.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
text.Parent = board
created += 1

-- The Keeper's Cottage ---------------------------------------------------------------------------------------------------
local house = fresh("Map", "House")
local floor = part(house, "Floor", Vector3.new(90, 0.5, 60), Vector3.new(0, 0, 200), Color3.fromRGB(150, 128, 104))
floor.Material = Enum.Material.WoodPlanks
-- Outer walls. The front (south, z = 170) has the door at x = 0; the back (north, z = 230) has a door at x = 0 to the walkway.
wall(house, "FrontWall", true, 170, -45, 45, { 0 })
wall(house, "BackWall", true, 230, -45, 45, { 0 })
wall(house, "WestWall", false, -45, 170, 230, {})
wall(house, "EastWall", false, 45, 170, 230, {})
-- Inner walls: two columns split (x = -15, 15) with doors in each row, one row split (z = 200) with a door in each column.
wall(house, "SplitWest", false, -15, 170, 230, { 185, 215 })
wall(house, "SplitEast", false, 15, 170, 230, { 185, 215 })
wall(house, "RowSplit", true, 200, -45, 45, { -30, 0, 30 })
-- Red trim over the front door, so you can find it from the path.
part(house, "DoorLintel", Vector3.new(10, 1.5, 1.6), Vector3.new(0, GROUND + WALL_HEIGHT - 0.25, 170), RED)
-- Covered walkway from the Bedroom to the tower door.
wall(house, "WalkwayWest", false, -4.5, 230, 244, {})
wall(house, "WalkwayEast", false, 4.5, 230, 244, {})
local walkFloor = part(house, "WalkwayFloor", Vector3.new(9, 0.5, 14), Vector3.new(0, 0, 237), Color3.fromRGB(150, 148, 150))
walkFloor.Material = Enum.Material.Cobblestone

-- Cottage props: blocky furniture, kept clear of the doors and spawn markers.
local PROP_BROWN = Color3.fromRGB(139, 94, 60)
type Prop = { name: string, x: number, z: number, size: Vector3, color: Color3 }
local props: { Prop } = {
	{ name = "Sofa", x = -39, z = 196, size = Vector3.new(6, 2.2, 2.5), color = Color3.fromRGB(60, 100, 150) },
	{ name = "SideTable", x = -21, z = 174, size = Vector3.new(3, 1.6, 3), color = PROP_BROWN },
	{ name = "CoatRack", x = -11, z = 174, size = Vector3.new(1, 5, 1), color = PROP_BROWN },
	{ name = "Plant", x = 11, z = 174, size = Vector3.new(2, 3.5, 2), color = Color3.fromRGB(70, 140, 80) },
	{ name = "Counter", x = 42.5, z = 185, size = Vector3.new(2.5, 3, 10), color = Color3.fromRGB(200, 200, 210) },
	{ name = "KitchenTable", x = 21, z = 195, size = Vector3.new(4, 1.8, 4), color = PROP_BROWN },
	{ name = "Bookshelf", x = -30, z = 229, size = Vector3.new(12, 8, 1.5), color = Color3.fromRGB(110, 70, 45) },
	{ name = "ReadingChair", x = -41, z = 205, size = Vector3.new(3, 2.4, 3), color = Color3.fromRGB(80, 100, 150) },
	{ name = "Bed", x = 9, z = 223, size = Vector3.new(5, 1.6, 8), color = Color3.fromRGB(230, 220, 240) },
	{ name = "Nightstand", x = -9, z = 228, size = Vector3.new(2, 1.8, 2), color = PROP_BROWN },
	{ name = "Crib", x = 39, z = 224, size = Vector3.new(4, 2.6, 6), color = Color3.fromRGB(245, 235, 210) },
	{ name = "ToyBox", x = 20, z = 225, size = Vector3.new(3, 2, 3), color = Color3.fromRGB(240, 180, 60) },
	{ name = "SeaChest", x = -39, z = 175, size = Vector3.new(4, 2, 2.5), color = Color3.fromRGB(110, 70, 45) },
	{ name = "Barrel", x = 41, z = 174, size = Vector3.new(2.5, 3, 2.5), color = PROP_BROWN },
}
for _, def in props do
	part(house, def.name, def.size, Vector3.new(def.x, GROUND + def.size.Y / 2, def.z), def.color)
end

-- The Lighthouse ---------------------------------------------------------------------------------------------------------
local tower: any = Instance.new("Folder")
tower.Name = "Lighthouse"
tower.Parent = house
created += 1
local TX, TZ = 0, 262
cylinder(tower, "LampRoomFloor", 38, 0.5, TX, 0, TZ, Color3.fromRGB(110, 110, 118), Enum.Material.Slate)
-- Wall ring (18 blocks; segments 8 and 9 face the cottage and are left out as the door).
ring(tower, "LampRoomWall", TX, TZ, 18, 18, WALL_HEIGHT, 1.2, WHITE, { 8, 9 })
-- A red band along the top of the wall.
ring(tower, "WallBand", TX, TZ, 18, 18, 1.6, 1.6, RED, { 8, 9 }, GROUND + WALL_HEIGHT - 1.2)
-- The column: red and white stripes, 6 x 11 studs up to y = 66.
for i = 0, 5 do
	cylinder(tower, `Column_{i}`, 16 - i * 0.8, 11, TX, GROUND + 5.5 + i * 11, TZ, if i % 2 == 0 then RED else WHITE, Enum.Material.Concrete)
end
cylinder(tower, "Gallery", 22, 1, TX, GROUND + 66.5, TZ, Color3.fromRGB(60, 60, 66), Enum.Material.Metal)
ring(tower, "GalleryRail", TX, TZ, 10.5, 12, 3, 0.4, Color3.fromRGB(60, 60, 66), {}, GROUND + 67, true)
local lantern = cylinder(tower, "Lantern", 9, 7, TX, GROUND + 71, TZ, LAMP_GLOW, Enum.Material.Neon)
lantern.Transparency = 0.15
lantern.CanCollide = false
light(lantern, 120, 3, LAMP_GLOW)
cylinder(tower, "LanternRoof", 12, 1.5, TX, GROUND + 75.5, TZ, RED, Enum.Material.Metal)
cylinder(tower, "LanternTip", 2, 3, TX, GROUND + 77.5, TZ, Color3.fromRGB(60, 60, 66), Enum.Material.Metal)
-- Two static light beams across the sea (the real thing would spin; no scripts in the map).
for _, dir in { 1, -1 } do
	local beam = part(tower, `Beam_{dir}`, Vector3.new(3, 3, 90), Vector3.new(TX, GROUND + 71, TZ + dir * 53), LAMP_GLOW)
	beam.Material = Enum.Material.Neon
	beam.Transparency = 0.7
	beam.CanCollide = false
	beam.CanQuery = false
	beam.CanTouch = false
end
-- Lamp Room props: crates and barrels against the wall and column.
for i, def in { { -13, 262 }, { 13, 262 }, { 0, 276 }, { 9, 270 } } do
	local crate = part(tower, `Crate_{i}`, Vector3.new(3, 3, 3), Vector3.new(TX + def[1] * 0.78, GROUND + 1.5, def[2]), Color3.fromRGB(160, 120, 70))
	crate.Material = Enum.Material.Wood
end
-- Door lintel.
part(tower, "TowerDoorLintel", Vector3.new(11, 1.5, 1.8), Vector3.new(0, GROUND + WALL_HEIGHT - 0.25, 244), RED)

-- Spawn markers -------------------------------------------------------------------------------------------------------
local creatureSpawns = fresh("Spawns", "Creature")
local relicSpawns = fresh("Spawns", "Relic")
local patrolSpawns = fresh("Spawns", "Lamplighter")
local glitchSpawns = fresh("Spawns", "Glitch")
local rooms: { { name: string, x: number, z: number } } = {
	{ name = "Parlor", x = -30, z = 185 },
	{ name = "Hall", x = 0, z = 185 },
	{ name = "Kitchen", x = 30, z = 185 },
	{ name = "Library", x = -30, z = 215 },
	{ name = "Bedroom", x = 0, z = 215 },
	{ name = "Nursery", x = 30, z = 215 },
}
local CREATURE_OFFSETS = { Vector2.new(-6, -5), Vector2.new(6, 5) }
local RELIC_OFFSETS = { Vector2.new(-8, 6), Vector2.new(8, -6), Vector2.new(0, 0) }
local function marker(folder: any, name: string, x: number, z: number, color: Color3, room: string)
	local m = part(folder, name, Vector3.new(2, 0.2, 2), Vector3.new(x, GROUND + 0.1, z), color)
	m:SetAttribute("Room", room)
	m.Transparency = 0.6
	m.CanCollide = false
	m.CanQuery = false
end
for _, room in rooms do
	for i, o in CREATURE_OFFSETS do
		marker(creatureSpawns, `{room.name}_C{i}`, room.x + o.X, room.z + o.Y, Color3.fromRGB(179, 71, 240), room.name)
	end
	for i, o in RELIC_OFFSETS do
		marker(relicSpawns, `{room.name}_R{i}`, room.x + o.X, room.z + o.Y, Color3.fromRGB(150, 110, 70), room.name)
	end
end
-- The Lamp Room: markers on the floor ring at radius 13 (angle from +Z toward +X; the door faces 180 degrees).
local function ringPoint(deg: number): (number, number)
	local t = math.rad(deg)
	return TX + 13 * math.sin(t), TZ + 13 * math.cos(t)
end
for i, deg in { 40, 320 } do
	local x, z = ringPoint(deg)
	marker(creatureSpawns, `LampRoom_C{i}`, x, z, Color3.fromRGB(179, 71, 240), "LampRoom")
end
for i, deg in { 0, 90, 270 } do
	local x, z = ringPoint(deg)
	marker(relicSpawns, `LampRoom_R{i}`, x, z, Color3.fromRGB(150, 110, 70), "LampRoom")
end

for i, room in rooms do
	marker(patrolSpawns, `Patrol_{i}`, room.x, room.z, Color3.fromRGB(255, 80, 80), room.name)
end
for i, deg in { 270, 0, 90 } do
	local x, z = ringPoint(deg)
	marker(patrolSpawns, `Patrol_{6 + i}`, x, z, Color3.fromRGB(255, 80, 80), "LampRoom")
end

-- GL1TCH event pieces (Batch 8): the Kitten's marker, the portal and the front-door barrier.
local kittenMarker = part(glitchSpawns, "KittenSpot", Vector3.new(2, 0.2, 2), Vector3.new(30, GROUND + 0.1, 215), Color3.fromRGB(20, 20, 31))
kittenMarker.Transparency = 0.6
kittenMarker.CanCollide = false
kittenMarker.CanQuery = false
local portal = part(house, "Portal", Vector3.new(0.3, 12, 12), Vector3.new(-30, GROUND + 0.25, 215), Color3.fromRGB(60, 255, 208))
portal.Shape = Enum.PartType.Cylinder
portal.CFrame = CFrame.new(-30, GROUND + 0.25, 215) * CFrame.Angles(0, 0, math.pi / 2)
portal.Transparency = 1
portal.CanCollide = false
portal.CanQuery = false
portal.CanTouch = false
portal.Material = Enum.Material.Neon
local blocker = part(house, "ExitBlocker", Vector3.new(DOOR_WIDTH, WALL_HEIGHT, 1.5), Vector3.new(0, GROUND + WALL_HEIGHT / 2, 170), Color3.fromRGB(255, 80, 80))
blocker.Transparency = 1
blocker.CanCollide = false
blocker.CanQuery = false
blocker.Material = Enum.Material.Neon

-- Everyone spawns in the yard: turn off any other spawn (like the default one at the origin).
local switchedOff = 0
for _, child in Workspace:GetDescendants() do
	if child:IsA("SpawnLocation") and child ~= spawn then
		(child :: any).Enabled = false
		switchedOff += 1
	end
end

print(`[80_house] lighthouse island built: {created} instances; {switchedOff} other spawn(s) switched off. Save the place.`)
return `80_house: {created} instances`
