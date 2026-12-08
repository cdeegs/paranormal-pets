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
-- Layout (studs): island centered x 0, z 170, radius 130. Open water; a stilt platform (radius 46) at x 0, z 215 with the Lighthouse (radius 36, 5 floors of 18 studs, roofs and spire above); a pier from z 78 to the platform; the boat at x 12, z 100.
-- Idempotent: it empties Map.Yard, Map.House and the spawn folders (builder-owned) and rebuilds them.
-- It also switches OFF any other SpawnLocation in Workspace so everyone spawns in the yard.
local Workspace = game:GetService("Workspace")

local GROUND = 14.2 -- the Lighthouse deck: 14 studs above the boat deck (y = 0.2), so you climb the staircase from the sea
local DECK_Y = GROUND - 0.2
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
local LAMP_GLOW = Color3.fromRGB(214, 160, 84)
local CENTER_X, CENTER_Z = 0, 170

-- Yard (open water, a platform on stilts, a staircase from the sea, a dock and the boat) -------------------------------------
local yard = fresh("Map", "Yard")
local SEA_Y = -2.5 -- water surface
local sea = part(yard, "Sea", Vector3.new(1000, 1, 1000), Vector3.new(0, SEA_Y - 0.5, CENTER_Z), Color3.fromRGB(34, 96, 146))
sea.Transparency = 0.3
part(yard, "SeaFloor", Vector3.new(1000, 1, 1000), Vector3.new(0, -42, CENTER_Z), Color3.fromRGB(14, 20, 30))
-- An invisible wall around the sea so the boat and dogs stay in the level.
ring(yard, "EdgeWall", CENTER_X, CENTER_Z, 150, 32, 60, 2, Color3.new(1, 1, 1), {}, SEA_Y - 5)
for _, w in yard:GetChildren() do
	if string.sub(w.Name, 1, 8) == "EdgeWall" then
		invisible(w)
	end
end
-- Sea stacks: rocks standing in the water around the edge.
for i = 0, 17 do
	local theta = (i + 0.5) * 2 * math.pi / 18
	local r = 112 + (i % 4) * 9
	local w = 8 + (i % 3) * 4
	local h = 10 + (i % 5) * 5
	local rx, rz = CENTER_X + r * math.sin(theta), CENTER_Z + r * math.cos(theta)
	local rock = part(yard, `SeaStack_{i}`, Vector3.new(w, h, w * 0.8), Vector3.new(rx, SEA_Y + h / 2 - 3, rz), if i % 2 == 0 then STONE else DARK_STONE)
	rock.CFrame = CFrame.new(rx, SEA_Y + h / 2 - 3, rz) * CFrame.Angles(0, theta + i, 0)
	rock.Material = Enum.Material.Slate
end

-- The platform the Lighthouse stands on, held up by red steel stilts with cross bracing (like a screwpile lighthouse).
local PLATFORM_R = 46
local TOWER_X, TOWER_Z = 0, 215
cylinder(yard, "Platform", PLATFORM_R * 2, 0.4, TOWER_X, DECK_Y, TOWER_Z, Color3.fromRGB(110, 78, 52), Enum.Material.WoodPlanks) -- top at y = GROUND
ring(yard, "PlatformRail", TOWER_X, TOWER_Z, PLATFORM_R - 0.6, 36, 3, 0.4, WHITE, { 17, 18 }, GROUND, false) -- white rail; the staircase joins on the south side
local STEEL = Color3.fromRGB(170, 48, 44)
local BOTTOM = -40
local stiltTops: { Vector3 } = {}
local stiltBottoms: { Vector3 } = {}
for i = 0, 11 do
	local theta = (i + 0.5) * 2 * math.pi / 12
	local sx, sz = TOWER_X + 42 * math.sin(theta), TOWER_Z + 42 * math.cos(theta)
	local post = cylinder(yard, `Stilt_{i}`, 2.8, DECK_Y - BOTTOM, sx, (DECK_Y + BOTTOM) / 2, sz, STEEL, Enum.Material.Metal)
	post.CanCollide = false
	table.insert(stiltTops, Vector3.new(sx, DECK_Y - 3, sz))
	table.insert(stiltBottoms, Vector3.new(sx, -9, sz))
