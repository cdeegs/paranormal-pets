--!strict
-- SimKit/ConveyorService: the seeded unit stream of Steal-a formats. Shared/SimKit/Conveyor decides WHAT spawn k is
-- (hash of seed + server salt + k, luck-adjusted) and WHEN (k * SpawnSeconds on the server clock); this shell shows it:
--   * the path = an authored instance tagged SimKitConveyor holding BaseParts WP_01..WP_NN (world builder)
--   * belt units = pooled clones of authored templates (ReplicatedStorage.SimKit.Units.<Model>) in its Belt folder,
--     attributes SpawnIndex, UnitId, Mut, Price; their authored ProximityPrompt (tag SimKitPrompt, SimAction BuyUnit)
--     makes the client send SimBuyUnit(spawnIndex)
--   * buying: on the belt, close enough (BuyDistance), room at home, SpendMoney, then UnitService.Give
-- Server luck = the best Config.Conveyor.LuckPasses multiplier owned by anyone in the server (ReplicatedStorage
-- attribute SimServerLuck). One Heartbeat loop at 10 Hz moves every belt unit (Bible 55). Idle without a path.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Conveyor = require(ReplicatedStorage.Shared.SimKit.Conveyor)
local Geometry = require(ReplicatedStorage.Shared.SimKit.Geometry)
local Rng = require(ReplicatedStorage.Shared.SimKit.Rng)
local Units = require(ReplicatedStorage.Shared.SimKit.Units)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local SimCore = require(script.Parent.SimCore)
local UnitService = require(script.Parent.UnitService)
local EconomyService = require(script.Parent.Parent.EconomyService)

local Config = SimCore.Config

type BeltUnit = { index: number, unitId: string, mut: string, price: number, model: Instance? }

local ConveyorService = {}

local active = false
local points: { Geometry.Point } = {}
local beltFolder: Instance? = nil
local pool: Instance? = nil
local belt: { [number]: BeltUnit } = {}
local sold: { [number]: boolean } = {}
local seed = 0
local spawnSeconds = 1
local serverLuck = 1

function ConveyorService.Luck(): number
	return serverLuck
end

local function updateLuck()
	local best = 1
	for _, player in Players:GetPlayers() do
		best = math.max(best, SimCore.luck(player))
	end
	serverLuck = best
	ReplicatedStorage:SetAttribute("SimServerLuck", best)
end

-- Price of a belt unit: the unit's Price x its mutation multiplier.
local function priceOf(unitId: string, mut: string): number
	local def = Config.Units[unitId]
	return if def then math.floor(def.Price * Units.mutMult(Config, mut) + 0.5) else 0
end

local function takeModel(unitId: string): Instance?
	local template = SimCore.unitTemplate(unitId)
	if template == nil then
		return nil
	end
	local p = pool
	if p ~= nil then
		for _, m in p:GetChildren() do
			if m:GetAttribute("PoolOf") == template.Name then
				return m
			end
		end
	end
	local model = template:Clone()
	model:SetAttribute("PoolOf", template.Name)
	return model
end

local function release(entry: BeltUnit)
	local model = entry.model
	entry.model = nil
	if model ~= nil then
		if pool ~= nil then
			model.Parent = pool
		else
			model:Destroy()
		end
	end
end

local function place(entry: BeltUnit, now: number)
	local model = entry.model
	if model == nil or not model:IsA("PVInstance") then
		return
	end
	local t = Conveyor.progress(entry.index, now, spawnSeconds, Config.Conveyor.WalkSeconds)
	local x, y, z = Geometry.along(points, t)
	local ax, ay, az = Geometry.along(points, math.min(1, t + 0.02))
	if ax == x and az == z then
		(model :: PVInstance):PivotTo(CFrame.new(x, y, z))
	else
		(model :: PVInstance):PivotTo(CFrame.lookAt(Vector3.new(x, y, z), Vector3.new(ax, ay, az)))
	end
end

