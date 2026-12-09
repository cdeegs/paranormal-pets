--!strict
-- ExpeditionService: one run (Batch 4): Lobby, Countdown, Running (the Dawn timer, banking at the van), Results, then Lobby again.
-- The state is a pair of Workspace attributes (RunState, RunEndsAt = server time) so late joiners see it; the
-- ExpeditionStateChanged remote tells the clients the moment it changes. Ghosts, the Lamplighter and the results screen come later.
-- Banking rules are in Pets/BankRules; "Auto" (default) banks an item the moment you carry it into the van zone.
-- (Named Expedition because "RunService" is a built-in Roblox service.)
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CarryConfig = require(ReplicatedStorage.Shared.Config.Carry)
local Expedition = require(ReplicatedStorage.Shared.Config.Expedition)
local BankRules = require(ReplicatedStorage.Shared.Pets.BankRules)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local CarryService = require(script.Parent.CarryService)
local CreatureService = require(script.Parent.CreatureService)
local LamplighterService = require(script.Parent.LamplighterService)
local GhostService = require(script.Parent.GhostService)
local FormService = require(script.Parent.FormService)
local GlitchService = require(script.Parent.GlitchService)
local SquadPoolService = require(script.Parent.SquadPoolService)
local BoatService = require(script.Parent.BoatService)
local LobbyService = require(script.Parent.LobbyService)

local ExpeditionService = {}

local state = "Lobby"
local endsAt = 0
local restingSince: { [Instance]: number } = {} -- "Drop" mode: when a loose item first sat in the zone

-- Returns the center of the van's bank zone (flat), or nil if the yard isn't built yet.
local function zoneCenter(): Vector3?
	local map = Workspace:FindFirstChild("Map")
	local yard = if map then map:FindFirstChild("Yard") else nil
	local van = if yard then yard:FindFirstChild("Van") else nil
	local zone = if van then van:FindFirstChild("BankZone") else nil
	if zone and zone:IsA("BasePart") then
		return (zone :: BasePart).Position
	end
	return nil
end

-- Flat (ground) distance between two points.
local function flatDistance(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

-- Moves to a new state, publishes it, and tells every player.
local function setState(new: string, seconds: number)
	state = new
	endsAt = Workspace:GetServerTimeNow() + seconds
	Workspace:SetAttribute("RunState", state)
	Workspace:SetAttribute("RunEndsAt", endsAt)
	Net.Server.fireAll("ExpeditionStateChanged", state, endsAt)
end

-- Banks one item: the coins go into the pool.
local function bankItem(itemId: string)
	local value = BankRules.valueOf(itemId)
	if value then
		SquadPoolService.add(value, itemId)
		FormService.onBanked(itemId)
	end
end

-- Runs every frame while a run is on: banks what is carried (or loose, per Config) inside the van zone.
local function checkBanking(center: Vector3)
	local running = state == "Running"
	if Expedition.Bank.Mode == "Auto" then
		for _, player in Players:GetPlayers() do
			local item = CarryService.carriedItem(player)
			local root = if item then item.PrimaryPart else nil
			if item and root then
				local ok = BankRules.shouldBank({
					running = running,
					carried = true,
					thrown = false,
					distance = flatDistance(root.Position, center),
					restSeconds = 0,
				})
				if ok then
					local id = CarryService.consume(player)
					if id then
						bankItem(id)
					end
				end
			end
		end
		return
	end
	local now = os.clock()
	for _, item in CollectionService:GetTagged(CarryConfig.Tag) do
		local root = (item :: Model).PrimaryPart
		local id = item:GetAttribute(CarryConfig.ItemIdAttribute)
		if root and type(id) == "string" then
			local carried = item:GetAttribute(CarryConfig.CarriedByAttribute) ~= nil
			local thrown = item:GetAttribute("Thrown") == true
			local distance = flatDistance(root.Position, center)
			if distance <= Expedition.BankZoneRadius and restingSince[item] == nil then
				restingSince[item] = now
			elseif distance > Expedition.BankZoneRadius then
				restingSince[item] = nil
			end
			local since = restingSince[item]
			local ok = BankRules.shouldBank({
				running = running,
				carried = carried,
				thrown = thrown,
				distance = distance,
				restSeconds = if since then now - since else 0,
			})
			if ok then
				restingSince[item] = nil
				item:Destroy()
				bankItem(id)
			end
		end
	end
end

-- Starts a run: empty pool, fresh creatures and relics.
local function startRun()
	SquadPoolService.reset()
	-- (The boat is NOT reset here: players are already on the dock or driving by the time the countdown ends. It goes back to its berth when everyone returns to the lobby.)
	restingSince = {}
	local placed = CreatureService.spawnRun()
	if placed == 0 then
		warn("[ExpeditionService] nothing spawned: run builders 80_house and 60_test_items")
	end
	LamplighterService.spawn()
	GlitchService.onRunStart()
	setState("Running", Expedition.DawnSeconds)
end

-- Ends a run: everyone lets go, items are cleared, and the squad's payout is announced (the results screen is Batch 6).
local function endRun(reason: string)
	CarryService.dropEveryone()
	LamplighterService.despawn()
	GlitchService.onRunEnd()
	local total = SquadPoolService.total()
	local share = BankRules.share(total, LobbyService.inMapCount())
	local banked = SquadPoolService.bankedList()
	for _, player in Players:GetPlayers() do
		if LobbyService.isInMap(player) then
			FormService.onRunFinished(player, share)
		end
	end
	CreatureService.clearRun()
	setState("Results", Expedition.ResultsSeconds)
	Net.Server.fireAll("ResultsShown", { total = total, share = share, banked = banked, reason = reason })
end

-- Advances the run clock once a frame: the lobby waits for players, the others wait for their timer.
local function onFrame()
	local now = Workspace:GetServerTimeNow()
	local count = LobbyService.inMapCount() -- only dogs that went through the lobby portal
	if state == "Lobby" then
		if count >= Expedition.MinPlayersToStart then
			setState("Countdown", Expedition.CountdownSeconds)
		end
	elseif state == "Countdown" then
		if count < Expedition.MinPlayersToStart then
			setState("Lobby", 0)
		elseif now >= endsAt then
			startRun()
		end
	elseif state == "Running" then
		if count == 0 or now >= endsAt then
			endRun("Dawn")
		elseif GhostService.everyoneIsGhost() then
			endRun("AllCaught")
		end
	elseif state == "Results" then
		if now >= endsAt then
			GhostService.reviveAll()
			LobbyService.returnAll() -- everyone back to the lobby
			BoatService.reset() -- the boat goes back to its berth at the start dock (nobody is in the map now)
			setState("Lobby", 0)
		end
	end
	local center = zoneCenter()
	if center and state == "Running" then
		checkBanking(center)
	end
end

-- Init: publish the starting state. Must not yield.
function ExpeditionService:Init()
	Workspace:SetAttribute("RunState", "Lobby")
	Workspace:SetAttribute("RunEndsAt", 0)
end

-- Start: the per-frame run loop.
function ExpeditionService:Start()
	RunService.Heartbeat:Connect(onFrame)
end

-- Returns the current state: Lobby | Countdown | Running | Results.
function ExpeditionService.state(): string
	return state
end

return ExpeditionService
