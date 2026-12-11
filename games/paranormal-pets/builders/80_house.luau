--!strict
-- 80_house: EDIT-TIME BUILDER for Paranormal Pets: the Lighthouse Island map. Run in Studio EDIT mode after 10_pets_layout (and 75_lobby), then save.
-- All parts are blocky Roblox parts (no scripts, no waits, about 1,100 instances).
--   * Workspace.Map.Yard: open night sea with an invisible edge wall and sea stacks; the stilt platform (red cross-braced stilts) the lighthouse
--     stands on; the staircase and lighthouse dock; the START DOCK far to the south (z 0) with the boat ("Van") parked beside it.
--   * Workspace.Map.House.Lighthouse: a 3-story screwpile lighthouse like the reference photo: story 1 a white hexagonal cottage with a railed balcony
--     and a wide red hip roof, story 2 a smaller white story with a red roof edge, story 3 a black lantern room with the LampRotor
--     (a bulb with two light beams that Controllers/Pets/LampController spins). Ramps join the stories.
--   * Map.House.Portal (a see-through disc in the cottage, hidden until the GL1TCH event) and Map.House.ExitBlocker (a barrier across the front door
--     that turns solid during the event). Spawns.Glitch: the Kitten's spot on story 2.
--   * Workspace.Spawns.Creature / Relic: 2 creature and 3 relic markers per story with a Tier attribute (1..3): the best loot is on top.
--   * Workspace.Spawns.Lamplighter: Patrol_01 .. Patrol_06, two per story, walked in order from the bottom up.
-- Dogs spawn in the lobby (builder 75_lobby); the portal there drops them on the start dock.
-- Idempotent: it empties Map.Yard, Map.House and the spawn folders (builder-owned) and rebuilds them.
local Workspace = game:GetService("Workspace")

local GROUND = 14.2 -- the Lighthouse deck: 14 studs above the boat deck (y = 0.2), so you climb the staircase from the sea
local DECK_Y = GROUND - 0.2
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
			local h = height - (i % 2) * 0.03 -- neighbours overlap at the corners: stagger their tops so they never share a surface
			local py = (if baseY then baseY else GROUND) + h / 2
			local p = part(parent, `{name}_{i}`, Vector3.new(length, h, thick), Vector3.new(px, py, pz), color)
			p.CFrame = CFrame.new(px, py, pz) * CFrame.Angles(0, theta, 0)
			if noCollide then
				p.CanCollide = false
			end
		end
	end
end

local function light(p: any, range: number, brightness: number, color: Color3): any
	local l: any = Instance.new("PointLight")
	l.Range = range
	l.Brightness = brightness
	l.Color = color
	l.Parent = p
	created += 1
	return l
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

-- A voxel lantern on a lamp post (v135 review F13: the bulbs were flat neon cubes): a glowing glass block in a dark iron frame, with
-- a cap, a knob and a base. Returns the glass block (the part that carries the light), named `name`.
local LANTERN_IRON = Color3.fromRGB(40, 40, 46)
local function lantern(parent: any, name: string, at: Vector3): any
	local function bit(suffix: string, size: Vector3, offset: Vector3, color: Color3): any
		local p = part(parent, if suffix == "" then name else `{name}_{suffix}`, size, at + offset, color)
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		return p
	end
	local glass = bit("", Vector3.new(1.1, 1.1, 1.1), Vector3.zero, LAMP_GLOW)
	glass.Material = Enum.Material.Neon
	bit("Cap", Vector3.new(1.6, 0.35, 1.6), Vector3.new(0, 0.72, 0), LANTERN_IRON)
	bit("Knob", Vector3.new(0.5, 0.3, 0.5), Vector3.new(0, 1.05, 0), LANTERN_IRON)
	bit("Base", Vector3.new(1.4, 0.3, 1.4), Vector3.new(0, -0.7, 0), LANTERN_IRON)
	for _, c in { { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 } } do
		bit(`Post{c[1]}{c[2]}`, Vector3.new(0.2, 1.1, 0.2), Vector3.new(c[1] * 0.6, 0, c[2] * 0.6), LANTERN_IRON)
	end
	return glass
end
local CENTER_X, CENTER_Z = 0, 170

-- Yard (open water, a platform on stilts, a staircase from the sea, a dock and the boat) -------------------------------------
local yard = fresh("Map", "Yard")
local SEA_Y = -2.5 -- water surface
local sea = part(yard, "Sea", Vector3.new(1000, 1, 1000), Vector3.new(0, SEA_Y - 0.5, CENTER_Z), Color3.fromRGB(34, 96, 146))
sea.Transparency = 0.3
part(yard, "SeaFloor", Vector3.new(1000, 1, 1000), Vector3.new(0, -42, CENTER_Z), Color3.fromRGB(14, 20, 30))
-- An invisible wall around the sea so the boat and dogs stay in the level.
ring(yard, "EdgeWall", CENTER_X, CENTER_Z, 205, 44, 60, 2, Color3.new(1, 1, 1), {}, SEA_Y - 5)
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
local function brace(name: string, a: Vector3, b: Vector3, thick: number?)
	local length = (b - a).Magnitude
	local mid = (a + b) / 2
	local t = thick or 0.9
	local br = part(yard, name, Vector3.new(t, t, length), mid, STEEL)
	br.CFrame = CFrame.new(mid, b)
	br.CanCollide = false
end
for i = 1, 12 do
	local j = if i == 12 then 1 else i + 1
	brace(`BraceA_{i}`, stiltBottoms[i], stiltTops[j])
	brace(`BraceB_{i}`, stiltBottoms[j], stiltTops[i], 0.75) -- thinner, so the two braces of an X never share a surface where they cross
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
	local step = part(yard, `Step_{i}`, Vector3.new(12, h, run), Vector3.new(0, top - h / 2, STAIR_Z0 + run * (i - 0.5)), Color3.fromRGB(235, 232, 225))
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
-- No invisible wall on the dock's west side (removed 2026-12-11): it ran the whole west edge, 14 studs tall, and blocked the only way
-- from the dock onto the side catwalk (SeaExtras CatwalkJoin at x -10, z 126-132). Stepping off the edge just lands you in the sea.
-- (No wall on the south end: that is the front, where a boat arrives bow first and you hop across. The east side is open for side-on boats too.)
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
		local bulb = lantern(yard, `LampBulb_{i}_{side}`, Vector3.new(side, 0.2 + rise * (z - 138) / run + 5.4, z))
		if i % 2 == 0 then
			light(bulb, 22, 1.2, LAMP_GLOW)
		end
	end
end

