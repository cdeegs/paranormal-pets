--!strict
-- MapPlaces: where each map's run pieces are in the Workspace (server and client both use it).
--   Lighthouse (map 1): built by builders 80_house / 75_lobby. Portal Map.Lobby.PortalTrigger, bank disc Map.Yard.Van.BankZone (on the boat),
--                       loot markers Workspace.Spawns.Creature / Relic.
--   Land maps (you walk in, no boat). Each is one model with the same children: BankZone (the bank disc), SpawnPoint (where dogs arrive,
--   facing -Z), Spawns.Creature / Relic (markers with Tier) and Spawns.Patrol (the monster's round). Its portal is a sibling LobbyPortal
--   (PortalTrigger + PortalSign) in the cemetery lobby.
--     Carnival   (map 2): Workspace.Map2.MoonlightCarnival, placed by ServerStorage.CarnivalArt.apply(). You bank at the train.
--     Greenhouse (map 3): Workspace.Map3.Greenhouse, placed by ServerStorage.GreenhouseArt.apply(). You bank at the garden cart.
--                         It also has Vines (vine walls) and Lanterns (lantern posts): see Config/Greenhouse.
-- The map of the current (or next) run is the Workspace attribute RunMap; LobbyService sets it when the first dog steps through a portal.
local Workspace = game:GetService("Workspace")

local Progression = require(script.Parent.Parent.Config.Progression)

local MapPlaces = {}

export type Land = { Folder: string, Model: string, Ride: string }

MapPlaces.Land = {
	Carnival = { Folder = "Map2", Model = "MoonlightCarnival", Ride = "train" },
	Greenhouse = { Folder = "Map3", Model = "Greenhouse", Ride = "cart" },
} :: { [string]: Land }

MapPlaces.Portals = { "Lighthouse", "Carnival", "Greenhouse" } -- every map with a lobby portal

-- The map of the run that is on (or being gathered for).
function MapPlaces.runMap(): string
	local id = Workspace:GetAttribute("RunMap")
	return if type(id) == "string" and Progression.MapById[id] then id else Progression.CurrentMap
end

-- True for a map you walk into (no boat). Default: the run's map.
function MapPlaces.isLand(mapId: string?): boolean
	return MapPlaces.Land[mapId or MapPlaces.runMap()] ~= nil
end

-- What you bring pets to on a map: "boat", "train" or "cart". Default: the run's map.
function MapPlaces.ride(mapId: string?): string
	local land = MapPlaces.Land[mapId or MapPlaces.runMap()]
	return if land then land.Ride else "boat"
end

-- A land map's model in the Workspace (Workspace.Map2.MoonlightCarnival, Workspace.Map3.Greenhouse), or nil.
function MapPlaces.landModel(mapId: string): Instance?
	local land = MapPlaces.Land[mapId]
	local folder = if land then Workspace:FindFirstChild(land.Folder) else nil
	return if folder and land then folder:FindFirstChild(land.Model) else nil
end

-- Workspace.Map2.MoonlightCarnival, or nil.
function MapPlaces.carnival(): Instance?
	return MapPlaces.landModel("Carnival")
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
	if MapPlaces.Land[id] then
		return asPart(child(MapPlaces.landModel(id), "BankZone"))
	end
	return asPart(child(Workspace, "Map", "Yard", "Van", "BankZone"))
end

-- The folder holding a map's loot markers (Creature, Relic, Patrol, ...).
function MapPlaces.spawns(mapId: string?): Instance?
	local id = mapId or MapPlaces.runMap()
	if MapPlaces.Land[id] then
		return child(MapPlaces.landModel(id), "Spawns")
	end
	return Workspace:FindFirstChild("Spawns")
end

-- A map's lobby portal trigger (the glowing part you walk into).
function MapPlaces.portal(mapId: string): BasePart?
	local land = MapPlaces.Land[mapId]
	if land then
		return asPart(child(Workspace, land.Folder, "LobbyPortal", "PortalTrigger"))
	end
	return asPart(child(Workspace, "Map", "Lobby", "PortalTrigger"))
end

-- A map's portal sign (a part with a SurfaceGui TextLabel named Label), or nil.
function MapPlaces.portalSign(mapId: string): BasePart?
	local land = MapPlaces.Land[mapId]
	if land then
		return asPart(child(Workspace, land.Folder, "LobbyPortal", "PortalSign"))
	end
	return asPart(child(Workspace, "Map", "Lobby", "PortalSign"))
end

-- Where dogs arrive on a land map (the carnival's station platform, the greenhouse gate), or nil.
function MapPlaces.arrival(mapId: string): BasePart?
	return asPart(child(MapPlaces.landModel(mapId), "SpawnPoint"))
end

function MapPlaces.carnivalArrival(): BasePart?
	return MapPlaces.arrival("Carnival")
end

return MapPlaces
