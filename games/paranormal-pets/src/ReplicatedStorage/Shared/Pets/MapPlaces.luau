--!strict
-- MapPlaces: where each map's run pieces are in the Workspace (server and client both use it).
--   Lighthouse (map 1): built by builders 80_house / 75_lobby. Portal Map.Lobby.PortalTrigger, bank disc Map.Yard.Van.BankZone (on the boat),
--                       loot markers Workspace.Spawns.Creature / Relic.
--   Carnival   (map 2): placed by ServerStorage.CarnivalArt.apply(). Portal Map2.LobbyPortal.PortalTrigger (in the cemetery lobby), bank disc
--                       Map2.MoonlightCarnival.BankZone (the train), arrival Map2.MoonlightCarnival.SpawnPoint (station platform), loot markers
--                       Map2.MoonlightCarnival.Spawns.Creature / Relic, Ringmaster patrol markers Spawns.Patrol.
-- The map of the current (or next) run is the Workspace attribute RunMap; LobbyService sets it when the first dog steps through a portal.
local Workspace = game:GetService("Workspace")

local Progression = require(script.Parent.Parent.Config.Progression)

local MapPlaces = {}

MapPlaces.Portals = { "Lighthouse", "Carnival" } -- every map with a lobby portal

-- The map of the run that is on (or being gathered for).
function MapPlaces.runMap(): string
	local id = Workspace:GetAttribute("RunMap")
	return if type(id) == "string" and Progression.MapById[id] then id else Progression.CurrentMap
end

-- Workspace.Map2.MoonlightCarnival, or nil.
function MapPlaces.carnival(): Instance?
	local map2 = Workspace:FindFirstChild("Map2")
	return if map2 then map2:FindFirstChild("MoonlightCarnival") else nil
end

local function child(parent: Instance?, ...: string): Instance?
	local at = parent
	for _, name in { ... } do
		if at == nil then
			return nil
		end
		at = at:FindFirstChild(name)
	end
	return at
end

local function asPart(i: Instance?): BasePart?
	return if i and i:IsA("BasePart") then i :: BasePart else nil
end

-- The bank disc of a map (default: the run's map).
function MapPlaces.bankZone(mapId: string?): BasePart?
	local id = mapId or MapPlaces.runMap()
	if id == "Carnival" then
		return asPart(child(MapPlaces.carnival(), "BankZone"))
	end
	return asPart(child(Workspace, "Map", "Yard", "Van", "BankZone"))
end

-- The folder holding a map's loot markers (Creature, Relic, Patrol, ...).
function MapPlaces.spawns(mapId: string?): Instance?
	local id = mapId or MapPlaces.runMap()
	if id == "Carnival" then
		return child(MapPlaces.carnival(), "Spawns")
	end
	return Workspace:FindFirstChild("Spawns")
end

-- A map's lobby portal trigger (the glowing part you walk into).
function MapPlaces.portal(mapId: string): BasePart?
	if mapId == "Carnival" then
		return asPart(child(Workspace, "Map2", "LobbyPortal", "PortalTrigger"))
	end
	return asPart(child(Workspace, "Map", "Lobby", "PortalTrigger"))
end

-- The carnival portal's sign (a part with a SurfaceGui TextLabel named Label), or nil.
function MapPlaces.portalSign(mapId: string): BasePart?
	if mapId == "Carnival" then
		return asPart(child(Workspace, "Map2", "LobbyPortal", "PortalSign"))
	end
	return asPart(child(Workspace, "Map", "Lobby", "PortalSign"))
end

-- Where dogs arrive for the carnival (the station platform), or nil.
function MapPlaces.carnivalArrival(): BasePart?
	return asPart(child(MapPlaces.carnival(), "SpawnPoint"))
end

return MapPlaces