end
for i = 0, 5 do
	local theta = i * math.pi / 3
	local sx, sz = TOWER_X + 22 * math.sin(theta), TOWER_Z + 22 * math.cos(theta)
	local post = cylinder(yard, `InnerStilt_{i}`, 2.8, DECK_Y - BOTTOM, sx, (DECK_Y + BOTTOM) / 2, sz, STEEL, Enum.Material.Metal)
	post.CanCollide = false
end
-- Cross braces (an X between each pair of neighbouring outer stilts) and two ring beams.
local function brace(name: string, a: Vector3, b: Vector3)
	local length = (b - a).Magnitude
	local mid = (a + b) / 2
	local br = part(yard, name, Vector3.new(0.9, 0.9, length), mid, STEEL)
	br.CFrame = CFrame.new(mid, b)
	br.CanCollide = false
end
for i = 1, 12 do
	local j = if i == 12 then 1 else i + 1
	brace(`BraceA_{i}`, stiltBottoms[i], stiltTops[j])
	brace(`BraceB_{i}`, stiltBottoms[j], stiltTops[i])
	brace(`BeamLow_{i}`, stiltBottoms[i], stiltBottoms[j])
	brace(`BeamHigh_{i}`, stiltTops[i], stiltTops[j])
end

-- The staircase from the sea up to the deck (south side), a landing dock at the bottom, and invisible walls on its sides.
local STAIR_Z0, STAIR_Z1 = 138, TOWER_Z - PLATFORM_R + 1 -- 138 .. 170
local STEPS = 16
local rise = (GROUND - 0.2) / STEPS
local run = (STAIR_Z1 - STAIR_Z0) / STEPS
-- The steps are for looks only (no collision): a dog's collision box can't climb a 0.9 stud rise, so an invisible smooth ramp along the
-- step edges carries you up.
for i = 1, STEPS do
	local top = 0.2 + rise * i
	local h = top + 1
	local step = part(yard, `Step_{i}`, Vector3.new(12, h, run + 0.05), Vector3.new(0, top - h / 2, STAIR_Z0 + run * (i - 0.5)), Color3.fromRGB(235, 232, 225))
	step.Material = Enum.Material.Concrete
	step.CanCollide = false
	if i % 2 == 0 then
		step.Color = Color3.fromRGB(215, 212, 205)
	end
end
local stairAngle = math.atan2(GROUND - 0.2, STAIR_Z1 - STAIR_Z0)
local stairLength = math.sqrt((GROUND - 0.2) ^ 2 + (STAIR_Z1 - STAIR_Z0) ^ 2)
do
	local midY = (GROUND + 0.2) / 2
	local midZ = (STAIR_Z0 + STAIR_Z1) / 2
	local nY, nZ = math.cos(stairAngle), -math.sin(stairAngle)
	local walkRamp = part(yard, "StairRamp", Vector3.new(12, 1, stairLength + 1), Vector3.new(0, midY - nY * 0.5, midZ - nZ * 0.5), Color3.fromRGB(235, 232, 225))
	walkRamp.CFrame = CFrame.new(0, midY - nY * 0.5, midZ - nZ * 0.5) * CFrame.Angles(-stairAngle, 0, 0)
	invisible(walkRamp)
end
for _, side in { -6.3, 6.3 } do
	local midY = (GROUND + 0.2) / 2 + 2
	local rail = part(yard, `StairRail_{side}`, Vector3.new(0.5, 0.6, stairLength), Vector3.new(side, midY, (STAIR_Z0 + STAIR_Z1) / 2), WHITE)
	rail.CFrame = CFrame.new(side, midY, (STAIR_Z0 + STAIR_Z1) / 2) * CFrame.Angles(-stairAngle, 0, 0)
	rail.CanCollide = false
	local wallPart = part(yard, `StairWall_{side}`, Vector3.new(0.6, 30, STAIR_Z1 - STAIR_Z0), Vector3.new(side * 1.03, 12, (STAIR_Z0 + STAIR_Z1) / 2), Color3.new(1, 1, 1))
	invisible(wallPart)
