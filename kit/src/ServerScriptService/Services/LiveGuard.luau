--!strict
-- LiveGuard: the boot audit that keeps Studio test patches away from live players (Game Bible 5, 54; race-ducks
-- release 10-06). The protections themselves run where the data is (Shared/LiveGuardRules, asked by DataService and
-- PurchaseService): a Mock store is swapped for the real one live, receipts are held from Mock profiles, Id-0
-- products are free only in Studio, QA seeds run only in Studio. This service collects the facts after every other
-- service has started and prints what would be wrong on a live server (Studio gets the reminders only).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Products = require(ReplicatedStorage.Shared.Config.Products)
local FlagsConfig = require(ReplicatedStorage.Shared.Config.Flags)
local LiveGuardRules = require(ReplicatedStorage.Shared.LiveGuardRules)
local Variants = require(ReplicatedStorage.Shared.Variants)
local DataService = require(script.Parent.DataService)

local LiveGuard = {}

local findings: { string } = {}

function LiveGuard.IsLive(): boolean
	return not RunService:IsStudio()
end

-- The last audit's lines (the admin panel can show them).
function LiveGuard.Findings(): { string }
	return table.clone(findings)
end

function LiveGuard.Audit(): { string }
	local zeroProducts, zeroPasses, flagsOff = {}, {}, {}
	for key, def in Products.Items do
		if def.Id == 0 then
			table.insert(zeroProducts, key)
		end
	end
	for key, def in Products.Passes do
		if def.Id == 0 then
			table.insert(zeroPasses, key)
		end
	end
	for name, on in FlagsConfig.Defaults do
		if not on then
			table.insert(flagsOff, name)
		end
	end
	table.sort(zeroProducts)
	table.sort(zeroPasses)
	table.sort(flagsOff)
	findings = LiveGuardRules.audit({
		isStudio = RunService:IsStudio(),
		qaSeedPresent = ServerStorage:FindFirstChild("__QASeed") ~= nil,
		mockStore = DataService.MockReachedLive(),
		zeroIdProducts = zeroProducts,
		zeroIdPasses = zeroPasses,
		flagsOff = flagsOff,
	})
	-- A/B test definitions (Config/Variants): a broken test would mis-assign or mis-tag players.
	for _, problem in Variants.Problems() do
		table.insert(findings, "Config/Variants: " .. problem)
	end
	return findings
end

function LiveGuard.Init(_self: any) end

function LiveGuard.Start(_self: any)
	for _, line in LiveGuard.Audit() do
		if LiveGuard.IsLive() then
			warn("[LiveGuard] " .. line)
		else
			print("[LiveGuard] " .. line)
		end
	end
end

return LiveGuard
