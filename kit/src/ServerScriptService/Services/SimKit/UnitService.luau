--!strict
-- SimKit/UnitService: owned units, slots, the backpack, stackable items, income and the collect pad. The rules are
-- Shared/SimKit/Units (pure); this shell replicates (DataService deltas: Sim key), pays through EconomyService only,
-- and keeps the plot's unit MODELS in sync by cloning authored templates (ReplicatedStorage.SimKit.Units.<Model>).
-- ONE Heartbeat loop ticks income for every player (Bible 55). Pad mode banks income on the plot until the owner
-- collects (SimCollectIncome, CollectPad distance); Auto mode pays every tick. Player attributes for the HUD:
-- SimIncome (money/s after multipliers), SimMult. Boot ORDER: "SimKit/UnitService" (after PlotService).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Units = require(ReplicatedStorage.Shared.SimKit.Units)
local Index = require(ReplicatedStorage.Shared.SimKit.Index)
local SimTypes = require(ReplicatedStorage.Shared.SimKit.Types)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local SimCore = require(script.Parent.SimCore)
local PlotService = require(script.Parent.PlotService)
local EconomyService = require(script.Parent.Parent.EconomyService)
local PassService = require(script.Parent.Parent.PassService)

type SimUnit = SimTypes.SimUnit

local Config = SimCore.Config

local UnitService = {}

local active = false
local carryOver: { [Player]: number } = {} -- Auto mode: fractional money not paid yet
local warnedTemplate: { [string]: boolean } = {}

function UnitService.Income(player: Player): number
	local sim = SimCore.data(player)
	return if sim then Units.income(sim, Config, SimCore.passes(player)) else 0
end

function UnitService.Multiplier(player: Player): number
	local sim = SimCore.data(player)
	return if sim then Units.multiplier(sim, Config, SimCore.passes(player)) else 1
end

local function modelsFolder(player: Player): Instance?
	local plot = PlotService.Get(player)
	return plot and plot.Units
end

local function setLabel(model: Instance, name: string, text: string)
	local label = model:FindFirstChild(name, true)
	if label ~= nil and label:IsA("TextLabel") then
		(label :: TextLabel).Text = text
	end
end

-- Placed units <-> models in the plot's Units folder (clone authored templates; never Instance.new).
local function syncModels(player: Player)
	local folder = modelsFolder(player)
	local plot = PlotService.Get(player)
	local sim = SimCore.data(player)
	if folder == nil or plot == nil or sim == nil then
		return
	end
	local existing: { [string]: Instance } = {}
	for _, child in folder:GetChildren() do
		local uid: unknown = child:GetAttribute("Uid")
		if type(uid) == "string" then
			local u = sim.Units[uid]
			if u == nil or u.Slot <= 0 or child:GetAttribute("Slot") ~= u.Slot then
				child:Destroy()
			else
				existing[uid] = child
			end
		end
	end
	for uid, u in sim.Units do
		if u.Slot > 0 and existing[uid] == nil then
			local slotPart = plot.Slots[u.Slot]
			local template = SimCore.unitTemplate(u.Id)
			if template == nil then
				if not warnedTemplate[u.Id] then
					warnedTemplate[u.Id] = true
					warn(`[SimKit] no authored template for unit {u.Id} (SimKit.Units folder); it earns but is invisible`)
				end
			elseif slotPart ~= nil then
				local model = template:Clone()
				model.Name = uid
				model:SetAttribute("Uid", uid)
				model:SetAttribute("UnitId", u.Id)
				model:SetAttribute("Mut", u.Mut)
				model:SetAttribute("Slot", u.Slot)
				model:SetAttribute("OwnerUserId", player.UserId)
				local def = Config.Units[u.Id]
				local mut = Units.mutation(Config, u.Mut)
				setLabel(model, "UnitName", (if mut then mut.Name .. " " else "") .. (if def then def.Name else u.Id))
				setLabel(model, "UnitIncome", `+{Format.short(Units.unitIncome(Config, u))}/s`)
				local p = slotPart.Position
				if model:IsA("PVInstance") then
					(model :: PVInstance):PivotTo(CFrame.new(p.X, p.Y + slotPart.Size.Y / 2 + 2, p.Z))
				end
				model.Parent = folder
			end
		end
	end
