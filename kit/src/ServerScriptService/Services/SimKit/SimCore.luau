--!strict
-- Services/SimKit/SimCore: what every SimKit service shares (not a service: it has no Init/Start and lives in a folder,
-- so Boot never lists it). Content detection, the player's SimData, replication, passes, the server clock, funnel
-- steps by NAME, distances from server-side character positions, and the SimKit signals.
-- "Installed" = Config/SimKit.Enabled and the place has SimKit content: ServerStorage.SimKit or a plot tagged
-- Config/SimKit.Plots.Tag. Otherwise every SimKit service stays idle (like TableKit in a non-table place).
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config.SimKit)
local AnalyticsConfig = require(ReplicatedStorage.Shared.Config.Analytics)
local SimTypes = require(ReplicatedStorage.Shared.SimKit.Types)
local Geometry = require(ReplicatedStorage.Shared.SimKit.Geometry)
local TunableConfig = require(ReplicatedStorage.Shared.Config.Tunables)
local Tunables = require(ReplicatedStorage.Shared.Tunables)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local DataService = require(script.Parent.Parent.DataService)
local AnalyticsService = require(script.Parent.Parent.AnalyticsService)
local PassService = require(script.Parent.Parent.PassService)
local FlagService = require(script.Parent.Parent.FlagService)

local SimCore = {}

SimCore.Config = Config
-- (player, uid, unit, source) after a unit joins a player's data. source: "Conveyor" | "Stock" | "Roll" | "Steal" | ...
SimCore.UnitAdded = Signal.new()
-- (player) after the player's units changed in any way (models + income are refreshed from it)
SimCore.UnitsChanged = Signal.new()
-- (event, carry, thief?, owner?) for every theft event: Started | Delivered | Recovered | Returned (StealService)
SimCore.Theft = Signal.new()

local installedCache: boolean? = nil

function SimCore.installed(): boolean
	if installedCache == nil then
		installedCache = Config.Enabled
			and (ServerStorage:FindFirstChild("SimKit") ~= nil or #CollectionService:GetTagged(Config.Plots.Tag) > 0)
	end
	return installedCache == true
end

function SimCore.idleNote(service: string)
	print(`[SimKit] no ServerStorage.SimKit and no {Config.Plots.Tag} plots: not a SimKit place, {service} idle`)
end

function SimCore.data(player: Player): SimTypes.SimData?
	local data = DataService.Get(player)
	return if data then data.Sim else nil
end

-- Mark the Sim key dirty: DataService sends the changed paths once this frame (Bible 56a).
function SimCore.dirty(player: Player)
	DataService.Replicate(player, "Sim")
end

function SimCore.now(): number
	return workspace:GetServerTimeNow()
end

-- Passes that matter to SimKit (income multipliers + luck), from PassService (= Pass_<Key> attributes).
function SimCore.passes(player: Player): { [string]: boolean }
	local out: { [string]: boolean } = {}
	for key in Config.Income.PassMultipliers do
		out[key] = PassService.Owns(player, key)
	end
	for key in Config.Conveyor.LuckPasses do
		out[key] = PassService.Owns(player, key)
	end
	return out
end

-- Personal luck: the best LuckPasses multiplier the player owns (1 = none).
function SimCore.luck(player: Player): number
	local best = 1
	for key, mult in Config.Conveyor.LuckPasses do
		if mult > best and PassService.Owns(player, key) then
			best = mult
		end
	end
	return best
end

function SimCore.flagOn(name: string?): boolean
	return name == nil or FlagService.On(name)
end

function SimCore.notify(player: Player, text: string, kind: string)
	Net.Server.fire(player, "Notify", text, kind)
end

-- Onboarding funnel step by NAME (Config/SimKit.Funnel -> Config/Analytics.Funnel); unknown names are skipped.
function SimCore.funnel(player: Player, name: string)
	local step = table.find(AnalyticsConfig.Funnel, name)
	if step ~= nil then
		AnalyticsService.Funnel(player, step, name)
	end
end

-- Server-side position of the player's character (HumanoidRootPart), or nil while dead/loading.
function SimCore.rootPosition(player: Player): Geometry.Point?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root ~= nil and root:IsA("BasePart") then
		return (root :: BasePart).Position :: any
	end
	return nil
end

-- Flat distance from the player's character to a part (math.huge when unknown: fails every distance rung).
function SimCore.distanceTo(player: Player, part: Instance?): number
	local at = SimCore.rootPosition(player)
	if at == nil or part == nil or not part:IsA("BasePart") then
		return math.huge
	end
	return Geometry.flat(at, (part :: BasePart).Position :: any)
end

-- A Config/Tunables override (server-wide default) when the key exists there, else the fallback.
function SimCore.tunable(key: string?, fallback: number): number
	if key == nil then
		return fallback
	end
	if TunableConfig.Defs[key] == nil then
		return fallback
	end
	local value: unknown = Tunables.Default(key)
	return if type(value) == "number" then value else fallback
end

-- An authored unit template: ReplicatedStorage.SimKit.Units.<name>, else ServerStorage.SimKit.Units.<name>.
function SimCore.unitTemplate(unitId: string): Instance?
	local def = Config.Units[unitId]
	local name = (def and def.Model) or unitId
	for _, root in { ReplicatedStorage:FindFirstChild("SimKit"), ServerStorage:FindFirstChild("SimKit") } do
		local units = root and root:FindFirstChild("Units")
		local found = units and units:FindFirstChild(name)
		if found ~= nil then
			return found
		end
	end
	return nil
end

return SimCore
