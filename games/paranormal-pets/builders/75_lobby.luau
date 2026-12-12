--!strict
-- 75_lobby: EDIT-TIME BUILDER for Paranormal Pets: the lobby = a large spooky PET CEMETERY island far from the map (x 1500).
-- This builder makes the GAMEPLAY LAYER (ground, collision, spawn, portal, shop spots, show-off plots). The pretty voxel art is made in Blender
-- (art\blender\lobby.blend on the PC) and laid over it; the builder's own parts stay as simple stand-ins (see OrigTransparency in lighthouse notes).
-- Layout (x relative to the center LX, z relative to LZ; the spawn is south, the portal gate is north):
--   z -95 .. -60  entrance: LobbySpawn on a stone path with iron gate posts
--   z -20 .. 20   the central plaza (radius 30) with a ghost-dog statue; the Doghouse crypt (west) and the Wardrobe crypt (east) face it
--   z  25 .. 55   Collection Book monument (west of the path), Party pads in front of the portal
--   z  95         the portal gate: PortalTrigger (LobbyService listens to it); a ring of party pads (decor) lies in front of it
--   x +-90        two rows of four show-off PLOTS (Map.Lobby.Plots.Plot_1..8): fenced graves with 6 Pedestal_N each and a NameSign.
-- Run in Studio EDIT mode after 10_pets_layout, then save. Idempotent: it empties Workspace.Map.Lobby and rebuilds it.
local Workspace = game:GetService("Workspace")

local LX, LZ = 1500, 0 -- lobby center
local created = 0
local STONE = Color3.fromRGB(104, 104, 116)
local STONE_DARK = Color3.fromRGB(70, 70, 82)
local GRASS = Color3.fromRGB(52, 78, 56)
local DIRT = Color3.fromRGB(70, 54, 46)
local IRON = Color3.fromRGB(34, 34, 40)
local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)

local map = Workspace:FindFirstChild("Map")
assert(map, "[75_lobby] Workspace.Map is missing: run 10_pets_layout first")
local old = map:FindFirstChild("Lobby")
if old then
	old:Destroy()
end
local lobby: any = Instance.new("Folder")
lobby.Name = "Lobby"
lobby.Parent = map
created += 1

local function part(parent: any, name: string, size: Vector3, position: Vector3, color: Color3, material: any?): any
	local p: any = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Position = position
	p.Color = color
	p.Anchored = true
	p.Material = material or Enum.Material.Slate
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	created += 1
	return p
end
local function at(x: number, y: number, z: number): Vector3
	return Vector3.new(LX + x, y, LZ + z)
end
local function glow(p: any, color: Color3, range: number, brightness: number)
	local l: any = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Parent = p
	created += 1
end
-- A sign: a dark board with a SurfaceGui label on its Back face (faces -Z, toward the spawn, when the part is not rotated).
local function sign(parent: any, name: string, text: string, size: Vector3, position: Vector3, color: Color3): any
	local s = part(parent, name, size, position, Color3.fromRGB(30, 26, 38), Enum.Material.SmoothPlastic)
	local g: any = Instance.new("SurfaceGui")
	g.Face = Enum.NormalId.Back
	g.Parent = s
	local l: any = Instance.new("TextLabel")
	l.Name = "Label"
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(1, 1)
	l.Text = text
	l.TextScaled = true
	l.TextColor3 = color
	l.FontFace = FONT
	l.Parent = g
	created += 2
	return s
end

-- Ground: a big round island (radius 120) of dark grass, a dirt rim and sand.
local function disc(name: string, diameter: number, y: number, color: Color3, material: any): any
	local p = part(lobby, name, Vector3.new(2, diameter, diameter), at(0, y, 0), color, material)
	p.Shape = Enum.PartType.Cylinder
	p.CFrame = CFrame.new(LX, y, LZ) * CFrame.Angles(0, 0, math.pi / 2)
	return p
end
disc("Sand", 270, -1, Color3.fromRGB(90, 84, 76), Enum.Material.Sand)
disc("Grass", 250, -0.9, GRASS, Enum.Material.Grass) -- top at y = 0.1
-- Paved plaza and the stone path from the entrance to the portal.
local plaza = disc("Plaza", 62, -0.8, STONE_DARK, Enum.Material.Cobblestone)
plaza.Position = at(0, -0.8, 0)
part(lobby, "PathSouth", Vector3.new(12, 0.3, 80), at(0, 0.15, -55), STONE_DARK, Enum.Material.Cobblestone)
part(lobby, "PathNorth", Vector3.new(12, 0.3, 60), at(0, 0.15, 62), STONE_DARK, Enum.Material.Cobblestone)

-- An invisible wall so nobody walks off the island.
for i = 0, 23 do
	local theta = (i + 0.5) * 2 * math.pi / 24
	local r = 118
	local length = 2 * r * math.tan(math.pi / 24) * 1.05
	local px, pz = r * math.sin(theta), r * math.cos(theta)
	local w = part(lobby, `EdgeWall_{i}`, Vector3.new(length, 60, 1), at(px, 30, pz), Color3.new(1, 1, 1))
	w.CFrame = CFrame.new(LX + px, 30, LZ + pz) * CFrame.Angles(0, theta, 0)
	w.Transparency = 1
	w.CanQuery = false
	w.CanTouch = false
