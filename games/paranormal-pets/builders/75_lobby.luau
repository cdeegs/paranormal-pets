--!strict
-- 75_lobby: EDIT-TIME BUILDER for Paranormal Pets: the lobby = a haunted pet shelter (brick building) on a small island far away from the map (x 1500), with a spawn point and ONE glowing portal.
-- Walking into the portal starts the game (LobbyService puts you on the start dock). Run in Studio EDIT mode after 10_pets_layout, then save.
-- Idempotent: it empties Workspace.Map.Lobby and rebuilds it. The SpawnLocation here is the only one 80_house leaves on.
local Workspace = game:GetService("Workspace")

local LX, LZ = 1500, 0 -- lobby center
local created = 0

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

-- The ground: a round grass island with a sandy rim.
local function disc(name: string, diameter: number, height: number, y: number, color: Color3, material: any): any
	local p = part(lobby, name, Vector3.new(height, diameter, diameter), Vector3.new(LX, y, LZ), color)
	p.Shape = Enum.PartType.Cylinder
	p.CFrame = CFrame.new(LX, y, LZ) * CFrame.Angles(0, 0, math.pi / 2)
	p.Material = material
	return p
end
disc("Sand", 86, 2, -1, Color3.fromRGB(222, 200, 150), Enum.Material.Sand)
disc("Grass", 76, 2, -0.9, Color3.fromRGB(78, 130, 72), Enum.Material.Grass) -- top at y = 0.1
disc("Floor", 30, 0.3, 0.15, Color3.fromRGB(190, 186, 176), Enum.Material.Concrete) -- a paved circle in the middle

-- An invisible wall so nobody walks off the island.
for i = 0, 15 do
	local theta = (i + 0.5) * 2 * math.pi / 16
	local r = 40
	local length = 2 * r * math.tan(math.pi / 16) * 1.05
	local px, pz = LX + r * math.sin(theta), LZ + r * math.cos(theta)
	local w = part(lobby, `EdgeWall_{i}`, Vector3.new(length, 40, 1), Vector3.new(px, 20, pz), Color3.new(1, 1, 1))
	w.CFrame = CFrame.new(px, 20, pz) * CFrame.Angles(0, theta, 0)
	w.Transparency = 1
	w.CanQuery = false
	w.CanTouch = false
end

-- The spawn point (the one place dogs appear).
local spawn: any = Instance.new("SpawnLocation")
spawn.Name = "LobbySpawn"
spawn.Size = Vector3.new(8, 0.4, 8)
spawn.Position = Vector3.new(LX, 0.5, LZ - 20)
spawn.Anchored = true
spawn.Neutral = true
spawn.Duration = 0
spawn.Transparency = 0.5
spawn.Color = Color3.fromRGB(255, 216, 74)
spawn.Parent = lobby
created += 1

