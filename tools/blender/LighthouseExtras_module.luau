-- LighthouseExtras: puts the lighthouse map extras (shipwreck island, basement under the stilts, spooky sea; tools/blender/make_lighthouse_extras.py)
-- into the world from ServerStorage.LighthouseExtrasStore: Workspace.Map.SeaExtras (art, invisible Colliders, PointLights) and loot markers in
-- Workspace.Spawns.Creature / Relic (attribute Extra = true, dropped onto the colliders). Safe to run again.
--   Edit mode, command bar:  require(game.ServerStorage.LighthouseExtras).apply()   then save.   Remove: require(game.ServerStorage.LighthouseExtras).revert()
local M = {}

local function removeMarkers()
	local spawns = workspace:FindFirstChild("Spawns")
	if spawns == nil then return end
	for _, d in spawns:GetDescendants() do
		if d:GetAttribute("Extra") then d:Destroy() end
	end
end

function M.revert()
	local map = workspace:FindFirstChild("Map")
	local old = map and map:FindFirstChild("SeaExtras")
	if old then old:Destroy() end
	removeMarkers()
end

function M.apply()
	local store = game:GetService("ServerStorage"):FindFirstChild("LighthouseExtrasStore")
	assert(store, "ServerStorage.LighthouseExtrasStore is missing: run art/LighthouseExtrasInstall.rbxmx first")
	local map = workspace:FindFirstChild("Map")
	assert(map, "Workspace.Map is missing")
	M.revert()
	local m = store.SeaExtras:Clone()
	m.Parent = map
	local spawns = workspace:FindFirstChild("Spawns")
	if spawns == nil then
		spawns = Instance.new("Folder")
		spawns.Name = "Spawns"
		spawns.Parent = workspace
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { m:FindFirstChild("Colliders") }
	local made, missed = 0, {}
	for _, v in store.MarkerData:GetChildren() do
		local kind = v:GetAttribute("Kind")
		local f = spawns:FindFirstChild(kind)
		if f == nil then
			f = Instance.new("Folder")
			f.Name = kind
			f.Parent = spawns
		end
		local from = v.Value
		local hit = workspace:Raycast(from, Vector3.new(0, -(from.Y + 8), 0), params)
		if hit == nil then
			table.insert(missed, v.Name)
			continue
		end
		local p = Instance.new("Part")
		p.Name = v.Name
		p.Size = Vector3.new(2, 0.2, 2)
		p.CFrame = CFrame.new(Vector3.new(from.X, hit.Position.Y + 0.1, from.Z))
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency = true, false, false, false, 1
		p:SetAttribute("Tier", v:GetAttribute("Tier"))
		p:SetAttribute("Room", v:GetAttribute("Room"))
		p:SetAttribute("Extra", true)
		p.Parent = f
		made += 1
	end
	local meshes = 0
	for _, d in m:GetDescendants() do
		if d:IsA("MeshPart") then meshes += 1 end
	end
	return `SeaExtras meshes {meshes} | markers {made} missed {#missed} {table.concat(missed, ",")}`
end

return M
