--!strict
-- CreatureService: panicked creatures (Batch 3). A creature that is loose (not in a mouth, not flying through the
-- air) for RunBackDelay seconds runs back toward its home spot, its "room". Relics stay where they land.
-- Home = the position the creature first sat at (attribute `Home`); Batch 4's spawn points will set it.
-- The straight-line run is a placeholder: walls and pathfinding come with the house (Batch 4/5).
-- Batch 4: spawnRun puts creatures and relics on the house's spawn points; clearRun removes them.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CarryConfig = require(ReplicatedStorage.Shared.Config.Carry)
local Fun = require(ReplicatedStorage.Shared.Config.Fun)
local Creatures = require(ReplicatedStorage.Shared.Config.Creatures)
local Expedition = require(ReplicatedStorage.Shared.Config.Expedition)
local Relics = require(ReplicatedStorage.Shared.Config.Relics)
local CarryRules = require(ReplicatedStorage.Shared.Pets.CarryRules)
local BankRules = require(ReplicatedStorage.Shared.Pets.BankRules)
local TierRules = require(ReplicatedStorage.Shared.Pets.TierRules)
local MapPlaces = require(ReplicatedStorage.Shared.Pets.MapPlaces)
local RosterRules = require(ReplicatedStorage.Shared.Pets.RosterRules)
local Cages = require(ReplicatedStorage.Shared.Config.Cages)
local MapRulesConfig = require(ReplicatedStorage.Shared.Config.MapRules)
local CageService = require(script.Parent.CageService)

local Comeback = require(ReplicatedStorage.Shared.Config.Comeback)
local ComebackRules = require(ReplicatedStorage.Shared.Pets.ComebackRules)

local CreatureService = {}

-- A pet that ends up on the sea hops back onto dry land (overhaul batch 7: a dog that walks off a dock is put back on the boat,
-- but the pet in its mouth was left floating out of reach).
local SEA_CHECK_BELOW = -0.5 -- only pets lying this low are checked (a pet on a dock or the boat deck lies above 1)
local SEA_SECONDS = 1.5 -- on the sea this long: back to dry land
local lastDry: { [Instance]: Vector3 } = {} -- where its carrier last stood on solid ground
local seaSince: { [Instance]: number } = {}

-- What is under a spot: "Sea", "Land" or nil (nothing within reach).
local function groundKind(at: Vector3, ignore: Instance): string?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local live = Workspace:FindFirstChild("Live")
	params.FilterDescendantsInstances = if live then { ignore, live } else { ignore }
	local hit = Workspace:Raycast(at + Vector3.new(0, 3, 0), Vector3.new(0, -12, 0), params)
	if hit == nil then
		return nil
	end
	return if hit.Instance.Name == "Sea" then "Sea" else "Land"
end

local looseSince: { [Instance]: number } = {} -- when each creature last became loose (os.clock)

