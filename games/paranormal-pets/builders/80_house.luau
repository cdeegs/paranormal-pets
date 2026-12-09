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

-- The start dock, far south of the Lighthouse. The lobby portal drops you here and the boat is parked alongside: sail north to the Lighthouse dock.
local START_Z = 0
local startDock = part(yard, "StartDock", Vector3.new(14, 0.4, 16), Vector3.new(0, 0, START_Z), Color3.fromRGB(150, 110, 70))
startDock.Material = Enum.Material.WoodPlanks -- top at y = 0.2
local startWalls: { { any } } = {
	{ "StartWallWest", Vector3.new(0.6, 14, 16), Vector3.new(-7.3, 7, START_Z) },
	{ "StartWallSouth", Vector3.new(14, 14, 0.6), Vector3.new(0, 7, START_Z - 8.3) },
	{ "StartWallNorth", Vector3.new(14, 14, 0.6), Vector3.new(0, 7, START_Z + 8.3) },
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
	local bulb = part(yard, `StartBulb_{dz}`, Vector3.new(1.4, 1.4, 1.4), Vector3.new(-6.5, 5.6, START_Z + dz), LAMP_GLOW)
	bulb.Material = Enum.Material.Neon
	bulb.CanCollide = false
	light(bulb, 24, 1.2, LAMP_GLOW)
end
local startSpot = part(yard, "StartSpot", Vector3.new(4, 0.2, 4), Vector3.new(-1, 0.3, START_Z), Color3.fromRGB(255, 216, 74)) -- BoatService puts every dog here
startSpot.Transparency = 0.7
startSpot.CanCollide = false
startSpot.CanQuery = false
startSpot.CanTouch = false

-- Step-on / step-off posts, so getting between the boat and the docks never depends on the boat sitting just right.
-- BoatService wires the prompts: "StepOff" puts you on the lighthouse dock, "StepOn" puts you on the boat's deck.
local dockSpot = part(yard, "DockSpot", Vector3.new(4, 0.2, 4), Vector3.new(-2, 0.3, DOCK_Z), Color3.fromRGB(255, 216, 74))
dockSpot.Transparency = 1
dockSpot.CanCollide = false
dockSpot.CanQuery = false
dockSpot.CanTouch = false
local function postWithPrompt(name: string, x: number, z: number, promptName: string, action: string, key: any)
	local post = part(yard, name, Vector3.new(0.6, 4, 0.6), Vector3.new(x, 2.2, z), Color3.fromRGB(40, 40, 46))
	local knob = part(yard, `{name}_Light`, Vector3.new(1.2, 1.2, 1.2), Vector3.new(x, 4.6, z), LAMP_GLOW)
	knob.Material = Enum.Material.Neon
	knob.CanCollide = false
	local pr: any = Instance.new("ProximityPrompt")
	pr.Name = promptName
	pr.ActionText = action
	pr.ObjectText = "Dock"
	pr.KeyboardKeyCode = key
	pr.HoldDuration = 0.2
	pr.MaxActivationDistance = 30
	pr.RequiresLineOfSight = false
	pr.Parent = post
	created += 1
end
postWithPrompt("DockPost_Off", -5.8, DOCK_Z + 6, "StepOff", "Climb onto the dock", Enum.KeyCode.E)
postWithPrompt("DockPost_On", -5.8, DOCK_Z - 6, "StepOn", "Back on the boat", Enum.KeyCode.F)
postWithPrompt("StartPost_On", -5.8, START_Z + 6, "StepOn", "Hop on the boat", Enum.KeyCode.E)

-- The boat ("Van" is the name the server looks for): a drivable bank. It waits at the start dock. Sit at the helm (G), drive with W A S D; carry loot onto the deck
-- and it banks. Its BankZone moves with it. BoatService drives it; everything is welded to the Hull and nothing is anchored.
local BOAT_X, BOAT_Z = 14, START_Z + 2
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
		bp.CanQuery = false -- the camera can see through it (the wheelhouse must not block the view while you drive)
	end
	return bp
end
local hull = boatPart("Hull", Vector3.new(12, 2.7, 26), 0, -1.15, 0, HULL_COLOR)
local bow = boatPart("Bow", Vector3.new(8.5, 2.6, 8.5), 0, -1.2, -13, HULL_COLOR) -- a hair lower than the hull, so their tops never share a surface
bow.Orientation = Vector3.new(0, 45, 0)
local bowDeck = boatPart("BowDeck", Vector3.new(8.5, 0.1, 8.5), 0, 0.21, -13, Color3.fromRGB(150, 110, 70))
bowDeck.Orientation = Vector3.new(0, 45, 0)
boatPart("Stripe", Vector3.new(12.2, 0.8, 26.2), 0, -0.4, 0, WHITE, false)
local deckBoards = boatPart("Deck", Vector3.new(11, 0.2, 25), 0, 0.12, 0, Color3.fromRGB(150, 110, 70))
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
seat.CFrame = CFrame.new(BOAT_X, 0.6, BOAT_Z - 4) * CFrame.Angles(0, math.pi, 0)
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
-- A screwpile lighthouse, 3 stories, like the reference photo: a white hexagonal cottage with a wraparound railed balcony and a wide red hip
-- roof (story 1), a smaller white story with a red roof edge and a gallery rail (story 2), and a black lantern room on top with a spinning lamp
-- (story 3). Ramps join the stories. Loot markers carry Tier = story number (best loot at the top, Pets/TierRules).
-- A hexagon here has flat faces to the north and south. A = apothem (centre to the middle of a flat face). Local coordinates (lx, lz) are measured from
-- the tower centre; the front door is on the south face (z = -A1 local).
local house = fresh("Map", "House")
local TX, TZ = TOWER_X, TOWER_Z
local A1, A2, A3 = 26, 18, 12
local H1, H2, H3 = 16, 14, 10
local Y1 = GROUND
local Y2 = Y1 + H1
local Y3 = Y2 + H2
local DOOR_W = 8
local BLACK = Color3.fromRGB(34, 34, 40)
local AMBER = Color3.fromRGB(255, 190, 100)
local PROP_BROWN = Color3.fromRGB(139, 94, 60)
local floorColor = Color3.fromRGB(150, 128, 104)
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
		local py = baseY + height / 2
		if door and i == 3 then
			local piece = (length - DOOR_W) / 2
			for _, side in { -1, 1 } do
				local off = side * (DOOR_W / 2 + piece / 2)
				local p = part(parent, `{name}_{i}_{side}`, Vector3.new(piece, height, thick), Vector3.new(px + off, py, pz), color)
				p.CFrame = CFrame.new(px + off, py, pz) * CFrame.Angles(0, theta, 0)
				finish(p, noCollide, material, transparency)
			end
		else
			local p = part(parent, `{name}_{i}`, Vector3.new(length, height, thick), Vector3.new(px, py, pz), color)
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
				finish(win, true, Enum.Material.Neon, 0.35)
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
local function ramp(parent: any, name: string, x: number, zBottom: number, zTop: number, yBottom: number, rise: number)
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
		rail.CanCollide = false
	end
end

local tower: any = Instance.new("Folder")
tower.Name = "Lighthouse"
tower.Parent = house
created += 1

cylinder(tower, "Foundation", 74, 0.5, TX, DECK_Y - 0.6, TZ, Color3.fromRGB(110, 110, 118), Enum.Material.Slate)

-- Story 1: the white cottage, a railed balcony all around (the platform is its floor), a wide red hip roof ------------------------
hexWall(tower, "Wall1", A1, H1 - 0.1, 1.5, WHITE, Y1, true)
hexWall(tower, "Balcony", 33, 3, 0.4, WHITE, Y1, true) -- railing around the cottage; the staircase arrives at the gap in the south
windows(tower, "S1", A1, Y1 + 8, { -8, 8 }, true)
hexWall(tower, "Roof1A", 34, 1.6, 4, ROOF_RED, Y2 - 4.8, false, true) -- the hip roof steps up toward the cottage walls
hexWall(tower, "Roof1B", 31.5, 1.6, 5, RED, Y2 - 3.2, false, true)
hexWall(tower, "Roof1C", 28.5, 1.6, 5, ROOF_RED, Y2 - 1.8, false, true)
part(tower, "DoorLintel", Vector3.new(DOOR_W + 3, 1.2, 2.4), Vector3.new(TX, Y1 + 12, TZ - A1), RED)
-- Inside: closets to hide in, crates for cover, two hanging lamps.
local function closet(parent: any, name: string, y: number, cx: number, zFront: number)
	box(parent, `{name}_Back`, cx, y + 4, zFront + 3.5, 6.4, 8, 1, PROP_BROWN)
	box(parent, `{name}_W`, cx - 3, y + 4, zFront + 0.9, 1, 8, 5.8, PROP_BROWN)
	box(parent, `{name}_E`, cx + 3, y + 4, zFront + 0.9, 1, 8, 5.8, PROP_BROWN)
	box(parent, `{name}_Roof`, cx, y + 8.2, zFront + 1, 7, 0.4, 6.4, Color3.fromRGB(110, 70, 45))
end
local function crate(parent: any, name: string, lx: number, lz: number, y: number)
	local c = box(parent, name, lx, y + 1.6, lz, 3.2, 3.2, 3.2, Color3.fromRGB(160, 120, 70))
	c.Material = Enum.Material.Wood
end
local function hangingLamp(parent: any, name: string, lx: number, lz: number, y: number)
	local lamp = part(parent, name, Vector3.new(2, 2, 2), Vector3.new(TX + lx, y, TZ + lz), LAMP_GLOW)
	lamp.Material = Enum.Material.Neon
	lamp.CanCollide = false
	light(lamp, 28, 0.8, Color3.fromRGB(255, 165, 85))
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
	box(parent, `{name}_Seat`, lx, y + 1.6, lz, 1.8, 0.3, 1.8, PROP_BROWN)
	box(parent, `{name}_Legs`, lx, y + 0.75, lz, 1.2, 1.4, 1.2, WOOD_DARK)
	box(parent, `{name}_Back`, lx, y + 2.9, lz + backDir * 0.8, 1.8, 2.2, 0.3, PROP_BROWN)
end
local function rug(parent: any, name: string, lx: number, lz: number, y: number, d: number, c1: Color3, c2: Color3)
	deco(cylinder(parent, name, d, 0.15, TX + lx, y + 0.1, TZ + lz, c1, Enum.Material.Fabric))
	deco(cylinder(parent, `{name}_Inner`, d * 0.6, 0.15, TX + lx, y + 0.13, TZ + lz, c2, Enum.Material.Fabric))
end
local function chest(parent: any, name: string, lx: number, lz: number, y: number)
	box(parent, `{name}_Body`, lx, y + 0.9, lz, 3.2, 1.8, 2, PROP_BROWN)
	box(parent, `{name}_Lid`, lx, y + 2.05, lz, 3.3, 0.5, 2.1, WOOD_DARK)
	deco(box(parent, `{name}_Clasp`, lx, y + 1.7, lz - 1.05, 0.5, 0.7, 0.15, Color3.fromRGB(230, 180, 70)))
end
local function sconce(parent: any, name: string, lx: number, lz: number, y: number)
	local sc = deco(box(parent, name, lx, y, lz, 0.8, 1.2, 0.6, LAMP_GLOW))
	sc.Material = Enum.Material.Neon
	light(sc, 16, 0.65, Color3.fromRGB(255, 165, 85))
end
local function painting(parent: any, name: string, lx: number, lz: number, y: number, w: number, h: number, color: Color3)
	deco(box(parent, `{name}_Frame`, lx, y, lz, w + 0.6, h + 0.6, 0.2, Color3.fromRGB(150, 110, 60)))
	deco(box(parent, `{name}_Canvas`, lx, y, lz + 0.15, w, h, 0.15, color))
end
local function stove(parent: any, name: string, lx: number, lz: number, y: number, topY: number)
	box(parent, `{name}_Body`, lx, y + 2, lz, 3.6, 4, 3, Color3.fromRGB(70, 70, 78))
	local fire = deco(box(parent, `{name}_Fire`, lx, y + 1.6, lz - 1.55, 2, 1.6, 0.15, Color3.fromRGB(255, 140, 50)))
	fire.Material = Enum.Material.Neon
	light(fire, 22, 1, Color3.fromRGB(255, 140, 60))
	local height = topY - (y + 4)
	cylinder(parent, `{name}_Chimney`, 1.6, height, TX + lx, y + 4 + height / 2, TZ + lz, Color3.fromRGB(50, 50, 58), Enum.Material.Metal)
end
local function coil(parent: any, name: string, lx: number, lz: number, y: number)
	deco(cylinder(parent, name, 3, 0.5, TX + lx, y + 0.3, TZ + lz, Color3.fromRGB(190, 160, 110), Enum.Material.Fabric))
	deco(cylinder(parent, `{name}_Core`, 1.2, 0.55, TX + lx, y + 0.3, TZ + lz, WOOD_DARK, Enum.Material.Wood))
end

-- A crawl duct (a "vent"): a metal ramp along the X axis with side walls and ribs. Climb it to skip the main ramps.
local DUCT = Color3.fromRGB(78, 84, 98)
local function duct(parent: any, name: string, z: number, width: number, xBottom: number, xTop: number, yBottom: number, rise: number, ribs: { number })
	local run = math.abs(xTop - xBottom)
	local angle = math.atan2(rise, run)
	local length = math.sqrt(rise * rise + run * run)
	local toPlusX = xTop > xBottom
	local midX = (xBottom + xTop) / 2
	local midY = yBottom + rise / 2
	local tilt = if toPlusX then angle else -angle
	local nx = if toPlusX then -math.sin(angle) else math.sin(angle)
	local ny = math.cos(angle)
	local floorPart = part(parent, name, Vector3.new(length, 1, width), Vector3.new(TX + midX - nx * 0.5, midY - ny * 0.5, TZ + z), DUCT)
	floorPart.CFrame = CFrame.new(TX + midX - nx * 0.5, midY - ny * 0.5, TZ + z) * CFrame.Angles(0, 0, tilt)
	floorPart.Material = Enum.Material.DiamondPlate
	for _, side in { -1, 1 } do
		local wz = TZ + z + side * (width / 2 + 0.2)
		local wall = part(parent, `{name}_Wall{side}`, Vector3.new(length, 3, 0.4), Vector3.new(TX + midX + nx * 1.5, midY + ny * 1.5, wz), DUCT)
		wall.CFrame = CFrame.new(TX + midX + nx * 1.5, midY + ny * 1.5, wz) * CFrame.Angles(0, 0, tilt)
		wall.Material = Enum.Material.Metal
	end
	for i, x in ribs do
		local surfaceY = yBottom + rise * (x - xBottom) / (xTop - xBottom)
		local rib = part(parent, `{name}_Rib{i}`, Vector3.new(0.5, 0.5, width + 0.8), Vector3.new(TX + x, surfaceY + 3.4, TZ + z), DUCT)
		rib.Material = Enum.Material.Metal
		rib.CanCollide = false
	end
	-- the opening at the bottom end: a dark frame and loose slats you can walk through
	local frameX = TX + xBottom + (if toPlusX then -0.3 else 0.3)
	deco(part(parent, `{name}_FrameTop`, Vector3.new(0.5, 0.5, width + 1.2), Vector3.new(frameX, yBottom + 3.6, TZ + z), Color3.fromRGB(30, 30, 36)))
	for k = 0, 3 do
		deco(part(parent, `{name}_Slat{k}`, Vector3.new(0.3, 3.2, 0.3), Vector3.new(frameX, yBottom + 1.9, TZ + z - width / 2 + 0.3 + k * ((width - 0.6) / 3)), Color3.fromRGB(30, 30, 36)))
	end
end

-- Story 1 interior: a living room (rug, table and chairs, bookshelves, stove), a barrel corner, a chest, paintings and sconces.
crate(tower, "Crate1_1", -16, -16, Y1)
crate(tower, "Crate1_3", -8, -21, Y1)
crate(tower, "Crate1_4", 20, 10, Y1)
rug(tower, "Rug1", 10, 4, Y1, 14, Color3.fromRGB(150, 50, 50), Color3.fromRGB(220, 190, 110))
table_(tower, "Table1", 10, 4, Y1, 6, 4)
chair(tower, "Chair1_A", 10, 0.6, Y1, -1)
chair(tower, "Chair1_B", 10, 7.4, Y1, 1)
bookshelf(tower, "Shelf1_A", -24, 4, Y1, 6)
bookshelf(tower, "Shelf1_B", -19, 12, Y1, 6)
stove(tower, "Stove1", -22, -8, Y1, Y2 - 2.2)
barrel(tower, "Barrel1_A", 25, 0, Y1)
barrel(tower, "Barrel1_B", 22.6, 2.6, Y1)
barrel(tower, "Barrel1_C", 25, 3.4, Y1)
coil(tower, "Coil1", 22, -2, Y1)
chest(tower, "Chest1", 7, -21, Y1)
painting(tower, "Painting1_A", -12, -25.1, Y1 + 8, 6, 4, Color3.fromRGB(70, 110, 150))
painting(tower, "Painting1_B", 12, -25.1, Y1 + 8, 6, 4, Color3.fromRGB(150, 110, 70))
sconce(tower, "Sconce1_A", -7, -24.9, Y1 + 8)
sconce(tower, "Sconce1_B", 7, -24.9, Y1 + 8)
hangingLamp(tower, "Lamp1_A", 14, 4, Y2 - 3.5)
hangingLamp(tower, "Lamp1_B", -16, -10, Y2 - 3.5)
-- The north vent: a crawl duct along the north wall, from the corner by the bookshelves up to the terrace outside story 2.
duct(tower, "Vent1", 21, 4, -15.5, 15.5, Y1, H1, { -12, -6, 0 })
part(tower, "DoorHeader1", Vector3.new(DOOR_W, H1 - 12.7, 1.5), Vector3.new(TX, Y1 + 12.6 + (H1 - 12.7) / 2, TZ - A1), WHITE)

-- Story 2: the smaller story on top of the cottage: a terrace around it, white walls, a red roof edge ---------------------------------
local RAMP1_X, RAMP1_Z0, RAMP1_Z1 = -8, -14, 10
local RAMP2_X, RAMP2_Z0, RAMP2_Z1 = 0, 14, -10
hexSlab(tower, "Slab2", Y2, A1, { { RAMP1_X - 4.7, RAMP1_X + 4.7, RAMP1_Z0, RAMP1_Z1 - 0.3 }, { 5, 15.3, 18.6, 23.4 } }, floorColor)
hexWall(tower, "TerraceRail", A1 - 0.8, 3, 0.4, WHITE, Y2, false)
hexWall(tower, "Wall2", A2, H2 - 0.1, 1.5, WHITE, Y2, true)
windows(tower, "S2", A2, Y2 + 8, { 0 }, true)
closet(tower, "Closet2_E", Y2, 10, 8)
crate(tower, "Crate2_1", 11, -8, Y2)
crate(tower, "Crate2_2", -15, 4, Y2)
crate(tower, "Crate2_3", -9, -14, Y2)
hangingLamp(tower, "Lamp2_A", 10, -2, Y3 - 3.5)
hangingLamp(tower, "Lamp2_B", -10, 6, Y3 - 3.5)
-- Story 2 interior: a bedroom and study (bunk bed, desk, rug, barrels, telescope, paintings).
rug(tower, "Rug2", 0, -6, Y2, 11, Color3.fromRGB(60, 100, 150), Color3.fromRGB(230, 220, 190))
for _, level in { 0, 1 } do
	local by = Y2 + 1.2 + level * 2.6
	box(tower, `Bunk_Bed{level}`, 15, by, 1, 3, 0.6, 6.4, Color3.fromRGB(70, 110, 170))
	deco(box(tower, `Bunk_Pillow{level}`, 15, by + 0.55, 3.6, 2, 0.5, 1.2, Color3.fromRGB(240, 238, 230)))
end
for _, sx in { -1, 1 } do
	for _, sz in { -1, 1 } do
		box(tower, `Bunk_Post{sx}{sz}`, 15 + sx * 1.6, Y2 + 3, 1 + sz * 3.3, 0.4, 6, 0.4, WOOD_DARK)
	end
end
table_(tower, "Desk2", -13, -8, Y2, 5, 2.4)
chair(tower, "DeskChair2", -13, -5.4, Y2, 1)
deco(box(tower, "Desk2_Book", -14, Y2 + 3.2, -8, 1.2, 0.4, 1.6, Color3.fromRGB(176, 52, 48)))
local deskLamp = deco(box(tower, "Desk2_Lamp", -11.8, Y2 + 3.4, -8, 0.8, 0.8, 0.8, LAMP_GLOW))
deskLamp.Material = Enum.Material.Neon
light(deskLamp, 14, 0.75, Color3.fromRGB(255, 190, 110))
barrel(tower, "Barrel2_A", -16, -3, Y2)
barrel(tower, "Barrel2_B", -13.4, -1.6, Y2)
-- a brass telescope on a stand by the door
box(tower, "Telescope_Stand", 7, Y2 + 1.8, -14.5, 0.4, 3.6, 0.4, WOOD_DARK)
deco(box(tower, "Telescope_Tube", 7, Y2 + 3.9, -14.9, 0.9, 0.9, 3.6, Color3.fromRGB(200, 160, 70)))
local lens = deco(box(tower, "Telescope_Lens", 7, Y2 + 3.9, -16.75, 0.7, 0.7, 0.15, Color3.fromRGB(150, 220, 255)))
lens.Material = Enum.Material.Neon
painting(tower, "Painting2_A", -8, -17.1, Y2 + 7, 4, 3, Color3.fromRGB(110, 150, 90))
painting(tower, "Painting2_B", 8, -17.1, Y2 + 7, 4, 3, Color3.fromRGB(150, 90, 110))
sconce(tower, "Sconce2_A", -3, -16.9, Y2 + 7)
sconce(tower, "Sconce2_B", 3, -16.9, Y2 + 7)
part(tower, "DoorHeader2", Vector3.new(DOOR_W, H2 - 10.1, 1.5), Vector3.new(TX, Y2 + 10 + (H2 - 10.1) / 2, TZ - A2), WHITE)
-- The inside vent: from the north-west corner of this story up to the gallery, beside the lantern room.
duct(tower, "Vent2", 15.55, 3.1, -10.5, 10.5, Y2, H2, { -8, -3 })
ramp(tower, "Ramp1", RAMP1_X, RAMP1_Z0, RAMP1_Z1, Y1, H1)

-- Story 3: a black lantern room on a gallery, with the spinning lamp -------------------------------------------------------------------
hexSlab(tower, "Slab3", Y3, 23, { { RAMP2_X - 4.7, RAMP2_X + 4.7, RAMP2_Z1, RAMP2_Z0 - 11.5 }, { 2.4, 10.9, 14.1, 17.2 } }, Color3.fromRGB(70, 70, 78))
hexWall(tower, "Fascia3A", 21.5, 2.4, 5, RED, Y3 - 4.4, false, true) -- the red edge under the gallery (the roof of story 2)
hexWall(tower, "Fascia3B", 23.4, 1.6, 3, ROOF_RED, Y3 - 3.2, false, true)
hexWall(tower, "GalleryRail", 22.4, 3.2, 0.4, BLACK, Y3, false)
ramp(tower, "Ramp2", RAMP2_X, RAMP2_Z0, RAMP2_Z1, Y2, H2)
hexWall(tower, "LanternBase", A3, 1.4, 1.4, BLACK, Y3, true)
hexWall(tower, "LanternGlass", A3, 7.4, 0.5, AMBER, Y3 + 1.4, true, false, Enum.Material.Neon, 0.5)
hexWall(tower, "LanternBand", A3, 1.2, 1.4, BLACK, Y3 + 8.8, true)
for i = 0, 5 do
	local theta = i * math.pi / 3 + math.pi / 6
	local post = part(tower, `LanternPost_{i}`, Vector3.new(1.2, H3, 1.2), Vector3.new(TX + CORNER * A3 * math.sin(theta), Y3 + H3 / 2, TZ + CORNER * A3 * math.cos(theta)), BLACK)
	post.Material = Enum.Material.Metal
end
local roofCaps: { { any } } = { { "LanternRoofA", 30, 1.4, 10.7 }, { "LanternRoofB", 22, 1.6, 12.2 }, { "LanternCap", 8, 3, 14.5 } }
for _, c in roofCaps do
	local cap = cylinder(tower, c[1], c[2], c[3], TX, Y3 + c[4], TZ, BLACK, Enum.Material.Metal)
	cap.CanCollide = false
end
local antenna = cylinder(tower, "Antenna", 0.6, 10, TX, Y3 + 20, TZ, BLACK, Enum.Material.Metal)
antenna.CanCollide = false

-- The lamp: a pedestal, then a rotor (bulb, cage and two long light beams) that the client spins (Controllers/Pets/LampController).
local LAMP_Z = 6
local pedestal = cylinder(tower, "LampPedestal", 4, 3, TX, Y3 + 1.5, TZ + LAMP_Z, BLACK, Enum.Material.Metal)
local rotor: any = Instance.new("Model")
rotor.Name = "LampRotor"
rotor.Parent = tower
created += 1
local pivot = part(rotor, "Pivot", Vector3.new(0.4, 0.4, 0.4), Vector3.new(TX, Y3 + 5.5, TZ + LAMP_Z), BLACK)
invisible(pivot)
pivot.CanCollide = false
local bulb = cylinder(rotor, "Bulb", 3.6, 4.2, TX, Y3 + 5.5, TZ + LAMP_Z, LAMP_GLOW, Enum.Material.Neon)
bulb.CanCollide = false
light(bulb, 90, 3, LAMP_GLOW)
for _, dy in { -2.4, 2.4 } do
	local cage = cylinder(rotor, `Cage_{dy}`, 5.2, 0.5, TX, Y3 + 5.5 + dy, TZ + LAMP_Z, BLACK, Enum.Material.Metal)
	cage.CanCollide = false
end
for _, dir in { 1, -1 } do
	local beam = part(rotor, `Beam_{dir}`, Vector3.new(3, 3, 120), Vector3.new(TX, Y3 + 5.5, TZ + LAMP_Z + dir * 62), LAMP_GLOW)
	beam.Material = Enum.Material.Neon
	beam.Transparency = 0.7
	beam.CanCollide = false
	beam.CanQuery = false
	beam.CanTouch = false
end
rotor.PrimaryPart = pivot
pedestal.CanCollide = true
-- Story 3 props: the keeper's logbook desk, oil barrels, a telescope and lamp posts on the gallery.
table_(tower, "Desk3", 7, -6, Y3, 4.5, 2.4)
chair(tower, "DeskChair3", 7, -3.6, Y3, 1)
deco(box(tower, "Desk3_Logbook", 7, Y3 + 3.2, -6, 1.6, 0.3, 1.2, Color3.fromRGB(70, 60, 120)))
barrel(tower, "Oil3_A", -10, 3, Y3)
barrel(tower, "Oil3_B", -10, 5.6, Y3)
barrel(tower, "Oil3_C", 10, 3, Y3)
coil(tower, "Coil3", 6, 9, Y3)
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
-- Story 1 (tier 1): the closets and the sides of the cottage
marker(creatureSpawns, "S1_C1", -19, 6, Y1, CREATURE_COLOR, 1)
marker(creatureSpawns, "S1_C2", 18, 14, Y1, CREATURE_COLOR, 1)
marker(relicSpawns, "S1_R1", -22, 14, Y1, RELIC_COLOR, 1)
marker(relicSpawns, "S1_R2", 22, 6, Y1, RELIC_COLOR, 1)
marker(relicSpawns, "S1_R3", 4, 14, Y1, RELIC_COLOR, 1)
-- Story 2 (tier 2)
marker(creatureSpawns, "S2_C1", 10, 9.5, Y2, CREATURE_COLOR, 2)
marker(creatureSpawns, "S2_C2", -15, -4, Y2, CREATURE_COLOR, 2)
marker(relicSpawns, "S2_R1", 14, -6, Y2, RELIC_COLOR, 2)
marker(relicSpawns, "S2_R2", -14, 9, Y2, RELIC_COLOR, 2)
marker(relicSpawns, "S2_R3", 0, -13, Y2, RELIC_COLOR, 2)
-- Story 3 (tier 3): creatures on the gallery, the best relics inside the lantern room around the lamp
marker(creatureSpawns, "S3_C1", -17, 4, Y3, CREATURE_COLOR, 3)
marker(creatureSpawns, "S3_C2", 17, 4, Y3, CREATURE_COLOR, 3)
marker(relicSpawns, "S3_R1", -8, 9, Y3, RELIC_COLOR, 3)
marker(relicSpawns, "S3_R2", 8, 9, Y3, RELIC_COLOR, 3)
marker(relicSpawns, "S3_R3", -9, -5, Y3, RELIC_COLOR, 3)
-- The Lamplighter walks two spots on every story, bottom to top.
local patrols: { { number } } = {
	{ 10, -4, Y1, 1 }, { 0, 16, Y1, 1 },
	{ 8, 4, Y2, 2 }, { 6, -10, Y2, 2 },
	{ 16, 0, Y3, 3 }, { 6, 8, Y3, 3 },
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
