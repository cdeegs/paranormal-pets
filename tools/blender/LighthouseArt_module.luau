-- LighthouseArt: puts the voxel art (made in Blender by tools/blender/make_lighthouse.py) back on the map after builder 80_house rebuilds it.
-- Edit mode, command bar:  require(game.ServerStorage.LighthouseArt).apply()   then save.   Undo: .revert()
-- The art lives in ServerStorage.LighthouseArtStore (Tower, Yard, Van), already positioned. It only fits if the builder geometry is unchanged
-- (else regenerate: art/blender/lighthouse_import_notes.txt). Builder parts stay as invisible collision (attribute OrigTransparency keeps the old value).
local M = {}
local TOWER_KEEP = { "^LanternGlass", "^S1Window", "^S2Window", "^Foundation", "^HideZone" }
local YARD = {}
for _, n in { "BeamHigh_1", "BeamHigh_10", "BeamHigh_11", "BeamHigh_12", "BeamHigh_2", "BeamHigh_3", "BeamHigh_4", "BeamHigh_5", "BeamHigh_6", "BeamHigh_7", "BeamHigh_8", "BeamHigh_9", "BeamLow_1", "BeamLow_10", "BeamLow_11", "BeamLow_12", "BeamLow_2", "BeamLow_3", "BeamLow_4", "BeamLow_5", "BeamLow_6", "BeamLow_7", "BeamLow_8", "BeamLow_9", "BraceA_1", "BraceA_10", "BraceA_11", "BraceA_12", "BraceA_2", "BraceA_3", "BraceA_4", "BraceA_5", "BraceA_6", "BraceA_7", "BraceA_8", "BraceA_9", "BraceB_1", "BraceB_10", "BraceB_11", "BraceB_12", "BraceB_2", "BraceB_3", "BraceB_4", "BraceB_5", "BraceB_6", "BraceB_7", "BraceB_8", "BraceB_9", "Dock", "DockPile_-6_-7", "DockPile_-6_7", "DockPile_6_-7", "DockPile_6_7", "InnerStilt_0", "InnerStilt_1", "InnerStilt_2", "InnerStilt_3", "InnerStilt_4", "InnerStilt_5", "LampPole_0_-7.2", "LampPole_0_7.2", "LampPole_1_-7.2", "LampPole_1_7.2", "LampPole_2_-7.2", "LampPole_2_7.2", "LampPole_3_-7.2", "LampPole_3_7.2", "LampPole_4_-7.2", "LampPole_4_7.2", "Platform", "PlatformRail_0", "PlatformRail_1", "PlatformRail_10", "PlatformRail_11", "PlatformRail_12", "PlatformRail_13", "PlatformRail_14", "PlatformRail_15", "PlatformRail_16", "PlatformRail_19", "PlatformRail_2", "PlatformRail_20", "PlatformRail_21", "PlatformRail_22", "PlatformRail_23", "PlatformRail_24", "PlatformRail_25", "PlatformRail_26", "PlatformRail_27", "PlatformRail_28", "PlatformRail_29", "PlatformRail_3", "PlatformRail_30", "PlatformRail_31", "PlatformRail_32", "PlatformRail_33", "PlatformRail_34", "PlatformRail_35", "PlatformRail_4", "PlatformRail_5", "PlatformRail_6", "PlatformRail_7", "PlatformRail_8", "PlatformRail_9", "StairRail_-6.3", "StairRail_6.3", "StartDock", "StartPile_-6_-7", "StartPile_-6_7", "StartPile_6_-7", "StartPile_6_7", "Step_1", "Step_10", "Step_11", "Step_12", "Step_13", "Step_14", "Step_15", "Step_16", "Step_2", "Step_3", "Step_4", "Step_5", "Step_6", "Step_7", "Step_8", "Step_9", "Stilt_0", "Stilt_1", "Stilt_10", "Stilt_11", "Stilt_2", "Stilt_3", "Stilt_4", "Stilt_5", "Stilt_6", "Stilt_7", "Stilt_8", "Stilt_9" } do YARD[n] = true end
local VAN = { Hull = true, Bow = true, Stripe = true, Deck = true, BowDeck = true, Mast = true }
local VAN_PREFIX = { "Rail", "Bench_", "Oarlock_", "Oar_", "OarBlade_" } -- rails, benches, oars (BoatLamp, CabinWindow, HelmSeat, Wheel, BankZone stay)
local function hide(p)
	if p.Transparency < 0.99 then
		p:SetAttribute("OrigTransparency", p.Transparency)
		p.Transparency = 1
		return 1
	end
	return 0
end
function M.apply()
	local store = game:GetService("ServerStorage").LighthouseArtStore
	local map = workspace.Map
	local L, Y = map.House.Lighthouse, map.Yard
	local V = Y.Van
	for _, pair in { { store.Tower, L }, { store.Yard, Y }, { store.Van, V } } do
		local old = pair[2]:FindFirstChild("Art")
		if old then old:Destroy() end
		local a = pair[1]:Clone()
		a.Name = "Art"
		a.Parent = pair[2]
	end
	for _, mp in V.Art:GetChildren() do
		mp.Anchored = false
		mp.Massless = true
		local w = Instance.new("WeldConstraint")
		w.Part0 = V.Hull
		w.Part1 = mp
		w.Parent = mp
	end
	local n = 0
	for _, p in L:GetChildren() do
		if p:IsA("BasePart") and p.Material ~= Enum.Material.Neon then
			local keep = false
			for _, pat in TOWER_KEEP do
				if string.find(p.Name, pat) then keep = true end
			end
			if not keep then n += hide(p) end
		end
	end
	for _, p in Y:GetChildren() do
		if p:IsA("BasePart") and YARD[p.Name] then n += hide(p) end
	end
	for _, p in V:GetChildren() do
		if p:IsA("BasePart") and (VAN[p.Name] or (function() for _, pre in VAN_PREFIX do if string.sub(p.Name, 1, #pre) == pre then return true end end return false end)()) then n += hide(p) end
	end
	return n
end
function M.revert()
	local map = workspace.Map
	for _, f in { map.House.Lighthouse:FindFirstChild("Art"), map.Yard:FindFirstChild("Art"), map.Yard.Van:FindFirstChild("Art") } do
		if f then f:Destroy() end
	end
	for _, p in map:GetDescendants() do
		local t = p:GetAttribute("OrigTransparency")
		if t then
			p.Transparency = t
			p:SetAttribute("OrigTransparency", nil)
		end
	end
end
return M