-- The jackpot creature runs from the nearest living dog in range (never further than Leash from home, never off a ledge).
-- Returns true while it is fleeing (then the run-home step is skipped).
local function flee(item: any, body: BasePart, home: Vector3): boolean
	local nearest: Vector3? = nil
	local nearestD = Fun.Jackpot.FleeRadius
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root: any = if character and player:GetAttribute("InMap") == true then character.PrimaryPart else nil
		local humanoid: any = if character then character:FindFirstChildOfClass("Humanoid") else nil
		if root and humanoid and humanoid.Health > 0 then
			local d = Vector3.new(root.Position.X - body.Position.X, 0, root.Position.Z - body.Position.Z).Magnitude
			if d < nearestD then
				nearest, nearestD = root.Position, d
			end
		end
	end
	if nearest == nil then
		return false
	end
	local away = Vector3.new(body.Position.X - nearest.X, 0, body.Position.Z - nearest.Z)
	if away.Magnitude < 0.1 then
		away = Vector3.new(1, 0, 0)
	end
	local dir = away.Unit
	local fromHome = Vector3.new(body.Position.X - home.X, 0, body.Position.Z - home.Z)
	if fromHome.Magnitude > Fun.Jackpot.Leash then
		dir = (dir - fromHome.Unit * 1.2).Unit -- at the end of its leash it bends back toward home
	end
	-- never run off a ledge: try straight away, then left and right, else stand still (cornered!)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { item }
	local chosen: Vector3? = nil
	for _, angle in { 0, 50, -50, 100, -100 } do
		local r = math.rad(angle)
		local d = Vector3.new(dir.X * math.cos(r) + dir.Z * math.sin(r), 0, -dir.X * math.sin(r) + dir.Z * math.cos(r)) -- dir turned by angle
		local ahead = body.Position + d * 3
		local floor = Workspace:Raycast(ahead + Vector3.new(0, 1, 0), Vector3.new(0, -5, 0), params)
		local wall = Workspace:Raycast(body.Position, d * 2.5, params)
		if floor and wall == nil then
			chosen = d
			break
		end
	end
	if chosen then
		body.AssemblyLinearVelocity = Vector3.new(chosen.X * Fun.Jackpot.FleeSpeed, body.AssemblyLinearVelocity.Y, chosen.Z * Fun.Jackpot.FleeSpeed)
		body.AssemblyAngularVelocity = Vector3.zero
	end
	return true
end

-- Runs one frame for one creature: starts the loose timer, and runs it home once the delay has passed.
local function stepCreature(item: any, now: number)
	local body = item.PrimaryPart
	local id = item:GetAttribute(CarryConfig.ItemIdAttribute)
	if body == nil or type(id) ~= "string" or Creatures.ById[id] == nil then
		return -- relics (and anything unknown) stay where they land
	end
	if item:GetAttribute(Cages.CagedAttribute) == true then
		return -- locked in its cage (CageService): it waits for a dog
	end
	if item:GetAttribute("Home") == nil then
		item:SetAttribute("Home", body.Position) -- first time we see it: here is home
	end
	-- Held in a mouth or flying through the air: not loose.
	local carrierId = item:GetAttribute(CarryConfig.CarriedByAttribute)
	if carrierId ~= nil or item:GetAttribute("Thrown") == true then
		looseSince[item] = nil
		seaSince[item] = nil
		local carrier = if type(carrierId) == "number" then Players:GetPlayerByUserId(carrierId) else nil
		local character = if carrier then carrier.Character else nil
		local root: any = if character then character:FindFirstChild("HumanoidRootPart") else nil
		local humanoid: any = if character then character:FindFirstChildOfClass("Humanoid") else nil
		if root and humanoid and humanoid.FloorMaterial ~= Enum.Material.Air and humanoid.SeatPart == nil and root.Position.Y > 0.5 then
			lastDry[item] = root.Position
		end
		return
	end
	if body.Position.Y < SEA_CHECK_BELOW then
		local since = seaSince[item]
		if since == nil then
			seaSince[item] = now
		elseif now - since >= SEA_SECONDS then
			seaSince[item] = nil
			if groundKind(body.Position, item) == "Sea" then
				local dry = lastDry[item]
				local home = item:GetAttribute("Home")
				local spot: Vector3? = if dry and groundKind(dry, item) == "Land" then dry elseif typeof(home) == "Vector3" and groundKind(home, item) == "Land" then home else nil
				if spot then
					item:PivotTo(CFrame.new(spot + Vector3.new(0, 1.5, 0)) * item:GetPivot().Rotation)
					body.AssemblyLinearVelocity = Vector3.zero
					body.AssemblyAngularVelocity = Vector3.zero
				end
			end
		end
	else
		seaSince[item] = nil
	end
	local jackpot = item:GetAttribute(Fun.Jackpot.Attribute) == true
	if not CarryConfig.Panic.RunBackEnabled and not jackpot then
		return -- dropped creatures stay put
	end
	local home: Vector3 = item:GetAttribute("Home")
	local freedAt = item:GetAttribute("FreedAt")
	if jackpot and type(freedAt) == "number" and now - freedAt < Cages.FreedCalm then
		return -- just let out of its cage: it blinks for a moment before it runs
	end
	if jackpot and flee(item, body, home) then
		looseSince[item] = now -- running away, not going home
		return
	end
	if not CarryConfig.Panic.RunBackEnabled then
		return
	end
	local since = looseSince[item]
	if since == nil then
		looseSince[item] = now
		return
	end
	local toHome = Vector3.new(home.X - body.Position.X, 0, home.Z - body.Position.Z)
	if CarryRules.shouldRunBack(now - since, toHome.Magnitude) then
		local dir = toHome.Unit
		local speed = CarryConfig.Panic.RunBackSpeed
		-- Keep gravity (Y), set the sideways speed, and stop it tumbling.
		body.AssemblyLinearVelocity = Vector3.new(dir.X * speed, body.AssemblyLinearVelocity.Y, dir.Z * speed)
		body.AssemblyAngularVelocity = Vector3.zero
	end