end

-- Recompute the HUD attributes and models after any unit/rebirth/pass change.
function UnitService.Refresh(player: Player)
	if not active then
		return
	end
	player:SetAttribute("SimIncome", UnitService.Income(player))
	player:SetAttribute("SimMult", UnitService.Multiplier(player))
	syncModels(player)
end

-- Adds a unit (first free slot, else the backpack). force = ignore the backpack cap (returning a stolen unit).
function UnitService.Give(player: Player, unitId: string, mut: string, source: string, force: boolean?): (string?, string?)
	local sim = SimCore.data(player)
	if sim == nil then
		return nil, "noData"
	end
	local uid, where = Units.add(sim, Config, unitId, mut, os.time())
	if uid == nil and force and Config.Units[unitId] ~= nil then
		uid = "u" .. sim.NextUid
		sim.NextUid += 1
		sim.Units[uid :: string] = { Id = unitId, Slot = 0, Mut = mut, At = os.time() }
	elseif uid == nil then
		return nil, if type(where) == "string" then where else "full"
	end
	local isNew = Index.discover(sim, unitId)
	SimCore.dirty(player)
	UnitService.Refresh(player)
	local finalUid = uid :: string
	SimCore.UnitAdded:Fire(player, finalUid, sim.Units[finalUid], source)
	SimCore.UnitsChanged:Fire(player)
	if isNew then
		local def = Config.Units[unitId]
		SimCore.notify(player, `New in your {Config.Names.Index}: {if def then def.Name else unitId}!`, "Reward")
	end
	return finalUid, nil
end

-- Removes a unit from the player's data (atomic: the caller owns it from here on).
function UnitService.Take(player: Player, uid: string): SimUnit?
	local sim = SimCore.data(player)
	if sim == nil then
		return nil
	end
	local u = Units.remove(sim, uid)
	if u ~= nil then
		SimCore.dirty(player)
		UnitService.Refresh(player)
		SimCore.UnitsChanged:Fire(player)
	end
	return u
end

function UnitService.AddItem(player: Player, id: string, n: number)
	local sim = SimCore.data(player)
	if sim ~= nil then
		Units.addItem(sim, id, n)
		SimCore.dirty(player)
	end
end

function UnitService.RemoveItem(player: Player, id: string, n: number): boolean
	local sim = SimCore.data(player)
	if sim ~= nil and Units.removeItem(sim, id, n) then
		SimCore.dirty(player)
		return true
	end
	return false
end

-- Counts a purchase (any source) for stats and the onboarding funnel: 1st = First Action, 2nd = First Upgrade.
function UnitService.CountPurchase(player: Player)
	local sim = SimCore.data(player)
	if sim == nil then
		return
	end
	sim.Stats.Bought += 1
	if sim.Stats.Bought == 1 then
		SimCore.funnel(player, Config.Funnel.FirstAction)
	elseif sim.Stats.Bought == 2 then
		SimCore.funnel(player, Config.Funnel.FirstUpgrade)
	end
end

local function countCollect(player: Player, sim: SimTypes.SimData)
	sim.Stats.Collects += 1
	if sim.Stats.Collects == 1 then
		SimCore.funnel(player, Config.Funnel.FirstPayoff)
	elseif sim.Stats.Collects == 2 then
		SimCore.funnel(player, Config.Funnel.SecondLoop)
	end
end

function UnitService.Collect(player: Player): number
	local sim = SimCore.data(player)
	if sim == nil or sim.Bank < 1 then
		return 0
	end
	local amount = math.floor(sim.Bank)
	local added = EconomyService.AddMoney(player, amount, Config.Reasons.Income)
	if added > 0 then
		sim.Bank -= amount
		countCollect(player, sim)
		SimCore.dirty(player)
	end
	return added
