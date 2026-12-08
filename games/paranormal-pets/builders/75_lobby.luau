--!strict
-- 75_lobby: EDIT-TIME BUILDER for Paranormal Pets: the lobby. A small island far away from the map (x 1500) with a spawn point and ONE glowing portal.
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

-- The portal: a stone arch with a glowing disc. LobbyService listens for touches on "PortalTrigger".
local PZ = LZ + 14
local STONE = Color3.fromRGB(96, 96, 106)
for _, side in { -1, 1 } do
	part(lobby, `ArchPillar_{side}`, Vector3.new(3, 18, 3), Vector3.new(LX + side * 8.5, 9, PZ), STONE).Material = Enum.Material.Slate
end
part(lobby, "ArchTop", Vector3.new(20, 3, 3), Vector3.new(LX, 19.5, PZ), STONE).Material = Enum.Material.Slate
local glow = part(lobby, "PortalTrigger", Vector3.new(14, 16, 0.6), Vector3.new(LX, 8.5, PZ), Color3.fromRGB(60, 255, 208))
glow.Material = Enum.Material.Neon
glow.Transparency = 0.35
glow.CanCollide = false
glow.CanTouch = true
local light: any = Instance.new("PointLight")
light.Color = Color3.fromRGB(60, 255, 208)
light.Range = 40
light.Brightness = 2
light.Parent = glow
created += 1

-- A sign over the portal.
local signPart = part(lobby, "Sign", Vector3.new(16, 4, 0.6), Vector3.new(LX, 23.5, PZ), Color3.fromRGB(34, 34, 40))
local gui: any = Instance.new("SurfaceGui")
gui.Face = Enum.NormalId.Back -- the face toward the spawn (the part is not rotated: its Back faces -Z)
gui.Parent = signPart
created += 1
local label: any = Instance.new("TextLabel")
label.BackgroundTransparency = 1
label.Size = UDim2.fromScale(1, 1)
label.Text = "Enter the Lighthouse"
label.TextScaled = true
label.TextColor3 = Color3.fromRGB(255, 214, 120)
label.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
label.Parent = gui
created += 1

-- Lamps around the paved circle so the lobby is lit at night.
for i = 0, 5 do
	local theta = i * math.pi / 3
	local px, pz = LX + 17 * math.sin(theta), LZ + 17 * math.cos(theta)
	part(lobby, `LampPost_{i}`, Vector3.new(0.6, 8, 0.6), Vector3.new(px, 4, pz), Color3.fromRGB(40, 40, 46))
	local bulb = part(lobby, `LampBulb_{i}`, Vector3.new(1.6, 1.6, 1.6), Vector3.new(px, 8.6, pz), Color3.fromRGB(214, 160, 84))
	bulb.Material = Enum.Material.Neon
	local l: any = Instance.new("PointLight")
	l.Range = 30
	l.Brightness = 1.2
	l.Color = Color3.fromRGB(255, 200, 120)
	l.Parent = bulb
	created += 1
end

print(`[75_lobby] lobby built: {created} instances. Run 80_house, then save the place.`)
return `75_lobby: {created} instances`