end
local DOCK_Z = 130
part(yard, "Dock", Vector3.new(14, 0.4, 16), Vector3.new(0, 0, DOCK_Z), Color3.fromRGB(150, 110, 70)).Material = Enum.Material.WoodPlanks -- top at y = 0.2
-- Invisible rails on the dock's west side and south end (the east side is open to the boat).
local dockWest = part(yard, "DockWallWest", Vector3.new(0.6, 14, 16), Vector3.new(-7.3, 7, DOCK_Z), Color3.new(1, 1, 1))
invisible(dockWest)
local dockSouth = part(yard, "DockWallSouth", Vector3.new(14, 14, 0.6), Vector3.new(0, 7, DOCK_Z - 8.3), Color3.new(1, 1, 1))
invisible(dockSouth)
for _, dx in { -6, 6 } do
	for _, dz in { -7, 7 } do
		local pile = cylinder(yard, `DockPile_{dx}_{dz}`, 1.6, 40, dx, -18, DOCK_Z + dz, Color3.fromRGB(70, 50, 34), Enum.Material.Wood)
		pile.CanCollide = false
	end
end
for i = 0, 4 do
	local z = 140 + i * 6.4
	for _, side in { -7.2, 7.2 } do
		local pole = part(yard, `LampPole_{i}_{side}`, Vector3.new(0.5, 5, 0.5), Vector3.new(side, 0.2 + rise * (z - 138) / run + 2.5, z), Color3.fromRGB(40, 40, 46))
		pole.CanCollide = false
		local bulb = part(yard, `LampBulb_{i}_{side}`, Vector3.new(1.4, 1.4, 1.4), Vector3.new(side, 0.2 + rise * (z - 138) / run + 5.4, z), LAMP_GLOW)
		bulb.Material = Enum.Material.Neon
		bulb.CanCollide = false
		if i % 2 == 0 then
			light(bulb, 22, 1.2, LAMP_GLOW)
		end
	end
end

-- The spawn point is on the dock; BoatService puts every dog aboard the boat when it spawns.
local spawn: any = Instance.new("SpawnLocation")
spawn.Name = "YardSpawn"
spawn.Size = Vector3.new(6, 0.4, 6)
spawn.Position = Vector3.new(0, 0.2, DOCK_Z)
spawn.Anchored = true
spawn.Neutral = true
spawn.Duration = 0
spawn.Transparency = 0.6
spawn.Color = Color3.fromRGB(255, 216, 74)
spawn.Parent = yard
created += 1

-- The boat ("Van" is the name the server looks for): a drivable bank. You start aboard. Sit at the helm (G), drive with W A S D; carry loot onto the deck
-- and it banks. Its BankZone moves with it. BoatService drives it; everything is welded to the Hull and nothing is anchored.
local BOAT_X, BOAT_Z = 14, 132
local boat: any = Instance.new("Model")
boat.Name = "Van"
boat.Parent = yard
created += 1
local HULL_COLOR = Color3.fromRGB(46, 92, 150)
local function boatPart(name: string, size: Vector3, x: number, y: number, z: number, color: Color3, collide: boolean?): any
	local bp = part(boat, name, size, Vector3.new(BOAT_X + x, y, BOAT_Z - z), color) -- bow (negative z in the numbers below) points to +Z, toward the Lighthouse
	bp.Anchored = false
	if collide == false then
		bp.CanCollide = false
		bp.CanQuery = false -- the camera can see through it (the wheelhouse must not block the view while you drive)
	end
	return bp
