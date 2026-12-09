-- CarnivalArt: puts map 2, the Moonlight Carnival (voxel art from tools/blender/make_carnival.py, file art/blender/carnival/carnival.blend),
-- into the world as Workspace.Map2.MoonlightCarnival. No builder makes Map2, so this is the only thing that places it; run it again after
-- anything wipes the Workspace:
--   Edit mode, command bar:  require(game.ServerStorage.CarnivalArt).apply()   then save.     Remove:  require(game.ServerStorage.CarnivalArt).revert()
-- The placed copy lives in ServerStorage.CarnivalArtStore.MoonlightCarnival: one folder per Blender collection (Grounds, Station, Train, Gate,
-- Fence, Midway, Lights, Carousel, FerrisWheel, BigTop, Funhouse, Props) + Colliders (invisible, CanCollide) + PointLights + SpawnPoint.
-- Art MeshParts never collide; the Colliders folder is the collision (smooth slabs over every stepped voxel ramp).
-- Moving pieces carry attributes for phase 2: RotateAxis + RotatePivot (Wheel_Rotor, Carousel_Rotor, Carousel_Horses), HangPivot (gondolas),
-- Bank (the train).
-- Runs (make_carnival_portal_studio.py): MoonlightCarnival.Spawns (Creature / Relic markers with Tier, Patrol markers for the Ringmaster),
-- MoonlightCarnival.BankZone (the train's bank disc) and Map2.LobbyPortal: the carnival portal in the cemetery lobby (art + PortalTrigger +
-- PortalSign + invisible collision), stored as ServerStorage.CarnivalArtStore.LobbyPortal. apply() puts both back.
local M = {}

function M.apply()
	local store = game:GetService("ServerStorage"):FindFirstChild("CarnivalArtStore")
	assert(store, "ServerStorage.CarnivalArtStore is missing: run art/blender/carnival/carnival_place_in_studio.lua first")
	local map2 = workspace:FindFirstChild("Map2")
	if map2 == nil then
		map2 = Instance.new("Folder")
		map2.Name = "Map2"
		map2.Parent = workspace
	end
	local old = map2:FindFirstChild("MoonlightCarnival")
	if old then
		old:Destroy()
	end
	local m = store.MoonlightCarnival:Clone()
	m.Parent = map2
	local oldPortal = map2:FindFirstChild("LobbyPortal")
	if oldPortal then
		oldPortal:Destroy()
	end
	local portalStore = store:FindFirstChild("LobbyPortal")
	if portalStore then
		portalStore:Clone().Parent = map2
	end
	local meshes, colliders = 0, 0
	for _, d in m:GetDescendants() do
		if d:IsA("MeshPart") then
			meshes += 1
		elseif d:IsA("BasePart") and d.Parent and d.Parent.Name == "Colliders" then
			colliders += 1
		end
	end
	return meshes, colliders
end

function M.revert()
	local map2 = workspace:FindFirstChild("Map2")
	for _, name in { "MoonlightCarnival", "LobbyPortal" } do
		local old = if map2 then map2:FindFirstChild(name) else nil
		if old then
			old:Destroy()
		end
	end
end

return M