end

local function tickIncome(seconds: number)
	for _, player in Players:GetPlayers() do
		local sim = SimCore.data(player)
		if sim ~= nil and PlotService.Get(player) ~= nil then
			local perSecond = UnitService.Income(player)
			if perSecond > 0 then
				if Config.Income.Collect == "Auto" then
					local due = (carryOver[player] or 0) + perSecond * seconds
					local whole = math.floor(due)
					carryOver[player] = due - whole
					if whole > 0 and EconomyService.AddMoney(player, whole, Config.Reasons.Income) > 0 then
						if sim.Stats.Collects < 2 then
							countCollect(player, sim)
							SimCore.dirty(player)
						end
					end
				else
					local nextBank = Units.bankAfter(sim.Bank, perSecond, seconds, Config)
					if nextBank ~= sim.Bank then
						sim.Bank = nextBank
						SimCore.dirty(player)
					end
				end
			end
		end
	end
end

function UnitService.Init(_self: any)
	if not SimCore.installed() then
		SimCore.idleNote("UnitService")
		return
	end
	active = true
	Net.Server.on("SimSellUnit", Remotes.SimSellUnit, function(player: Player, uid: string)
		local sim = SimCore.data(player)
		local u = sim and sim.Units[uid]
		if sim == nil or u == nil then
			return -- stale click (already sold or stolen): ignored, not punished
		end
		local value = Units.sellValue(Config, u)
		if UnitService.Take(player, uid) ~= nil then
			sim.Stats.Sold += 1
			EconomyService.AddMoney(player, value, Config.Reasons.Sell)
		end
	end)
	Net.Server.on("SimPlaceUnit", Remotes.SimPlaceUnit, function(player: Player, uid: string, slot: number)
		local sim = SimCore.data(player)
		if sim == nil then
			return
		end
		local ok = Units.place(sim, Config, uid, slot)
		if ok then
			SimCore.dirty(player)
			UnitService.Refresh(player)
			SimCore.UnitsChanged:Fire(player)
		end
	end)
	Net.Server.on("SimCollectIncome", Remotes.SimCollectIncome, function(player: Player)
		local plot = PlotService.Get(player)
		if plot == nil or Config.Income.Collect ~= "Pad" then
			return
		end
		if plot.CollectPad ~= nil and SimCore.distanceTo(player, plot.CollectPad) > Config.Income.CollectDistance then
			return -- too far from your pad: lag-shaped, ignored
		end
		UnitService.Collect(player)
	end)
end

function UnitService.Start(_self: any)
	if not active then
		return
	end
	local missing: { string } = {}
	for id in Config.Units do
		if SimCore.unitTemplate(id) == nil then
			table.insert(missing, id)
		end
	end
	if #missing > 0 then
		table.sort(missing)
		warn(`[SimKit] unit templates missing from the SimKit.Units folder (run the world builder): {table.concat(missing, ", ")}`)
	end
	PlotService.OnAssigned(function(player: Player)
		-- A brand-new profile (never owned a unit) gets Config.StartUnits once: the first core action is free (FTUE).
		local sim = SimCore.data(player)
		if sim ~= nil and sim.NextUid == 1 then
			for _, unitId in Config.StartUnits do
				UnitService.Give(player, unitId, "", "Start")
			end
		end
		UnitService.Refresh(player)
	end)
	PlotService.OnReleased(function(_player: Player, plot: PlotService.Plot)
		if plot.Units ~= nil then
			for _, child in plot.Units:GetChildren() do
				if child:GetAttribute("Uid") ~= nil then
					child:Destroy()
				end
			end
		end
	end)
	PassService.OnGranted(function(player: Player)
		UnitService.Refresh(player)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		carryOver[player] = nil
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		local step = Config.Income.TickSeconds
		if acc >= step then
			acc -= step
			tickIncome(step)
		end
	end)
end

return UnitService
