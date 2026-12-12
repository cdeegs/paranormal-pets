-- LobbyArt: puts the pet-cemetery voxel art (made in Blender by tools/blender/make_lobby.py, file art/blender/lobby.blend) on the lobby.
-- Builder 75_lobby makes Workspace.Map.Lobby (the gameplay layer) and empties it each run, so re-apply after it:
--   Edit mode, command bar:  require(game.ServerStorage.LobbyArt).apply()   then save.     Undo:  require(game.ServerStorage.LobbyArt).revert()
-- The placed art lives in ServerStorage.LobbyArtStore (one folder per Blender collection + Colliders, Lights, Signs) and is cloned to Map.Lobby.Art.
-- The builder's own parts stay as invisible collision (attribute OrigTransparency keeps the old value). Kept visible: Neon parts (portal, party pads,
-- lamps, lanterns, book pages) and every SurfaceGui sign text (WelcomeSign, crypt signs, BookSign, PortalSign, plot NameSigns).
local M = {}
local function hide(p)
	if p.Transparency < 0.99 then
		p:SetAttribute("OrigTransparency", p.Transparency)
		p.Transparency = 1
		return 1
	end
	return 0
end
function M.apply()
	local lobby = workspace.Map.Lobby
	local old = lobby:FindFirstChild("Art")
	if old then old:Destroy() end
	local art = game:GetService("ServerStorage").LobbyArtStore:Clone()
	art.Name = "Art"
	local n = 0
	for _, p in lobby:GetDescendants() do
		if p:IsA("BasePart") and p.Material ~= Enum.Material.Neon and p.Name ~= "PortalTrigger" then
			n += hide(p)
		end
	end
	-- the builder's lamp lights are tuned for its flat parts; over the darker voxel art they wash everything green, so dim them (kept as attributes)
	for _, l in lobby:GetDescendants() do
		if l:IsA("PointLight") and l:GetAttribute("OrigBrightness") == nil then
			l:SetAttribute("OrigBrightness", l.Brightness)
			l:SetAttribute("OrigRange", l.Range)
			l.Brightness = l.Brightness * 0.45
			l.Range = math.min(l.Range, 26)
		end
	end
	-- builder signs whose text is on the Back (+Z) face point it into a wall (crypt Sign, BookSign, PortalSign, NameSign): turn the text to the
	-- Front (-Z) face, toward the plaza and the paths. WelcomeSign already faces the spawn. Kept as attribute OrigFace.
	for _, g in lobby:GetDescendants() do
		if g:IsA("SurfaceGui") and g.Parent and g.Parent.Name ~= "WelcomeSign" and g.Face == Enum.NormalId.Back and g:GetAttribute("OrigFace") == nil then
			g:SetAttribute("OrigFace", "Back")
			g.Face = Enum.NormalId.Front
		end
	end
	-- each show-off plot gets a soft moonlight so the creatures on its pedestals can be seen at night
	local plots = lobby:FindFirstChild("Plots")
	if plots then
		for _, plot in plots:GetChildren() do
			local sign = plot:FindFirstChild("Ground") -- the plot's middle (the NameSign moved to the open side, 2026-12-12)
			if sign and sign:IsA("BasePart") then
				local x = sign.Position.X
				local lamp = Instance.new("Part")
				lamp.Name = "PlotLight_" .. plot.Name
				lamp.Anchored = true
				lamp.CanCollide = false
				lamp.CanQuery = false
				lamp.CanTouch = false
				lamp.Transparency = 1
				lamp.Size = Vector3.new(1, 1, 1)
				lamp.Position = Vector3.new(x, 14, sign.Position.Z)
				local l = Instance.new("PointLight")
				l.Color = Color3.fromRGB(190, 205, 255)
				l.Brightness = 1.6
				l.Range = 24
				l.Shadows = false
				l.Parent = lamp
				lamp.Parent = art
			end
		end
	end
	art.Parent = lobby
	return n
end
function M.revert()
	local lobby = workspace.Map.Lobby
	local old = lobby:FindFirstChild("Art")
	if old then old:Destroy() end
	for _, g in lobby:GetDescendants() do
		if g:IsA("SurfaceGui") and g:GetAttribute("OrigFace") then
			g.Face = Enum.NormalId[g:GetAttribute("OrigFace")]
			g:SetAttribute("OrigFace", nil)
		end
	end
	for _, l in lobby:GetDescendants() do
		if l:IsA("PointLight") and l:GetAttribute("OrigBrightness") ~= nil then
			l.Brightness = l:GetAttribute("OrigBrightness")
			l.Range = l:GetAttribute("OrigRange")
			l:SetAttribute("OrigBrightness", nil)
			l:SetAttribute("OrigRange", nil)
		end
	end
	for _, p in lobby:GetDescendants() do
		local t = p:GetAttribute("OrigTransparency")
		if t then
			p.Transparency = t
			p:SetAttribute("OrigTransparency", nil)
		end
	end
end
return M