-- The haunted pet shelter (Charlie's pick): a brick building north of the spawn. Front door in the south wall, a kennel row on the west wall,
-- the Doghouse counter and the collection-book portrait wall on the back wall, a party rug in the middle, and the spooky portal on the back wall.
-- Walls are one brick colour with a voxel stepped roof, like the rest of the game.
local BRICK = Color3.fromRGB(150, 74, 62)
local BRICK_DARK = Color3.fromRGB(112, 56, 50)
local WOOD = Color3.fromRGB(120, 84, 56)
local ROOF = Color3.fromRGB(60, 56, 78)
local STONE = Color3.fromRGB(96, 96, 106)
local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
local X0, X1 = LX - 19, LX + 19 -- outer walls
local Z0, Z1 = LZ + 4, LZ + 36
local H = 14 -- wall height
local T = 1.5 -- wall thickness
local function box(name: string, size: Vector3, pos: Vector3, color: Color3, material: any?): any
	local p = part(lobby, name, size, pos, color)
	p.Material = material or Enum.Material.Brick
	return p
end
local function sign(host: any, text: string, size: Vector3, pos: Vector3, textColor: Color3, name: string): any
	local sp = box(name, size, pos, Color3.fromRGB(34, 30, 40), Enum.Material.SmoothPlastic)
	local g: any = Instance.new("SurfaceGui")
	g.Face = Enum.NormalId.Back -- the part is not rotated, its Back faces -Z (toward the spawn)
	g.Parent = sp
	local l: any = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(1, 1)
	l.Text = text
	l.TextScaled = true
	l.TextColor3 = textColor
	l.FontFace = FONT
	l.Parent = g
	created += 2
	return sp
end
local function glowLight(p: any, color: Color3, range: number, brightness: number)
	local l: any = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Parent = p
	created += 1
end

-- Floor (wood boards), walls and the stepped roof.
box("ShelterFloor", Vector3.new(X1 - X0, 0.3, Z1 - Z0), Vector3.new(LX, 0.3, (Z0 + Z1) / 2), WOOD, Enum.Material.WoodPlanks)
box("WallWest", Vector3.new(T, H, Z1 - Z0), Vector3.new(X0 + T / 2, H / 2 + 0.3, (Z0 + Z1) / 2), BRICK)
box("WallEast", Vector3.new(T, H, Z1 - Z0), Vector3.new(X1 - T / 2, H / 2 + 0.3, (Z0 + Z1) / 2), BRICK)
box("WallBack", Vector3.new(X1 - X0, H, T), Vector3.new(LX, H / 2 + 0.3, Z1 - T / 2), BRICK)
local DOOR = 5 -- half width of the front door
box("WallFrontL", Vector3.new(19 - DOOR, H, T), Vector3.new(LX - (19 + DOOR) / 2, H / 2 + 0.3, Z0 + T / 2), BRICK)
box("WallFrontR", Vector3.new(19 - DOOR, H, T), Vector3.new(LX + (19 + DOOR) / 2, H / 2 + 0.3, Z0 + T / 2), BRICK)
box("DoorLintel", Vector3.new(DOOR * 2, H - 11, T), Vector3.new(LX, 11.3 + (H - 11) / 2, Z0 + T / 2), BRICK_DARK)
for i, layer in { { 40, 34, 15.3 }, { 32, 26, 17.3 }, { 24, 18, 19.3 }, { 16, 10, 21.3 } } do
	box(`Roof_{i}`, Vector3.new(layer[1], 2, layer[2]), Vector3.new(LX, layer[3], (Z0 + Z1) / 2), ROOF, Enum.Material.Slate)
end
box("Chimney", Vector3.new(3, 8, 3), Vector3.new(LX + 12, 20, Z0 + 10), BRICK_DARK)
-- Glowing window panes on the front wall and sides (decor, no collision).
for _, x in { -13, 13 } do
	local w = box(`WindowFront_{x}`, Vector3.new(4, 5, 0.3), Vector3.new(LX + x, 8, Z0 - 0.05), Color3.fromRGB(255, 205, 110), Enum.Material.Neon)
	w.CanCollide = false
end
sign(lobby, "PARANORMAL PETS SHELTER", Vector3.new(18, 3, 0.5), Vector3.new(LX, 13.1, Z0 - 0.4), Color3.fromRGB(255, 214, 120), "FrontSign")

-- The party area: a rug in the middle with two benches and a lantern chandelier.
box("PartyRug", Vector3.new(14, 0.1, 10), Vector3.new(LX, 0.5, LZ + 18), Color3.fromRGB(96, 52, 110), Enum.Material.Fabric)
for _, dz in { -6, 6 } do
	box("Bench", Vector3.new(10, 1.2, 1.6), Vector3.new(LX, 1.1, LZ + 18 + dz), WOOD, Enum.Material.WoodPlanks)
end
local chand = box("Chandelier", Vector3.new(2, 2, 2), Vector3.new(LX, 12, LZ + 18), Color3.fromRGB(255, 190, 90), Enum.Material.Neon)
chand.CanCollide = false
glowLight(chand, Color3.fromRGB(255, 190, 110), 40, 1.6)
box("ChandelierChain", Vector3.new(0.3, 3, 0.3), Vector3.new(LX, 13.8, LZ + 18), Color3.fromRGB(40, 40, 46), Enum.Material.Metal).CanCollide = false

-- The kennel row along the west wall: three open kennels (dog-sized), each with a glowing pair of eyes inside.
for i = 0, 2 do
	local kz = LZ + 11 + i * 8
	local kx = X0 + T + 3
	box(`KennelBack_{i}`, Vector3.new(0.5, 6, 6), Vector3.new(kx - 2.8, 3.3, kz), BRICK_DARK)
	box(`KennelRoof_{i}`, Vector3.new(6.4, 0.6, 6.4), Vector3.new(kx, 6.6, kz), ROOF, Enum.Material.Slate)
	for _, dz in { -3, 3 } do
		box(`KennelPost_{i}_{dz}`, Vector3.new(0.6, 6, 0.6), Vector3.new(kx + 2.8, 3.3, kz + dz), STONE, Enum.Material.Metal)
	end
	box(`KennelSide_{i}A`, Vector3.new(6, 6, 0.4), Vector3.new(kx, 3.3, kz - 3), BRICK_DARK)
	box(`KennelSide_{i}B`, Vector3.new(6, 6, 0.4), Vector3.new(kx, 3.3, kz + 3), BRICK_DARK)
	for _, dz in { -0.8, 0.8 } do
		local eye = box(`KennelEye_{i}_{dz}`, Vector3.new(0.3, 0.5, 0.5), Vector3.new(kx - 2.4, 2, kz + dz), Color3.fromRGB(120, 255, 220), Enum.Material.Neon)
		eye.CanCollide = false
	end
end

-- Back wall, left: the portrait wall = the collection book (press H). Six frames with coloured pages.
local portraitColors = { Color3.fromRGB(150, 120, 255), Color3.fromRGB(255, 160, 80), Color3.fromRGB(120, 230, 160), Color3.fromRGB(255, 120, 160), Color3.fromRGB(120, 190, 255), Color3.fromRGB(255, 230, 120) }
for i = 1, 6 do
	local col = (i - 1) % 3
	local row = (i - 1) // 3
	local fx, fy = LX - 16 + col * 4.4, 4.6 + row * 5.4
	box(`PortraitFrame_{i}`, Vector3.new(3.6, 4.4, 0.4), Vector3.new(fx, fy, Z1 - T - 0.2), Color3.fromRGB(70, 48, 30), Enum.Material.Wood).CanCollide = false
	local pic = box(`Portrait_{i}`, Vector3.new(2.8, 3.6, 0.2), Vector3.new(fx, fy, Z1 - T - 0.5), portraitColors[i], Enum.Material.Neon)
	pic.CanCollide = false
	pic.Transparency = 0.25
end
sign(lobby, "COLLECTION BOOK  (H)", Vector3.new(13, 2, 0.4), Vector3.new(LX - 11.6, 12.4, Z1 - T - 0.4), Color3.fromRGB(190, 150, 255), "BookSign")

-- Back wall, right: the Doghouse counter (shop and perks, press H).
box("Counter", Vector3.new(11, 3.6, 2.4), Vector3.new(LX + 12.5, 2.1, Z1 - T - 3), WOOD, Enum.Material.WoodPlanks)
box("CounterTop", Vector3.new(11.6, 0.4, 3), Vector3.new(LX + 12.5, 4.1, Z1 - T - 3), Color3.fromRGB(60, 40, 28), Enum.Material.Wood)
box("ShelfBack", Vector3.new(11, 7, 0.6), Vector3.new(LX + 12.5, 5.5, Z1 - T - 0.5), BRICK_DARK)
for i, c in { Color3.fromRGB(255, 120, 60), Color3.fromRGB(120, 255, 190), Color3.fromRGB(255, 220, 90) } do
	local jar = box(`Jar_{i}`, Vector3.new(1.2, 1.6, 1.2), Vector3.new(LX + 9.5 + i * 2.2, 5.1, Z1 - T - 2.2), c, Enum.Material.Neon)
	jar.CanCollide = false
	jar.Transparency = 0.3
end
local pumpkin = box("Pumpkin", Vector3.new(2, 1.8, 2), Vector3.new(LX + 16.5, 5.2, Z1 - T - 3), Color3.fromRGB(255, 130, 30), Enum.Material.Neon)
pumpkin.Shape = Enum.PartType.Ball
pumpkin.CanCollide = false
glowLight(pumpkin, Color3.fromRGB(255, 150, 60), 14, 1)
sign(lobby, "THE DOGHOUSE  (H)", Vector3.new(11, 2, 0.4), Vector3.new(LX + 12.5, 10.6, Z1 - T - 0.4), Color3.fromRGB(255, 214, 120), "ShopSign")

-- The spooky portal in the middle of the back wall: a stone arch with a glowing door. LobbyService listens for touches on "PortalTrigger".
local PZ = Z1 - T - 1
for _, side in { -1, 1 } do
	box(`ArchPillar_{side}`, Vector3.new(2, 12, 2), Vector3.new(LX + side * 5.5, 6.3, PZ), STONE, Enum.Material.Slate)
end
box("ArchTop", Vector3.new(13, 2, 2), Vector3.new(LX, 12.3, PZ), STONE, Enum.Material.Slate)
local glow = part(lobby, "PortalTrigger", Vector3.new(9, 11, 0.6), Vector3.new(LX, 6.3, PZ + 0.5), Color3.fromRGB(60, 255, 208))
glow.Material = Enum.Material.Neon
glow.Transparency = 0.35
glow.CanCollide = false
glow.CanTouch = true
glowLight(glow, Color3.fromRGB(60, 255, 208), 36, 2)
sign(lobby, "Enter the Lighthouse", Vector3.new(11, 2, 0.4), Vector3.new(LX, 14.2, PZ - 0.2), Color3.fromRGB(110, 255, 220), "PortalSign")

-- Yard: lamp posts and a short fence in front of the shelter, plus a gravestone for the mood.
for i, x in { -26, -12, 12, 26 } do
	box(`LampPost_{i}`, Vector3.new(0.6, 8, 0.6), Vector3.new(LX + x, 4, LZ - 2), Color3.fromRGB(40, 40, 46), Enum.Material.Metal)
	local bulb = box(`LampBulb_{i}`, Vector3.new(1.6, 1.6, 1.6), Vector3.new(LX + x, 8.6, LZ - 2), Color3.fromRGB(214, 160, 84), Enum.Material.Neon)
	bulb.CanCollide = false
	glowLight(bulb, Color3.fromRGB(255, 200, 120), 30, 1.2)
end
box("Gravestone", Vector3.new(2.4, 3.2, 0.8), Vector3.new(LX - 24, 1.7, LZ + 8), Color3.fromRGB(120, 120, 132), Enum.Material.Slate)
box("Gravestone2", Vector3.new(2, 2.4, 0.8), Vector3.new(LX + 25, 1.3, LZ + 14), Color3.fromRGB(110, 110, 122), Enum.Material.Slate)

print(`[75_lobby] lobby built: {created} instances. Run 80_house, then save the place.`)
return `75_lobby: {created} instances`