end

-- Rotation: the spots used last night on each map go to the back of the line, so the cages move round all ~20 hand-checked
-- spots instead of landing on the same few (Charlie's v157 playtest).
local lastUsed: { [string]: { [Instance]: boolean } } = {}

-- Returns the spawn Parts in <the map's spawns folder>.<folderName>, shuffled (Pets/MapPlaces: Workspace.Spawns for the lighthouse,
-- Map2.MoonlightCarnival.Spawns for the carnival), last night's spots last.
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
	local key = mapId .. "/" .. folderName
	local used = lastUsed[key] or {}
	local fresh: { BasePart } = {}
	local stale: { BasePart } = {}
	for _, p in points do
		table.insert(if used[p] then stale else fresh, p)
	end
	for _, p in stale do
		table.insert(fresh, p)
	end
	-- a marker with AlwaysFill (the lighthouse's tide flats, Config/MapRules.Tide) always gets a pet: the reason to go at low tide
	local first: { BasePart } = {}
	local rest: { BasePart } = {}
	-- ...but only Tide.AlwaysFillCount of them: with all four first, a 6-pet first night put 4 pets out on the far flats (playtest 2026-12-16)
	for _, p in fresh do
		local always = p:GetAttribute("AlwaysFill") == true and #first < MapRulesConfig.Tide.AlwaysFillCount
		table.insert(if always then first else rest, p)
	end
	for _, p in rest do
		table.insert(first, p)
	end
	return first
end

-- Remembers which spots tonight used (the first `count` of the list fill() was given).
local function remember(folderName: string, mapId: string, points: { BasePart }, count: number)
	local set = {}
	for i = 1, math.min(count, #points) do
		set[points[i]] = true
	end
	lastUsed[mapId .. "/" .. folderName] = set
end

-- The Pet of the Week's gold glow and "Pet of the Week" tag (Config/Comeback).
local function weekTag(copy: any)
	copy:SetAttribute("PetOfWeek", true)
	local part = copy.PrimaryPart or copy:FindFirstChildWhichIsA("BasePart", true)
	if part == nil then
		return
	end
	local glow = Instance.new("PointLight")
	glow.Color = Comeback.EventColor
	glow.Range = 12
	glow.Brightness = 1.6
	glow.Parent = part
	local tag = Instance.new("BillboardGui")
	tag.Name = "WeekTag"
	tag.Size = UDim2.fromOffset(150, 30)
	tag.StudsOffsetWorldSpace = Vector3.new(0, 4.5, 0)
	tag.AlwaysOnTop = false
	tag.MaxDistance = 70
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Size = UDim2.fromScale(1, 1)
	text.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
	text.TextScaled = true
	text.Text = Comeback.EventTag
	text.TextColor3 = Comeback.EventColor
	text.TextStrokeTransparency = 0.2
	text.Parent = tag
	tag.Parent = part
end

-- Clones `count` models, each a weighted pick from `ids`, onto the first `count` of these points. Returns how many it placed.
-- `variantOf` (pets only) may turn a picked id into a rare variant; if that variant's art isn't installed the normal pet spawns.
local function fill(points: { BasePart }, count: number, source: Instance?, ids: { string }, weights: { number }, values: { number }, mapId: string?, variantOf: ((string) -> string)?, firstId: string?): number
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
		local id = if pick then ids[pick] else nil
		local forced = i == 1 and firstId ~= nil and source:FindFirstChild(firstId :: string) ~= nil
		if forced then
			id = firstId -- the Pet of the Week (Config/Comeback): one waits in every night, on every map
		end
		local template = if id then source:FindFirstChild(id) else nil
		if id and variantOf and not forced then
			local rolled = variantOf(id)
			local fancy = if rolled ~= id then source:FindFirstChild(rolled) else nil
			if fancy and fancy:IsA("Model") then
				id, template = rolled, fancy
			end
		end
		if id and template and template:IsA("Model") then
			local copy: any = template:Clone()
			local rotation = (template :: any):GetPivot().Rotation
			local creature = Creatures.ById[id]
			if creature then
				copy:ScaleTo(copy:GetScale() * creature.Scale * Creatures.WorldScale) -- real size (Config/Creatures.Scale, WorldScale); Motor6Ds and attachments scale too
			end
			copy:PivotTo(CFrame.new(points[i].Position + Vector3.new(0, 1.5, 0)) * rotation)
			if forced then
				weekTag(copy)
			end
			copy.Parent = items
			if creature then
				CageService.lock(copy, mapId, points[i]) -- pets wait in cages (Config/Cages); relics don't
			end
			placed += 1
		end
	end
	return placed
end

-- Puts this run's creatures and relics on the map's spawn points (random points, weighted picks). Returns how many it placed.
function CreatureService.spawnRun(mapId: string?): number
	local id = mapId or MapPlaces.runMap()
	local land: any = if MapPlaces.isLand(id) then (Expedition :: any)[id] else nil -- Expedition.Carnival / Expedition.Greenhouse
	local creatureCount = if land then land.CreatureSpawnsPerRun else Expedition.CreatureSpawnsPerRun
	local relicCount = if land then land.RelicSpawnsPerRun else Expedition.RelicSpawnsPerRun
	CreatureService.clearRun()
	local models = ReplicatedStorage:FindFirstChild("Models")
	local ids, weights, values = RosterRules.pool(id) -- this map's pets (Config/Creatures.Maps)
	local function variantOf(petId: string): string
		return RosterRules.rollVariant(petId, math.random()) -- a rare Moonlit or Rainbow pet now and then
	end
	local weekPet = ComebackRules.eventPet(ComebackRules.week(os.time()))
	local creaturePoints = shuffledPoints("Creature", id)
	remember("Creature", id, creaturePoints, creatureCount)
	local placed = fill(creaturePoints, creatureCount, if models then models:FindFirstChild("Creatures") else nil, ids, weights, values, id, variantOf, weekPet)
	local relicIds: { string } = {}
	local relicWeights: { number } = {}
	local relicValues: { number } = {}
	for _, r in Relics.List do
		table.insert(relicIds, r.Id)
		table.insert(relicWeights, r.SpawnWeight)
		table.insert(relicValues, r.Value)
	end
	-- One creature a night is the jackpot: gold, worth more, and it runs away (Config/Fun.Jackpot).
	local live = Workspace:FindFirstChild("Live")
	local liveItems = if live then live:FindFirstChild("Items") else nil
	if Fun.Jackpot.Enabled and liveItems then
		local creatures: { Instance } = {}
		for _, item in liveItems:GetChildren() do
			local itemId = item:GetAttribute(CarryConfig.ItemIdAttribute)
			if type(itemId) == "string" and Creatures.ById[itemId] and Creatures.ById[itemId].Rarity ~= "Secret" then
				table.insert(creatures, item)
			end
		end
		if #creatures > 0 then
			creatures[math.random(#creatures)]:SetAttribute(Fun.Jackpot.Attribute, true)
		end
	end
	local relicPoints = shuffledPoints("Relic", id)
	remember("Relic", id, relicPoints, relicCount)
	placed += fill(relicPoints, relicCount, if models then models:FindFirstChild("Relics") else nil, relicIds, relicWeights, relicValues, id)
	return placed
end

-- Makes more of tonight's creatures gold jackpots, up to `total` (the Full Moon night, Config/Expedition.Week.FinaleJackpots).
function CreatureService.setJackpots(total: number)
	local live = Workspace:FindFirstChild("Live")
	local liveItems = if live then live:FindFirstChild("Items") else nil
	if not Fun.Jackpot.Enabled or liveItems == nil then
		return
	end
	local plain: { Instance } = {}
	local have = 0
	for _, item in liveItems:GetChildren() do
		local itemId = item:GetAttribute(CarryConfig.ItemIdAttribute)
		if type(itemId) == "string" and Creatures.ById[itemId] and Creatures.ById[itemId].Rarity ~= "Secret" then
			if item:GetAttribute(Fun.Jackpot.Attribute) == true then
				have += 1
			else
				table.insert(plain, item)
			end
		end
	end
	while have < total and #plain > 0 do
		table.remove(plain, math.random(#plain)):SetAttribute(Fun.Jackpot.Attribute, true)
		have += 1
	end
end

-- The star moment (Config/Fun.StarMoment): one more of tonight's pets that nobody is carrying turns gold, worth a jackpot, and is
-- marked as the star pet (the clients raise a beam over it). Returns it, or nil if there is none left.
function CreatureService.starPet(): Instance?
	local live = Workspace:FindFirstChild("Live")
	local liveItems = if live then live:FindFirstChild("Items") else nil
	if not Fun.StarMoment.Enabled or liveItems == nil then
		return nil
	end
	local plain: { Instance } = {}
	for _, item in liveItems:GetChildren() do
		local itemId = item:GetAttribute(CarryConfig.ItemIdAttribute)
		if type(itemId) == "string" and Creatures.ById[itemId] and Creatures.ById[itemId].Rarity ~= "Secret"
			and item:GetAttribute(Fun.Jackpot.Attribute) ~= true and item:GetAttribute(CarryConfig.CarriedByAttribute) == nil then
			table.insert(plain, item)
		end
	end
	if #plain == 0 then
		return nil
	end
	local chosen = plain[math.random(#plain)]
	chosen:SetAttribute(Fun.Jackpot.Attribute, true)
	chosen:SetAttribute(Fun.StarMoment.Attribute, true)
	return chosen
end

-- A brand-new dog's first night (Config/Onboarding.Rookie): one free, uncaged Sheet Pup waits at `position` (the lighthouse dock),
-- glowing a little so it's the obvious first grab. Returns true if it was placed.
function CreatureService.spawnGift(position: Vector3): boolean
	local models = ReplicatedStorage:FindFirstChild("Models")
	local source = if models then models:FindFirstChild("Creatures") else nil
	local template = if source then source:FindFirstChild("SheetPup") else nil
	local live = Workspace:FindFirstChild("Live")
	local items = if live then live:FindFirstChild("Items") else nil
	if template == nil or not template:IsA("Model") or items == nil then
		return false
	end
	local copy: any = template:Clone()
	local creature = Creatures.ById.SheetPup
	if creature then
		copy:ScaleTo(copy:GetScale() * creature.Scale * Creatures.WorldScale)
	end
	copy:PivotTo(CFrame.new(position) * (template :: any):GetPivot().Rotation)
	copy:SetAttribute("Gift", true)
	copy:SetAttribute("Home", position) -- its spot on the dock (it comes back here if it lands in the sea far from land)
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(150, 245, 230)
	glow.Range = 10
	glow.Brightness = 1.5
	glow.Parent = copy.PrimaryPart or copy:FindFirstChildWhichIsA("BasePart", true)
	copy.Parent = items
	return true
end

-- Removes everything the last run spawned.
function CreatureService.clearRun()
	local live = Workspace:FindFirstChild("Live")
	local items = if live then live:FindFirstChild("Items") else nil
	if items then
		items:ClearAllChildren()
	end
	CageService.clear()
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