end
local hull = boatPart("Hull", Vector3.new(12, 2.7, 26), 0, -1.15, 0, HULL_COLOR)
local bow = boatPart("Bow", Vector3.new(8.5, 2.7, 8.5), 0, -1.15, -13, HULL_COLOR)
bow.Orientation = Vector3.new(0, 45, 0)
local bowDeck = boatPart("BowDeck", Vector3.new(8.5, 0.1, 8.5), 0, 0.15, -13, Color3.fromRGB(150, 110, 70))
bowDeck.Orientation = Vector3.new(0, 45, 0)
boatPart("Stripe", Vector3.new(12.2, 0.8, 26.2), 0, -0.4, 0, WHITE, false)
local deckBoards = boatPart("Deck", Vector3.new(11, 0.2, 25), 0, 0.1, 0, Color3.fromRGB(150, 110, 70))
deckBoards.Material = Enum.Material.WoodPlanks
-- Solid rails on the sides and the stern (the pier side has a gap midships so dogs can hop on).
for _, side in { -5.7, 5.7 } do
	boatPart(`RailA_{side}`, Vector3.new(0.5, 1.6, 9), side, 1.0, 8, WHITE)
	boatPart(`RailB_{side}`, Vector3.new(0.5, 1.6, 9), side, 1.0, -8, WHITE)
end
boatPart("RailStern", Vector3.new(12, 1.6, 0.5), 0, 1.0, 12.7, WHITE, false)
boatPart("Cabin", Vector3.new(8, 6, 5), 0, 3.2, 9.5, WHITE, false)
boatPart("CabinRoof", Vector3.new(9.6, 0.8, 6.6), 0, 6.5, 9.5, RED, false)
boatPart("CabinWindow", Vector3.new(5, 2, 0.3), 0, 4, 6.9, Color3.fromRGB(255, 205, 110), false).Material = Enum.Material.Neon
boatPart("Mast", Vector3.new(0.5, 9, 0.5), 0, 9.5, -2, Color3.fromRGB(100, 70, 45), false)
local lampBoat = boatPart("BoatLamp", Vector3.new(1.4, 1.4, 1.4), 0, 14, -2, LAMP_GLOW, false)
lampBoat.Material = Enum.Material.Neon
light(lampBoat, 30, 1.2, LAMP_GLOW)
-- The helm: a seat in front of the cabin and a wheel with the "Drive" prompt.
local seat: any = Instance.new("VehicleSeat")
seat.Name = "HelmSeat"
seat.Size = Vector3.new(3, 0.6, 3)
seat.Position = Vector3.new(BOAT_X, 0.6, BOAT_Z - 4)
seat.Anchored = false
seat.Disabled = true -- BoatService seats you when you use the prompt (no accidental sitting)
seat.Transparency = 0.4
seat.Color = Color3.fromRGB(70, 50, 34)
seat.Parent = boat
created += 1
local wheel = boatPart("Wheel", Vector3.new(0.4, 2.2, 2.2), 0, 2.4, 6.2, Color3.fromRGB(110, 70, 40), false)
wheel.Shape = Enum.PartType.Cylinder
wheel.Orientation = Vector3.new(0, 90, 0)
local prompt: any = Instance.new("ProximityPrompt")
prompt.Name = "DrivePrompt"
prompt.ActionText = "Drive the boat"
prompt.ObjectText = "Hold G"
prompt.KeyboardKeyCode = Enum.KeyCode.G
prompt.HoldDuration = 0.3
prompt.MaxActivationDistance = 14
prompt.RequiresLineOfSight = false
prompt.Parent = wheel
created += 1
for _, d in boat:GetChildren() do
	if d:IsA("BasePart") and d ~= hull then
		local weld: any = Instance.new("WeldConstraint")
		weld.Name = "Weld"
		weld.Part0 = hull
		weld.Part1 = d
		weld.Parent = hull
		created += 1
	end
end
boat.PrimaryPart = hull
local zone = boatPart("BankZone", Vector3.new(0.3, 12, 12), 0, 0.35, -2, Color3.fromRGB(91, 203, 91), false)
zone.Shape = Enum.PartType.Cylinder
zone.CFrame = CFrame.new(BOAT_X, 0.35, BOAT_Z + 2) * CFrame.Angles(0, 0, math.pi / 2) -- a Cylinder's axis is X: stand it on end, lying flat
zone.Transparency = 0.6
zone.CanQuery = false
zone.CanTouch = false
zone.Material = Enum.Material.Neon
do
	local weld: any = Instance.new("WeldConstraint")
	weld.Name = "ZoneWeld"
	weld.Part0 = hull
	weld.Part1 = zone
	weld.Parent = hull
	created += 1