-- The start dock, far south of the Lighthouse. The lobby portal drops you here and the boat is parked alongside: sail north to the Lighthouse dock.
local START_Z = 0
local startDock = part(yard, "StartDock", Vector3.new(14, 0.4, 16), Vector3.new(0, 0, START_Z), Color3.fromRGB(150, 110, 70))
startDock.Material = Enum.Material.WoodPlanks -- top at y = 0.2
local startWalls: { { any } } = {
	{ "StartWallWest", Vector3.new(0.6, 14, 16), Vector3.new(-7.3, 7, START_Z) },
	{ "StartWallSouth", Vector3.new(14, 14, 0.6), Vector3.new(0, 7, START_Z - 8.3) },
}
for _, rail in startWalls do
	invisible(part(yard, rail[1], rail[2], rail[3], Color3.new(1, 1, 1)))
end
for _, dx in { -6, 6 } do
	for _, dz in { -7, 7 } do
		local pile = cylinder(yard, `StartPile_{dx}_{dz}`, 1.6, 40, dx, -18, START_Z + dz, Color3.fromRGB(70, 50, 34), Enum.Material.Wood)
		pile.CanCollide = false
	end
end
for _, dz in { -7, 7 } do
	local pole = part(yard, `StartPole_{dz}`, Vector3.new(0.5, 5, 0.5), Vector3.new(-6.5, 2.7, START_Z + dz), Color3.fromRGB(40, 40, 46))
	pole.CanCollide = false
	local bulb = lantern(yard, `StartBulb_{dz}`, Vector3.new(-6.5, 5.6, START_Z + dz))
	light(bulb, 24, 1.2, LAMP_GLOW)
end
local startSpot = part(yard, "StartSpot", Vector3.new(4, 0.2, 4), Vector3.new(-1, 0.3, START_Z), Color3.fromRGB(255, 216, 74)) -- BoatService puts every dog here
startSpot.Transparency = 0.7
startSpot.CanCollide = false
startSpot.CanQuery = false
startSpot.CanTouch = false


-- The boat ("Van" is the name the server looks for): a drivable bank. It waits at the start dock. Sit at the helm (G), drive with W A S D; carry loot onto the deck
-- and it banks. Its BankZone moves with it. BoatService drives it; everything is welded to the Hull and nothing is anchored.
local BOAT_X, BOAT_Z = 12, START_Z + 2
local boat: any = Instance.new("Model")
boat.Name = "Van"
boat.Parent = yard
created += 1
local HULL_COLOR = Color3.fromRGB(46, 92, 150)
local function boatPart(name: string, size: Vector3, x: number, y: number, z: number, color: Color3, collide: boolean?): any
	-- The numbers below are for a boat whose bow is at negative z; the whole boat is turned half a circle so the bow points to +Z (toward the
	-- Lighthouse) and the hull's LookVector is the bow direction (W drives forward, the seat and the dog face the bow).
	local bp = part(boat, name, size, Vector3.new(BOAT_X - x, y, BOAT_Z - z), color)
	bp.CFrame = CFrame.new(BOAT_X - x, y, BOAT_Z - z) * CFrame.Angles(0, math.pi, 0)
	bp.Anchored = false
	if collide == false then
		bp.CanCollide = false
		bp.CanQuery = false
	end
	return bp
end
-- A small rowing boat: 8 wide and 18 long with a pointed bow, two benches, oars, a lantern on a post at the bow and a tiller at the stern.
local WOOD = Color3.fromRGB(150, 110, 70)
local hull = boatPart("Hull", Vector3.new(8, 2.7, 18), 0, -1.15, 0, HULL_COLOR)
local bow = boatPart("Bow", Vector3.new(5.7, 2.6, 5.7), 0, -1.2, -9, HULL_COLOR) -- a hair lower than the hull, so their tops never share a surface
bow.Orientation = Vector3.new(0, 45, 0)
local bowDeck = boatPart("BowDeck", Vector3.new(5.7, 0.1, 5.7), 0, 0.21, -9, WOOD)
bowDeck.Orientation = Vector3.new(0, 45, 0)
boatPart("Stripe", Vector3.new(8.2, 0.7, 18.2), 0, -0.4, 0, WHITE, false)
local deckBoards = boatPart("Deck", Vector3.new(7, 0.2, 17), 0, 0.12, 0, WOOD)
deckBoards.Material = Enum.Material.WoodPlanks
-- Low rails on the sides and the stern (the pier side has a wide gap midships so dogs can hop on).
for _, side in { -3.8, 3.8 } do
	boatPart(`RailA_{side}`, Vector3.new(0.5, 0.9, 5.5), side, 0.67, 6.25, WHITE)
	boatPart(`RailB_{side}`, Vector3.new(0.5, 0.9, 5.5), side, 0.67, -6.25, WHITE)
end
boatPart("RailStern", Vector3.new(8, 0.9, 0.5), 0, 0.67, 8.75, WHITE, false)
-- Two benches, a pair of oars resting in oarlocks, and a lantern post at the bow.
for i, z in { 5.2, -3.2 } do
	boatPart(`Bench_{i}`, Vector3.new(6.6, 0.4, 1.4), 0, 0.9, z, Color3.fromRGB(110, 78, 48), false)
end
for _, side in { -1, 1 } do
	boatPart(`Oarlock_{side}`, Vector3.new(0.5, 0.7, 0.5), side * 4.0, 1.1, 0.8, Color3.fromRGB(60, 60, 66), false)
	local oar = boatPart(`Oar_{side}`, Vector3.new(0.3, 0.3, 7.5), side * 5.4, 1.3, 0.8, Color3.fromRGB(190, 150, 95), false)
	oar.CFrame = oar.CFrame * CFrame.Angles(0, math.rad(side * 60), math.rad(side * 10))
	boatPart(`OarBlade_{side}`, Vector3.new(1.0, 0.15, 1.6), side * 8.4, 0.9, 2.8, Color3.fromRGB(190, 150, 95), false)
