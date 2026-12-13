-- GreenhouseArt: builds map 3, the Overgrown Greenhouse, out of voxel Parts. It lives in ServerStorage.GreenhouseArt; the copy in the
-- repo is tools/blender/GreenhouseArt_module.luau. Everything is made by this script, so to change the map change the numbers here and
-- run it again:
--   Edit mode, command bar:  require(game.ServerStorage.GreenhouseArt).apply()   then save.     Remove:  require(game.ServerStorage.GreenhouseArt).revert()
-- It makes:
--   Workspace.Map3.Greenhouse   the map (a Model): Grounds, Walls, Hedges, Beds, Props, Roof, Colliders, PointLights (art and collision),
--                               Vines (one Model per vine wall, tag "VineWall", attributes InsideCenter / InsideSize), Lanterns (PostNN
--                               markers where a lantern hangs), Spawns.Creature / Relic / Patrol, BankZone (the garden cart), SpawnPoint.
--   Workspace.Map3.LobbyPortal  the green portal in the cemetery lobby (PortalTrigger, PortalSign).
--   ServerStorage.Monsters.Gardener   her model (GardenerService clones it).
-- Local map coordinates: +x east, -z is "in" (dogs arrive at the gate facing -z). The floor is y = 0. No door is on x = 0.
local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local M = {}