end
boat:SetAttribute("BerthX", BOAT_X)
boat:SetAttribute("BerthZ", BOAT_Z)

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
-- One tall tower: 5 floors, 18 studs apart, joined by zigzag ramps. Local coordinates (lx, lz) are measured from the tower center.
-- Floor k (k = 0..4) has its floor top at y = GROUND + 18 k. Ramp k climbs from floor k to floor k+1; even ramps run toward +z in the
-- west lane (lx = -14), odd ramps toward -z in the east lane (lx = +14). The slab above each ramp has a hole over it.
-- Each floor has a pillar, a back wall with doors, closets to hide in, crates, and a lamp. Loot markers carry Tier = floor number
-- (best loot on top, Pets/TierRules). The front door is on the south side (z = -36 local).
local house = fresh("Map", "House")
local TX, TZ = TOWER_X, TOWER_Z
local FLOORS = 5
local FLOOR_H = 18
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
cylinder(tower, "Foundation", 74, 0.5, TX, DECK_Y, TZ, stoneColor, Enum.Material.Slate)

for k = 0, FLOORS - 1 do
	local y = floorY(k)
	local wallColor = WHITE
	-- The outer wall of this floor (from the slab bottom up to the next slab). Ground floor: a front door facing the yard.
	local skip: { number } = if k == 0 then { 13, 14 } else {}
	ring(tower, `Wall{k}`, TX, TZ, RADIUS, 28, if k == 0 then FLOOR_H - 2 else FLOOR_H, 2, wallColor, skip, if k == 0 then GROUND else y - 2)
	-- Roofs: floors 2 and 4 (index 1 and 3) end in a wide red tiered roof like the reference; the others get a thin white trim.
	if k == 1 or k == 3 then
		local roofBase = y + FLOOR_H - 3.4
		ring(tower, `RoofA{k}`, TX, TZ, RADIUS + 5, 32, 1.6, 8, RED, skip, roofBase, true)
		ring(tower, `RoofB{k}`, TX, TZ, RADIUS + 3.4, 32, 1.6, 6, Color3.fromRGB(176, 52, 48), skip, roofBase + 1.6, true)
		ring(tower, `RoofC{k}`, TX, TZ, RADIUS + 2.2, 32, 1.6, 4, RED, skip, roofBase + 3.2, true)
	else
		ring(tower, `Trim{k}`, TX, TZ, RADIUS + 1.6, 28, 1.2, 3, WHITE, skip, y + FLOOR_H - 3.2, true)
	end
	for j = 0, 9 do
		if not (k == 0 and j == 5) then
			local theta = j * math.pi / 5
			local wx, wz = TX + (RADIUS + 1.15) * math.sin(theta), TZ + (RADIUS + 1.15) * math.cos(theta)
			local win = part(tower, `Window{k}_{j}`, Vector3.new(4.4, 6, 0.5), Vector3.new(wx, y + 8, wz), Color3.fromRGB(255, 190, 100))
			win.CFrame = CFrame.new(wx, y + 8, wz) * CFrame.Angles(0, theta, 0)
			win.Material = Enum.Material.Neon
			win.Transparency = 0.35
			win.CanCollide = false
			win.CanQuery = false
			win.CanTouch = false
			local frame = part(tower, `WindowFrame{k}_{j}`, Vector3.new(5.4, 7, 0.4), Vector3.new(wx, y + 8, wz), Color3.fromRGB(245, 245, 240))
			frame.CFrame = CFrame.new(wx, y + 8, wz) * CFrame.Angles(0, theta, 0)
			frame.CanCollide = false
			frame.Transparency = 0.1
		end
	end
	-- The slab this floor stands on (not for the ground floor), with the hole for the ramp that arrives here.
	if k > 0 then
		local cx = if (k - 1) % 2 == 0 then -RAMP_X else RAMP_X
		local hole = if (k - 1) % 2 == 0 then { cx - 4.7, cx + 4.7, RAMP_Z0, RAMP_Z1 - 0.3 } else { cx - 4.7, cx + 4.7, RAMP_Z0 + 0.3, RAMP_Z1 }
		slab(tower, `Slab{k}`, y, hole, floorColor)
	end
	-- Inner walls: a back wall with 3 doors, a front corridor wall on upper floors, a central pillar.
	local top = y + FLOOR_H - 2
	lwall(tower, `Back{k}`, true, 18, -30, 30, { -20, 0, 20 }, y, FLOOR_H - 2, Color3.fromRGB(226, 222, 212))
	if k > 0 then
		lwall(tower, `Front{k}`, true, -27, -22, 22, { -14, 14 }, y, FLOOR_H - 2, Color3.fromRGB(226, 222, 212))
	end
	local pillar = box(tower, `Pillar{k}`, 0, y + (FLOOR_H - 2) / 2, -3, 10, FLOOR_H - 2, 10, Color3.fromRGB(190, 70, 64))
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
	light(lamp, 26, 0.9, Color3.fromRGB(255, 170, 90))