end
boatPart("Mast", Vector3.new(0.4, 4, 0.4), 0, 2.7, -7, Color3.fromRGB(100, 70, 45), false)
local lampBoat = boatPart("BoatLamp", Vector3.new(1.1, 1.1, 1.1), 0, 5, -7, LAMP_GLOW, false)
lampBoat.Material = Enum.Material.Neon
light(lampBoat, 26, 1.0, LAMP_GLOW)
local cabinWindow = boatPart("CabinWindow", Vector3.new(0.6, 0.6, 0.3), 0, 0.9, 8.4, Color3.fromRGB(255, 205, 110), false) -- a small stern lantern
cabinWindow.Material = Enum.Material.Neon
-- The helm: a seat on the rear bench and a tiller with the "Drive" prompt.
local seat: any = Instance.new("VehicleSeat")
seat.Name = "HelmSeat"
seat.Size = Vector3.new(3, 0.6, 3)
seat.CFrame = CFrame.new(BOAT_X, 0.6, BOAT_Z - 5.2) * CFrame.Angles(0, math.pi, 0)
seat.Anchored = false
seat.Disabled = true -- BoatService seats you when you use the prompt (no accidental sitting)
seat.Transparency = 0.4
seat.Color = Color3.fromRGB(70, 50, 34)
seat.Parent = boat
created += 1
local wheel = boatPart("Wheel", Vector3.new(0.4, 1.6, 1.6), 0, 1.9, 7.4, Color3.fromRGB(110, 70, 40), false)
wheel.Shape = Enum.PartType.Cylinder
wheel.Orientation = Vector3.new(0, 90, 0)
local prompt: any = Instance.new("ProximityPrompt")
prompt.Name = "DrivePrompt"
prompt.ActionText = "Row"
prompt.ObjectText = "Boat"
prompt.KeyboardKeyCode = Enum.KeyCode.G
prompt.HoldDuration = 0.3
prompt.MaxActivationDistance = 22 -- shows from anywhere on the boat (v135 review F4)
prompt.RequiresLineOfSight = false
-- A prompt only shows while its spot is on screen. On the wheel (the stern) it sat behind a dog walking aboard, so the Row prompt
-- never showed until you were seated (v135 review F4). It hangs over the middle of the boat, a little toward the bow, instead.
local rowSpot: any = Instance.new("Attachment")
rowSpot.Name = "RowSpot"
local flat = Vector3.new(hull.Position.X - wheel.Position.X, 0, hull.Position.Z - wheel.Position.Z)
rowSpot.WorldPosition = hull.Position + (if flat.Magnitude > 0 then flat.Unit * 3 else Vector3.zero) + Vector3.new(0, 3.2, 0)
rowSpot.Parent = hull
prompt.Parent = rowSpot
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
local zone = boatPart("BankZone", Vector3.new(0.3, 10, 10), 0, 0.35, -2, Color3.fromRGB(91, 203, 91), false)
zone.Shape = Enum.PartType.Cylinder
zone.CFrame = CFrame.new(BOAT_X, 0.35, BOAT_Z + 2) * CFrame.Angles(0, 0, math.pi / 2) -- a Cylinder's axis is X: stand it on end, lying flat
zone.Transparency = 1 -- invisible: the bank range is the disc, but Charlie did not want a green circle on the water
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

-- No "Bank Here" sign: a voxel coin shows over the boat while you carry something (MarkerController).
-- The Lighthouse (the whole map) -------------------------------------------------------------------------------------------
-- A screwpile lighthouse, 3 stories, like the reference photo: a white hexagonal cottage with a wraparound railed balcony and a wide red hip
-- roof (story 1), a smaller white story with a red roof edge and a gallery rail (story 2), and a black lantern room on top with a spinning lamp
-- (story 3). Ramps join the stories. Loot markers carry Tier = story number (best loot at the top, Pets/TierRules).
-- A hexagon here has flat faces to the north and south. A = apothem (centre to the middle of a flat face). Local coordinates (lx, lz) are measured from
-- the tower centre; the front door is on the south face (z = -A1 local).
local house = fresh("Map", "House")
local TX, TZ = TOWER_X, TOWER_Z
local A1, A2, A3 = 26, 18, 14.5
local H1, H2, H3 = 16, 14, 10
local Y1 = GROUND
local Y2 = Y1 + H1
local Y3 = Y2 + H2
local DOOR_W = 8
local BLACK = Color3.fromRGB(34, 34, 40)
local AMBER = Color3.fromRGB(150, 110, 60)
local PROP_BROWN = Color3.fromRGB(139, 94, 60)
local floorColor = Color3.fromRGB(112, 94, 76)
local ROOF_RED = Color3.fromRGB(176, 52, 48)
local CORNER = 1.1547 -- a hexagon's corner distance divided by its apothem

-- A block in local coordinates: size (sx, sy, sz), center (lx, y, lz).
local function box(parent: any, name: string, lx: number, y: number, lz: number, sx: number, sy: number, sz: number, color: Color3): any
	return part(parent, name, Vector3.new(sx, sy, sz), Vector3.new(TX + lx, y, TZ + lz), color)
end

-- Sets the look of a wall piece.
local function finish(p: any, noCollide: boolean?, material: any?, transparency: number?)
	if noCollide then
		p.CanCollide = false
	end
	if material then
		p.Material = material
	end
	if transparency then
		p.Transparency = transparency
	end
end

-- A hexagonal wall: 6 flat segments around the tower centre at distance `a`. Face 3 is the south face; `door` leaves a gap of DOOR_W in it.
local function hexWall(parent: any, name: string, a: number, height: number, thick: number, color: Color3, baseY: number, door: boolean, noCollide: boolean?, material: any?, transparency: number?)
	local length = 2 * a * math.tan(math.pi / 6) * 1.04
	for i = 0, 5 do
		local theta = i * math.pi / 3
		local px, pz = TX + a * math.sin(theta), TZ + a * math.cos(theta)
		local h = height - (i % 2) * 0.03 -- stagger the tops of neighbouring segments (they overlap at the corners)
		local py = baseY + h / 2
		if door and i == 3 then
			local piece = (length - DOOR_W) / 2
			for _, side in { -1, 1 } do
				local off = side * (DOOR_W / 2 + piece / 2)
				local p = part(parent, `{name}_{i}_{side}`, Vector3.new(piece, h, thick), Vector3.new(px + off, py, pz), color)
				p.CFrame = CFrame.new(px + off, py, pz) * CFrame.Angles(0, theta, 0)
				finish(p, noCollide, material, transparency)
			end
		else
			local p = part(parent, `{name}_{i}`, Vector3.new(length, h, thick), Vector3.new(px, py, pz), color)
			p.CFrame = CFrame.new(px, py, pz) * CFrame.Angles(0, theta, 0)
			finish(p, noCollide, material, transparency)
		end
	end
end