local ORIGIN = Vector3.new(3000, 0, 0) -- far east of the lighthouse (0), the lobby (1500) and the carnival (-1500)
local PORTAL = Vector3.new(1542, 0.1, 84) -- in the cemetery lobby, right of the lighthouse portal (the carnival's is on its left)

local rgb = Color3.fromRGB
local SMOOTH = Enum.Material.SmoothPlastic
local STONE = rgb(92, 98, 110)
local STONE2 = rgb(74, 80, 92)
local MOSS = rgb(70, 104, 84)
local SOIL = rgb(70, 48, 36)
local IRON = rgb(36, 40, 44)
local GLASS = rgb(150, 220, 210)
local WOOD = rgb(110, 78, 50)
local WOOD2 = rgb(134, 96, 60)
local GRASS = rgb(30, 54, 42)
local LEAVES = { rgb(46, 110, 60), rgb(58, 134, 70), rgb(38, 92, 58), rgb(72, 150, 84) }
local BLOOMS = { rgb(255, 130, 190), rgb(255, 220, 110), rgb(190, 140, 255), rgb(240, 240, 255), rgb(120, 240, 230) }

local rng = Random.new(7)
local base = ORIGIN
local count = 0

local function leaf(): Color3
	return LEAVES[rng:NextInteger(1, #LEAVES)]
end

local function bloom(): Color3
	return BLOOMS[rng:NextInteger(1, #BLOOMS)]
end

-- One box from its corners (local coordinates).
local function P(parent: Instance, name: string, x0: number, x1: number, y0: number, y1: number, z0: number, z1: number, color: Color3, material: Enum.Material?, props: { [string]: any }?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = Vector3.new(math.abs(x1 - x0), math.abs(y1 - y0), math.abs(z1 - z0))
	p.Position = base + Vector3.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)
	p.Color = color
	p.Material = material or SMOOTH
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if props then
		for k, v in props do
			(p :: any)[k] = v
		end
	end
	p.Parent = parent
	count += 1
	if count % 250 == 0 then
		task.wait()
	end
	return p
end

local DECOR = { CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }
local GHOST = { CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Transparency = 1 }
local WALL = { Transparency = 1, CastShadow = false, CanQuery = true }

local function folder(parent: Instance, name: string): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

-- Calls fn(s0, s1) for each piece of [a, b] that is not in a gap.
local function runs(a: number, b: number, gaps: { { number } }, fn: (number, number) -> ())
	table.sort(gaps, function(g1, g2)
		return g1[1] < g2[1]
	end)
	local at = a
	for _, g in gaps do
		if g[1] > at then
			fn(at, g[1])
		end
		at = math.max(at, g[2])
	end
	if at < b then
		fn(at, b)
	end
end

-- A hedge wall on a stone planter. axis "x": it runs along x at z = fixed. axis "z": along z at x = fixed.
local function hedge(parent: Instance, axis: string, fixed: number, a: number, b: number, gaps: { { number } })
	runs(a, b, gaps, function(s0: number, s1: number)
		if axis == "x" then
			P(parent, "Planter", s0, s1, 0, 2, fixed - 1.5, fixed + 1.5, STONE2)
		else
			P(parent, "Planter", fixed - 1.5, fixed + 1.5, 0, 2, s0, s1, STONE2)
		end
		local at = s0
		while at < s1 do
			local to = math.min(s1, at + 4)
			local h = 6 + rng:NextInteger(0, 2)
			local c = leaf()
			local chunk
			if axis == "x" then
				chunk = P(parent, "Hedge", at, to, 2, h, fixed - 1.3, fixed + 1.3, c, Enum.Material.Grass)
			else
				chunk = P(parent, "Hedge", fixed - 1.3, fixed + 1.3, 2, h, at, to, c, Enum.Material.Grass)
			end
			if rng:NextNumber() < 0.35 then
				local q = chunk.Position - base
				P(parent, "Bloom", q.X - 0.3, q.X + 0.3, h, h + 0.6, q.Z - 0.3, q.Z + 0.3, bloom(), Enum.Material.Neon, DECOR)
			end
			at = to
		end
	end)
end

-- A vine wall that fills a gap: stacked 2-stud vine blocks, with a flower here and there. The Gardener walks through it.
local function vine(parent: Instance, name: string, axis: string, fixed: number, a: number, b: number, insideCenter: Vector3, insideSize: Vector3)
	local m = Instance.new("Model")
	m.Name = name
	local at = a
	while at < b do
		local to = math.min(b, at + 2)
		for y = 0, 6, 2 do
			local top = y + 2 + (if y == 6 then rng:NextInteger(0, 1) else 0)
			local block
			if axis == "x" then
				block = P(m, "Vine", at, to, y, top, fixed - 1, fixed + 1, leaf(), Enum.Material.Grass)
			else
				block = P(m, "Vine", fixed - 1, fixed + 1, y, top, at, to, leaf(), Enum.Material.Grass)
			end
			block.CollisionGroup = "Vine"
			local pass = Instance.new("PathfindingModifier")
			pass.PassThrough = true
			pass.Parent = block
		end
		at = to
	end
	m:SetAttribute("InsideCenter", base + insideCenter)
	m:SetAttribute("InsideSize", insideSize)
	m:SetAttribute("Open", false)
	CollectionService:AddTag(m, "VineWall")
	m.Parent = parent
end

-- A planting bed: a stone box of soil with plants on top.
local function bed(parent: Instance, x0: number, x1: number, z0: number, z1: number)
	P(parent, "Bed", x0, x1, 0, 1.6, z0, z1, STONE)
	P(parent, "Soil", x0 + 0.5, x1 - 0.5, 1.6, 1.9, z0 + 0.5, z1 - 0.5, SOIL, nil, DECOR)
	local x = x0 + 1
	while x < x1 - 1 do
		local z = z0 + 1
		while z < z1 - 1 do
			if rng:NextNumber() < 0.6 then
				local h = rng:NextInteger(1, 3)
				P(parent, "Plant", x, x + 1, 1.9, 1.9 + h, z, z + 1, leaf(), Enum.Material.Grass, DECOR)
				if rng:NextNumber() < 0.5 then
					P(parent, "Bloom", x, x + 1, 1.9 + h, 2.9 + h, z, z + 1, bloom(), Enum.Material.Neon, DECOR)
				end
			end
			z += 2
		end
		x += 2
	end
end

local function marker(parent: Instance, name: string, x: number, y: number, z: number, tier: number?): Part
	local p = P(parent, name, x - 1, x + 1, y - 0.1, y + 0.1, z - 1, z + 1, STONE, nil, GHOST)
	if tier then
		p:SetAttribute("Tier", tier)
	end
	return p
end

local function light(parent: Instance, x: number, y: number, z: number, color: Color3, range: number, brightness: number)
	local p = P(parent, "Light", x - 0.5, x + 0.5, y - 0.5, y + 0.5, z - 0.5, z + 0.5, color, nil, GHOST)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Shadows = false
	l.Parent = p
end

local function beam(parent: Instance, from: Vector3, to: Vector3, thick: number)
	local p = Instance.new("Part")
	p.Name = "Rib"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Color = IRON
	p.Material = Enum.Material.Metal
	p.Size = Vector3.new(thick, thick, (to - from).Magnitude)
	p.CFrame = CFrame.lookAt(base + (from + to) / 2, base + to)
	p.Parent = parent
end

-- ===== The two new wings (2026-12-13): plain-block art in the Wings folder; the Blender meshes never hide it. =====
-- A wall or pillar that dogs can bump into is recorded here, so a cage or a lantern post is never placed inside one (checked at the end).
local solids: { { number } } = {}
local function S(parent: Instance, name: string, x0: number, x1: number, y0: number, y1: number, z0: number, z1: number, color: Color3, material: Enum.Material?, props: { [string]: any }?): Part
	table.insert(solids, { math.min(x0, x1), math.max(x0, x1), math.min(z0, z1), math.max(z0, z1) })
	return P(parent, name, x0, x1, y0, y1, z0, z1, color, material, props)
end

local function wallHedge(parent: Instance, axis: string, fixed: number, a: number, b: number, gaps: { { number } })
	hedge(parent, axis, fixed, a, b, gaps)
	runs(a, b, gaps, function(s0: number, s1: number)
		if axis == "x" then
			table.insert(solids, { s0, s1, fixed - 1.5, fixed + 1.5 })
		else
			table.insert(solids, { fixed - 1.5, fixed + 1.5, s0, s1 })
		end
	end)
end

local function nookVine(vines: Folder, name: string, axis: string, fixed: number, a: number, b: number, inside: Vector3, size: Vector3)
	vine(vines, name, axis, fixed, a, b, inside, size)
	local m = vines:FindFirstChild(name)
	if m then
		m:SetAttribute("Wing", true)
	end
end

local function buildWings(map: Model, vines: Folder, lanterns: Folder, creature: Folder, relic: Folder, lights: Folder)
	local wings = folder(map, "Wings")
	local MOSSY = rgb(48, 86, 72)
	local CAVE = rgb(58, 50, 78)
	local CAVE2 = rgb(44, 36, 64)
	local SPORE = { rgb(190, 120, 255), rgb(120, 240, 230), rgb(255, 130, 210), rgb(150, 150, 255) }
	local function spore(): Color3
		return SPORE[rng:NextInteger(1, #SPORE)]
	end
	local function post(i: number, x: number, z: number)
		S(wings, "LanternPole", x + 1.4, x + 2, 0, 7, z - 0.3, z + 0.3, IRON, Enum.Material.Metal)
		P(wings, "LanternArm", x - 0.3, x + 2, 6.4, 7, z - 0.3, z + 0.3, IRON, Enum.Material.Metal, DECOR)
		P(wings, "LanternChain", x - 0.1, x + 0.1, 3.5, 6.4, z - 0.1, z + 0.1, IRON, Enum.Material.Metal, DECOR)
		P(wings, "PoleFoot", x + 1, x + 2.4, 0, 0.4, z - 0.7, z + 0.7, STONE2)
		marker(lanterns, string.format("Post%02d", i), x, 2.4, z)
	end
	local function tiles(x0: number, x1: number, z0: number, z1: number, step: number, color: Color3)
		for x = x0, x1 - 2, step do
			for z = z0, z1 - 2, step do
				P(wings, "Stone", x + 0.2, x + step - 0.4, 0.05, 0.12, z + 0.2, z + step - 0.4, if rng:NextNumber() < 0.5 then color else STONE2, nil, DECOR)
			end
		end
	end
	local function bench(x: number, z: number, alongX: boolean)
		if alongX then
			S(wings, "Bench", x - 3, x + 3, 0, 1.6, z - 1, z + 1, WOOD2)
			P(wings, "BenchBack", x - 3, x + 3, 1.6, 3, z + 0.8, z + 1, WOOD, nil, DECOR)
		else
			S(wings, "Bench", x - 1, x + 1, 0, 1.6, z - 3, z + 3, WOOD2)
			P(wings, "BenchBack", x + 0.8, x + 1, 1.6, 3, z - 3, z + 3, WOOD, nil, DECOR)
		end
	end

	-- ===== WEST: the Pond Garden (moss, water, willow, a little maze) =====
	P(wings, "PondFloor", -104, -16, 0, 0.06, 51, 135, MOSSY, Enum.Material.Grass, DECOR)
	tiles(-100, -16, 60, 72, 4, STONE) -- the path in from the garden
	tiles(-36, -28, 72, 132, 4, STONE) -- and the path south to the gazebo
	wallHedge(wings, "z", -104, 50, 135, {})
	wallHedge(wings, "x", 135, -104, -16, {})
	wallHedge(wings, "x", 50, -104, -60, {})
	wallHedge(wings, "z", -16, 104, 135, {})
	-- the pond: a stone rim round a lid of water. Dogs go round it.
	S(wings, "PondRim", -80, -40, 0, 1.6, 80, 110, STONE)
	P(wings, "PondWater", -78, -42, 1.6, 1.8, 82, 108, rgb(70, 200, 190), Enum.Material.Neon, { CanCollide = false, CanQuery = false, CastShadow = false, Transparency = 0.35 })
	for _, lp in { { -74, 86 }, { -66, 98 }, { -58, 90 }, { -50, 100 }, { -72, 102 }, { -48, 86 } } do
		P(wings, "LilyPad", lp[1], lp[1] + 3, 1.8, 1.9, lp[2], lp[2] + 3, leaf(), Enum.Material.Grass, DECOR)
		if rng:NextNumber() < 0.6 then
			P(wings, "Bloom", lp[1] + 1, lp[1] + 2, 1.9, 2.6, lp[2] + 1, lp[2] + 2, bloom(), Enum.Material.Neon, DECOR)
		end
	end
	for _ = 1, 26 do
		local onX = rng:NextNumber() < 0.5
		local x = if onX then rng:NextInteger(-81, -40) else (if rng:NextNumber() < 0.5 then -82 else -39)
		local z = if onX then (if rng:NextNumber() < 0.5 then 79 else 111) else rng:NextInteger(80, 110)
		P(wings, "Reed", x, x + 0.6, 0, rng:NextInteger(3, 6), z, z + 0.6, leaf(), Enum.Material.Grass, DECOR)
	end
	-- the old willow, by the path
	S(wings, "WillowTrunk", -52, -48, 0, 16, 55, 59, WOOD)
	P(wings, "WillowRoot", -55, -45, 0, 1.4, 53, 61, WOOD2, nil, DECOR)
	for _ = 1, 20 do
		local x, y, z = rng:NextInteger(-60, -42), rng:NextInteger(14, 19), rng:NextInteger(52, 62)
		P(wings, "Canopy", x, x + 5, y, y + 4, z, z + 5, leaf(), Enum.Material.Grass, DECOR)
	end
	for _ = 1, 34 do
		local a = rng:NextNumber() * math.pi * 2
		local r = rng:NextNumber() * 9 + 2
		local x, z = -50 + math.cos(a) * r, 57 + math.sin(a) * r
		P(wings, "Strand", x, x + 0.5, rng:NextInteger(2, 8), 16, z, z + 0.5, leaf(), Enum.Material.Grass, DECOR)
	end
	-- the gazebo: four pillars, a roof, a wooden floor
	P(wings, "GazeboFloor", -68, -52, 0, 0.3, 116, 132, WOOD2, nil, DECOR)
	for _, c in { { -68, 116 }, { -53, 116 }, { -68, 131 }, { -53, 131 } } do
		S(wings, "GazeboPillar", c[1], c[1] + 1, 0, 9, c[2], c[2] + 1, STONE)
	end
	P(wings, "GazeboRoof", -70, -50, 9, 9.8, 114, 134, WOOD, nil, DECOR)
	P(wings, "GazeboRoof", -66, -54, 9.8, 10.6, 118, 130, WOOD2, nil, DECOR)
	P(wings, "GazeboRoof", -62, -58, 10.6, 11.4, 122, 126, WOOD, nil, DECOR)
	-- benches, a statue, a little maze in the south-west corner
	bench(-26, 90, false)
	bench(-26, 108, false)
	bench(-90, 78, true)
	S(wings, "StatueBase", -99, -95, 0, 2, 98, 102, STONE)
	S(wings, "StatueBody", -98, -96, 2, 8, 99, 101, STONE2)
	P(wings, "StatueHead", -98.5, -95.5, 8, 10, 98.5, 101.5, STONE2, nil, DECOR)
	wallHedge(wings, "x", 118, -104, -84, { { -100, -92 } })
	wallHedge(wings, "z", -84, 118, 135, { { 126, 134 } })
	wallHedge(wings, "z", -94, 118, 126, {})
	-- two nooks, each shut by a vine wall and opened from a lantern post
	wallHedge(wings, "x", 121, -34, -16, { { -29, -21 } })
	wallHedge(wings, "z", -34, 121, 135, {})
	nookVine(vines, "Vine_PondNookS", "x", 121, -29, -21, Vector3.new(-25, 4, 128), Vector3.new(18, 8, 14))
	post(5, -30, 112)
	wallHedge(wings, "x", 65, -104, -86, { { -99, -91 } })
	wallHedge(wings, "z", -86, 51, 65, {})
	nookVine(vines, "Vine_PondNookN", "x", 65, -99, -91, Vector3.new(-95, 4, 58), Vector3.new(18, 8, 14))
	post(6, -92, 74)
	for _ = 1, 30 do
		local x, z = rng:NextInteger(-102, -18), rng:NextInteger(53, 133)
		P(wings, "Flower", x, x + 0.5, 0, 1.4, z, z + 0.5, leaf(), Enum.Material.Grass, DECOR)
		P(wings, "FlowerHead", x - 0.2, x + 0.7, 1.4, 1.9, z - 0.2, z + 0.7, bloom(), Enum.Material.Neon, DECOR)
	end
	light(lights, -60, 9, 70, rgb(120, 220, 200), 46, 0.75)
	light(lights, -60, 9, 124, rgb(255, 214, 140), 40, 0.7)
	light(lights, -92, 9, 98, rgb(120, 220, 200), 40, 0.7)
	light(lights, -28, 9, 100, rgb(255, 214, 140), 36, 0.7)

	-- ===== EAST: the Mushroom Cellar (purple stone, giant mushrooms, glowing pools) =====
	P(wings, "CellarFloor", 32, 116, 0, 0.06, 51, 135, CAVE2, nil, DECOR)
	tiles(34, 116, 60, 72, 4, CAVE)
	S(wings, "RockWall", 60, 120, 0, 14, 48, 51, CAVE)
	S(wings, "RockWall", 116, 120, 0, 14, 48, 138, CAVE)
	S(wings, "RockWall", 32, 120, 0, 14, 135, 138, CAVE)
	S(wings, "RockWall", 31, 34, 0, 14, 104, 138, CAVE)
	for _ = 1, 24 do
		local x, z = rng:NextInteger(36, 114), rng:NextInteger(54, 132)
		P(wings, "MossPatch", x, x + 2, 0.06, 0.16, z, z + 2, leaf(), Enum.Material.Grass, DECOR)
	end
	-- giant mushrooms: a stem to run round, a cap overhead
	for _, g in { { 50, 100, 6 }, { 70, 78, 7 }, { 88, 112, 8 }, { 104, 70, 6 }, { 62, 122, 5 }, { 96, 92, 5 } } do
		local x, z, r = g[1], g[2], g[3]
		S(wings, "MushroomStem", x - 1.5, x + 1.5, 0, 9, z - 1.5, z + 1.5, rgb(225, 220, 235))
		local c = spore()
		P(wings, "MushroomCap", x - r, x + r, 9, 11.5, z - r, z + r, CAVE, nil, DECOR)
		P(wings, "MushroomCap", x - r + 2, x + r - 2, 11.5, 13, z - r + 2, z + r - 2, CAVE, nil, DECOR)
		P(wings, "CapGlow", x - r + 1, x + r - 1, 8.7, 9, z - r + 1, z + r - 1, c, Enum.Material.Neon, { CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Transparency = 0.45 })
		for _ = 1, 5 do
			local sx, sz = x + rng:NextInteger(-r + 2, r - 3), z + rng:NextInteger(-r + 2, r - 3)
			P(wings, "CapSpot", sx, sx + 1.4, 13, 13.3, sz, sz + 1.4, c, Enum.Material.Neon, DECOR)
		end
		light(lights, x, 7, z, c, 34, 0.6)
	end
	-- rock ridges and stalagmites to hide behind
	for _, rk in { { 58, 74, 92, 95, 6 }, { 76, 79, 98, 112, 7 }, { 40, 52, 76, 79, 5 }, { 84, 100, 64, 67, 6 }, { 44, 56, 112, 115, 6 }, { 100, 103, 100, 120, 7 } } do
		S(wings, "Ridge", rk[1], rk[2], 0, rk[5], rk[3], rk[4], CAVE)
		P(wings, "RidgeMoss", rk[1], rk[2], rk[5], rk[5] + 0.4, rk[3], rk[4], leaf(), Enum.Material.Grass, DECOR)
	end
	for _ = 1, 16 do
		local x, z = rng:NextInteger(36, 112), rng:NextInteger(56, 130)
		if math.abs(z - 66) > 8 then
			local h = rng:NextInteger(3, 7)
			S(wings, "Stalagmite", x, x + 2, 0, h, z, z + 2, CAVE)
			P(wings, "StalagmiteTip", x + 0.5, x + 1.5, h, h + 1.5, z + 0.5, z + 1.5, CAVE2, nil, DECOR)
		end
	end
	-- glowing spore pools and crystals
	for _, pl in { { 36, 78 }, { 66, 106 }, { 84, 84 }, { 108, 108 }, { 48, 126 } } do
		P(wings, "SporePool", pl[1], pl[1] + 6, 0.07, 0.2, pl[2], pl[2] + 5, spore(), Enum.Material.Neon, { CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Transparency = 0.3 })
	end
	for _ = 1, 14 do
		local x, z = rng:NextInteger(36, 112), rng:NextInteger(56, 130)
		local h = rng:NextInteger(2, 4)
		P(wings, "Crystal", x, x + 1, 0, h, z, z + 1, spore(), Enum.Material.Neon, DECOR)
	end
	for _ = 1, 45 do
		local x, z = rng:NextInteger(36, 114), rng:NextInteger(54, 133)
		P(wings, "Stem", x + 0.3, x + 0.7, 0, 0.9, z + 0.3, z + 0.7, rgb(230, 225, 235), nil, DECOR)
		P(wings, "Shroom", x, x + 1, 0.9, 1.5, z, z + 1, spore(), Enum.Material.Neon, DECOR)
	end
	-- two nooks
	wallHedge(wings, "x", 121, 98, 116, { { 103, 111 } })
	wallHedge(wings, "z", 98, 121, 135, {})
	nookVine(vines, "Vine_CellarNookS", "x", 121, 103, 111, Vector3.new(107, 4, 128), Vector3.new(18, 8, 14))
	post(7, 92, 112)
	wallHedge(wings, "x", 65, 98, 116, { { 103, 111 } })
	wallHedge(wings, "z", 98, 51, 65, {})
	nookVine(vines, "Vine_CellarNookN", "x", 65, 103, 111, Vector3.new(107, 4, 58), Vector3.new(18, 8, 14))
	post(8, 92, 78)
	light(lights, 60, 9, 62, rgb(190, 130, 255), 44, 0.7)
	light(lights, 96, 9, 126, rgb(120, 240, 230), 40, 0.7)
	light(lights, 60, 9, 110, rgb(255, 130, 210), 40, 0.6)
	light(lights, 100, 9, 96, rgb(150, 150, 255), 40, 0.6)

	-- ===== pets, treasure =====
	local function cage(i: number, x: number, z: number, tier: number, lockFaces: number?)
		local m = marker(creature, string.format("K%02d", i), x, 0.1, z, tier)
		if lockFaces then
			m:SetAttribute("FixedFacing", true)
			m.CFrame = CFrame.lookAt(m.Position, m.Position + Vector3.new(0, 0, lockFaces))
		end
	end
	cage(14, -34, 84, 1)
	cage(15, -62, 68, 1)
	cage(16, -92, 90, 1)
	cage(17, -94, 126, 1)
	cage(18, -60, 124, 1)
	cage(19, -25, 128, 3, -1)
	cage(20, -95, 58, 2, 1)
	cage(21, 44, 86, 1)
	cage(22, 62, 68, 1)
	cage(23, 80, 100, 1)
	cage(24, 93, 104, 1)
	cage(25, 58, 128, 1)
	cage(26, 107, 128, 3, -1)
	cage(27, 107, 58, 2, 1)
	for i, f in {
		{ -30, 76, 1 }, { -46, 70, 1 }, { -72, 72, 1 }, { -98, 80, 1 }, { -100, 106, 1 }, { -76, 114, 1 }, { -42, 122, 1 }, { -22, 100, 1 },
		{ -100, 56, 2 }, { -22, 126, 3 }, { 40, 72, 1 }, { 52, 58, 1 }, { 70, 70, 1 }, { 84, 58, 1 }, { 90, 88, 1 }, { 78, 118, 1 },
		{ 46, 110, 1 }, { 108, 112, 1 }, { 66, 104, 1 }, { 108, 126, 3 }, { 107, 62, 2 },
	} do
		marker(relic, string.format("F%02d", 15 + i), f[1], 0.6, f[2], f[3])
	end
end

-- Returns the first of these spots that sits inside a solid, or nil.
local function stuckSpot(spots: { { number } }): { number }?
	for _, s in spots do
		for _, r in solids do
			if s[1] >= r[1] - 1.5 and s[1] <= r[2] + 1.5 and s[2] >= r[3] - 1.5 and s[2] <= r[4] + 1.5 then
				return s
			end
		end
	end
	return nil
end

local function buildMap(map: Model)
	base = ORIGIN
	local grounds = folder(map, "Grounds")
	local walls = folder(map, "Walls")
	local hedges = folder(map, "Hedges")
	local beds = folder(map, "Beds")
	local props = folder(map, "Props")
	local roof = folder(map, "Roof")
	local colliders = folder(map, "Colliders")
	local lights = folder(map, "PointLights")
	local vines = folder(map, "Vines")
	local lanterns = folder(map, "Lanterns")
	local spawns = folder(map, "Spawns")
	local creature = folder(spawns, "Creature")
	local relic = folder(spawns, "Relic")
	local patrol = folder(spawns, "Patrol")

	-- Ground: one big dark lawn, the greenhouse's stone floor, the garden path.
	P(grounds, "Ground", -160, 160, -4, 0, -150, 180, GRASS, Enum.Material.Grass)
	P(grounds, "Floor", -60, 60, 0, 0.05, -50, 50, STONE2, nil, DECOR)
	for x = -60, 52, 8 do
		for z = -50, 42, 8 do
			local r = rng:NextNumber()
			if r < 0.45 then
				P(grounds, "Tile", x + 0.3, x + 7.7, 0.05, 0.1, z + 0.3, z + 7.7, if r < 0.2 then STONE else MOSS, nil, DECOR)
			end
		end
	end
	for z = 50, 96, 4 do
		P(grounds, "Path", 4.2, 11.8, 0, 0.06, z + 0.2, z + 3.8, if (z / 4) % 2 == 0 then STONE else STONE2, nil, DECOR)
	end

	-- Outer walls: a low stone wall, glass above it between iron posts. Door: south wall, x 4..12.
	local function outer(axis: string, fixed: number, a: number, b: number, gaps: { { number } })
		runs(a, b, gaps, function(s0: number, s1: number)
			if axis == "x" then
				P(walls, "Base", s0, s1, 0, 3, fixed - 1, fixed + 1, STONE)
				P(colliders, "OuterWall", s0, s1, 3, 30, fixed - 0.5, fixed + 0.5, STONE, nil, WALL)
			else
				P(walls, "Base", fixed - 1, fixed + 1, 0, 3, s0, s1, STONE)
				P(colliders, "OuterWall", fixed - 0.5, fixed + 0.5, 3, 30, s0, s1, STONE, nil, WALL)
			end
			local at = s0
			while at < s1 do
				local to = math.min(s1, at + 8)
				local whole = rng:NextNumber() > 0.18 -- a few panes are broken out
				if axis == "x" then
					P(walls, "Post", at - 0.4, at + 0.4, 3, 16, fixed - 0.4, fixed + 0.4, IRON, Enum.Material.Metal, DECOR)
					if whole then
						P(walls, "Glass", at + 0.4, to - 0.4, 3, 16, fixed - 0.15, fixed + 0.15, GLASS, Enum.Material.Glass, { CanCollide = false, CanQuery = false, CastShadow = false, Transparency = 0.7 })
					end
				else
					P(walls, "Post", fixed - 0.4, fixed + 0.4, 3, 16, at - 0.4, at + 0.4, IRON, Enum.Material.Metal, DECOR)
					if whole then
						P(walls, "Glass", fixed - 0.15, fixed + 0.15, 3, 16, at + 0.4, to - 0.4, GLASS, Enum.Material.Glass, { CanCollide = false, CanQuery = false, CastShadow = false, Transparency = 0.7 })
					end
				end
				at = to
			end
			if axis == "x" then
				P(walls, "Rail", s0, s1, 16, 16.8, fixed - 0.5, fixed + 0.5, IRON, Enum.Material.Metal, DECOR)
			else
				P(walls, "Rail", fixed - 0.5, fixed + 0.5, 16, 16.8, s0, s1, IRON, Enum.Material.Metal, DECOR)
			end
		end)
	end
	outer("x", 50, -60, 60, { { 4, 12 } })
	outer("x", -50, -60, 60, {})
	outer("z", -60, -50, 50, {})
	outer("z", 60, -50, 50, {})
	-- the door frame
	P(walls, "DoorPost", 3, 4, 0, 12, 49, 51, IRON, Enum.Material.Metal)
	P(walls, "DoorPost", 12, 13, 0, 12, 49, 51, IRON, Enum.Material.Metal)
	P(walls, "DoorTop", 3, 13, 12, 13.5, 49, 51, IRON, Enum.Material.Metal, DECOR)

	-- The roof: open iron ribs (the glass is long gone), so the moon shines in and the camera is never blocked.
	for x = -60, 60, 12 do
		beam(roof, Vector3.new(x, 16.4, 50), Vector3.new(x, 26, 0), 0.8)
		beam(roof, Vector3.new(x, 16.4, -50), Vector3.new(x, 26, 0), 0.8)
	end
	beam(roof, Vector3.new(-60, 26, 0), Vector3.new(60, 26, 0), 1)
	for _ = 1, 26 do
		local x, z = rng:NextInteger(-58, 58), rng:NextInteger(-48, 48)
		local top = 26 - math.abs(z) * 0.19
		local len = rng:NextInteger(2, 6)
		P(roof, "Hanging", x, x + 1, top - len, top, z, z + 1, leaf(), Enum.Material.Grass, DECOR)
		if rng:NextNumber() < 0.4 then
			P(roof, "Bloom", x, x + 1, top - len - 1, top - len, z, z + 1, bloom(), Enum.Material.Neon, DECOR)
		end
	end

	-- Inside walls: six rooms. Doors are 8 wide. One door (west, on z = 0) is full of vines.
	hedge(hedges, "z", -20, -50, 50, { { 20, 28 }, { -30, -22 } })
	hedge(hedges, "z", 20, -50, 50, { { 20, 28 }, { -30, -22 } })
	hedge(hedges, "x", 0, -60, 60, { { -44, -36 }, { -12, -4 }, { 36, 44 } })
	vine(vines, "Vine_WestDoor", "x", 0, -44, -36, Vector3.new(-40, 4, 0), Vector3.new(8, 8, 4))
	-- Five nooks, each shut by a vine wall: the best pets wait in them.
	hedge(hedges, "x", 38, -60, -48, { { -57, -51 } })
	hedge(hedges, "z", -48, 38, 50, {})
	vine(vines, "Vine_NookSW", "x", 38, -57, -51, Vector3.new(-54, 4, 44), Vector3.new(10, 8, 10))
	hedge(hedges, "x", 38, 48, 60, { { 51, 57 } })
	hedge(hedges, "z", 48, 38, 50, {})
	vine(vines, "Vine_NookSE", "x", 38, 51, 57, Vector3.new(54, 4, 44), Vector3.new(10, 8, 10))
	hedge(hedges, "x", -38, -60, -48, { { -57, -51 } })
	hedge(hedges, "z", -48, -50, -38, {})
	vine(vines, "Vine_NookNW", "x", -38, -57, -51, Vector3.new(-54, 4, -44), Vector3.new(10, 8, 10))
	hedge(hedges, "x", -38, 48, 60, { { 51, 57 } })
	hedge(hedges, "z", 48, -50, -38, {})
	vine(vines, "Vine_NookNE", "x", -38, 51, 57, Vector3.new(54, 4, -44), Vector3.new(10, 8, 10))
	hedge(hedges, "z", 2, -50, -38, {})
	hedge(hedges, "z", 14, -50, -38, {})
	hedge(hedges, "x", -38, 2, 14, { { 5, 11 } })
	vine(vines, "Vine_NookN", "x", -38, 5, 11, Vector3.new(8, 4, -44), Vector3.new(9, 8, 10))

	-- THE GARDEN GROWS (fun review 2026-12-13, Config/MapRules.Grow): two open doorways that vines grow over during the night, so the
	-- greenhouse shrinks. GardenerService opens them at the start of a night and lets each grow shut at its GrowAt share of the night
	-- (the sprinklers grow them all at once). The west-south one has a lantern post inside its room (-34, 22) so a dog in there can
	-- always open it to get out; nothing is ever shut with a dog in the doorway. Plain vine blocks, kept visible (attribute Wing).
	local grow = folder(map, "GrowVines")
	grow:SetAttribute("Wing", true)
	vine(grow, "Grow_EastNorth", "z", 20, -30, -22, Vector3.new(20, 4, -26), Vector3.new(4, 8, 8))
	vine(grow, "Grow_WestSouth", "z", -20, 20, 28, Vector3.new(-20, 4, 24), Vector3.new(4, 8, 8))
	for name, at in { Grow_EastNorth = 0.3, Grow_WestSouth = 0.7 } do
		local wall = grow:FindFirstChild(name)
		if wall then
			wall:SetAttribute("GrowAt", at)
		end
	end
	-- the sprinklers (Config/MapRules.Sprinklers): brass heads on short pipes; Pets/VineController turns their spray on while they run
	local heads = folder(map, "Sprinklers")
	heads:SetAttribute("Wing", true)
	for i, at in { { 0, -40 }, { 0, 30 }, { -38, -8 }, { 38, 8 } } do
		local x, z = at[1], at[2]
		S(heads, "SprinklerPipe", x - 0.3, x + 0.3, 0, 1.6, z - 0.3, z + 0.3, IRON, Enum.Material.Metal)
		local head = P(heads, "SprinklerHead", x - 0.6, x + 0.6, 1.6, 2.2, z - 0.6, z + 0.6, rgb(200, 160, 70), Enum.Material.Metal, DECOR)
		head.Name = string.format("Sprinkler%02d", i)
		local spray = Instance.new("ParticleEmitter")
		spray.Enabled = false
		spray.Rate = 60
		spray.Lifetime = NumberRange.new(0.8, 1.2)
		spray.Speed = NumberRange.new(14, 20)
		spray.SpreadAngle = Vector2.new(180, 25)
		spray.EmissionDirection = Enum.NormalId.Top
		spray.Acceleration = Vector3.new(0, -30, 0)
		spray.Size = NumberSequence.new(0.25, 0.1)
		spray.Color = ColorSequence.new(Color3.fromRGB(170, 220, 255))
		spray.Transparency = NumberSequence.new(0.3, 1)
		spray.Parent = head
	end

	-- Planting beds (things to run round).
	bed(beds, -16, -10, 34, 46)
	bed(beds, 14, 18, 6, 16)
	bed(beds, -46, -28, 12, 16)
	bed(beds, -46, -28, 30, 34)
	bed(beds, 28, 46, 12, 16)
	bed(beds, 28, 46, 30, 34)
	bed(beds, 28, 46, -16, -12)
	bed(beds, 38, 44, -46, -34)
	bed(beds, -46, -28, -16, -12)
	bed(beds, -44, -38, -46, -34)
	bed(beds, 6, 16, -16, -10)

	-- The pond in the middle of the first room.
	P(props, "PondRim", -5, 5, 0, 1.2, 20, 30, STONE)
	P(props, "PondWater", -4, 4, 1.2, 1.4, 21, 29, rgb(70, 200, 190), Enum.Material.Neon, { CanCollide = false, CanQuery = false, CastShadow = false, Transparency = 0.35 })
	P(props, "LilyPad", -2, 0, 1.4, 1.5, 23, 25, leaf(), nil, DECOR)
	P(props, "LilyPad", 1, 3, 1.4, 1.5, 26, 28, leaf(), nil, DECOR)
	P(props, "Bloom", 1.5, 2.5, 1.5, 2.3, 26.5, 27.5, bloom(), Enum.Material.Neon, DECOR)

	-- The old tree that grew through the roof.
	P(props, "Trunk", -14, -10, 0, 24, -44, -40, WOOD)
	P(props, "Root", -16, -8, 0, 1.5, -46, -38, WOOD2)
	for _ = 1, 22 do
		local x, y, z = rng:NextInteger(-22, -6), rng:NextInteger(20, 30), rng:NextInteger(-50, -36)
		local s = rng:NextInteger(3, 6)
		P(props, "Canopy", x, x + s, y, y + s, z, z + s, leaf(), Enum.Material.Grass, DECOR)
	end

	-- Glowing mushrooms and loose leaves along the walls.
	for _ = 1, 40 do
		local x, z = rng:NextInteger(-57, 56), rng:NextInteger(-47, 46)
		if math.abs(math.abs(x) - 20) > 4 and math.abs(z) > 4 then
			if rng:NextNumber() < 0.5 then
				P(props, "Stem", x + 0.3, x + 0.7, 0, 0.8, z + 0.3, z + 0.7, rgb(230, 230, 220), nil, DECOR)
				P(props, "Mushroom", x, x + 1, 0.8, 1.3, z, z + 1, rgb(120, 240, 230), Enum.Material.Neon, DECOR)
			else
				P(props, "Leaf", x, x + 1, 0.1, 0.3, z, z + 1, leaf(), Enum.Material.Grass, DECOR)
			end
		end
	end

	-- Soft room lights, so a phone can see.
	for _, at in { { -40, 25 }, { 0, 34 }, { 40, 25 }, { -40, -25 }, { 4, -22 }, { 40, -25 } } do
		light(lights, at[1], 11, at[2], rgb(120, 210, 180), 46, 0.75)
	end
	light(lights, 8, 9, 70, rgb(150, 170, 255), 40, 0.7)
	light(lights, 8, 9, 92, rgb(150, 170, 255), 30, 0.7)

	-- Lantern posts: an iron pole with an arm; the lantern hangs from the arm (GardenerService makes the lanterns).
	for i, at in { { 14, 42 }, { 40, -25 }, { -40, -22 }, { -34, 22 } } do
		local x, z = at[1], at[2]
		P(props, "LanternPole", x + 1.4, x + 2, 0, 7, z - 0.3, z + 0.3, IRON, Enum.Material.Metal)
		P(props, "LanternArm", x - 0.3, x + 2, 6.4, 7, z - 0.3, z + 0.3, IRON, Enum.Material.Metal, DECOR)
		P(props, "LanternChain", x - 0.1, x + 0.1, 3.5, 6.4, z - 0.1, z + 0.1, IRON, Enum.Material.Metal, DECOR)
		P(props, "PoleFoot", x + 1, x + 2.4, 0, 0.4, z - 0.7, z + 0.7, STONE2)
		marker(lanterns, string.format("Post%02d", i), x, 2.4, z)
	end

	-- The front garden: fence, gate, and the garden cart you bring pets to.
	local function fence(axis: string, fixed: number, a: number, b: number, gaps: { { number } }?)
		if gaps then
			-- the side fences have a gate-sized gap into each wing
			runs(a, b, gaps, function(s0: number, s1: number)
				fence(axis, fixed, s0, s1)
			end)
			return
		end
		if axis == "x" then
			P(colliders, "FenceWall", a, b, 0, 30, fixed - 0.5, fixed + 0.5, STONE, nil, WALL)
			P(props, "FenceRail", a, b, 3.6, 4, fixed - 0.2, fixed + 0.2, IRON, Enum.Material.Metal, DECOR)
			for x = a, b, 2 do
				P(props, "FenceBar", x - 0.2, x + 0.2, 0, 5, fixed - 0.2, fixed + 0.2, IRON, Enum.Material.Metal, DECOR)
			end
		else
			P(colliders, "FenceWall", fixed - 0.5, fixed + 0.5, 0, 30, a, b, STONE, nil, WALL)
			P(props, "FenceRail", fixed - 0.2, fixed + 0.2, 3.6, 4, a, b, IRON, Enum.Material.Metal, DECOR)
			for z = a, b, 2 do
				P(props, "FenceBar", fixed - 0.2, fixed + 0.2, 0, 5, z - 0.2, z + 0.2, IRON, Enum.Material.Metal, DECOR)
			end
		end
	end
	fence("z", -16, 51, 104, { { 60, 72 } })
	fence("z", 32, 51, 104, { { 60, 72 } })
	fence("x", 104, -16, 32)
	P(props, "GatePost", 2, 4, 0, 9, 103, 105, STONE)
	P(props, "GatePost", 12, 14, 0, 9, 103, 105, STONE)
	P(props, "GateArch", 2, 14, 9, 10.5, 103, 105, STONE2, nil, DECOR)
	-- the cart: a wooden box on four wheels with a blanket, parked by the gate
	P(props, "CartBed", 4, 12, 1.4, 2, 95, 101, WOOD)
	P(props, "CartSide", 4, 12, 2, 3.4, 100.4, 101, WOOD2)
	P(props, "CartSide", 4, 4.6, 2, 3.4, 95, 101, WOOD2)
	P(props, "CartSide", 11.4, 12, 2, 3.4, 95, 101, WOOD2)
	P(props, "CartBlanket", 4.8, 11.2, 2, 2.3, 95.6, 100.2, rgb(190, 90, 110), Enum.Material.Fabric, DECOR)
	for _, w in { { 4, 96 }, { 4, 100 }, { 12, 96 }, { 12, 100 } } do
		P(props, "CartWheel", w[1] - 0.4, w[1] + 0.4, 0, 2, w[2] - 1, w[2] + 1, IRON, Enum.Material.Metal, DECOR)
	end
	P(props, "CartHandle", 7.6, 8.4, 1.4, 1.8, 91, 95, WOOD2, nil, DECOR)
	for _ = 1, 14 do
		local x, z = rng:NextInteger(-14, 29), rng:NextInteger(53, 101)
		if x < 2 or x > 14 then
			local h = rng:NextInteger(1, 3)
			P(props, "Bush", x, x + 2, 0, h, z, z + 2, leaf(), Enum.Material.Grass, DECOR)
			if rng:NextNumber() < 0.5 then
				P(props, "Bloom", x + 0.5, x + 1.5, h, h + 1, z + 0.5, z + 1.5, bloom(), Enum.Material.Neon, DECOR)
			end
		end
	end

	-- The bank disc (in front of the cart) and where dogs arrive.
	local zone = Instance.new("Part")
	zone.Name = "BankZone"
	zone.Shape = Enum.PartType.Cylinder
	zone.Size = Vector3.new(0.3, 10, 10)
	zone.CFrame = CFrame.new(base + Vector3.new(8, 0.2, 89)) * CFrame.Angles(0, 0, math.rad(90))
	zone.Anchored = true
	zone.CanCollide = false
	zone.CanQuery = false
	zone.CastShadow = false
	zone.Material = Enum.Material.Neon
	zone.Color = rgb(91, 203, 91)
	zone.Transparency = 0.6
	zone.Parent = map
	marker(map, "SpawnPoint", 8, 0.1, 74).Size = Vector3.new(4, 0.2, 4)

	-- Pet cages (Tier 1 in the open, 2 and 3 behind vines), treasure, and the Gardener's round.
	for i, k in {
		{ -54, 45, 2 }, { 54, 45, 2 }, { -54, -45, 3 }, { 54, -45, 3 }, { 8, -45, 3 },
		{ -12, 12, 1 }, { -30, 42, 1 }, { 36, 22, 1 }, { 26, -42, 1 }, { -14, -8, 1 }, { -30, -44, 2 }, { 30, 44, 1 }, { -26, 6, 1 },
	} do
		local m = marker(creature, string.format("K%02d", i), k[1], 0.1, k[2], k[3])
		if i <= 5 then
			-- a nook: the cage's lock faces the way in (CageService FixedFacing), so a dog never has to squeeze round the cage
			m:SetAttribute("FixedFacing", true)
			m.CFrame = CFrame.lookAt(m.Position, m.Position + Vector3.new(0, 0, if k[2] > 0 then -1 else 1))
		end
	end
	for i, f in {
		{ -16, 30, 1 }, { 16, 44, 1 }, { 10, 8, 1 }, { -52, 20, 1 }, { -24, 46, 1 }, { 52, 20, 1 }, { 24, 40, 1 },
		{ 52, -20, 2 }, { 24, -8, 1 }, { -52, -20, 2 }, { -24, -36, 2 }, { -51, 47, 2 }, { 51, -47, 3 }, { 11, -47, 3 }, { -6, -30, 1 },
	} do
		marker(relic, string.format("F%02d", i), f[1], 0.6, f[2], f[3])
	end
	-- her round: the greenhouse, out the door, the Pond Garden, back through the garden, the Mushroom Cellar, home
	local round = {
		{ -38, -26 }, { -10, -16 }, { -8, 10 }, { -36, 24 }, { -8, 38 }, { 8, 60 }, { -30, 66 }, { -60, 72 }, { -94, 96 }, { -60, 124 },
		{ -30, 100 }, { 8, 68 }, { 46, 66 }, { 62, 100 }, { 94, 100 }, { 68, 128 }, { 46, 100 }, { 8, 58 }, { 38, 24 }, { 40, -20 }, { 6, -24 },
	}
	for i, r in round do
		marker(patrol, string.format("Patrol_%02d", i), r[1], 0.1, r[2])
	end
	buildWings(map, vines, lanterns, creature, relic, lights)
	local spots: { { number } } = {}
	for _, r in round do
		table.insert(spots, r)
	end
	for _, folderOf in { creature, relic, lanterns } do
		for _, m in folderOf:GetChildren() do
			if m:IsA("BasePart") and m.Position.Z > 51 then
				table.insert(spots, { m.Position.X - ORIGIN.X, m.Position.Z - ORIGIN.Z })
			end
		end
	end
	local bad = stuckSpot(spots)
	if bad then
		warn(`[GreenhouseArt] a marker or patrol point is inside a wall at {bad[1]}, {bad[2]}`)
	end
end

local function buildPortal(root: Model)
	base = PORTAL
	local art = folder(root, "Art")
	P(art, "Pillar", -12.5, -9.5, 0, 23, -1.5, 1.5, STONE)
	P(art, "Pillar", 9.5, 12.5, 0, 23, -1.5, 1.5, STONE)
	P(art, "Lintel", -13.5, 13.5, 23, 26, -2, 2, STONE2)
	P(art, "Step", -11, 11, -0.1, 0.3, -5, -1, STONE2, nil, DECOR)
	for _ = 1, 46 do
		local side = if rng:NextNumber() < 0.5 then -1 else 1
		local x = if rng:NextNumber() < 0.6 then side * rng:NextInteger(9, 12) else rng:NextInteger(-13, 12)
		local y = if math.abs(x) >= 9 then rng:NextInteger(0, 24) else rng:NextInteger(22, 27)
		local z = if rng:NextNumber() < 0.5 then -2.6 else 1.6
		P(art, "Ivy", x, x + rng:NextInteger(1, 2), y, y + rng:NextInteger(1, 3), z, z + 1, leaf(), Enum.Material.Grass, DECOR)
		if rng:NextNumber() < 0.3 then
			P(art, "Bloom", x, x + 1, y + 1, y + 2, z - 0.4, z + 0.6, bloom(), Enum.Material.Neon, DECOR)
		end
	end
	-- the swirl: neon pixels in two greens
	for col = 0, 11 do
		for row = 0, 13 do
			local cx, cy = -9 + col * 1.5 + 0.75, 0.5 + row * 1.5 + 0.75
			local dx, dy = cx, cy - 11
			local v = (math.atan2(dy, dx) / (2 * math.pi) + math.sqrt(dx * dx + dy * dy) * 0.085) % 1
			local bright = (v * 3) % 1 < 0.5
			P(art, "Swirl", cx - 0.75, cx + 0.75, cy - 0.75, cy + 0.75, 0.6, 1, if bright then rgb(150, 255, 160) else rgb(40, 140, 80), Enum.Material.Neon, DECOR)
		end
	end
	local trigger = P(root, "PortalTrigger", -9, 9, 1, 21, -0.4, 0.4, rgb(120, 255, 140), Enum.Material.Neon, { CanCollide = false, CastShadow = false, Transparency = 0.7 })
	local glow = Instance.new("PointLight")
	glow.Color = rgb(120, 255, 140)
	glow.Range = 24
	glow.Brightness = 1.2
	glow.Parent = trigger
	local sign = P(root, "PortalSign", -12, 12, 27, 30, -2.6, -2.2, rgb(30, 44, 36), nil, { CanCollide = false, CastShadow = false })
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.Parent = sign
	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json")
	label.TextScaled = true
	label.TextColor3 = rgb(150, 255, 140)
	label.Text = "Overgrown Greenhouse"
	label.Parent = gui
end

-- The Gardener: a tall thin lady in a wide straw hat, all voxels. Front is -z. Joints (Motor6D) let the walk animation swing her.
local function buildGardener(): Model
	base = Vector3.new(0, 0, 0)
	local m = Instance.new("Model")
	m.Name = "Gardener"
	local ART = { CanCollide = false, CanQuery = false, CanTouch = false, Massless = true, Anchored = true }
	local root = P(m, "HumanoidRootPart", -1.5, 1.5, 3, 7, -1, 1, STONE, nil, { Transparency = 1, CanQuery = false })
	local dress = rgb(88, 122, 100)
	local skin = rgb(196, 220, 204)
	local torso = P(m, "Art_Torso", -1.3, 1.3, 3, 6.4, -0.8, 0.8, dress, nil, ART)
	local head = P(m, "Art_Head", -1, 1, 6.4, 8.4, -1, 1, skin, nil, ART)
	local armL = P(m, "Art_ArmL", -2.2, -1.3, 3.4, 6.4, -0.45, 0.45, dress, nil, ART)
	local armR = P(m, "Art_ArmR", 1.3, 2.2, 3.4, 6.4, -0.45, 0.45, dress, nil, ART)
	local legL = P(m, "Art_LegL", -1.1, -0.2, 0, 3, -0.5, 0.5, rgb(52, 60, 56), nil, ART)
	local legR = P(m, "Art_LegR", 0.2, 1.1, 0, 3, -0.5, 0.5, rgb(52, 60, 56), nil, ART)
	local function stick(to: BasePart, p: BasePart)
		p.Anchored = false
		local w = Instance.new("WeldConstraint")
		w.Part0 = to
		w.Part1 = p
		w.Parent = p
	end
	local function joint(a: BasePart, b: BasePart, pivot: Vector3)
		local at = CFrame.new(pivot)
		local j = Instance.new("Motor6D")
		j.Name = b.Name
		j.Part0 = a
		j.Part1 = b
		j.C0 = a.CFrame:ToObjectSpace(at)
		j.C1 = b.CFrame:ToObjectSpace(at)
		j.Parent = a
	end
	-- dress and apron (on the torso)
	stick(torso, P(m, "Skirt", -1.5, 1.5, 1.6, 3.4, -1, 1, dress, nil, ART))
	stick(torso, P(m, "Apron", -0.9, 0.9, 2, 5.6, -1.05, -0.8, rgb(232, 226, 200), nil, ART))
	stick(torso, P(m, "Pocket", -0.5, 0.5, 2.8, 3.6, -1.15, -1.05, rgb(200, 190, 160), nil, ART))
	stick(torso, P(m, "ShoulderVine", -1.5, -0.5, 6.4, 7, -0.6, 0.4, LEAVES[2], Enum.Material.Grass, ART))
	stick(torso, P(m, "ShoulderBloom", -1.4, -0.8, 7, 7.6, -0.4, 0.2, BLOOMS[1], Enum.Material.Neon, ART))
	stick(torso, P(m, "BackVine", -0.6, 0.6, 3.4, 6, 0.8, 1.2, LEAVES[3], Enum.Material.Grass, ART))
	-- face and hat (on the head)
	local eyeL = P(m, "Eye", -0.7, -0.3, 7.3, 7.8, -1.08, -1, rgb(150, 255, 140), Enum.Material.Neon, ART)
	stick(head, eyeL)
	stick(head, P(m, "Eye", 0.3, 0.7, 7.3, 7.8, -1.08, -1, rgb(150, 255, 140), Enum.Material.Neon, ART))
	stick(head, P(m, "Mouth", -0.4, 0.4, 6.8, 6.95, -1.06, -1, rgb(90, 110, 100), nil, ART))
	stick(head, P(m, "Hair", -1.1, 1.1, 7.6, 8.5, -0.2, 1.2, rgb(170, 176, 180), nil, ART))
	stick(head, P(m, "HatBrim", -2.4, 2.4, 8.4, 8.8, -2.4, 2.4, rgb(214, 186, 120), nil, ART))
	stick(head, P(m, "HatCrown", -1.2, 1.2, 8.8, 9.8, -1.2, 1.2, rgb(226, 200, 134), nil, ART))
	stick(head, P(m, "HatBand", -1.25, 1.25, 8.8, 9.1, -1.25, 1.25, LEAVES[1], nil, ART))
	stick(head, P(m, "HatBloom", 0.6, 1.4, 9, 9.8, -1.6, -1.2, BLOOMS[2], Enum.Material.Neon, ART))
	-- hands, and the watering can in her left hand
	stick(armL, P(m, "HandL", -2.2, -1.3, 2.8, 3.4, -0.45, 0.45, skin, nil, ART))
	stick(armR, P(m, "HandR", 1.3, 2.2, 2.8, 3.4, -0.45, 0.45, skin, nil, ART))
	stick(armL, P(m, "Can", -2.5, -1, 1.4, 2.8, -0.7, 0.7, rgb(96, 150, 160), Enum.Material.Metal, ART))
	stick(armL, P(m, "CanSpout", -2, -1.5, 2.2, 2.6, -1.7, -0.7, rgb(96, 150, 160), Enum.Material.Metal, ART))
	stick(legL, P(m, "BootL", -1.15, -0.15, 0, 0.8, -0.9, 0.5, rgb(40, 44, 40), nil, ART))
	stick(legR, P(m, "BootR", 0.15, 1.15, 0, 0.8, -0.9, 0.5, rgb(40, 44, 40), nil, ART))
	local glow = Instance.new("PointLight")
	glow.Color = rgb(150, 255, 140)
	glow.Range = 14
	glow.Brightness = 0.9
	glow.Shadows = false
	glow.Parent = head
	for _, p in { torso, head, armL, armR, legL, legR } do
		p.Anchored = false
	end
	joint(root, torso, Vector3.new(0, 3.4, 0))
	joint(torso, head, Vector3.new(0, 6.4, 0))
	joint(torso, armL, Vector3.new(-1.75, 6.2, 0))
	joint(torso, armR, Vector3.new(1.75, 6.2, 0))
	joint(torso, legL, Vector3.new(-0.65, 3, 0))
	joint(torso, legR, Vector3.new(0.65, 3, 0))
	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R15
	humanoid.HipHeight = 3
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.RequiresNeck = false
	humanoid.BreakJointsOnDeath = false
	humanoid.Parent = m
	m.PrimaryPart = root
	return m
end

-- ---------------------------------------------------------------- Blender art (tools/blender/make_greenhouse.py)
-- The voxel meshes made in Blender and uploaded as four models. ServerStorage.GreenhouseMeshes holds the imports
-- (any nesting; meshes are found by name). Each mesh's centre is in studs from its root's origin (art/glb/greenhouse/greenhouse.json).
local MESHES: { [string]: { Root: string, Center: Vector3, Size: Vector3, Glow: string?, Limb: string?, Vine: string? } } = {
	BedPlants = { Root = "G", Center = Vector3.new(-0.75, 3.375, -0.75), Size = Vector3.new(89.5, 3.25, 90) },
	Beds = { Root = "G", Center = Vector3.new(0, 1, 0), Size = Vector3.new(92, 2, 92) },
	Blooms_Glow_78f0e6 = { Root = "G", Center = Vector3.new(-7, 5.25, 24.25), Size = Vector3.new(97, 7.5, 134.5), Glow = "78f0e6" },
	Blooms_Glow_be8cff = { Root = "G", Center = Vector3.new(2.75, 14, 25.5), Size = Vector3.new(91.5, 24, 142), Glow = "be8cff" },
	Blooms_Glow_f0f0ff = { Root = "G", Center = Vector3.new(0, 12.25, 9), Size = Vector3.new(97, 20.5, 115), Glow = "f0f0ff" },
	Blooms_Glow_ff82be = { Root = "G", Center = Vector3.new(9.5, 10.75, 23.5), Size = Vector3.new(60, 18.5, 144), Glow = "ff82be" },
	Blooms_Glow_ffdc6e = { Root = "G", Center = Vector3.new(-5, 14.5, 22.5), Size = Vector3.new(107, 26, 142), Glow = "ffdc6e" },
	Bushes = { Root = "G", Center = Vector3.new(7, 1.25, 77.25), Size = Vector3.new(43, 3.5, 46.5) },
	Cart = { Root = "G", Center = Vector3.new(8, 1.75, 95.875), Size = Vector3.new(9.5, 3.5, 10.25) },
	Fence = { Root = "G", Center = Vector3.new(8, 3.5, 77.5), Size = Vector3.new(49, 7, 54) },
	GHPortal_Arch = { Root = "P", Center = Vector3.new(0, 16.75, 0), Size = Vector3.new(28, 33.5, 4) },
	GHPortal_Blooms_Glow_78f0e6 = { Root = "P", Center = Vector3.new(9.75, 20.25, 2.25), Size = Vector3.new(0.5, 0.5, 0.5), Glow = "78f0e6" },
	GHPortal_Blooms_Glow_be8cff = { Root = "P", Center = Vector3.new(2, 20.25, -2), Size = Vector3.new(21, 9.5, 2), Glow = "be8cff" },
	GHPortal_Blooms_Glow_f0f0ff = { Root = "P", Center = Vector3.new(1, 22, 0.25), Size = Vector3.new(22, 7, 4.5), Glow = "f0f0ff" },
	GHPortal_Blooms_Glow_ff82be = { Root = "P", Center = Vector3.new(-0.5, 18, -2), Size = Vector3.new(21, 16, 2), Glow = "ff82be" },
	GHPortal_Blooms_Glow_ffdc6e = { Root = "P", Center = Vector3.new(0.25, 16.5, -2.75), Size = Vector3.new(25.5, 17, 0.5), Glow = "ffdc6e" },
	GHPortal_Ivy = { Root = "P", Center = Vector3.new(0.25, 13.25, 0), Size = Vector3.new(28.5, 27.5, 5) },
	GHPortal_Step = { Root = "P", Center = Vector3.new(0, 0.125, -3), Size = Vector3.new(22, 0.25, 4) },
	GHPortal_Swirl_Glow_96ff8c = { Root = "P", Center = Vector3.new(0, 11, -0.75), Size = Vector3.new(18, 20, 0.5), Glow = "96ff8c" },
	Gardener_Art_ArmL = { Root = "M", Center = Vector3.new(-1.75, 3.85, -0.55), Size = Vector3.new(1.5, 4.9, 2.7), Limb = "Art_ArmL" },
	Gardener_Art_ArmR = { Root = "M", Center = Vector3.new(1.75, 4.55, 0), Size = Vector3.new(1.1, 3.5, 1), Limb = "Art_ArmR" },
	Gardener_Art_Head = { Root = "M", Center = Vector3.new(0, 8.1, 0), Size = Vector3.new(5, 3.4, 5), Limb = "Art_Head" },
	Gardener_Art_Head_Glow_96ff8c = { Root = "M", Center = Vector3.new(0, 7.55, -1), Size = Vector3.new(1.4, 0.5, 0.2), Glow = "96ff8c", Limb = "Art_Head" },
	Gardener_Art_Head_Glow_ffdc6e = { Root = "M", Center = Vector3.new(0.9, 9.2, -1.3), Size = Vector3.new(0.6, 0.6, 0.4), Glow = "ffdc6e", Limb = "Art_Head" },
	Gardener_Art_LegL = { Root = "M", Center = Vector3.new(-0.65, 1.5, -0.25), Size = Vector3.new(1.1, 3, 1.7), Limb = "Art_LegL" },
	Gardener_Art_LegR = { Root = "M", Center = Vector3.new(0.65, 1.5, -0.25), Size = Vector3.new(1.1, 3, 1.7), Limb = "Art_LegR" },
	Gardener_Art_Torso = { Root = "M", Center = Vector3.new(0, 4.2, -0.05), Size = Vector3.new(4, 5.2, 3.5), Limb = "Art_Torso" },
	Gardener_Art_Torso_Glow_ff82be = { Root = "M", Center = Vector3.new(-1.05, 7, -0.05), Size = Vector3.new(0.5, 0.4, 0.5), Glow = "ff82be", Limb = "Art_Torso" },
	Gate = { Root = "G", Center = Vector3.new(8, 7, 104), Size = Vector3.new(14, 14, 4) },
	Ground = { Root = "G", Center = Vector3.new(0, -1, 15), Size = Vector3.new(320, 2, 330) },
	Hedge_01 = { Root = "G", Center = Vector3.new(-20, 4.25, 0.25), Size = Vector3.new(3, 8.5, 100.5) },
	Hedge_02 = { Root = "G", Center = Vector3.new(20, 4.25, 0), Size = Vector3.new(3, 8.5, 100) },
	Hedge_03 = { Root = "G", Center = Vector3.new(0, 4.5, 0), Size = Vector3.new(120, 9, 3) },
	Hedge_04 = { Root = "G", Center = Vector3.new(-54, 3, 38), Size = Vector3.new(12, 6, 3) },
	Hedge_05 = { Root = "G", Center = Vector3.new(-48, 4.25, 44), Size = Vector3.new(3, 8.5, 12) },
	Hedge_06 = { Root = "G", Center = Vector3.new(54, 3, 38), Size = Vector3.new(12, 6, 3) },
	Hedge_07 = { Root = "G", Center = Vector3.new(48, 4.25, 44), Size = Vector3.new(3, 8.5, 12) },
	Hedge_08 = { Root = "G", Center = Vector3.new(-54, 3, -38), Size = Vector3.new(12, 6, 3) },
	Hedge_09 = { Root = "G", Center = Vector3.new(-48, 4.25, -44), Size = Vector3.new(3, 8.5, 12) },
	Hedge_10 = { Root = "G", Center = Vector3.new(54, 3, -38), Size = Vector3.new(12, 6, 3) },
	Hedge_11 = { Root = "G", Center = Vector3.new(48, 4.25, -44), Size = Vector3.new(3, 8.5, 12) },
	Hedge_12 = { Root = "G", Center = Vector3.new(2, 4.25, -44), Size = Vector3.new(3, 8.5, 12) },
	Hedge_13 = { Root = "G", Center = Vector3.new(14, 4.25, -44), Size = Vector3.new(3, 8.5, 12) },
	Hedge_14 = { Root = "G", Center = Vector3.new(8, 3, -38), Size = Vector3.new(12, 6, 3) },
	LanternChains = { Root = "G", Center = Vector3.new(0.625, 5, 8.5), Size = Vector3.new(81.75, 3, 67.5) },
	LanternPosts = { Root = "G", Center = Vector3.new(1, 4, 8.5), Size = Vector3.new(83, 8, 69) },
	Mushrooms = { Root = "G", Center = Vector3.new(-0.5, 0.5, 0.375), Size = Vector3.new(110.5, 1, 94.25) },
	Mushrooms_Glow_78f0e6 = { Root = "G", Center = Vector3.new(-0.5, 1, 0.375), Size = Vector3.new(111, 1, 94.75), Glow = "78f0e6" },
	Pond = { Root = "G", Center = Vector3.new(0, 2.25, 25), Size = Vector3.new(10, 4.5, 10) },
	Pond_Glow_46c8be = { Root = "G", Center = Vector3.new(0, 0.75, 25), Size = Vector3.new(8, 0.5, 8), Glow = "46c8be" },
	Roof = { Root = "G", Center = Vector3.new(0, 21.25, 0), Size = Vector3.new(121, 10.5, 101) },
	RoofVines = { Root = "G", Center = Vector3.new(1.75, 18.75, -6.25), Size = Vector3.new(114.5, 15.5, 82.5) },
	RoofVines_Glow_78f0e6 = { Root = "G", Center = Vector3.new(-17.75, 19.25, 0.75), Size = Vector3.new(66.5, 1.5, 31.5), Glow = "78f0e6" },
	RoofVines_Glow_be8cff = { Root = "G", Center = Vector3.new(-11.25, 14.5, -22.75), Size = Vector3.new(63.5, 7, 48.5), Glow = "be8cff" },
	RoofVines_Glow_f0f0ff = { Root = "G", Center = Vector3.new(-10.75, 15.5, -3.25), Size = Vector3.new(42.5, 7, 67.5), Glow = "f0f0ff" },
	RoofVines_Glow_ff82be = { Root = "G", Center = Vector3.new(0.25, 20.75, -1.75), Size = Vector3.new(0.5, 0.5, 0.5), Glow = "ff82be" },
	RoofVines_Glow_ffdc6e = { Root = "G", Center = Vector3.new(-10.25, 15.5, -11.75), Size = Vector3.new(89.5, 10, 62.5), Glow = "ffdc6e" },
	Tree = { Root = "G", Center = Vector3.new(-12, 13.25, -42), Size = Vector3.new(16, 27.5, 11) },
	TreeLeaves = { Root = "G", Center = Vector3.new(-12.25, 26.5, -41.75), Size = Vector3.new(22.5, 17, 18.5) },
	Vine_NookN = { Root = "G", Center = Vector3.new(8, 4.25, -38), Size = Vector3.new(6, 8.5, 3), Vine = "Vine_NookN" },
	Vine_NookNE = { Root = "G", Center = Vector3.new(54, 4, -38), Size = Vector3.new(6, 8, 3), Vine = "Vine_NookNE" },
	Vine_NookNW = { Root = "G", Center = Vector3.new(-54, 4, -38), Size = Vector3.new(6, 9, 3), Vine = "Vine_NookNW" },
	Vine_NookSE = { Root = "G", Center = Vector3.new(54, 4, 38), Size = Vector3.new(6, 8, 3), Vine = "Vine_NookSE" },
	Vine_NookSW = { Root = "G", Center = Vector3.new(-54, 4, 38), Size = Vector3.new(6, 8, 3), Vine = "Vine_NookSW" },
	Vine_WestDoor = { Root = "G", Center = Vector3.new(-40, 3.75, 0), Size = Vector3.new(8, 8.5, 3), Vine = "Vine_WestDoor" },
	Walls_1 = { Root = "G", Center = Vector3.new(-41, 8.5, 0), Size = Vector3.new(41, 17, 103) },
	Walls_2 = { Root = "G", Center = Vector3.new(0, 9.25, 0), Size = Vector3.new(41, 18.5, 103) },
	Walls_3 = { Root = "G", Center = Vector3.new(41, 8.5, 0), Size = Vector3.new(41, 17, 103) },
}

-- The plain blocks the Blender meshes stand in for are made invisible (they stay as collision, as the rig and as the vine walls the
-- server opens). These keep their own look: the glass panes, the cart's green disc, the portal's glowing pane and its sign.
local KEEP = { Glass = true, BankZone = true, PortalTrigger = true, PortalSign = true, HumanoidRootPart = true, FenceBar = true, FenceRail = true }
local SKIP = { Fence = true } -- the garden fence mesh is left out: the plain bars show, with a gate-sized gap into each wing

local function inWing(p: Instance): boolean
	local at: Instance? = p.Parent
	while at and at.Name ~= "Greenhouse" do
		if at.Name == "Wings" or at:GetAttribute("Wing") == true then
			return true
		end
		at = at.Parent
	end
	return false
end

local function replaced(p: Instance): boolean
	return p:IsA("BasePart") and not p:IsA("MeshPart") and (p :: BasePart).Transparency < 1 and not KEEP[p.Name] and not inWing(p)
end

-- Swaps the plain blocks for the Blender meshes: the meshes are only looks (no collision). A Gardener mesh is welded to its limb,
-- a vine wall's mesh goes inside that wall's model (Pets/VineController shrinks every part in it), the rest sit in a BlenderArt folder.
-- Returns how many meshes were placed (0 = ServerStorage.GreenhouseMeshes is missing: the plain blocks stay visible).
function M.applyMeshes(): number
	local store = ServerStorage:FindFirstChild("GreenhouseMeshes")
	local map3 = Workspace:FindFirstChild("Map3")
	local monsters = ServerStorage:FindFirstChild("Monsters")
	local map = if map3 then map3:FindFirstChild("Greenhouse") else nil
	local portal = if map3 then map3:FindFirstChild("LobbyPortal") else nil
	local gardener = if monsters then monsters:FindFirstChild("Gardener") else nil
	if store == nil or map == nil or portal == nil or gardener == nil then
		return 0
	end
	local found: { [string]: MeshPart } = {}
	for _, d in store:GetDescendants() do
		if d:IsA("MeshPart") and MESHES[d.Name] then
			found[d.Name] = d :: MeshPart
		end
	end
	local roots: { [string]: { model: Instance, origin: Vector3 } } = {
		G = { model = map, origin = ORIGIN },
		P = { model = portal, origin = Vector3.new(PORTAL.X, 0, PORTAL.Z) },
		M = { model = gardener, origin = Vector3.zero }, -- the rig is built standing on the origin
	}
	local placed = 0
	for key, root in roots do
		for _, d in root.model:GetDescendants() do
			if d:IsA("MeshPart") or (d:IsA("Folder") and d.Name == "BlenderArt") then
				d:Destroy()
			end
		end
		local into = Instance.new("Folder")
		into.Name = "BlenderArt"
		local any = false
		for name, info in MESHES do
			local source = found[name]
			if info.Root == key and source and not SKIP[name] then
				local mesh = source:Clone()
				mesh.Size = info.Size
				mesh.CFrame = CFrame.new(root.origin + info.Center) * CFrame.Angles(0, math.pi, 0) -- the importer turns meshes half a turn
				mesh.Anchored = key ~= "M"
				mesh.CanCollide = false
				mesh.CanQuery = false
				mesh.CanTouch = false
				mesh.Massless = true
				mesh.CastShadow = info.Glow == nil and name ~= "Ground"
				if info.Glow then
					mesh.Material = Enum.Material.Neon
					mesh.Color = Color3.fromHex(info.Glow)
					mesh.TextureID = ""
				else
					mesh.Material = Enum.Material.SmoothPlastic
				end
				local parent: Instance = into
				if info.Limb then
					local limb = root.model:FindFirstChild(info.Limb)
					if limb and limb:IsA("BasePart") then
						local weld = Instance.new("WeldConstraint")
						weld.Part0 = limb
						weld.Part1 = mesh
						weld.Parent = mesh
					end
				elseif info.Vine then
					local vines = root.model:FindFirstChild("Vines")
					local wall = if vines then vines:FindFirstChild(info.Vine) else nil
					if wall then
						mesh.Name = "Art"
						mesh.CollisionGroup = "Vine"
						parent = wall
					end
				end
				mesh.Parent = parent
				any = true
				placed += 1
			end
		end
		if any then
			for _, d in root.model:GetDescendants() do
				if replaced(d) then
					(d :: BasePart).Transparency = 1
					;(d :: BasePart).CastShadow = false
					d:SetAttribute("ArtHidden", true)
				end
			end
			into.Parent = root.model
		end
	end
	return placed
end

function M.revert()
	local map3 = Workspace:FindFirstChild("Map3")
	if map3 then
		map3:Destroy()
	end
	local monsters = ServerStorage:FindFirstChild("Monsters")
	local old = if monsters then monsters:FindFirstChild("Gardener") else nil
	if old then
		old:Destroy()
	end
end

function M.apply()
	M.revert()
	rng = Random.new(7)
	count = 0
	local map3 = Instance.new("Folder")
	map3.Name = "Map3"
	map3.Parent = Workspace
	local map = Instance.new("Model")
	map.Name = "Greenhouse"
	map.Parent = map3
	buildMap(map)
	local portal = Instance.new("Model")
	portal.Name = "LobbyPortal"
	portal.Parent = map3
	buildPortal(portal)
	local monsters = ServerStorage:FindFirstChild("Monsters")
	if monsters == nil then
		monsters = Instance.new("Folder")
		monsters.Name = "Monsters"
		monsters.Parent = ServerStorage
	end
	buildGardener().Parent = monsters
	local meshes = M.applyMeshes()
	print(`[GreenhouseArt] built map 3: {count} parts, {meshes} Blender meshes`)
	return count
end

return M
