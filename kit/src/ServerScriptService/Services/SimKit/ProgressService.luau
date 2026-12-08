--!strict
-- SimKit/ProgressService: rebirth, index milestones and offline earnings.
--   * SimRebirth: Shared/SimKit/Rebirth.preview (the SAME function the client's Rebirth screen shows: what is kept,
--     what is lost, the new multiplier) must say Ready; then ALL money goes through EconomyService.SpendMoney and
--     Rebirth.apply resets units/items/bank. Index, milestones, passes and stats stay.
--   * SimClaimMilestone: Shared/SimKit/Index.claim, Money through EconomyService.AddMoney, Mult changes income.
--   * Offline (D37, revised): on load, Shared/OfflineEarnings.compute(LastSeen, now, income, Config/Economy.Offline,
--     DataService.LastSessionAtJoin): 10% of income for the time away, at most 4 h and at most half the last session
--     (Config/SimKit.Offline.SessionCap), paid through
--     EconomyService ("Offline") and announced with SimOffline -> the client's docked card (D8 PopupGate).
-- Boot ORDER: "SimKit/ProgressService" (last SimKit service).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Rebirth = require(ReplicatedStorage.Shared.SimKit.Rebirth)
local Index = require(ReplicatedStorage.Shared.SimKit.Index)
local Units = require(ReplicatedStorage.Shared.SimKit.Units)
local OfflineEarnings = require(ReplicatedStorage.Shared.OfflineEarnings)
local EconomyConfig = require(ReplicatedStorage.Shared.Config.Economy)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local SimCore = require(script.Parent.SimCore)
local Twist = require(script.Parent.Twist)
local UnitService = require(script.Parent.UnitService)
local DataService = require(script.Parent.Parent.DataService)
local EconomyService = require(script.Parent.Parent.EconomyService)

local Config = SimCore.Config

local ProgressService = {}

local active = false

function ProgressService.Preview(player: Player): Rebirth.Preview?
	local sim = SimCore.data(player)
	if sim == nil then
		return nil
	end
	return Rebirth.preview(sim, EconomyService.GetMoney(player), Config, Index.bonus(sim, Config), Units.passMult(Config, SimCore.passes(player)))
end

-- (ok, reason)
function ProgressService.Rebirth(player: Player): (boolean, string?)
	local sim = SimCore.data(player)
	local preview = ProgressService.Preview(player)
	if sim == nil or preview == nil then
		return false, "noData"
	end
	if not preview.Ready then
		return false, if not preview.CanAfford then "money" else "notReady"
	end
	if not EconomyService.SpendMoney(player, EconomyService.GetMoney(player), Config.Reasons.Rebirth) then
		return false, "money"
	end
	Rebirth.apply(sim, Config)
	SimCore.dirty(player)
	UnitService.Refresh(player)
	SimCore.UnitsChanged:Fire(player)
	SimCore.notify(player, `Rebirth {sim.Rebirths}! Income x{math.floor(preview.MultAfter * 100 + 0.5) / 100}`, "Reward")
	return true, nil
end

-- (milestone id claimed?, reason)
function ProgressService.ClaimMilestone(player: Player, id: string): (boolean, string?)
	local sim = SimCore.data(player)
	if sim == nil then
		return false, "noData"
	end
	local m, reason = Index.claim(sim, Config, id)
	if m == nil then
		return false, reason
	end
	if m.Money ~= nil and m.Money > 0 then
		EconomyService.AddMoney(player, m.Money, Config.Reasons.Milestone)
	end
	SimCore.dirty(player)
	UnitService.Refresh(player)
	return true, nil
end

-- Offline earnings for a player who just loaded. Returns (amount, seconds counted).
function ProgressService.PayOffline(player: Player): (number, number)
	local sim = SimCore.data(player)
	if sim == nil then
		return 0, 0
	end
	local income = UnitService.Income(player)
	local amount, seconds = OfflineEarnings.compute(DataService.LastSeenAtJoin(player), os.time(), income, EconomyConfig.Offline, DataService.LastSessionAtJoin(player), Config.Offline.SessionCap)
	if amount <= 0 then
		return 0, seconds
	end
	local paid = EconomyService.AddMoney(player, amount, Config.Reasons.Offline)
	if paid > 0 then
		Net.Server.fire(player, "SimOffline", paid, seconds)
	end
	return paid, seconds
end

function ProgressService.Init(_self: any)
	if not SimCore.installed() then
		SimCore.idleNote("ProgressService")
		return
	end
	active = true
	Net.Server.on("SimRebirth", Remotes.SimRebirth, function(player: Player)
		local ok, reason = ProgressService.Rebirth(player)
		if not ok and reason == "money" then
			SimCore.notify(player, `Not enough {Config.Names.Currency} to rebirth yet!`, "Bad")
		end
	end)
	Net.Server.on("SimClaimMilestone", Remotes.SimClaimMilestone, function(player: Player, id: string)
		ProgressService.ClaimMilestone(player, id)
	end)
end

function ProgressService.Start(_self: any)
	if not active then
		return
	end
	DataService.OnLoaded(function(player: Player)
		UnitService.Refresh(player)
		ProgressService.PayOffline(player)
	end)
	Twist.Start() -- the game's twist module (kit default: none)
	print(`[SimKit] started; twist: {Twist.Name}`)
end

return ProgressService
