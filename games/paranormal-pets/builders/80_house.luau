--!strict
-- 80_house: EDIT-TIME BUILDER for Paranormal Pets (Batch 4, rebuilt as the Lighthouse Island map). Run in Studio EDIT mode after
-- 10_pets_layout, then save. All parts are blocky Roblox parts (no scripts, no waits, about 600 instances).
--   * Workspace.Map.Yard: the island (grass, sand ring, sea, rocks, an invisible edge wall), a stone path with lamp posts,
--     a pier, the player SpawnLocation, and the Van (a beached supply boat) with its green BankZone disc. The server banks
--     things carried into the disc; its radius is Config/Expedition.BankZoneRadius, the disc is 10 studs radius to match.
--   * Workspace.Map.House: the whole map is ONE tall Lighthouse: 5 floors joined by zigzag ramps, each with a pillar, a back wall
--     with doors, two closets to hide in, crates for cover and a lamp; a lantern and light beams on top. The front door faces the yard.
--   * Map.House.Portal (a see-through disc on the ground floor's back room, hidden until the GL1TCH event) and Map.House.ExitBlocker
--     (an invisible barrier across the front door that turns solid during the event). Spawns.Glitch: the Kitten's spot on floor 3.
--   * Workspace.Spawns.Creature / Relic: markers with a Tier attribute (the floor, 1..5): 2 creature and 3 relic markers per floor. The
--     best loot spawns on the top floors (Pets/TierRules).
--   * Workspace.Spawns.Lamplighter: Patrol_01 .. Patrol_10, two per floor, walked in order from the ground floor up.
-- Layout (studs): island centered x 0, z 170, radius 130. Yard z 70..180; Lighthouse tower centered x 0, z 215, radius 36, 5 floors of 16 studs.
-- Idempotent: it empties Map.Yard, Map.House and the spawn folders (builder-owned) and rebuilds them.
-- It also switches OFF any other SpawnLocation in Workspace so everyone spawns in the yard.
local Workspace = game:GetService("Workspace")

local GROUND = 0.2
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
local path = part(yard, "Path", Vector3.new(8, 0.5, 109), Vector3.new(0, 0, 124.5), Color3.fromRGB(150, 148, 150))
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

-- The Lighthouse (the whole map) -------------------------------------------------------------------------------------------
-- One tall tower: 5 floors, 16 studs apart, joined by zigzag ramps. Local coordinates (lx, lz) are measured from the tower center.
-- Floor k (k = 0..4) has its floor top at y = GROUND + 16 k. Ramp k climbs from floor k to floor k+1; even ramps run toward +z in the
-- west lane (lx = -14), odd ramps toward -z in the east lane (lx = +14). The slab above each ramp has a hole over it.
-- Each floor has a pillar, a back wall with doors, closets to hide in, crates, and a lamp. Loot markers carry Tier = floor number
-- (best loot on top, Pets/TierRules). The front door is on the south side (z = -36 local).
local house = fresh("Map", "House")
local TX, TZ = 0, 215
local FLOORS = 5
local FLOOR_H = 16
local RADIUS = 36
local RAMP_X = 14
local RAMP_Z0, RAMP_Z1 = -22, 10
local PROP_BROWN = Color3.fromRGB(139, 94, 60)

local function floorY(k: number): number
	return GROUND + FLOOR_H * k
end

-- A block in local coordinates: size (sx, sy, sz), center (lx, y, lz).
local function box(parent: any, name: string, lx: number, y: number, lz: number, sx: number, sy: number, sz: number, color: Color3): any
	return part(parent, name, Vector3.new(sx, sy, sz), Vector3.new(TX + lx, y, TZ + lz), color)
end

-- A wall in local coordinates from y0 up `h`, along X (at z = fixed) or along Z (at x = fixed), with door gaps at `gaps`.
local function lwall(parent: any, name: string, alongX: boolean, fixed: number, a: number, b: number, gaps: { number }, y0: number, h: number, color: Color3)
	local cursor = a
	local list: { number } = table.clone(gaps)
	table.sort(list)
	local cuts: { { number } } = {}
	for _, g in list do
		table.insert(cuts, { cursor, g - DOOR_WIDTH / 2 })
		cursor = g + DOOR_WIDTH / 2
	end
	table.insert(cuts, { cursor, b })
	for i, c in cuts do
		local length = c[2] - c[1]
		if length > 0.01 then
			local mid = (c[1] + c[2]) / 2
			if alongX then
				box(parent, `{name}_{i}`, mid, y0 + h / 2, fixed, length, h, WALL_THICK, color)
			else
				box(parent, `{name}_{i}`, fixed, y0 + h / 2, mid, WALL_THICK, h, length, color)
			end
		end
	end
end

-- A floor slab (2 studs thick, top at y) made of strips, with an optional rectangular hole (hx0, hx1, hz0, hz1) for a ramp.
local function slab(parent: any, name: string, y: number, hole: { number }?, color: Color3)
	local STRIP = 3
	local rows = math.floor(2 * RADIUS / STRIP)
	for r = 0, rows - 1 do
		local z0 = -RADIUS + r * STRIP
		local z1 = z0 + STRIP
		local nearEdge = math.min(math.abs(z0), math.abs(z1))
		if z0 < 0 and z1 > 0 then
			nearEdge = 0
		end
		local half = math.sqrt(math.max(0, 35.5 * 35.5 - nearEdge * nearEdge))
		if half > 1 then
			local zc = (z0 + z1) / 2
			local pieces: { { number } } = { { -half, half } }
			if hole and z1 > hole[3] and z0 < hole[4] then
				pieces = { { -half, math.min(half, hole[1]) }, { math.max(-half, hole[2]), half } }
			end
			for i, piece in pieces do
				local len = piece[2] - piece[1]
				if len > 0.05 then
					local p = box(parent, `{name}_{r}_{i}`, (piece[1] + piece[2]) / 2, y - 1, zc, len, 2, STRIP, color)
					p.Material = Enum.Material.WoodPlanks
				end
			end
		end
	end
end

local tower: any = Instance.new("Folder")
tower.Name = "Lighthouse"
tower.Parent = house
created += 1

local floorColor = Color3.fromRGB(150, 128, 104)
local stoneColor = Color3.fromRGB(110, 110, 118)
cylinder(tower, "Foundation", 74, 0.5, TX, 0, TZ, stoneColor, Enum.Material.Slate)

for k = 0, FLOORS - 1 do
	local y = floorY(k)
	local wallColor = if k % 2 == 0 then WHITE else RED
	-- The outer wall of this floor (from the slab bottom up to the next slab). Ground floor: a front door facing the yard.
	local skip: { number } = if k == 0 then { 13, 14 } else {}
	ring(tower, `Wall{k}`, TX, TZ, RADIUS, 28, if k == 0 then FLOOR_H - 2 else FLOOR_H, 2, wallColor, skip, if k == 0 then GROUND else y - 2)
	-- The slab this floor stands on (not for the ground floor), with the hole for the ramp that arrives here.
	if k > 0 then
		local cx = if (k - 1) % 2 == 0 then -RAMP_X else RAMP_X
		local hole = if (k - 1) % 2 == 0 then { cx - 4.7, cx + 4.7, RAMP_Z0, RAMP_Z1 - 0.3 } else { cx - 4.7, cx + 4.7, RAMP_Z0 + 0.3, RAMP_Z1 }
		slab(tower, `Slab{k}`, y, hole, floorColor)
	end
	-- Inner walls: a back wall with 3 doors, a front corridor wall on upper floors, a central pillar.
	local top = y + 14
	lwall(tower, `Back{k}`, true, 18, -30, 30, { -20, 0, 20 }, y, 14, Color3.fromRGB(226, 222, 212))
	if k > 0 then
		lwall(tower, `Front{k}`, true, -27, -22, 22, { -14, 14 }, y, 14, Color3.fromRGB(226, 222, 212))
	end
	local pillar = box(tower, `Pillar{k}`, 0, y + 7, -3, 10, 14, 10, Color3.fromRGB(190, 70, 64))
	pillar.Material = Enum.Material.Concrete
	-- Closets (3 walls each, open to the south) to hide in, in the back room.
	for _, cx in { -11, 11 } do
		local name = `Closet{k}_{cx}`
		box(tower, `{name}_Back`, cx, y + 4, 28, 6.4, 8, 1, PROP_BROWN)
		box(tower, `{name}_W`, cx - 3, y + 4, 25, 1, 8, 6, PROP_BROWN)
		box(tower, `{name}_E`, cx + 3, y + 4, 25, 1, 8, 6, PROP_BROWN)
		box(tower, `{name}_Roof`, cx, y + 8.2, 25, 7, 0.4, 6.4, Color3.fromRGB(110, 70, 45))
	end
	-- Cover: crates and barrels to break the Lamplighter's line of sight.
	local covers = { { -26, -6 }, { 26, -6 }, { -26, 8 }, { 26, 8 }, { -6, 13 }, { 6, 13 }, { 0, -18 } }
	for i, c in covers do
		if k > 0 or i ~= 7 then
			local crate = box(tower, `Crate{k}_{i}`, c[1], y + 1.6, c[2], 3.2, 3.2, 3.2, Color3.fromRGB(160, 120, 70))
			crate.Material = Enum.Material.Wood
		end
	end
	-- A hanging lamp in the middle of the floor.
	local lamp = part(tower, `Lamp{k}`, Vector3.new(2, 2, 2), Vector3.new(TX, top - 1.5, TZ + 12), LAMP_GLOW)
	lamp.Material = Enum.Material.Neon
	lamp.CanCollide = false
	light(lamp, 60, 1.5, LAMP_GLOW)
end

-- Roof slab, gallery and lantern.
local roofY = floorY(FLOORS)
cylinder(tower, "RoofSlab", 74, 2, TX, roofY - 1, TZ, floorColor, Enum.Material.WoodPlanks)
cylinder(tower, "Gallery", 78, 1, TX, roofY + 0.5, TZ, Color3.fromRGB(60, 60, 66), Enum.Material.Metal)
ring(tower, "GalleryRail", TX, TZ, 38, 28, 3, 0.4, Color3.fromRGB(60, 60, 66), {}, roofY + 1, true)
cylinder(tower, "Dome", 56, 6, TX, roofY + 4, TZ, RED, Enum.Material.Metal)
cylinder(tower, "DomeTop", 36, 6, TX, roofY + 10, TZ, WHITE, Enum.Material.Metal)
local lantern = cylinder(tower, "Lantern", 22, 12, TX, roofY + 19, TZ, LAMP_GLOW, Enum.Material.Neon)
lantern.Transparency = 0.15
lantern.CanCollide = false
light(lantern, 150, 3, LAMP_GLOW)
cylinder(tower, "LanternRoof", 28, 2, TX, roofY + 26, TZ, RED, Enum.Material.Metal)
cylinder(tower, "LanternCap", 10, 4, TX, roofY + 29, TZ, Color3.fromRGB(60, 60, 66), Enum.Material.Metal)
for _, dir in { 1, -1 } do
	local beam = part(tower, `Beam_{dir}`, Vector3.new(4, 4, 120), Vector3.new(TX, roofY + 19, TZ + dir * 80), LAMP_GLOW)
	beam.Material = Enum.Material.Neon
	beam.Transparency = 0.7
	beam.CanCollide = false
	beam.CanQuery = false
	beam.CanTouch = false
end

-- The ramps, one per floor pair (zigzag).
local RISE = FLOOR_H
local RUN = RAMP_Z1 - RAMP_Z0
local ANGLE = math.atan2(RISE, RUN)
local LENGTH = math.sqrt(RISE * RISE + RUN * RUN)
for k = 0, FLOORS - 2 do
	local even = k % 2 == 0
	local cx = if even then -RAMP_X else RAMP_X
	local midY = floorY(k) + RISE / 2
	local midZ = (RAMP_Z0 + RAMP_Z1) / 2
	local nx, ny, nz = 0, math.cos(ANGLE), if even then -math.sin(ANGLE) else math.sin(ANGLE)
	local ramp = part(tower, `Ramp{k}`, Vector3.new(8, 1, LENGTH), Vector3.new(TX + cx - nx * 0.5, midY - ny * 0.5, TZ + midZ - nz * 0.5), Color3.fromRGB(176, 140, 96))
	ramp.CFrame = CFrame.new(TX + cx - nx * 0.5, midY - ny * 0.5, TZ + midZ - nz * 0.5) * CFrame.Angles(if even then -ANGLE else ANGLE, 0, 0)
	ramp.Material = Enum.Material.WoodPlanks
	-- Handrails along both sides.
	for _, side in { -4.4, 4.4 } do
		local rail = part(tower, `Rail{k}_{side}`, Vector3.new(0.4, 1.2, LENGTH), Vector3.new(TX + cx + side, midY + 0.9, TZ + midZ), Color3.fromRGB(100, 70, 45))
		rail.CFrame = CFrame.new(TX + cx + side, midY + 0.9, TZ + midZ) * CFrame.Angles(if even then -ANGLE else ANGLE, 0, 0)
		rail.CanCollide = false
	end
end

-- Door lintel and a red band, so the front door is easy to find from the path.
part(tower, "DoorLintel", Vector3.new(16, 1.5, 2.2), Vector3.new(TX, GROUND + FLOOR_H - 3, TZ - RADIUS), RED)

-- Spawn markers -------------------------------------------------------------------------------------------------------
local creatureSpawns = fresh("Spawns", "Creature")
local relicSpawns = fresh("Spawns", "Relic")
local patrolSpawns = fresh("Spawns", "Lamplighter")
local glitchSpawns = fresh("Spawns", "Glitch")
local function marker(folder: any, name: string, lx: number, lz: number, y: number, color: Color3, tier: number)
	local m = part(folder, name, Vector3.new(2, 0.2, 2), Vector3.new(TX + lx, y + 0.1, TZ + lz), color)
	m:SetAttribute("Room", `Floor {tier}`)
	m:SetAttribute("Tier", tier)
	m.Transparency = 0.6
	m.CanCollide = false
	m.CanQuery = false
end
for k = 0, FLOORS - 1 do
	local y = floorY(k)
	local tier = k + 1
	-- creatures hide in the closets; relics sit in the back room and the corners
	marker(creatureSpawns, `F{tier}_C1`, -11, 25, y, Color3.fromRGB(179, 71, 240), tier)
	marker(creatureSpawns, `F{tier}_C2`, 11, 25, y, Color3.fromRGB(179, 71, 240), tier)
	marker(relicSpawns, `F{tier}_R1`, -20, 22, y, Color3.fromRGB(150, 110, 70), tier)
	marker(relicSpawns, `F{tier}_R2`, 20, 22, y, Color3.fromRGB(150, 110, 70), tier)
	marker(relicSpawns, `F{tier}_R3`, 0, 29, y, Color3.fromRGB(150, 110, 70), tier)
	-- the Lamplighter walks the landing and the back room of every floor, bottom to top
	marker(patrolSpawns, `Patrol_{string.format("%02d", k * 2 + 1)}`, 0, 12, y, Color3.fromRGB(255, 80, 80), tier)
	marker(patrolSpawns, `Patrol_{string.format("%02d", k * 2 + 2)}`, 0, 26, y, Color3.fromRGB(255, 80, 80), tier)
end

-- GL1TCH event pieces: the Kitten on floor 3, the portal on the ground floor's back room, the front-door barrier.
local kittenMarker = part(glitchSpawns, "KittenSpot", Vector3.new(2, 0.2, 2), Vector3.new(TX - 18, floorY(2) + 0.1, TZ + 29), Color3.fromRGB(20, 20, 31))
kittenMarker.Transparency = 0.6
kittenMarker.CanCollide = false
kittenMarker.CanQuery = false
local portal = part(house, "Portal", Vector3.new(0.3, 12, 12), Vector3.new(TX, GROUND + 0.25, TZ + 27), Color3.fromRGB(60, 255, 208))
portal.Shape = Enum.PartType.Cylinder
portal.CFrame = CFrame.new(TX, GROUND + 0.25, TZ + 27) * CFrame.Angles(0, 0, math.pi / 2)
portal.Transparency = 1
portal.CanCollide = false
portal.CanQuery = false
portal.CanTouch = false
portal.Material = Enum.Material.Neon
local blocker = part(house, "ExitBlocker", Vector3.new(16, FLOOR_H - 2, 1.5), Vector3.new(TX, GROUND + (FLOOR_H - 2) / 2, TZ - RADIUS), Color3.fromRGB(255, 80, 80))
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

print(`[80_house] lighthouse tower built: {created} instances; {switchedOff} other spawn(s) switched off. Save the place.`)
return `80_house: {created} instances`