end

-- Roof: a wide red tiered roof, a slim striped tower and a lantern room on top (taller and narrower, like the reference lighthouse).
local roofY = floorY(FLOORS)
cylinder(tower, "RoofSlab", 74, 2, TX, roofY - 1, TZ, floorColor, Enum.Material.WoodPlanks)
cylinder(tower, "Gallery", 82, 0.8, TX, roofY + 0.4, TZ, RED, Enum.Material.Metal)
local tiers = { { 76, 5 }, { 62, 5 }, { 48, 5 }, { 34, 5 } }
local tierY = roofY + 0.8
for i, t in tiers do
	cylinder(tower, `RoofTier{i}`, t[1], t[2], TX, tierY + t[2] / 2, TZ, RED, Enum.Material.Metal)
	tierY += t[2]
end
-- The slim tower: red and white bands, 8 studs each.
local spireBase = tierY
for i = 0, 5 do
	cylinder(tower, `Spire{i}`, 24 - i * 1.2, 8, TX, spireBase + 4 + i * 8, TZ, if i == 2 or i == 3 then RED else WHITE, Enum.Material.Concrete)
end
local spireTop = spireBase + 48
cylinder(tower, "LanternGallery", 30, 1, TX, spireTop + 0.5, TZ, Color3.fromRGB(40, 40, 46), Enum.Material.Metal)
ring(tower, "LanternRail", TX, TZ, 14.5, 20, 3, 0.4, Color3.fromRGB(40, 40, 46), {}, spireTop + 1, true)
local lantern = cylinder(tower, "Lantern", 16, 12, TX, spireTop + 7, TZ, LAMP_GLOW, Enum.Material.Neon)
lantern.Transparency = 0.15
lantern.CanCollide = false
light(lantern, 150, 3, LAMP_GLOW)
cylinder(tower, "LanternRoof", 21, 2.5, TX, spireTop + 14.2, TZ, Color3.fromRGB(30, 30, 34), Enum.Material.Metal)
cylinder(tower, "LanternCap", 6, 4, TX, spireTop + 17.5, TZ, Color3.fromRGB(40, 40, 46), Enum.Material.Metal)
cylinder(tower, "Antenna", 0.6, 10, TX, spireTop + 24, TZ, Color3.fromRGB(40, 40, 46), Enum.Material.Metal)
for _, dir in { 1, -1 } do
	local beam = part(tower, `Beam_{dir}`, Vector3.new(4, 4, 140), Vector3.new(TX, spireTop + 7, TZ + dir * 80), LAMP_GLOW)
	beam.Material = Enum.Material.Neon
	beam.Transparency = 0.75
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

-- The level is open water: remove the template Baseplate (a 2048-stud grey slab would hide the sea and the stilts).
local baseplate: any = Workspace:FindFirstChild("Baseplate")
if baseplate then
	baseplate:Destroy()
end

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
