--!strict
-- TideService: the Stilt Lighthouse's own rule (Config/MapRules.Tide, .Storm, .Beam; fun review 2026-12-13).
--   * The TIDE runs on a clock everyone sees: Low, Rise, High, Fall (Pets/MapRules.tideAt). Workspace attributes TideLevel (world Y of
--     the tide water), TidePhase and TidePhaseEnds (server time) tell every screen (Pets/TideController draws the water over the flood
--     zones and the "Tide coming in 0:08" line). The flood zones are invisible parts in Workspace.Map.Tide.Zones: the sandbar, the
--     shipwreck beach. The real sea and the boat never move.
--   * A dog whose feet are WadeDepth under the tide water in a zone wades: slower (Player attribute SpeedMult, read by DogService and
--     DogController) and splashing (a noise the Lamplighter hears).
--   * A closed cage in a zone with CageDepth of water over its floor is under water (cage attribute Underwater): nobody can work its
--     lock (CageService) until the tide goes out. The sandbar's cages hold the best pets (their markers have a high Tier).
--   * The STORM comes at Storm.At of the night: a warning, then Storm.Seconds of rain and lightning. Each flash (Workspace attribute
--     LightningAt) shows every closed cage through the walls for a moment on every screen, and the storm pushes the tide higher.
--   * The LAMP BEAM: the lighthouse lamp's two beams sweep round (Config/Lamp.SecondsPerTurn, the same clock on every screen). A dog
--     cranking a cage lock out in the open while a beam is on it is heard (a loud noise every Beam.NoiseEvery seconds) and its screen
--     says so (Player attribute InBeam). A roof over your head hides you.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.MapRules)
local LampConfig = require(ReplicatedStorage.Shared.Config.Lamp)
local Expedition = require(ReplicatedStorage.Shared.Config.Expedition)
local MapRules = require(ReplicatedStorage.Shared.Pets.MapRules)
local NoiseService = require(script.Parent.NoiseService)
local CageService = require(script.Parent.CageService)

local TideService = {}

local active = false
local startedAt = 0 -- os.clock() of the night's start
local zones: { BasePart } = {}
local nextStep = 0
local lastSplash: { [Player]: number } = {}
local lastBeam: { [Player]: number } = {}
local stormState = "" -- "", "Warn", "On", "Done"
local stormEnds = 0
local nextFlash = 0
local surge = 0 -- 0..1: how much of Storm.Surge is on right now
local lampPivot: BasePart? = nil

local function dogRoot(player: Player): (BasePart?, any)
	local character = player.Character
	local humanoid: any = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local root: any = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if root == nil or humanoid == nil or humanoid.Health <= 0 or player:GetAttribute("InMap") ~= true then
		return nil, nil
	end
	return root, humanoid
end

-- The parts under Workspace.Map.Tide.Zones (Config/MapRules.Tide.ZoneFolder).
local function findZones(): { BasePart }
	local node: Instance? = Workspace
	for _, name in Config.Tide.ZoneFolder do
		node = if node then node:FindFirstChild(name) else nil
	end
	local list: { BasePart } = {}
	if node then
		for _, d in node:GetDescendants() do
			if d:IsA("BasePart") then
				table.insert(list, d :: BasePart)
			end
		end
	end
	return list
end

