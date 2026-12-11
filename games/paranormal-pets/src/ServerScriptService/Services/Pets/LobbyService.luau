--!strict
-- LobbyService: the lobby and its portals. Dogs spawn in the lobby (Map.Lobby.LobbySpawn, builder 75_lobby). Walking into a glowing
-- portal sends you into that portal's map: the player attribute InMap becomes true and you appear at the map's start.
--   * Lighthouse portal (Map.Lobby.PortalTrigger): the start dock next to the boat.
--   * Carnival portal (Map2.LobbyPortal.PortalTrigger, west of the lighthouse gate): the station platform next to the train (the bank).
-- The first dog through a portal picks the night's map (Workspace attribute RunMap); during the countdown only that portal lets friends in.
-- A map needs Progression.Maps[..].StarsToUnlock total stars (player attribute StarsTotal); a locked portal pushes you back. In Studio the
-- lock is skipped (Config/Progression.Gate). Only dogs that are InMap count for the run (ExpeditionService), the ghost check, the monster and
-- the boat. When the run's results are over, returnAll() sends everyone back to the lobby.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Net = require(ReplicatedStorage.Shared.Net.Net)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local BoatService = require(script.Parent.BoatService)
local MoveGuardService = require(script.Parent.MoveGuardService)
local Progression = require(ReplicatedStorage.Shared.Config.Progression)
local Expedition = require(ReplicatedStorage.Shared.Config.Expedition)
local MapPlaces = require(ReplicatedStorage.Shared.Pets.MapPlaces)
local Onboarding = require(ReplicatedStorage.Shared.Config.Onboarding)
local FormService = require(script.Parent.FormService)
local DataService = require(script.Parent.Parent.DataService)

local LobbyService = {}

-- True if this dog is in the map (went through the portal).
function LobbyService.isInMap(player: Player): boolean
	return player:GetAttribute("InMap") == true
end

-- How many dogs are in the map.
function LobbyService.inMapCount(): number
	local count = 0
	for _, player in Players:GetPlayers() do
		if LobbyService.isInMap(player) then
			count += 1
		end
	end
	return count
end

-- True if this dog has the stars for a map (always in Studio while Gate.SkipLockInStudio is on).
function LobbyService.canEnter(player: Player, mapId: string): boolean
	local map = Progression.MapById[mapId]
	if map == nil or not map.Available then
		return false
	end
	if RunService:IsStudio() and Progression.Gate.SkipLockInStudio then
		return true
	end
	local stars = player:GetAttribute("StarsTotal")
	return (if type(stars) == "number" then stars else 0) >= map.StarsToUnlock
end

local pushedAt: { [Player]: number } = {}

-- A locked (or wrong-map) portal: nudge the dog back out of it so it doesn't stand in the swirl.
local function pushBack(player: Player, portal: BasePart)
	local now = os.clock()
	if (pushedAt[player] or 0) + Progression.Gate.LockedPushCooldown > now then
		return
	end
	pushedAt[player] = now
	local character: any = player.Character
	local root: any = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if root == nil then
		return
	end
	local away = -portal.CFrame.LookVector -- the portal's front faces -Z of its part (toward the spawn)
	local flat = Vector3.new(away.X, 0, away.Z)
	local dir = if flat.Magnitude > 0.01 then flat.Unit else Vector3.new(0, 0, -1)
	if dir:Dot(root.Position - portal.Position) < 0 then
		dir = -dir
	end
	local spot = Vector3.new(portal.Position.X, root.Position.Y, portal.Position.Z) + dir * Progression.Gate.LockedPushBack
	root.AssemblyLinearVelocity = Vector3.zero
	character:PivotTo(CFrame.lookAt(spot, spot - dir))
	MoveGuardService.reset(player)
end

-- Puts a dog on the carnival's station platform (facing the gate), `slot` spreads the squad along the platform.
local function placeAtCarnival(player: Player, slot: number)
	local spot = MapPlaces.carnivalArrival()
	local character: any = player.Character
	if spot == nil or character == nil then
		warn("[LobbyService] no carnival SpawnPoint: apply the carnival art (CarnivalArt module in ServerStorage)")
		return
	end
	local humanoid: any = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.Sit = false
	end
	local root: any = character:FindFirstChild("HumanoidRootPart")
	if root then
		root.AssemblyLinearVelocity = Vector3.zero
	end
	local offset = ((slot % 4) - 1.5) * Expedition.Carnival.SlotSpacing
	character:PivotTo(CFrame.new(spot.Position + Vector3.new(offset, 3.5, 0))) -- unrotated = facing -Z: up the midway to the gate
	MoveGuardService.reset(player)
end

