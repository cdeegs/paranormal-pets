--!strict
-- 80_house: EDIT-TIME BUILDER for Paranormal Pets (Batch 4). Run in Studio EDIT mode after 10_pets_layout, then save.
-- Builds the gray-box world (all placeholder, art replaces it in Batch 9):
--   * Workspace.Map.Yard: a floor, the player SpawnLocation, and the Van with its green BankZone disc (the server banks things
--     carried into it; its radius is Config/Expedition.BankZoneRadius, the disc is 10 studs radius to match).
--   * Workspace.Map.House: a one-floor house, 90 x 60 studs, 6 rooms (Parlor, Hall, Kitchen / Library, Bedroom, Nursery) with
--     door gaps between them and one front door on the yard side. No roof, so the camera can see in.
--   * Workspace.Spawns.Creature / Relic: small see-through markers where creatures and relics can appear (2 and 3 per room).
--   * Map.House.Portal (a see-through disc in the Library, hidden until the GL1TCH event) and Map.House.ExitBlocker (an invisible
--     barrier across the front door that turns solid during the event). Spawns.Glitch: one marker in the Nursery for the Kitten.
--   * Workspace.Spawns.Lamplighter: one patrol marker in the middle of each room (Patrol_1 .. Patrol_6, he walks them in order).
-- Layout (studs): yard floor x -50..50, z 70..170; house x -45..45, z 170..230. Ground top is y = 0.2.
-- Idempotent: it empties Map.Yard, Map.House and the two spawn folders (builder-owned) and rebuilds them.
-- It also switches OFF any other SpawnLocation in Workspace so everyone spawns in the yard. No scripts, no waits.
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
			part(parent, `{name}_{i}`, size, pos, Color3.fromRGB(120, 112, 128))
		end
	end
end

-- Yard -------------------------------------------------------------------------------------------------------------
local yard = fresh("Map", "Yard")
part(yard, "Floor", Vector3.new(100, 0.4, 100), Vector3.new(0, 0, 120), Color3.fromRGB(86, 120, 82))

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

local van: any = Instance.new("Model")
van.Name = "Van"
van.Parent = yard
created += 1
local body = part(van, "Body", Vector3.new(8, 6, 16), Vector3.new(30, GROUND + 3, 95), Color3.fromRGB(235, 235, 240))
part(van, "Cab", Vector3.new(8, 4, 5), Vector3.new(30, GROUND + 2, 84), Color3.fromRGB(60, 190, 255))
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

-- House ------------------------------------------------------------------------------------------------------------
local house = fresh("Map", "House")
part(house, "Floor", Vector3.new(90, 0.4, 60), Vector3.new(0, 0, 200), Color3.fromRGB(150, 128, 104))
-- Outer walls. The front (south, z = 170) has the door at x = 0.
wall(house, "FrontWall", true, 170, -45, 45, { 0 })
wall(house, "BackWall", true, 230, -45, 45, {})
wall(house, "WestWall", false, -45, 170, 230, {})
wall(house, "EastWall", false, 45, 170, 230, {})
-- Inner walls: two columns split (x = -15, 15) with doors in each row, one row split (z = 200) with a door in each column.
wall(house, "SplitWest", false, -15, 170, 230, { 185, 215 })
wall(house, "SplitEast", false, 15, 170, 230, { 185, 215 })
wall(house, "RowSplit", true, 200, -45, 45, { -30, 0, 30 })

-- Props (Batch 9): a few blocky furniture pieces per room, kept clear of the doors and spawn markers. Names say what they are.
local PROP_BROWN = Color3.fromRGB(139, 94, 60)
type Prop = { name: string, x: number, z: number, size: Vector3, color: Color3 }
local props: { Prop } = {
	{ name = "Sofa", x = -39, z = 196, size = Vector3.new(6, 2.2, 2.5), color = Color3.fromRGB(176, 76, 96) },
	{ name = "SideTable", x = -21, z = 174, size = Vector3.new(3, 1.6, 3), color = PROP_BROWN },
	{ name = "CoatRack", x = -11, z = 174, size = Vector3.new(1, 5, 1), color = PROP_BROWN },
	{ name = "Plant", x = 11, z = 174, size = Vector3.new(2, 3.5, 2), color = Color3.fromRGB(70, 140, 80) },
	{ name = "Counter", x = 42.5, z = 185, size = Vector3.new(2.5, 3, 10), color = Color3.fromRGB(200, 200, 210) },
	{ name = "KitchenTable", x = 21, z = 195, size = Vector3.new(4, 1.8, 4), color = PROP_BROWN },
	{ name = "Bookshelf", x = -30, z = 229, size = Vector3.new(12, 8, 1.5), color = Color3.fromRGB(110, 70, 45) },
	{ name = "ReadingChair", x = -41, z = 205, size = Vector3.new(3, 2.4, 3), color = Color3.fromRGB(80, 100, 150) },
	{ name = "Bed", x = 9, z = 223, size = Vector3.new(5, 1.6, 8), color = Color3.fromRGB(230, 220, 240) },
	{ name = "Nightstand", x = -4, z = 228, size = Vector3.new(2, 1.8, 2), color = PROP_BROWN },
	{ name = "Crib", x = 39, z = 224, size = Vector3.new(4, 2.6, 6), color = Color3.fromRGB(245, 235, 210) },
	{ name = "ToyBox", x = 20, z = 225, size = Vector3.new(3, 2, 3), color = Color3.fromRGB(240, 180, 60) },
}
for _, def in props do
	part(house, def.name, def.size, Vector3.new(def.x, GROUND + def.size.Y / 2, def.z), def.color)
end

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
for _, room in rooms do
	local name, cx, cz = room.name, room.x, room.z
	for i, o in CREATURE_OFFSETS do
		local m = part(creatureSpawns, `{name}_C{i}`, Vector3.new(2, 0.2, 2), Vector3.new(cx + o.X, GROUND + 0.1, cz + o.Y), Color3.fromRGB(179, 71, 240))
		m:SetAttribute("Room", name)
		m.Transparency = 0.6
		m.CanCollide = false
		m.CanQuery = false
	end
	for i, o in RELIC_OFFSETS do
		local m = part(relicSpawns, `{name}_R{i}`, Vector3.new(2, 0.2, 2), Vector3.new(cx + o.X, GROUND + 0.1, cz + o.Y), Color3.fromRGB(150, 110, 70))
		m:SetAttribute("Room", name)
		m.Transparency = 0.6
		m.CanCollide = false
		m.CanQuery = false
	end
end

for i, room in rooms do
	local m = part(patrolSpawns, `Patrol_{i}`, Vector3.new(2, 0.2, 2), Vector3.new(room.x, GROUND + 0.1, room.z), Color3.fromRGB(255, 80, 80))
	m:SetAttribute("Room", room.name)
	m.Transparency = 0.6
	m.CanCollide = false
	m.CanQuery = false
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

print(`[80_house] yard, van, house and spawn markers built: {created} instances; {switchedOff} other spawn(s) switched off. Save the place.`)
return `80_house: {created} instances`
