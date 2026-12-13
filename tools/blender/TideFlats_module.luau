-- TideFlats: puts the lighthouse's tide flats into the world (fun review 2026-12-13, Config/MapRules.Tide; Pets/TideService).
-- Two sandy shelves off the shipwreck island (north and south of its beach) that are dry at low tide and under the sea at high tide.
-- Each has two pet markers (Tier 3, the best pets, AlwaysFill: a pet waits there every night) and a flood zone (an invisible part in
-- Workspace.Map.Tide.Zones: where the tide water is drawn and where a dog wades). The sand is 2-stud voxel blocks in three tones of the
-- island's sand, with shells, pebbles and seaweed, like the rest of the map. Safe to run again.
--   Edit mode, command bar:  require(game.ServerStorage.TideFlats).apply()   then save.   Remove: require(game.ServerStorage.TideFlats).revert()
-- World studs (the lighthouse map sits at the origin): the island is centred at (-82, 190), its beach is 22 studs round and 1 stud high,
-- the sea's top is at -2.5. The flats' top is at TOP (0.6): Config/MapRules.Tide.Low (-1) leaves them dry, High (3.2) floods them.
local M = {}

local TOP = 0.6
local FLATS = {
	-- name, x0, x1, z0, z1 (world studs): clear of the jetty (east, x -62..-44) and the wreck (west, x -110..-70 at z ~194)
	{ "North", -96, -68, 211, 227 },
	{ "South", -96, -68, 153, 169 },
}
local MARKERS = {
	-- flat, x, z
	{ "North", -88, 220 },
	{ "North", -75, 222 },
	{ "South", -88, 159 },
	{ "South", -75, 157 },
}
local SAND = { Color3.fromRGB(196, 176, 128), Color3.fromRGB(182, 160, 112), Color3.fromRGB(168, 146, 100) }
local WET = Color3.fromRGB(132, 116, 84)
local DECOR = { Color3.fromRGB(240, 230, 210), Color3.fromRGB(230, 160, 150), Color3.fromRGB(120, 120, 128), Color3.fromRGB(60, 110, 70) }

local function part(parent: Instance, name: string, size: Vector3, at: Vector3, color: Color3, collide: boolean): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = CFrame.new(at)
	p.Anchored = true
	p.CanCollide = collide
	p.CanQuery = collide
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.Color = color
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

function M.revert()
	local map = workspace:FindFirstChild("Map")
	local old = map and map:FindFirstChild("Tide")
	if old then
		old:Destroy()
	end
	local spawns = workspace:FindFirstChild("Spawns")
	if spawns then
		for _, d in spawns:GetDescendants() do
			if d:GetAttribute("TideMarker") then
				d:Destroy()
			end
		end
	end
end

function M.apply()
	local map = workspace:FindFirstChild("Map")
	assert(map, "Workspace.Map is missing")
	M.revert()
	local rng = Random.new(1213)
	local tide = Instance.new("Folder")
	tide.Name = "Tide"
	local flats = Instance.new("Folder")
	flats.Name = "Flats"
	flats.Parent = tide
	local zones = Instance.new("Folder")
	zones.Name = "Zones"
	zones.Parent = tide
	local made = 0
	for _, f in FLATS do
		local name, x0, x1, z0, z1 = f[1], f[2], f[3], f[4], f[5]
		local model = Instance.new("Model")
		model.Name = "Flat_" .. name
		-- one solid slab you walk on (smooth, no stepping), with the voxel sand on top as looks only
		local slab = part(model, "Collider", Vector3.new(x1 - x0, 3, z1 - z0), Vector3.new((x0 + x1) / 2, TOP - 1.5, (z0 + z1) / 2), SAND[2], true)
		slab.Transparency = 1
		for x = x0, x1 - 2, 2 do
			for z = z0, z1 - 2, 2 do
				local edge = x == x0 or z == z0 or x >= x1 - 2 or z >= z1 - 2
				local c = if edge then WET else SAND[rng:NextInteger(1, #SAND)]
				local h = if edge then 2.6 else 3 + (if rng:NextNumber() < 0.25 then 0.25 else 0)
				local b = part(model, "Sand", Vector3.new(2, h, 2), Vector3.new(x + 1, TOP - 3 + h / 2 - (if edge then 0.2 else 0), z + 1), c, false)
				b.CanQuery = false
				made += 1
				if not edge and rng:NextNumber() < 0.08 then
					local top = b.Position.Y + h / 2 -- on its own block, a hair above (no z-fighting)
					local d = part(model, "Shell", Vector3.new(0.5, 0.25, 0.5), Vector3.new(x + 0.4 + rng:NextNumber() * 1.2, top + 0.135, z + 0.4 + rng:NextNumber() * 1.2), DECOR[rng:NextInteger(1, #DECOR)], false)
					d.CanQuery = false
				end
			end
		end
		-- a tide pool and a few rocks on each flat (things to run round)
		local px, pz = (x0 + x1) / 2 + 4, (z0 + z1) / 2
		part(model, "Pool", Vector3.new(4, 0.5, 4), Vector3.new(px, TOP + 0.05, pz), Color3.fromRGB(60, 130, 150), false).CanQuery = false -- top 0.3 over the sand, past the raised blocks (0.25)
		part(model, "Rock", Vector3.new(3, 2, 2), Vector3.new(x0 + 4, TOP + 1, z0 + 4), Color3.fromRGB(90, 88, 96), true)
		part(model, "Rock", Vector3.new(2, 1.5, 3), Vector3.new(x1 - 5, TOP + 0.75, z1 - 5), Color3.fromRGB(80, 78, 88), true)
		model.Parent = flats
		-- the flood zone: from just under the sea up to the flat's top (TideController draws the water inside it)
		local zoneSize = Vector3.new(x1 - x0 + 2, 3.1 + TOP, z1 - z0 + 2) -- from under the sea's top (-2.5) up to the flat's top
		local zone = part(zones, "Zone_" .. name, zoneSize, Vector3.new((x0 + x1) / 2, TOP - zoneSize.Y / 2, (z0 + z1) / 2), Color3.new(0, 0, 0), false)
		zone.Transparency = 1
		zone.CanQuery = false
	end
	tide.Parent = map
	-- the pet markers (Tier 3: the best pets; AlwaysFill: CreatureService fills them first every night)
	local spawns = workspace:FindFirstChild("Spawns")
	if spawns == nil then
		spawns = Instance.new("Folder")
		spawns.Name = "Spawns"
		spawns.Parent = workspace
	end
	local creature = spawns:FindFirstChild("Creature")
	if creature == nil then
		creature = Instance.new("Folder")
		creature.Name = "Creature"
		creature.Parent = spawns
	end
	for i, m in MARKERS do
		local p = Instance.new("Part")
		p.Name = string.format("Tide%02d", i)
		p.Size = Vector3.new(2, 0.2, 2)
		p.CFrame = CFrame.new(m[2], TOP + 0.1, m[3])
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency = true, false, false, false, 1
		p:SetAttribute("Tier", 3)
		p:SetAttribute("Room", "Tide flats (" .. m[1] .. ")")
		p:SetAttribute("AlwaysFill", true)
		p:SetAttribute("TideMarker", true)
		p.Parent = creature
	end
	return `TideFlats: {#FLATS} flats, {made} sand blocks, {#MARKERS} markers`
end

return M