end

-- The spawn point (the one place dogs appear), south end, between two iron gate posts.
local spawn: any = Instance.new("SpawnLocation")
spawn.Name = "LobbySpawn"
spawn.Size = Vector3.new(14, 0.4, 14)
spawn.CFrame = CFrame.new(at(0, 0.5, -88)) * CFrame.Angles(0, math.pi, 0) -- faces +Z: toward the plaza and the portal
spawn.Anchored = true
spawn.Neutral = true
spawn.Duration = 0
spawn.Transparency = 0.6
spawn.Color = Color3.fromRGB(255, 216, 74)
spawn.Parent = lobby
created += 1
for _, side in { -1, 1 } do
	part(lobby, `GatePost_{side}`, Vector3.new(2, 14, 2), at(side * 9, 7, -100), IRON, Enum.Material.Metal)
	local lamp = part(lobby, `GateLamp_{side}`, Vector3.new(2, 2, 2), at(side * 9, 15, -100), Color3.fromRGB(150, 255, 200), Enum.Material.Neon)
	glow(lamp, Color3.fromRGB(150, 255, 200), 40, 1.5)
end
part(lobby, "GateArch", Vector3.new(20, 1.5, 1.5), at(0, 14.5, -100), IRON, Enum.Material.Metal).CanCollide = false
sign(lobby, "WelcomeSign", "PARANORMAL PETS", Vector3.new(16, 4, 0.5), at(0, 18, -100.5), Color3.fromRGB(150, 255, 200))

-- Ghost-dog statue in the middle of the plaza.
part(lobby, "StatueBase", Vector3.new(10, 3, 10), at(0, 1.5, 0), STONE)
part(lobby, "StatueBody", Vector3.new(4, 5, 6), at(0, 5.5, 0), Color3.fromRGB(190, 215, 225), Enum.Material.Marble)
local statueHead = part(lobby, "StatueHead", Vector3.new(3, 3, 3), at(0, 9, -2), Color3.fromRGB(190, 215, 225), Enum.Material.Marble)
glow(statueHead, Color3.fromRGB(150, 230, 255), 36, 1.2)

-- A crypt shop: a stone box with a dark door and a sign. `x` is west (-) or east (+) of the plaza.
local function crypt(name: string, text: string, x: number, z: number, color: Color3)
	local folder: any = Instance.new("Folder")
	folder.Name = name
	folder.Parent = lobby
	created += 1
	part(folder, "Walls", Vector3.new(28, 16, 20), at(x, 8, z), STONE)
	part(folder, "Roof", Vector3.new(32, 3, 24), at(x, 17.5, z), STONE_DARK)
	part(folder, "RoofTop", Vector3.new(22, 3, 16), at(x, 20.5, z), STONE_DARK)
	local doorSide = if x < 0 then 1 else -1 -- the door faces the plaza
	local door = part(folder, "Door", Vector3.new(0.6, 10, 8), at(x + doorSide * 14.2, 5, z), Color3.fromRGB(20, 18, 26), Enum.Material.SmoothPlastic)
	door.CanCollide = false
	local lamp = part(folder, "Lantern", Vector3.new(1.6, 1.6, 1.6), at(x + doorSide * 15.5, 11, z - 6), color, Enum.Material.Neon)
	glow(lamp, color, 36, 1.4)
	local s = sign(folder, "Sign", text, Vector3.new(16, 3, 0.5), at(x, 13.5, z - 10.3), color)
	s.Name = "Sign"
end
crypt("DoghouseCrypt", "Doghouse", -42, 4, Color3.fromRGB(255, 214, 120))
crypt("WardrobeCrypt", "Wardrobe", 42, 4, Color3.fromRGB(190, 150, 255))

-- The collection book monument: a tall obelisk with glowing pages.
part(lobby, "BookBase", Vector3.new(14, 2, 10), at(-26, 1, 40), STONE_DARK)
part(lobby, "BookObelisk", Vector3.new(6, 20, 4), at(-26, 12, 40), STONE)
local bookGlow = part(lobby, "BookGlow", Vector3.new(4.4, 12, 0.4), at(-26, 12, 37.8), Color3.fromRGB(190, 150, 255), Enum.Material.Neon)
bookGlow.CanCollide = false
bookGlow.Transparency = 0.3
glow(bookGlow, Color3.fromRGB(190, 150, 255), 34, 1.2)
sign(lobby, "BookSign", "Pet Book", Vector3.new(14, 2.5, 0.5), at(-26, 23.5, 37.5), Color3.fromRGB(190, 150, 255))

-- The portal gate at the north: an arch with the glowing PortalTrigger, and the party pads in front of it.
local PZ = 96
for _, side in { -1, 1 } do
	part(lobby, `ArchPillar_{side}`, Vector3.new(4, 26, 4), at(side * 11, 13, PZ), STONE)