-- Sends one dog through a portal: it is in the map now and starts at that map's start.
function LobbyService.enter(player: Player, mapId: string?)
	local id = mapId or Progression.CurrentMap
	if LobbyService.isInMap(player) then
		return
	end
	local runState = Workspace:GetAttribute("RunState")
	if runState ~= "Lobby" and runState ~= "Countdown" then
		return -- a night is already on: wait in the lobby for the next one
	end
	local character = player.Character
	local humanoid: any = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if humanoid == nil or humanoid.Health <= 0 then
		return
	end
	local portal = MapPlaces.portal(id)
	if LobbyService.inMapCount() >= Expedition.MaxSquadSize then
		Net.Server.fire(player, "Notify", "Squad is full!", "Info")
		if portal then
			pushBack(player, portal)
		end
		return
	end
	local first = LobbyService.inMapCount() == 0
	if not LobbyService.canEnter(player, id) or (not first and MapPlaces.runMap() ~= id) then
		if portal then
			pushBack(player, portal) -- locked, or the squad already picked the other map this night
		end
		return
	end
	if first then
		Workspace:SetAttribute("RunMap", id) -- the first dog picks tonight's map
		-- A brand-new dog leading the night starts at the lighthouse dock with the boat moored there (Config/Onboarding.Rookie).
		local rookieStart = id == "Lighthouse" and Onboarding.Rookie.Enabled and DataService.Get(player) ~= nil and FormService.runsOf(player) == 0
		if id == "Lighthouse" then
			BoatService.setRookie(rookieStart and Onboarding.Rookie.StartAtLighthouse)
		end
		Workspace:SetAttribute("RunRookieStart", rookieStart)
	end
	player:SetAttribute("InMap", true)
	if id == "Carnival" then
		placeAtCarnival(player, LobbyService.inMapCount() - 1)
	else
		BoatService.placeAtDock(player, LobbyService.inMapCount() - 1)
	end
end

-- Everyone in the map goes back to the lobby (a fresh spawn at the lobby point).
function LobbyService.returnAll()
	for _, player in Players:GetPlayers() do
		if LobbyService.isInMap(player) then
			player:SetAttribute("InMap", nil)
			player:SetAttribute("Ghost", nil)
			local p: any = player
			p:LoadCharacter()
		end
	end
end

-- Studio only (Admin bar, F2): spots the teleport buttons go to. Carnival = map 2's station platform (Workspace.Map2.MoonlightCarnival.SpawnPoint).
local function asPart(found: Instance?): BasePart?
	if found ~= nil and found:IsA("BasePart") then
		return found :: BasePart
	end
	return nil
end

local function studioSpot(place: string): BasePart?
	if place == "Carnival" then
		local map2 = Workspace:FindFirstChild("Map2")
		local carnival = if map2 then map2:FindFirstChild("MoonlightCarnival") else nil
		return asPart(if carnival then carnival:FindFirstChild("SpawnPoint") else nil)
	end
	local map = Workspace:FindFirstChild("Map")
	local lobby = if map then map:FindFirstChild("Lobby") else nil
	return asPart(if lobby then lobby:FindFirstChild("LobbySpawn") else nil)
end

-- Init: the Studio-only teleport (the portal is wired in Start). Must not yield.
function LobbyService:Init()
	Net.Server.on("RequestStudioTeleport", Remotes.RequestStudioTeleport, function(player: Player, place: string)
		if not RunService:IsStudio() then
			return -- a test tool: never on a live server
		end
		local character: any = player.Character
		local spot = studioSpot(place)
		if character == nil or spot == nil then
			warn(`[LobbyService] no spot for Studio teleport "{place}"`)
			return
		end
		character:PivotTo(CFrame.new(spot.Position + Vector3.new(0, 3.5, 0)) * CFrame.Angles(0, math.pi, 0))
		MoveGuardService.reset(player) -- the server moved the dog on purpose: not a teleport hack
	end)
end

-- A brand-new dog (0 nights, save loaded) spawns a short walk in front of the lighthouse portal, facing it (Config/Onboarding.Rookie).
local function placeNewDog(player: Player)
	local t0 = os.clock()
	while DataService.Get(player) == nil and os.clock() - t0 < 6 and player.Parent ~= nil do
		task.wait(0.25)
	end
	if not Onboarding.Rookie.Enabled or player.Parent == nil or LobbyService.isInMap(player) or DataService.Get(player) == nil or FormService.runsOf(player) > 0 then
		return
	end
	local portal = MapPlaces.portal("Lighthouse")
	local character: any = player.Character
	local root: any = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if portal == nil or root == nil then
		return
	end
	local front = portal.CFrame.LookVector -- the portal faces the lobby spawn
	local flat = Vector3.new(front.X, 0, front.Z)
	if flat.Magnitude < 0.01 then
		return
	end
	local spot = portal.Position + flat.Unit * Onboarding.Rookie.SpawnBeforePortal
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	local hit = Workspace:Raycast(Vector3.new(spot.X, root.Position.Y + 40, spot.Z), Vector3.new(0, -80, 0), params)
	if hit == nil then
		return
	end
	local at = hit.Position + Vector3.new(0, 3.5, 0)
	root.AssemblyLinearVelocity = Vector3.zero
	character:PivotTo(CFrame.lookAt(at, Vector3.new(portal.Position.X, at.Y, portal.Position.Z)))
	MoveGuardService.reset(player)
end

-- Start: listens for dogs touching each map's portal.
function LobbyService:Start()
	local function watch(player: Player)
		player.CharacterAdded:Connect(function()
			task.delay(0.2, placeNewDog, player)
		end)
		if player.Character then
			task.spawn(placeNewDog, player)
		end
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		pushedAt[player] = nil
	end)
	for _, mapId in MapPlaces.Portals do
		local trigger = MapPlaces.portal(mapId)
		if trigger == nil then
			warn(`[LobbyService] no {mapId} portal found: run builder 75_lobby (lighthouse) or CarnivalArt.apply() (carnival)`)
			continue
		end
		trigger.Touched:Connect(function(other: BasePart)
			local model = other:FindFirstAncestorOfClass("Model")
			local player = if model then Players:GetPlayerFromCharacter(model) else nil
			if player then
				LobbyService.enter(player, mapId)
			end
		end)
	end
end

return LobbyService