local function step()
	local now = SimCore.now()
	local live: { [number]: boolean } = {}
	for _, k in Conveyor.active(now, spawnSeconds, Config.Conveyor.WalkSeconds, Config.Conveyor.MaxOnBelt) do
		live[k] = true
		if belt[k] == nil and not sold[k] then
			local unitId, mut = Conveyor.roll(Config, seed, k, serverLuck)
			if unitId ~= nil then
				local entry: BeltUnit = { index = k, unitId = unitId, mut = mut, price = priceOf(unitId, mut), model = takeModel(unitId) }
				local model = entry.model
				if model ~= nil then
					model.Name = "Belt" .. k
					model:SetAttribute("SpawnIndex", k)
					model:SetAttribute("UnitId", unitId)
					model:SetAttribute("Mut", mut)
					model:SetAttribute("Price", entry.price)
					model.Parent = beltFolder
				end
				belt[k] = entry
			end
		end
	end
	for k, entry in belt do
		if not live[k] then
			release(entry)
			belt[k] = nil
		else
			place(entry, now)
		end
	end
	for k in sold do
		if not live[k] then
			sold[k] = nil
		end
	end
end

-- Buy belt unit k. (uid?, reason?)
function ConveyorService.Buy(player: Player, k: number): (string?, string?)
	local entry = belt[k]
	local sim = SimCore.data(player)
	if entry == nil or sim == nil then
		return nil, "gone"
	end
	local model = entry.model
	if model ~= nil and model:IsA("PVInstance") then
		local at = SimCore.rootPosition(player)
		local pivot = (model :: PVInstance):GetPivot().Position
		if at == nil or Geometry.flat(at, pivot :: any) > Config.Conveyor.BuyDistance then
			return nil, "far"
		end
	end
	if not Units.hasRoom(sim, Config) then
		return nil, "full"
	end
	if not EconomyService.SpendMoney(player, entry.price, Config.Reasons.Buy) then
		return nil, "money"
	end
	belt[k] = nil
	sold[k] = true
	release(entry)
	UnitService.CountPurchase(player)
	return UnitService.Give(player, entry.unitId, entry.mut, "Conveyor")
end

-- Belt contents for specs and admin tools: { [spawnIndex] = { unitId, mut, price } }.
function ConveyorService.Belt(): { [number]: { unitId: string, mut: string, price: number } }
	local out = {}
	for k, e in belt do
		out[k] = { unitId = e.unitId, mut = e.mut, price = e.price }
	end
	return out
end

function ConveyorService.Init(_self: any)
	if not SimCore.installed() or not Config.Conveyor.Enabled then
		SimCore.idleNote("ConveyorService")
		return
	end
	local path = CollectionService:GetTagged("SimKitConveyor")[1]
	if path == nil then
		print("[SimKit] no SimKitConveyor path in this place: ConveyorService idle")
		return
	end
	local wps: { { n: number, part: BasePart } } = {}
	for _, d in path:GetDescendants() do
		local n = tonumber(string.match(d.Name, "^WP_(%d+)$"))
		if n ~= nil and d:IsA("BasePart") then
			table.insert(wps, { n = n, part = d :: BasePart })
		end
	end
	table.sort(wps, function(a: { n: number, part: BasePart }, b: { n: number, part: BasePart }): boolean
		return a.n < b.n
	end)
	assert(#wps >= 2, `[SimKit] {path:GetFullName()} needs at least two waypoints WP_01, WP_02 (run the world builder)`)
	for _, w in wps do
		table.insert(points, w.part.Position :: any)
	end
	beltFolder = path:FindFirstChild("Belt") or path
	local storage = ServerStorage:FindFirstChild("SimKit")
	pool = storage and storage:FindFirstChild("Pool")
	seed = Rng.hash(Config.Conveyor.Seed, Rng.fromString(game.JobId))
	spawnSeconds = SimCore.tunable(Config.Conveyor.Tunable, Config.Conveyor.SpawnSeconds)
	active = true
	Net.Server.on("SimBuyUnit", Remotes.SimBuyUnit, function(player: Player, k: number)
		local uid, reason = ConveyorService.Buy(player, k)
		if uid == nil and reason == "money" then
			SimCore.notify(player, `Not enough {Config.Names.Currency} yet!`, "Bad")
		elseif uid == nil and reason == "full" then
			SimCore.notify(player, `Your {Config.Names.Base} is full. Sell a {Config.Names.Unit} first.`, "Bad")
		end
	end)
end

function ConveyorService.Start(_self: any)
	if not active then
		return
	end
	updateLuck()
	Players.PlayerAdded:Connect(function()
		task.delay(6, updateLuck) -- passes are verified a few seconds after join (PassService)
	end)
	Players.PlayerRemoving:Connect(function()
		task.defer(updateLuck)
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc >= 0.1 then
			acc = 0
			step()
		end
	end)
end

return ConveyorService