-- Two lit windows on each face (skipping the door face when `skipDoorFace`), with a white frame behind each.
local function windows(parent: any, name: string, a: number, y: number, offsets: { number }, skipDoorFace: boolean)
	for i = 0, 5 do
		if not (skipDoorFace and i == 3) then
			local theta = i * math.pi / 3
			for j, off in offsets do
				local wx = TX + (a + 0.7) * math.sin(theta) + off * math.cos(theta)
				local wz = TZ + (a + 0.7) * math.cos(theta) - off * math.sin(theta)
				local win = part(parent, `{name}Window_{i}_{j}`, Vector3.new(4.4, 6, 0.4), Vector3.new(wx, y, wz), AMBER)
				win.CFrame = CFrame.new(wx, y, wz) * CFrame.Angles(0, theta, 0)
				finish(win, true, Enum.Material.SmoothPlastic, 0.3)
				win.CanQuery = false
				win.CanTouch = false
				local frame = part(parent, `{name}Frame_{i}_{j}`, Vector3.new(5.4, 7, 0.3), Vector3.new(wx, y, wz), Color3.fromRGB(245, 245, 240))
				frame.CFrame = CFrame.new(wx, y, wz) * CFrame.Angles(0, theta, 0)
				frame.CanCollide = false
			end
		end
	end
end

-- A hexagonal floor slab (2 studs thick, top at y), made of strips, with holes {x0, x1, z0, z1} for ramps. Strips touch but never overlap.
local function hexSlab(parent: any, name: string, y: number, a: number, holes: { { number } }, color: Color3)
	local STRIP = 3
	local rows = math.ceil(2 * a / STRIP)
	for r = 0, rows - 1 do
		local z0 = -a + r * STRIP
		local z1 = math.min(z0 + STRIP, a)
		local half = CORNER * a - 0.57735 * math.max(math.abs(z0), math.abs(z1)) - 0.1
		if half > 1 and z1 > z0 then
			local zc = (z0 + z1) / 2
			local pieces: { { number } } = { { -half, half } }
			for _, h in holes do
				if z1 > h[3] and z0 < h[4] then
					local nextPieces: { { number } } = {}
					for _, pc in pieces do
						if pc[2] <= h[1] or pc[1] >= h[2] then
							table.insert(nextPieces, pc)
						else
							if pc[1] < h[1] then
								table.insert(nextPieces, { pc[1], h[1] })
							end
							if pc[2] > h[2] then
								table.insert(nextPieces, { h[2], pc[2] })
							end
						end
					end
					pieces = nextPieces
				end
			end
			for i, piece in pieces do
				local len = piece[2] - piece[1]
				if len > 0.05 then
					local p = box(parent, `{name}_{r}_{i}`, (piece[1] + piece[2]) / 2, y - 1, zc, len, 2, z1 - z0, color)
					p.Material = Enum.Material.WoodPlanks
				end
			end
		end
	end
end

-- A ramp from (x, zBottom) at height yBottom up to zTop at yBottom + rise (8 wide), with handrails.
local function ramp(parent: any, name: string, x: number, zBottom: number, zTop: number, yBottom: number, rise: number, solidRails: boolean?)
	local run = math.abs(zTop - zBottom)
	local angle = math.atan2(rise, run)
	local length = math.sqrt(rise * rise + run * run)
	local toPlusZ = zTop > zBottom
	local midY = yBottom + rise / 2
	local midZ = (zBottom + zTop) / 2
	local tilt = if toPlusZ then -angle else angle
	local ny = math.cos(angle)
	local nz = if toPlusZ then -math.sin(angle) else math.sin(angle)
	local r = part(parent, name, Vector3.new(8, 1, length), Vector3.new(TX + x, midY - ny * 0.5, TZ + midZ - nz * 0.5), Color3.fromRGB(176, 140, 96))
	r.CFrame = CFrame.new(TX + x, midY - ny * 0.5, TZ + midZ - nz * 0.5) * CFrame.Angles(tilt, 0, 0)
	r.Material = Enum.Material.WoodPlanks
	for _, side in { -4.4, 4.4 } do
		local rail = part(parent, `{name}Rail_{side}`, Vector3.new(0.4, 1.2, length), Vector3.new(TX + x + side, midY + 0.9, TZ + midZ), Color3.fromRGB(100, 70, 45))
		rail.CFrame = CFrame.new(TX + x + side, midY + 0.9, TZ + midZ) * CFrame.Angles(tilt, 0, 0)
		rail.CanCollide = solidRails == true -- solid side rails (Ramp1 only) keep him from slipping off the ramp into the gap; Ramp2's ends sit on his route
	end
end

local tower: any = Instance.new("Folder")
tower.Name = "Lighthouse"
tower.Parent = house
created += 1

cylinder(tower, "Foundation", 74, 0.5, TX, DECK_Y - 0.6, TZ, Color3.fromRGB(110, 110, 118), Enum.Material.Slate)

-- Story 1: the white cottage, a railed balcony all around (the platform is its floor), a wide red hip roof ------------------------
hexWall(tower, "Wall1", A1, H1 - 0.1, 1.5, Color3.fromRGB(205, 200, 190), Y1, true)
hexWall(tower, "Balcony", 33, 3, 0.4, WHITE, Y1, true) -- railing around the cottage; the staircase arrives at the gap in the south
windows(tower, "S1", A1, Y1 + 8, { -8, 8 }, true)
hexWall(tower, "Roof1A", 34, 1.6, 4, ROOF_RED, Y2 - 4.8, false, true) -- the hip roof steps up toward the cottage walls
hexWall(tower, "Roof1B", 31.5, 1.6, 5, RED, Y2 - 3.2, false, true)
hexWall(tower, "Roof1C", 28.5, 1.6, 5, ROOF_RED, Y2 - 1.8, false, true)
part(tower, "DoorLintel", Vector3.new(DOOR_W + 3, 1.2, 2.4), Vector3.new(TX, Y1 + 12, TZ - A1), RED)
-- Inside: crates for cover, two hanging lamps.
local function crate(parent: any, name: string, lx: number, lz: number, y: number)
	local c = box(parent, name, lx, y + 1.6, lz, 3.2, 3.2, 3.2, Color3.fromRGB(160, 120, 70))
	c.Material = Enum.Material.Wood
end
local function hangingLamp(parent: any, name: string, lx: number, lz: number, y: number)
	local lamp = part(parent, name, Vector3.new(2, 2, 2), Vector3.new(TX + lx, y, TZ + lz), LAMP_GLOW)
	lamp.Material = Enum.Material.Neon
	lamp.CanCollide = false
	light(lamp, 20, 0.28, Color3.fromRGB(255, 160, 80))
