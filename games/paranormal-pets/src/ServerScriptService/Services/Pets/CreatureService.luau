--!strict
-- CreatureService: panicked creatures (Batch 3). A creature that is loose (not in a mouth, not flying through the
-- air) for RunBackDelay seconds runs back toward its home spot, its "room". Relics stay where they land.
-- Home = the position the creature first sat at (attribute `Home`); Batch 4's spawn points will set it.
-- The straight-line run is a placeholder: walls and pathfinding come with the house (Batch 4/5).
-- Batch 4: spawnRun puts creatures and relics on the house's spawn points; clearRun removes them.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CarryConfig = require(ReplicatedStorage.Shared.Config.Carry)
local Creatures = require(ReplicatedStorage.Shared.Config.Creatures)
local Expedition = require(ReplicatedStorage.Shared.Config.Expedition)
local Relics = require(ReplicatedStorage.Shared.Config.Relics)
local CarryRules = require(ReplicatedStorage.Shared.Pets.CarryRules)
local BankRules = require(ReplicatedStorage.Shared.Pets.BankRules)
local TierRules = require(ReplicatedStorage.Shared.Pets.TierRules)
local MapPlaces = require(ReplicatedStorage.Shared.Pets.MapPlaces)

local CreatureService = {}

local looseSince: { [Instance]: number } = {} -- when each creature last became loose (os.clock)

-- Runs one frame for one creature: starts the loose timer, and runs it home once the delay has passed.
local function stepCreature(item: any, now: number)
	if not CarryConfig.Panic.RunBackEnabled then
		return -- dropped creatures stay put
	end
	local body = item.PrimaryPart
	local id = item:GetAttribute(CarryConfig.ItemIdAttribute)
	if body == nil or type(id) ~= "string" or Creatures.ById[id] == nil then
		return -- relics (and anything unknown) stay where they land
	end
	if item:GetAttribute("Home") == nil then
		item:SetAttribute("Home", body.Position) -- first time we see it: here is home
	end
	-- Held in a mouth or flying through the air: not loose.
	if item:GetAttribute(CarryConfig.CarriedByAttribute) ~= nil or item:GetAttribute("Thrown") == true then
		looseSince[item] = nil
		return
	end
	local since = looseSince[item]
	if since == nil then
		looseSince[item] = now
		return
	end
	local home: Vector3 = item:GetAttribute("Home")
	local toHome = Vector3.new(home.X - body.Position.X, 0, home.Z - body.Position.Z)
	if CarryRules.shouldRunBack(now - since, toHome.Magnitude) then
		local dir = toHome.Unit
		local speed = CarryConfig.Panic.RunBackSpeed
		-- Keep gravity (Y), set the sideways speed, and stop it tumbling.
		body.AssemblyLinearVelocity = Vector3.new(dir.X * speed, body.AssemblyLinearVelocity.Y, dir.Z * speed)
		body.AssemblyAngularVelocity = Vector3.zero
	end
end

-- Returns the spawn Parts in <the map's spawns folder>.<folderName>, shuffled (Pets/MapPlaces: Workspace.Spawns for the lighthouse,
-- Map2.MoonlightCarnival.Spawns for the carnival).
local function shuffledPoints(folderName: string, mapId: string): { BasePart }
	local spawns = MapPlaces.spawns(mapId)
	local folder = if spawns then spawns:FindFirstChild(folderName) else nil
	local points: { BasePart } = {}
	if folder then
		for _, child in folder:GetChildren() do
			if child:IsA("BasePart") then
				table.insert(points, child :: BasePart)
			end
		end
	end
	for i = #points, 2, -1 do
		local j = math.random(i)
		points[i], points[j] = points[j], points[i]
	end
	return points
end

-- Clones `count` models, each a weighted pick from `ids`, onto the first `count` of these points. Returns how many it placed.
local function fill(points: { BasePart }, count: number, source: Instance?, ids: { string }, weights: { number }, values: { number }): number
	local live = Workspace:FindFirstChild("Live")
	local items = if live then live:FindFirstChild("Items") else nil
	if source == nil or items == nil then
		warn("[CreatureService] Workspace.Live.Items or the item models are missing: run builders 10_pets_layout and 60_test_items")
		return 0
	end
	local placed = 0
	-- Floors: a marker with a Tier attribute favors the item whose value matches its floor (best loot at the top).
	local tiers = 1
	for _, point in points do
		local t = point:GetAttribute("Tier")
		if type(t) == "number" and t > tiers then
			tiers = t
		end
	end
	for i = 1, math.min(count, #points) do
		local tier = points[i]:GetAttribute("Tier")
		local useWeights = weights
		if type(tier) == "number" and tiers > 1 then
			useWeights = TierRules.weights(values, weights, tier, tiers)
		end
		local pick = BankRules.pickWeighted(useWeights, math.random())
		local template = if pick then source:FindFirstChild(ids[pick]) else nil
		if template and template:IsA("Model") then
			local copy: any = template:Clone()
			local rotation = (template :: any):GetPivot().Rotation
			copy:PivotTo(CFrame.new(points[i].Position + Vector3.new(0, 1.5, 0)) * rotation)
			copy.Parent = items
			placed += 1
		end
	end
	return placed
end

-- Puts this run's creatures and relics on the map's spawn points (random points, weighted picks). Returns how many it placed.
function CreatureService.spawnRun(mapId: string?): number
	local id = mapId or MapPlaces.runMap()
	local creatureCount = if id == "Carnival" then Expedition.Carnival.CreatureSpawnsPerRun else Expedition.CreatureSpawnsPerRun
	local relicCount = if id == "Carnival" then Expedition.Carnival.RelicSpawnsPerRun else Expedition.RelicSpawnsPerRun
	CreatureService.clearRun()
	local models = ReplicatedStorage:FindFirstChild("Models")
	local ids: { string } = {}
	local weights: { number } = {}
	local values: { number } = {}
	for _, c in Creatures.List do
		table.insert(ids, c.Id)
		table.insert(weights, c.SpawnWeight)
		table.insert(values, c.BankValue)
	end
	local placed = fill(shuffledPoints("Creature", id), creatureCount, if models then models:FindFirstChild("Creatures") else nil, ids, weights, values)
	local relicIds: { string } = {}
	local relicWeights: { number } = {}
	local relicValues: { number } = {}
	for _, r in Relics.List do
		table.insert(relicIds, r.Id)
		table.insert(relicWeights, r.SpawnWeight)
		table.insert(relicValues, r.Value)
	end
	placed += fill(shuffledPoints("Relic", id), relicCount, if models then models:FindFirstChild("Relics") else nil, relicIds, relicWeights, relicValues)
	return placed
end

-- Removes everything the last run spawned.
function CreatureService.clearRun()
	local live = Workspace:FindFirstChild("Live")
	local items = if live then live:FindFirstChild("Items") else nil
	if items then
		items:ClearAllChildren()
	end
	table.clear(looseSince)
end

-- Init: nothing to connect. Must not yield.
function CreatureService:Init() end

-- Start: the per-frame loop over every item tagged Grabbable.
function CreatureService:Start()
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		for _, item in CollectionService:GetTagged(CarryConfig.Tag) do
			stepCreature(item, now)
		end
	end)
end

return CreatureService
