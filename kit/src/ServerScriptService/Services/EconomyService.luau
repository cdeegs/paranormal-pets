--!strict
-- EconomyService: THE ONLY MONEY PATH (Game Bible 52). Every coin added or spent goes through AddMoney / SpendMoney
-- with a reason, so analytics sees every source and sink and a bug or exploit has one place to look.
--   AddMoney(player, amount, reason) -> number   amount actually added (floored, capped at MaxMoney); 0 = refused
--   SpendMoney(player, amount, reason) -> boolean check + deduct with NO yield between (no double-spend window)
--   GetMoney(player) -> number
-- Port of race-ducks EconomyService; the math is Shared/EconomyRules (spec'd). Never write data.Money elsewhere.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local EconomyConfig = require(ReplicatedStorage.Shared.Config.Economy)
local EconomyRules = require(ReplicatedStorage.Shared.EconomyRules)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local DataService = require(script.Parent.DataService)
local AnalyticsService = require(script.Parent.AnalyticsService)

local EconomyService = {}

local changedSignal = Signal.new() -- (player, balance, delta, reason)

local function log(player: Player, delta: number, reason: string, balance: number)
	if EconomyConfig.LogInStudio and RunService:IsStudio() then
		print(string.format("[Economy] %s %+d (%s) -> %d", player.Name, delta, reason, balance))
	end
end

local function track(player: Player, flow: "Source" | "Sink", amount: number, balance: number, reason: string)
	local txType, sku = EconomyRules.classify(reason, EconomyConfig.Reasons)
	-- A broken analytics call must never stop money from moving.
	local ok, err = pcall(function(): any
		AnalyticsService.Economy(player, flow, EconomyConfig.Currency, amount, balance, txType, sku)
		return nil
	end)
	if not ok then
		warn("[Economy] analytics failed:", err)
	end
end

local function validReason(reason: string): boolean
	return type(reason) == "string" and #reason > 0 and #reason <= 64
end

function EconomyService.GetMoney(player: Player): number
	local data = DataService.Get(player)
	return if data then data.Money else 0
end

function EconomyService.AddMoney(player: Player, amount: number, reason: string): number
	local data = DataService.Get(player)
	if data == nil or not validReason(reason) then
		return 0
	end
	local balance, added = EconomyRules.add(data.Money, amount, EconomyConfig.MaxMoney)
	if added <= 0 then
		return 0
	end
	data.Money = balance
	data.LifetimeMoney += added
	log(player, added, reason, balance)
	track(player, "Source", added, balance, reason)
	DataService.Replicate(player, "Money")
	DataService.Replicate(player, "LifetimeMoney")
	changedSignal:Fire(player, balance, added, reason)
	return added
end

function EconomyService.SpendMoney(player: Player, amount: number, reason: string): boolean
	local data = DataService.Get(player)
	if data == nil or not validReason(reason) then
		return false
	end
	local ok, balance, cost = EconomyRules.spend(data.Money, amount)
	if not ok then
		return false
	end
	data.Money = balance
	if cost > 0 then
		log(player, -cost, reason, balance)
		track(player, "Sink", cost, balance, reason)
		DataService.Replicate(player, "Money")
		changedSignal:Fire(player, balance, -cost, reason)
	end
	return true
end

-- fn(player, balance, delta, reason) after every change (quests, leaderboards, "+N" popups).
function EconomyService.OnChanged(fn: (player: Player, balance: number, delta: number, reason: string) -> ()): Signal.Connection
	return changedSignal:Connect(fn)
end

function EconomyService.Init(_self: any) end
function EconomyService.Start(_self: any) end

return EconomyService