end
-- Props (small ones don't collide) ---------------------------------------------------------------------------------------------------
local WOOD_DARK = Color3.fromRGB(96, 64, 40)
local BOOK_COLORS = { Color3.fromRGB(176, 52, 48), Color3.fromRGB(60, 100, 160), Color3.fromRGB(70, 130, 80), Color3.fromRGB(200, 160, 60), Color3.fromRGB(120, 70, 140) }
local function deco(p: any): any
	p.CanCollide = false
	return p
end
local function barrel(parent: any, name: string, lx: number, lz: number, y: number)
	cylinder(parent, name, 2.6, 3.2, TX + lx, y + 1.6, TZ + lz, PROP_BROWN, Enum.Material.Wood)
	deco(cylinder(parent, `{name}_BandA`, 2.75, 0.3, TX + lx, y + 0.8, TZ + lz, Color3.fromRGB(60, 60, 66), Enum.Material.Metal))
	deco(cylinder(parent, `{name}_BandB`, 2.75, 0.3, TX + lx, y + 2.4, TZ + lz, Color3.fromRGB(60, 60, 66), Enum.Material.Metal))
end
local function bookshelf(parent: any, name: string, lx: number, lz: number, y: number, w: number)
	box(parent, `{name}_Back`, lx, y + 3.5, lz + 0.7, w, 6.9, 0.3, WOOD_DARK)
	box(parent, `{name}_L`, lx - w / 2 + 0.2, y + 3.5, lz, 0.4, 7, 1.6, PROP_BROWN)
	box(parent, `{name}_R`, lx + w / 2 - 0.2, y + 3.5, lz, 0.4, 7, 1.6, PROP_BROWN)
	for row = 0, 3 do
		box(parent, `{name}_Shelf{row}`, lx, y + 0.3 + row * 2.2, lz, w - 0.8, 0.3, 1.5, PROP_BROWN)
		if row < 3 then
			for k = 0, 3 do
				local bk = box(parent, `{name}_Book{row}_{k}`, lx - w / 2 + 1.2 + k * ((w - 2.4) / 3), y + 1.2 + row * 2.2, lz, 0.6, 1.4, 1.0, BOOK_COLORS[(row + k) % 5 + 1])
				deco(bk)
			end
		end
	end
end
local function table_(parent: any, name: string, lx: number, lz: number, y: number, w: number, d: number)
	box(parent, `{name}_Top`, lx, y + 2.8, lz, w, 0.4, d, WOOD_DARK)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			box(parent, `{name}_Leg{sx}{sz}`, lx + sx * (w / 2 - 0.4), y + 1.3, lz + sz * (d / 2 - 0.4), 0.5, 2.6, 0.5, PROP_BROWN)
		end
	end
end
local function chair(parent: any, name: string, lx: number, lz: number, y: number, backDir: number)
	deco(box(parent, `{name}_Seat`, lx, y + 1.6, lz, 1.8, 0.3, 1.8, PROP_BROWN))
	deco(box(parent, `{name}_Legs`, lx, y + 0.75, lz, 1.2, 1.4, 1.2, WOOD_DARK))
	deco(box(parent, `{name}_Back`, lx, y + 2.9, lz + backDir * 0.8, 1.8, 2.2, 0.3, PROP_BROWN))
end
local function rug(parent: any, name: string, lx: number, lz: number, y: number, d: number, c1: Color3, c2: Color3)
	deco(cylinder(parent, name, d, 0.15, TX + lx, y + 0.1, TZ + lz, c1, Enum.Material.Fabric))
	deco(cylinder(parent, `{name}_Inner`, d * 0.6, 0.15, TX + lx, y + 0.13, TZ + lz, c2, Enum.Material.Fabric))
end
local function chest(parent: any, name: string, lx: number, lz: number, y: number)
	deco(box(parent, `{name}_Body`, lx, y + 0.9, lz, 3.2, 1.8, 2, PROP_BROWN))
	deco(box(parent, `{name}_Lid`, lx, y + 2.05, lz, 3.3, 0.5, 2.1, WOOD_DARK))
	deco(box(parent, `{name}_Clasp`, lx, y + 1.7, lz - 1.05, 0.5, 0.7, 0.15, Color3.fromRGB(230, 180, 70)))
end
local function sconce(parent: any, name: string, lx: number, lz: number, y: number)
	local sc = deco(box(parent, name, lx, y, lz, 0.8, 1.2, 0.6, LAMP_GLOW))
	sc.Material = Enum.Material.Neon
	light(sc, 12, 0.35, Color3.fromRGB(255, 160, 80))
end
local function painting(parent: any, name: string, lx: number, lz: number, y: number, w: number, h: number, color: Color3)
	deco(box(parent, `{name}_Frame`, lx, y, lz, w + 0.6, h + 0.6, 0.2, Color3.fromRGB(150, 110, 60)))
	deco(box(parent, `{name}_Canvas`, lx, y, lz + 0.15, w, h, 0.15, color))
end
local function stove(parent: any, name: string, lx: number, lz: number, y: number, topY: number)
	box(parent, `{name}_Body`, lx, y + 2, lz, 3.6, 4, 3, Color3.fromRGB(70, 70, 78))
	local fire = deco(box(parent, `{name}_Fire`, lx, y + 1.6, lz - 1.55, 2, 1.6, 0.15, Color3.fromRGB(255, 140, 50)))
	fire.Material = Enum.Material.Neon
	light(fire, 14, 0.6, Color3.fromRGB(255, 140, 60))
	local height = topY - (y + 4)
	cylinder(parent, `{name}_Chimney`, 1.6, height, TX + lx, y + 4 + height / 2, TZ + lz, Color3.fromRGB(50, 50, 58), Enum.Material.Metal)
end
local function coil(parent: any, name: string, lx: number, lz: number, y: number)
	deco(cylinder(parent, name, 3, 0.5, TX + lx, y + 0.3, TZ + lz, Color3.fromRGB(190, 160, 110), Enum.Material.Fabric))
	deco(cylinder(parent, `{name}_Core`, 1.2, 0.55, TX + lx, y + 0.3, TZ + lz, WOOD_DARK, Enum.Material.Wood))
end

-- Story 1 interior: a living room (rug, table and chairs, bookshelves, stove), a barrel corner, a chest, paintings and sconces.
-- Layout (north = the door wall, z negative): the entrance hall by the door (chest, crate), a living area on the east side (rug, table, two chairs), the kitchen
-- on the south wall (stove between the windows, a bookshelf on each side), supplies in the north-east corner, Ramp1 on the west side.
crate(tower, "Crate1_1", -21, -12, Y1)
crate(tower, "Crate1_3", -8, -23.4, Y1)
crate(tower, "Crate1_4", 21, 14, Y1)
rug(tower, "Rug1", 13, -3, Y1, 14, Color3.fromRGB(150, 50, 50), Color3.fromRGB(220, 190, 110))
table_(tower, "Table1", 13, -3, Y1, 6, 4)
chair(tower, "Chair1_A", 13, -6.4, Y1, -1)
chair(tower, "Chair1_B", 13, 0.4, Y1, 1)
bookshelf(tower, "Shelf1_A", -13, 24.3, Y1, 4)
bookshelf(tower, "Shelf1_B", 13, 24.3, Y1, 4)
stove(tower, "Stove1", 0, 23.6, Y1, Y2 - 2.2)
barrel(tower, "Barrel1_A", 21, -18, Y1)
barrel(tower, "Barrel1_B", 18.4, -19.4, Y1)
barrel(tower, "Barrel1_C", 21.4, -15.4, Y1)
coil(tower, "Coil1", 22, -8, Y1)
chest(tower, "Chest1", 7, -23, Y1)
painting(tower, "Painting1_A", -12, -25.1, Y1 + 8, 6, 4, Color3.fromRGB(70, 110, 150))
painting(tower, "Painting1_B", 12, -25.1, Y1 + 8, 6, 4, Color3.fromRGB(150, 110, 70))
sconce(tower, "Sconce1_A", -7, -24.9, Y1 + 8)
sconce(tower, "Sconce1_B", 7, -24.9, Y1 + 8)
hangingLamp(tower, "Lamp1_A", 13, -3, Y2 - 3.5)
hangingLamp(tower, "Lamp1_B", -16, -10, Y2 - 3.5)
part(tower, "DoorHeader1", Vector3.new(DOOR_W, H1 - 12.7, 1.5), Vector3.new(TX, Y1 + 12.6 + (H1 - 12.7) / 2, TZ - A1), WHITE)

-- Story 2: the smaller story on top of the cottage: a terrace around it, white walls, a red roof edge ---------------------------------
local RAMP1_X, RAMP1_Z0, RAMP1_Z1 = -8, -14, 10
local RAMP2_X, RAMP2_Z0, RAMP2_Z1 = 0, 14, -10
hexSlab(tower, "Slab2", Y2, A1, { { RAMP1_X - 4.7, RAMP1_X + 4.7, RAMP1_Z0, RAMP1_Z1 - 0.3 } }, floorColor)
hexWall(tower, "TerraceRail", A1 - 0.8, 3, 0.4, WHITE, Y2, false)
hexWall(tower, "Wall2", A2, H2 - 0.1, 1.5, Color3.fromRGB(205, 200, 190), Y2, true)
windows(tower, "S2", A2, Y2 + 8, { 0 }, true)
crate(tower, "Crate2_1", 10.5, -12.8, Y2)
crate(tower, "Crate2_2", -15.5, 5.5, Y2)
crate(tower, "Crate2_3", 12.4, -9, Y2)
hangingLamp(tower, "Lamp2_A", 10, -4, Y3 - 3.5)
hangingLamp(tower, "Lamp2_B", -10, 6, Y3 - 3.5)
-- Story 2 interior: a bedroom and study (bunk bed, desk, rug, barrels, telescope, paintings).
-- Layout: the bunk bed against the east wall with a rug in front of it, the desk and chair by the door wall under a painting, barrels beside the door,
-- the telescope at the west window. Nothing stands in the Ramp1 gap or under Ramp2.
rug(tower, "Rug2", 10, -4, Y2, 8, Color3.fromRGB(60, 100, 150), Color3.fromRGB(230, 220, 190))
for _, level in { 0, 1 } do
	local by = Y2 + 1.2 + level * 2.6
	box(tower, `Bunk_Bed{level}`, 16, by, -4, 3, 0.6, 6.4, Color3.fromRGB(70, 110, 170))
	deco(box(tower, `Bunk_Pillow{level}`, 16, by + 0.55, -1.4, 2, 0.5, 1.2, Color3.fromRGB(240, 238, 230)))
end
for _, sx in { -1, 1 } do
	for _, sz in { -1, 1 } do
		box(tower, `Bunk_Post{sx}{sz}`, 16 + sx * 1.6, Y2 + 3, -4 + sz * 3.3, 0.4, 6, 0.4, WOOD_DARK)
	end
end
table_(tower, "Desk2", 7, -15.9, Y2, 5, 2.4)
chair(tower, "DeskChair2", 7, -13.6, Y2, 1)
deco(box(tower, "Desk2_Book", 6, Y2 + 3.2, -15.9, 1.2, 0.4, 1.6, Color3.fromRGB(176, 52, 48)))
local deskLamp = deco(box(tower, "Desk2_Lamp", 8.4, Y2 + 3.4, -15.9, 0.8, 0.8, 0.8, LAMP_GLOW))
deskLamp.Material = Enum.Material.Neon
light(deskLamp, 10, 0.4, Color3.fromRGB(255, 190, 110))
barrel(tower, "Barrel2_A", -7, -15.8, Y2)
barrel(tower, "Barrel2_B", -4.4, -16, Y2)
-- a brass telescope on a stand at the west window
box(tower, "Telescope_Stand", -15, Y2 + 1.8, -3, 0.4, 3.6, 0.4, WOOD_DARK)
deco(box(tower, "Telescope_Tube", -15, Y2 + 3.9, -3.4, 0.9, 0.9, 3.6, Color3.fromRGB(200, 160, 70)))
local lens = deco(box(tower, "Telescope_Lens", -15, Y2 + 3.9, -5.25, 0.7, 0.7, 0.15, Color3.fromRGB(150, 220, 255)))
lens.Material = Enum.Material.Neon
painting(tower, "Painting2_A", -8, -17.1, Y2 + 7, 4, 3, Color3.fromRGB(110, 150, 90))
painting(tower, "Painting2_B", 8, -17.1, Y2 + 7, 4, 3, Color3.fromRGB(150, 90, 110))
sconce(tower, "Sconce2_A", -3, -16.9, Y2 + 7)
sconce(tower, "Sconce2_B", 3, -16.9, Y2 + 7)
part(tower, "DoorHeader2", Vector3.new(DOOR_W, H2 - 10.1, 1.5), Vector3.new(TX, Y2 + 10 + (H2 - 10.1) / 2, TZ - A2), WHITE)
ramp(tower, "Ramp1", RAMP1_X, RAMP1_Z0, RAMP1_Z1, Y1, H1, true)

-- Story 3: a black lantern room on a gallery, with the spinning lamp -------------------------------------------------------------------
hexSlab(tower, "Slab3", Y3, 23, { { RAMP2_X - 4.7, RAMP2_X + 4.7, RAMP2_Z1, RAMP2_Z0 - 6.2 } }, Color3.fromRGB(70, 70, 78))
hexWall(tower, "Fascia3A", 21.5, 2.4, 5, RED, Y3 - 4.4, false, true) -- the red edge under the gallery (the roof of story 2)
hexWall(tower, "Fascia3B", 23.4, 1.6, 3, ROOF_RED, Y3 - 3.2, false, true)
hexWall(tower, "GalleryRail", 22.4, 3.2, 0.4, BLACK, Y3, false)
ramp(tower, "Ramp2", RAMP2_X, RAMP2_Z0, RAMP2_Z1, Y2 - 0.3, H2 + 0.3) -- sunk 0.3 so its foot is flush with the floor (a 0.28 lip stopped the Lamplighter)
hexWall(tower, "LanternBase", A3, 1.4, 1.4, BLACK, Y3, true)
hexWall(tower, "LanternGlass", A3, 7.4, 0.5, Color3.fromRGB(255, 190, 100), Y3 + 1.4, true, false, Enum.Material.Neon, 0.9)
hexWall(tower, "LanternBand", A3, 1.2, 1.4, BLACK, Y3 + 8.8, true)
for i = 0, 5 do
	local theta = i * math.pi / 3 + math.pi / 6
	local post = part(tower, `LanternPost_{i}`, Vector3.new(1.2, H3, 1.2), Vector3.new(TX + CORNER * A3 * math.sin(theta), Y3 + H3 / 2, TZ + CORNER * A3 * math.cos(theta)), BLACK)
	post.Material = Enum.Material.Metal
end
local roofCaps: { { any } } = { { "LanternRoofA", 34, 1.4, 10.7 }, { "LanternRoofB", 26, 1.6, 12.2 }, { "LanternCap", 8, 3, 14.5 } }
for _, c in roofCaps do
	local cap = cylinder(tower, c[1], c[2], c[3], TX, Y3 + c[4], TZ, BLACK, Enum.Material.Metal)
	cap.CanCollide = false
end
local antenna = cylinder(tower, "Antenna", 0.6, 10, TX, Y3 + 20, TZ, BLACK, Enum.Material.Metal)
antenna.CanCollide = false

-- The lamp: a pedestal, then a rotor (bulb, cage and two long light beams) that the client spins (Controllers/Pets/LampController).
local LAMP_Z = 12 -- south of the ramp opening so the lamp stands on solid floor
local pedestal = cylinder(tower, "LampPedestal", 3.6, 3, TX, Y3 + 1.5, TZ + LAMP_Z, BLACK, Enum.Material.Metal)
local rotor: any = Instance.new("Model")
rotor.Name = "LampRotor"
rotor.Parent = tower
created += 1
local pivot = part(rotor, "Pivot", Vector3.new(0.4, 0.4, 0.4), Vector3.new(TX, Y3 + 5.5, TZ + LAMP_Z), BLACK)
invisible(pivot)
pivot.CanCollide = false
local bulb = cylinder(rotor, "Bulb", 3.6, 4.2, TX, Y3 + 5.5, TZ + LAMP_Z, LAMP_GLOW, Enum.Material.Neon)
bulb.CanCollide = false
local bulbLight: any = light(bulb, 18, 1.1, LAMP_GLOW)
if bulbLight then
	bulbLight.Shadows = true -- without shadows it shone down through the floors and washed out story 2
end
for _, dy in { -2.4, 2.4 } do
	local cage = cylinder(rotor, `Cage_{dy}`, 4.6, 0.5, TX, Y3 + 5.5 + dy, TZ + LAMP_Z, BLACK, Enum.Material.Metal)
	cage.CanCollide = false
end
-- Each beam is a soft shaft that fades out along its length (v135 review F13: it was one flat slab): a thin bright core in three
-- segments that get fainter, inside a wider, fainter halo.
local BEAM_LAYERS: { { any } } = {
	-- { name, width, from, to (studs out from the bulb), transparency }
	{ "Core1", 1.6, 2, 40, 0.72 },
	{ "Core2", 1.6, 40, 80, 0.84 },
	{ "Core3", 1.6, 80, 120, 0.93 },
	{ "Halo1", 4.5, 2, 60, 0.92 },
	{ "Halo2", 4.5, 60, 110, 0.96 },
}
for _, dir in { 1, -1 } do
	for _, layer in BEAM_LAYERS do
		local length = layer[4] - layer[3]
		local mid = (layer[3] + layer[4]) / 2
		local beam = part(rotor, `Beam_{dir}_{layer[1]}`, Vector3.new(layer[2], layer[2], length), Vector3.new(TX, Y3 + 5.5, TZ + LAMP_Z + dir * mid), LAMP_GLOW)
		beam.Material = Enum.Material.Neon
		beam.Transparency = layer[5]
		beam.CanCollide = false
		beam.CanQuery = false
		beam.CanTouch = false
		beam.CastShadow = false
	end
end
rotor.PrimaryPart = pivot
pedestal.CanCollide = true
-- Story 3 props: the keeper's logbook desk, oil barrels, a telescope and lamp posts on the gallery.
table_(tower, "Desk3", 10, -6, Y3, 4.5, 2.4)
chair(tower, "DeskChair3", 10, -3.6, Y3, 1)
deco(box(tower, "Desk3_Logbook", 10, Y3 + 3.2, -6, 1.6, 0.3, 1.2, Color3.fromRGB(70, 60, 120)))
barrel(tower, "Oil3_A", -10, 3, Y3)
barrel(tower, "Oil3_B", -10, 5.6, Y3)
barrel(tower, "Oil3_C", 10, 3, Y3)
coil(tower, "Coil3", 9.5, 9.5, Y3)
box(tower, "Telescope3_Stand", 17, Y3 + 1.8, -10, 0.4, 3.6, 0.4, BLACK)
deco(box(tower, "Telescope3_Tube", 17, Y3 + 3.9, -10.4, 0.9, 0.9, 3.6, Color3.fromRGB(200, 160, 70)))
barrel(tower, "Oil3_G", -18, -4, Y3)
barrel(tower, "Oil3_H", -19.8, -1.6, Y3)
for i = 0, 5 do
	local theta = i * math.pi / 3 + math.pi / 6
	local lx, lz = 21 * math.sin(theta), 21 * math.cos(theta)
	box(tower, `GalleryPost_{i}`, lx, Y3 + 2.5, lz, 0.4, 5, 0.4, BLACK)
	local gl = deco(box(tower, `GalleryBulb_{i}`, lx, Y3 + 5.4, lz, 1.2, 1.2, 1.2, LAMP_GLOW))
	gl.Material = Enum.Material.Neon
end

-- Spawn markers -------------------------------------------------------------------------------------------------------
local creatureSpawns = fresh("Spawns", "Creature")
local relicSpawns = fresh("Spawns", "Relic")
local patrolSpawns = fresh("Spawns", "Lamplighter")
local glitchSpawns = fresh("Spawns", "Glitch")
local function marker(folder: any, name: string, lx: number, lz: number, y: number, color: Color3, tier: number)
	local m = part(folder, name, Vector3.new(2, 0.2, 2), Vector3.new(TX + lx, y + 0.1, TZ + lz), color)
	m:SetAttribute("Room", `Story {tier}`)
	m:SetAttribute("Tier", tier)
	m.Transparency = 0.6
	m.CanCollide = false
	m.CanQuery = false
end
local CREATURE_COLOR = Color3.fromRGB(179, 71, 240)
local RELIC_COLOR = Color3.fromRGB(150, 110, 70)
-- Story 1 (tier 1): the sides of the cottage
marker(creatureSpawns, "S1_C1", -19, 6, Y1, CREATURE_COLOR, 1)
marker(creatureSpawns, "S1_C2", 18, 14, Y1, CREATURE_COLOR, 1)
marker(relicSpawns, "S1_R1", -22, 14, Y1, RELIC_COLOR, 1)
marker(relicSpawns, "S1_R2", 22, 6, Y1, RELIC_COLOR, 1)
marker(relicSpawns, "S1_R3", 4, 14, Y1, RELIC_COLOR, 1)
-- Story 2 (tier 2)
marker(creatureSpawns, "S2_C1", 10, 9.5, Y2, CREATURE_COLOR, 2)
marker(creatureSpawns, "S2_C2", -15, 1, Y2, CREATURE_COLOR, 2)
marker(relicSpawns, "S2_R1", 10, -3, Y2, RELIC_COLOR, 2)
marker(relicSpawns, "S2_R2", -14, 9, Y2, RELIC_COLOR, 2)
marker(relicSpawns, "S2_R3", 0, -13, Y2, RELIC_COLOR, 2)
-- Story 3 (tier 3): creatures on the gallery, the best relics inside the lantern room around the lamp
marker(creatureSpawns, "S3_C1", -17, 4, Y3, CREATURE_COLOR, 3)
marker(creatureSpawns, "S3_C2", 17, 4, Y3, CREATURE_COLOR, 3)
marker(relicSpawns, "S3_R1", -8, 9, Y3, RELIC_COLOR, 3)
marker(relicSpawns, "S3_R2", 8, 9, Y3, RELIC_COLOR, 3)
marker(relicSpawns, "S3_R3", -9, -5, Y3, RELIC_COLOR, 3)
-- The Lamplighter walks two spots on every story, bottom to top.
-- The Lamplighter's ROUTE: he walks these in order, in a loop, in straight lines (LamplighterService does no pathfinding for patrols), so every
-- straight segment must be clear: up Ramp1 to story 2, along the north side to Ramp2, up to the lantern room, round it, and back down.
-- {x, z, floor y, story}. Never put a point where a ramp is overhead (a ramp's underside is lower than he is tall).
local patrols: { { number } } = {
	{ 4, -4, Y1, 1 }, { 0, 16, Y1, 1 }, { 0, -15, Y1, 1 }, { -8, -15, Y1, 1 }, -- story 1, then to the foot of Ramp1
	{ -8, 11.5, Y2, 2 }, { -2, 12, Y2, 2 }, { 5.5, 3, Y2, 2 }, { 5.5, -10, Y2, 2 }, { 5.5, 16, Y2, 2 }, { 0, 16, Y2, 2 }, -- up Ramp1, around story 2, to the foot of Ramp2
	{ 0, -11, Y3, 3 }, { 6.5, -11, Y3, 3 }, { 6.5, 13, Y3, 3 }, { -6.5, 13, Y3, 3 }, { -6.5, -11, Y3, 3 }, { 0, -11, Y3, 3 }, -- up Ramp2, around the lamp
	{ 0, 16, Y2, 2 }, { 5.5, 16, Y2, 2 }, { 5.5, 3, Y2, 2 }, { -2, 12, Y2, 2 }, { -8, 11.5, Y2, 2 }, { -8, -15, Y1, 1 }, { 0, -15, Y1, 1 }, -- and back down
}
for i, p in patrols do
	marker(patrolSpawns, `Patrol_{string.format("%02d", i)}`, p[1], p[2], p[3], Color3.fromRGB(255, 80, 80), p[4])
end

-- GL1TCH event pieces: the Kitten on story 2, the portal in the cottage, the front-door barrier.
local kittenMarker = part(glitchSpawns, "KittenSpot", Vector3.new(2, 0.2, 2), Vector3.new(TX + 12, Y2 + 0.1, TZ - 4), Color3.fromRGB(20, 20, 31))
kittenMarker.Transparency = 0.6
kittenMarker.CanCollide = false
kittenMarker.CanQuery = false
local portal = part(house, "Portal", Vector3.new(0.3, 12, 12), Vector3.new(TX + 16, GROUND + 0.25, TZ - 12), Color3.fromRGB(60, 255, 208))
portal.Shape = Enum.PartType.Cylinder
portal.CFrame = CFrame.new(TX + 16, GROUND + 0.25, TZ - 12) * CFrame.Angles(0, 0, math.pi / 2)
portal.Transparency = 1
portal.CanCollide = false
portal.CanQuery = false
portal.CanTouch = false
portal.Material = Enum.Material.Neon
local blocker = part(house, "ExitBlocker", Vector3.new(DOOR_W + 4, H1 - 2, 1.5), Vector3.new(TX, GROUND + (H1 - 2) / 2, TZ - A1), Color3.fromRGB(255, 80, 80))
blocker.Transparency = 1
blocker.CanCollide = false
blocker.CanQuery = false
blocker.Material = Enum.Material.Neon

-- The level is open water: remove the template Baseplate (a 2048-stud grey slab would hide the sea and the stilts).
local baseplate: any = Workspace:FindFirstChild("Baseplate")
if baseplate then
	baseplate:Destroy()
end

-- Dogs spawn in the lobby (builder 75_lobby): turn off any other spawn (like the default one at the origin).
local mapFolder: any = Workspace:FindFirstChild("Map")
local lobby: any = if mapFolder then mapFolder:FindFirstChild("Lobby") else nil
local switchedOff = 0
for _, child in Workspace:GetDescendants() do
	if child:IsA("SpawnLocation") and not (lobby and child:IsDescendantOf(lobby)) then
		(child :: any).Enabled = false
		switchedOff += 1
	end
end

print(`[80_house] lighthouse built: {created} instances; {switchedOff} other spawn(s) switched off. Save the place.`)
return `80_house: {created} instances`
