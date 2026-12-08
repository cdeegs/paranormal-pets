--!strict
-- SimKit/StealService: base lock + stealing (Shared/SimKit/Steal holds the rules; this shell feeds it server facts).
--   * Lock: SimLockBase (owner only, when open; LockDistance from the plot's LockButton unless 0) sets the plot
--     attributes LockedUntil / LockTotal (server time). A plot is join-locked for JoinLockSeconds when assigned.
--     Authored parts under the plot named Laser* turn solid + visible while locked. Free base lock; extra lock time may be sold (D38).
--   * Steal: SimStealUnit(plotId, slot) -> Steal.check -> the unit leaves the owner's data at once (no dupes), the
--     thief carries it (WalkSpeed = CarryWalkSpeed; a carried clone rides the character via the template's authored
--     CarryWeld) and keeps it on reaching their own plot's Claim part. The owner can tag the thief (SimTagThief)
--     during RecoverSeconds; CarrySeconds is the limit. Thief leaves/dies or time runs out -> the unit goes home.
--     The owner leaving mid-carry gets the unit back in the save (OnReleasing) and the carry is dropped.
--   * SimTheft(event, plotId, unitId, thiefUserId, ownerUserId, endsAt) goes to everyone (alarms, the chase).
-- Kill switch: Config/SimKit.Steal.Flag. One Heartbeat loop at 10 Hz (Bible 55). Boot ORDER: "SimKit/StealService".
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Steal = require(ReplicatedStorage.Shared.SimKit.Steal)
local Units = require(ReplicatedStorage.Shared.SimKit.Units)
local Geometry = require(ReplicatedStorage.Shared.SimKit.Geometry)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local SimCore = require(script.Parent.SimCore)
local PlotService = require(script.Parent.PlotService)
local UnitService = require(script.Parent.UnitService)
local DataService = require(script.Parent.Parent.DataService)

local Config = SimCore.Config
local S = Config.Steal

type Carry = Steal.Carry

local StealService = {}

local active = false
local carries: { [Player]: Carry } = {} -- thief -> carry
local carriedModel: { [Player]: Instance } = {}
local cooldown: { [Player]: number } = {}
local oldSpeed: { [Player]: number } = {}
local lockBase = S.LockSeconds

local function enabled(): boolean
	return S.Enabled and SimCore.flagOn(S.Flag)
end

local function humanoid(player: Player): Humanoid?
	local character = player.Character
	local h = character and character:FindFirstChildOfClass("Humanoid")
	return if h ~= nil then h :: Humanoid else nil
end

local function setLasers(plot: PlotService.Plot, locked: boolean)
	for _, d in plot.Model:GetDescendants() do
		if d:IsA("BasePart") and string.sub(d.Name, 1, 5) == "Laser" then
			local laser = d :: BasePart
			laser.CanCollide = locked
			laser.Transparency = if locked then 0.35 else 1
		end
	end
end

function StealService.LockedUntil(plotId: number): number
	local plot = PlotService.ById(plotId)
	local v: unknown = plot and plot.Model:GetAttribute("LockedUntil")
	return if type(v) == "number" then v else 0
end

local function lockPlot(plot: PlotService.Plot, seconds: number)
	local now = SimCore.now()
	plot.Model:SetAttribute("LockedUntil", now + seconds)
	plot.Model:SetAttribute("LockTotal", seconds)
	setLasers(plot, true)
end

-- Arms the owner's lock. (ok, reason)
function StealService.Lock(player: Player): (boolean, string?)
	local plot = PlotService.Get(player)
	local sim = SimCore.data(player)
	if plot == nil or sim == nil then
		return false, "noPlot"
	end
	if Steal.isLocked(StealService.LockedUntil(plot.Id), SimCore.now()) then
		return false, "locked"
	end
	if S.LockDistance > 0 and SimCore.distanceTo(player, plot.LockButton) > S.LockDistance then
		return false, "far"
	end
	lockPlot(plot, Steal.lockSeconds(sim.Rebirths, S, lockBase))
	return true, nil
end

local function fireTheft(event: string, carry: Carry)
	Net.Server.fireAll("SimTheft", event, carry.PlotId, carry.Unit.Id, carry.Thief, carry.Owner, carry.RecoverUntil)
	SimCore.Theft:Fire(event, carry, Players:GetPlayerByUserId(carry.Thief), Players:GetPlayerByUserId(carry.Owner))
end

local function endCarry(thief: Player)
	carries[thief] = nil
	local model = carriedModel[thief]
	carriedModel[thief] = nil
	if model ~= nil then
		model:Destroy()
	end
	local h = humanoid(thief)
	local speed = oldSpeed[thief]
	oldSpeed[thief] = nil
	if h ~= nil and speed ~= nil then
		h.WalkSpeed = speed
	end
end

-- The unit goes back to its owner (if they are still here; else OnReleasing already restored it).
local function sendHome(thief: Player, event: string)
	local carry = carries[thief]
	if carry == nil then
		return
	end
	endCarry(thief)
	local owner = Players:GetPlayerByUserId(carry.Owner)
	if owner ~= nil and SimCore.data(owner) ~= nil then
		UnitService.Give(owner, carry.Unit.Id, carry.Unit.Mut, "Returned", true)
	end
	fireTheft(event, carry)
end

local function attachModel(thief: Player, unitId: string)
	local template = SimCore.unitTemplate(unitId)
	local character = thief.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if template == nil or character == nil or root == nil then
		return
	end
	local model = template:Clone()
	model:SetAttribute("Carried", true)
	local weld = model:FindFirstChild("CarryWeld", true)
	local primary = model:FindFirstChildWhichIsA("BasePart", true)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			(d :: BasePart).Anchored = false;
			(d :: BasePart).CanCollide = false
		end
	end
	if weld ~= nil and primary ~= nil then
		local p = (root :: BasePart).Position
		if model:IsA("PVInstance") then
			(model :: PVInstance):PivotTo(CFrame.new(p.X, p.Y + 3, p.Z))
		end
		weld:SetAttribute("Bound", true);
		(weld :: any).Part0 = primary;
		(weld :: any).Part1 = root
	end
	model.Parent = character
	carriedModel[thief] = model
end

-- Steal slot `slot` of plot `plotId`. (ok, reason)
function StealService.Steal(thief: Player, plotId: number, slot: number): (boolean, string?)
	local plot = PlotService.ById(plotId)
	local owner = plot and plot.Owner
	local mine = PlotService.Get(thief)
	local thiefSim = SimCore.data(thief)
	local ownerSim = owner and SimCore.data(owner)
	local uid = if ownerSim then (Units.atSlot(ownerSim, slot)) else nil
	local slotPart = plot and plot.Slots[slot]
	local ok, reason = Steal.check({
		enabled = enabled(),
		hasPlot = mine ~= nil,
		ownPlot = mine ~= nil and plot ~= nil and mine.Id == plot.Id,
		hasUnit = uid ~= nil,
		carrying = carries[thief] ~= nil,
		cooldownUntil = cooldown[thief] or 0,
		lockedUntil = StealService.LockedUntil(plotId),
		distance = SimCore.distanceTo(thief, slotPart),
		roomAtHome = thiefSim ~= nil and Units.hasRoom(thiefSim, Config),
		now = SimCore.now(),
	}, S)
	if not ok or owner == nil or ownerSim == nil or uid == nil or plot == nil then
		return false, reason or "gone"
	end
	local unit = UnitService.Take(owner, uid)
	if unit == nil then
		return false, "gone"
	end
	ownerSim.Stats.StolenFrom += 1
	local now = SimCore.now()
	local carry = Steal.start(thief.UserId, owner.UserId, plotId, unit, now, S)
	carries[thief] = carry
	cooldown[thief] = now + S.CooldownSeconds
	local h = humanoid(thief)
	if h ~= nil then
		oldSpeed[thief] = h.WalkSpeed
		h.WalkSpeed = S.CarryWalkSpeed
	end
	attachModel(thief, unit.Id)
	fireTheft("Started", carry)
	return true, nil
end

-- The owner tags the thief. (ok, reason)
function StealService.Tag(owner: Player, thiefUserId: number): (boolean, string?)
	local thief = Players:GetPlayerByUserId(thiefUserId)
	local carry = thief and carries[thief]
	if thief == nil or carry == nil then
		return false, "noCarry"
	end
	local at, theirs = SimCore.rootPosition(owner), SimCore.rootPosition(thief)
	local distance = if at ~= nil and theirs ~= nil then Geometry.flat(at, theirs) else math.huge
	local ok, reason = Steal.canTag(carry, owner.UserId, SimCore.now(), distance, S)
	if not ok then
		return false, reason
	end
	sendHome(thief, "Recovered")
	return true, nil
end

function StealService.CarryOf(thief: Player): Carry?
	return carries[thief]
end

local function step()
	local now = SimCore.now()
	for thief, carry in carries do
		if thief.Parent ~= Players or (humanoid(thief) ~= nil and (humanoid(thief) :: Humanoid).Health <= 0) then
			sendHome(thief, "Returned")
		elseif Steal.expired(carry, now) then
			sendHome(thief, "Returned")
		else
			local home = PlotService.Get(thief)
			local target = home and (home.Claim or home.Base)
			if target ~= nil and Steal.delivered(SimCore.distanceTo(thief, target), S) then
				endCarry(thief)
				local thiefSim = SimCore.data(thief)
				if thiefSim ~= nil then
					thiefSim.Stats.Steals += 1
				end
				UnitService.Give(thief, carry.Unit.Id, carry.Unit.Mut, "Steal", true)
				fireTheft("Delivered", carry)
			end
		end
	end
	for _, plot in PlotService.All() do
		local untilAt: unknown = plot.Model:GetAttribute("LockedUntil")
		if type(untilAt) == "number" and untilAt > 0 and not Steal.isLocked(untilAt, now) then
			plot.Model:SetAttribute("LockedUntil", 0)
			setLasers(plot, false)
		end
	end
end

function StealService.Init(_self: any)
	if not SimCore.installed() or not S.Enabled then
		SimCore.idleNote("StealService")
		return
	end
	active = true
	lockBase = SimCore.tunable(S.Tunable, S.LockSeconds)
	Net.Server.on("SimLockBase", Remotes.SimLockBase, function(player: Player)
		StealService.Lock(player)
	end)
	Net.Server.on("SimStealUnit", Remotes.SimStealUnit, function(player: Player, plotId: number, slot: number)
		local ok, reason = StealService.Steal(player, plotId, slot)
		if not ok and reason == "locked" then
			SimCore.notify(player, `That {Config.Names.Base} is locked!`, "Bad")
		elseif not ok and reason == "full" then
			SimCore.notify(player, `No room on your {Config.Names.Base}. Sell a {Config.Names.Unit} first.`, "Bad")
		end
	end)
	Net.Server.on("SimTagThief", Remotes.SimTagThief, function(player: Player, thiefUserId: number)
		StealService.Tag(player, thiefUserId)
	end)
end

function StealService.Start(_self: any)
	if not active then
		return
	end
	PlotService.OnAssigned(function(_player: Player, plot: PlotService.Plot)
		lockPlot(plot, S.JoinLockSeconds)
	end)
	PlotService.OnReleased(function(_player: Player, plot: PlotService.Plot)
		plot.Model:SetAttribute("LockedUntil", 0)
		plot.Model:SetAttribute("LockTotal", 0)
		setLasers(plot, false)
	end)
	-- The owner leaves mid-carry: put the unit back into their save before the final write; drop the carry.
	DataService.OnReleasing(function(player: Player, data: DataService.Data)
		for thief, carry in carries do
			if carry.Owner == player.UserId then
				local u = carry.Unit
				local uid = "u" .. data.Sim.NextUid
				data.Sim.NextUid += 1
				data.Sim.Units[uid] = { Id = u.Id, Slot = 0, Mut = u.Mut, At = u.At }
				endCarry(thief)
				fireTheft("Returned", carry)
			end
		end
		cooldown[player] = nil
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

return StealService