-- True when a point is over a flood zone (flat: inside the zone part's footprint).
local function inZone(at: Vector3): boolean
	for _, z in zones do
		local p = z.CFrame:PointToObjectSpace(at)
		if math.abs(p.X) <= z.Size.X / 2 and math.abs(p.Z) <= z.Size.Z / 2 then
			return true
		end
	end
	return false
end

local function findLamp(): BasePart?
	if lampPivot and lampPivot.Parent then
		return lampPivot
	end
	local map = Workspace:FindFirstChild("Map")
	local house = if map then map:FindFirstChild("House") else nil
	local lighthouse = if house then house:FindFirstChild("Lighthouse") else nil
	local rotor = if lighthouse then lighthouse:FindFirstChild("LampRotor") else nil
	local pivot = if rotor then rotor:FindFirstChild("Pivot") else nil
	lampPivot = if pivot and pivot:IsA("BasePart") then (pivot :: any) else nil
	return lampPivot
end

local function setPlayer(player: Player, name: string, value: any)
	if player:GetAttribute(name) ~= value then
		player:SetAttribute(name, value)
	end
end

-- The storm's clock (Config/MapRules.Storm): Warn, On, Done.
local function stepStorm(now: number, share: number)
	local S = Config.Storm
	if not S.Enabled then
		return
	end
	local serverNow = Workspace:GetServerTimeNow()
	if stormState == "" then
		local endsAt = Workspace:GetAttribute("RunEndsAt")
		local startsIn = if type(endsAt) == "number" then (S.At - share) * Expedition.DawnSeconds else math.huge
		if startsIn <= S.Warn then
			stormState = "Warn"
			Workspace:SetAttribute("StormState", "Warn")
			Workspace:SetAttribute("StormAt", serverNow + math.max(startsIn, 0))
		end
	elseif stormState == "Warn" then
		local at = Workspace:GetAttribute("StormAt")
		if type(at) ~= "number" or serverNow >= at then
			stormState = "On"
			stormEnds = now + S.Seconds
			nextFlash = now + 1
			Workspace:SetAttribute("StormState", "On")
			Workspace:SetAttribute("StormEnds", serverNow + S.Seconds)
		end
	elseif stormState == "On" then
		surge = math.min(1, surge + 0.1 / 3)
		if now >= nextFlash then
			nextFlash = now + S.FlashEvery[1] + math.random() * (S.FlashEvery[2] - S.FlashEvery[1])
			Workspace:SetAttribute("LightningAt", serverNow)
		end
		if now >= stormEnds then
			stormState = "Done"
			Workspace:SetAttribute("StormState", "Done")
		end
	elseif stormState == "Done" then
		surge = math.max(0, surge - 0.1 / 4)
	end
end

local function step()
	local now = os.clock()
	if not active or now < nextStep then
		return
	end
	nextStep = now + 0.1
	if Workspace:GetAttribute("RunState") ~= "Running" then
		return
	end
	local serverNow = Workspace:GetServerTimeNow()
	local endsAt = Workspace:GetAttribute("RunEndsAt")
	local share = if type(endsAt) == "number" then MapRules.nightShare(endsAt, serverNow, Expedition.DawnSeconds) else 0
	stepStorm(now, share)

	local level, phase, left = MapRules.tideAt(now - startedAt)
	level += surge * Config.Storm.Surge
	Workspace:SetAttribute("TideLevel", level)
	Workspace:SetAttribute("TidePhase", phase)
	Workspace:SetAttribute("TidePhaseEnds", serverNow + left)

	-- wading dogs
	local T = Config.Tide
	for _, player in Players:GetPlayers() do
		local root, humanoid = dogRoot(player)
		local wading = false
		if root and humanoid and player:GetAttribute("Ghost") ~= true and humanoid.SeatPart == nil then
			local feet = root.Position.Y - root.Size.Y / 2 - humanoid.HipHeight
			wading = level - feet >= T.WadeDepth and inZone(root.Position)
		end
		setPlayer(player, "Wading", if wading then true else nil)
		setPlayer(player, "SpeedMult", if wading then T.WadeSpeed else nil)
		if wading and root then
			local moving = humanoid.MoveDirection.Magnitude > 0.1
			if moving and now - (lastSplash[player] or -math.huge) >= T.SplashEvery then
				lastSplash[player] = now
				NoiseService.Emit(root.Position, T.SplashNoise, "Splash")
			end
		end
	end

	-- cages under the water
	for _, cage in CageService.closedCages() do
		local pivot = cage:GetPivot().Position
		local under = inZone(pivot) and level - pivot.Y >= T.CageDepth
		if (cage:GetAttribute("Underwater") == true) ~= under then
			cage:SetAttribute("Underwater", if under then true else nil)
		end
	end

	-- the lamp beam
	local B = Config.Beam
	local lamp = if B.Enabled then findLamp() else nil
	if lamp then
		local angle = MapRules.beamAngle(serverNow, LampConfig.SecondsPerTurn, B.Yaw0)
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		local ignore: { Instance } = {}
		for _, p in Players:GetPlayers() do
			if p.Character then
				table.insert(ignore, p.Character)
			end
		end
		local live = Workspace:FindFirstChild("Live")
		if live then
			table.insert(ignore, live)
		end
		local rotor = lamp.Parent
		if rotor then
			table.insert(ignore, rotor)
		end
		params.FilterDescendantsInstances = ignore
		for _, player in Players:GetPlayers() do
			local root = dogRoot(player)
			local caught = false
			if root and CageService.isWorking(player) and MapRules.inBeam(root.Position, lamp.Position, angle, B.HalfAngle, B.Reach) then
				caught = Workspace:Raycast(root.Position, Vector3.new(0, B.RoofCheck, 0), params) == nil -- out in the open
			end
			setPlayer(player, "InBeam", if caught then true else nil)
			if caught and root and now - (lastBeam[player] or -math.huge) >= B.NoiseEvery then
				lastBeam[player] = now
				NoiseService.Emit(root.Position, B.Noise, "Beam")
			end
		end
	end
end

-- A night starts (ExpeditionService): the tide and the storm run on the lighthouse only.
function TideService.startNight(mapId: string)
	TideService.endNight()
	if not Config.Tide.Enabled or mapId ~= Config.Tide.Map then
		return
	end
	zones = findZones()
	if #zones == 0 then
		warn("[TideService] Workspace.Map.Tide.Zones is missing: run tools/studio/fun_review_place.luau (the tide runs with no flood zones)")
	end
	active = true
	startedAt = os.clock()
	nextStep = 0
	stormState = ""
	surge = 0
end

-- The night is over: the tide, the storm and every dog's wading go away.
function TideService.endNight()
	active = false
	for _, name in { "TideLevel", "TidePhase", "TidePhaseEnds", "StormState", "StormAt", "StormEnds", "LightningAt" } do
		Workspace:SetAttribute(name, nil)
	end
	for _, player in Players:GetPlayers() do
		for _, name in { "Wading", "SpeedMult", "InBeam" } do
			player:SetAttribute(name, nil)
		end
	end
	table.clear(lastSplash)
	table.clear(lastBeam)
end

-- Init: nothing to set up. Must not yield.
function TideService:Init() end

-- Start: the tide loop.
function TideService:Start()
	RunService.Heartbeat:Connect(step)
	Players.PlayerRemoving:Connect(function(player: Player)
		lastSplash[player] = nil
		lastBeam[player] = nil
	end)
end

return TideService
