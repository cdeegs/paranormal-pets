-- CarnivalArt: puts map 2, the Moonlight Carnival (voxel art from tools/blender/make_carnival.py, file art/blender/carnival/carnival.blend),
-- into the world as Workspace.Map2.MoonlightCarnival. No builder makes Map2, so this is the only thing that places it; run it again after
-- anything wipes the Workspace:
--   Edit mode, command bar:  require(game.ServerStorage.CarnivalArt).apply()   then save.     Remove:  require(game.ServerStorage.CarnivalArt).revert()
-- The placed copy lives in ServerStorage.CarnivalArtStore.MoonlightCarnival: one folder per Blender collection (Grounds, Station, Train, Gate,
-- Fence, Midway, Lights, Carousel, FerrisWheel, BigTop, Funhouse, Props) + Colliders (invisible, CanCollide) + PointLights + SpawnPoint.
-- Art MeshParts never collide; the Colliders folder is the collision (smooth slabs over every stepped voxel ramp).
-- Moving pieces carry attributes for phase 2: RotateAxis + RotatePivot (Wheel_Rotor, Carousel_Rotor, Carousel_Horses), HangPivot (gondolas),
-- Bank (the train).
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
	local old = if map2 then map2:FindFirstChild("MoonlightCarnival") else nil
	if old then
		old:Destroy()
	end
end

return M