end
part(lobby, "ArchTop", Vector3.new(30, 4, 4), at(0, 27, PZ), STONE)
local portal = part(lobby, "PortalTrigger", Vector3.new(18, 24, 0.8), at(0, 13, PZ), Color3.fromRGB(60, 255, 208), Enum.Material.Neon)
portal.Transparency = 0.35
portal.CanCollide = false
portal.CanTouch = true
glow(portal, Color3.fromRGB(60, 255, 208), 60, 2)
sign(lobby, "PortalSign", "The Lighthouse", Vector3.new(24, 4, 0.5), at(0, 31, PZ - 2.4), Color3.fromRGB(110, 255, 220))
-- Party pads: a ring of glowing discs in front of the gate where the squad waits (decor; the portal is the gate itself).
for i = 0, 4 do
	local px = (i - 2) * 11
	local pad = part(lobby, `PartyPad_{i}`, Vector3.new(0.6, 8, 8), at(px, 0.35, 80), Color3.fromRGB(70, 255, 210), Enum.Material.Neon)
	pad.Shape = Enum.PartType.Cylinder
	pad.CFrame = CFrame.new(LX + px, 0.35, LZ + 80) * CFrame.Angles(0, 0, math.pi / 2)
	pad.Transparency = 0.45
	pad.CanCollide = false
end

-- The show-off plots: 8 fenced graves with six pedestals each (ShowcaseService puts your banked creatures and relics on them).
local plots: any = Instance.new("Folder")
plots.Name = "Plots"
plots.Parent = lobby
created += 1
local plotZ = { -30, 5, 40, 75 }
for n = 1, 8 do
	local east = n > 4
	local px = if east then 92 else -92
	local pz = plotZ[((n - 1) % 4) + 1]
	local folder: any = Instance.new("Model")
	folder.Name = `Plot_{n}`
	folder.Parent = plots
	created += 1
	part(folder, "Ground", Vector3.new(24, 0.4, 28), at(px, 0.3, pz), DIRT, Enum.Material.Ground)
	for i = 0, 5 do
		local col, row = i % 3, i // 3
		part(folder, `Pedestal_{i + 1}`, Vector3.new(4, 2.4, 4), at(px - 7 + col * 7, 1.5, pz - 5 + row * 10), STONE)
	end
	-- Fence on three sides (the open side faces the plaza).
	local openSide = if east then -1 else 1
	part(folder, "FenceBack", Vector3.new(1, 5, 28), at(px - openSide * 12, 2.5, pz), IRON, Enum.Material.Metal)
	part(folder, "FenceN", Vector3.new(24, 5, 1), at(px, 2.5, pz + 14), IRON, Enum.Material.Metal)
	part(folder, "FenceS", Vector3.new(24, 5, 1), at(px, 2.5, pz - 14), IRON, Enum.Material.Metal)
	local s = sign(folder, "NameSign", "Free plot", Vector3.new(10, 2.5, 0.5), at(px, 8, pz - 14.6), Color3.fromRGB(255, 214, 120))
	s.Name = "NameSign"
	-- The sign stands over the open side, facing the path (playtest 2026-12-12: it was on the side fence), on two iron posts.
	local signAt = at(px + openSide * 12.6, 8, pz)
	s.CFrame = CFrame.lookAt(signAt, signAt + Vector3.new(openSide, 0, 0))
	for i, dz in { -5.4, 5.4 } do
		part(folder, if i == 1 then "SignPost_A" else "SignPost_B", Vector3.new(0.5, 9.5, 0.5), at(px + openSide * 12.15, 4.75, pz + dz), IRON, Enum.Material.SmoothPlastic)
	end
end

-- Lamp posts along the paths, and a few gravestones and dead-tree stand-ins for the mood.
for i, z in { -75, -40, 40, 75 } do
	for _, side in { -1, 1 } do
		part(lobby, `LampPost_{i}_{side}`, Vector3.new(0.8, 9, 0.8), at(side * 8, 4.5, z), IRON, Enum.Material.Metal)
		local bulb = part(lobby, `LampBulb_{i}_{side}`, Vector3.new(1.8, 1.8, 1.8), at(side * 8, 9.6, z), Color3.fromRGB(150, 255, 200), Enum.Material.Neon)
		glow(bulb, Color3.fromRGB(150, 255, 200), 32, 1)
	end
end
for i = 1, 14 do
	local ang = i * 2.399
	local r = 45 + (i * 13) % 55
	local gx, gz = r * math.sin(ang), r * math.cos(ang)
	if math.abs(gx) > 20 or gz < -60 then
		if math.abs(math.abs(gx) - 92) > 20 then
			part(lobby, `Gravestone_{i}`, Vector3.new(2.4, 3.2 + (i % 3), 0.8), at(gx, 1.7, gz), STONE_DARK)
		end
	end
end

print(`[75_lobby] cemetery lobby built: {created} instances. Run 80_house, then save the place.`)
return `75_lobby: {created} instances`
