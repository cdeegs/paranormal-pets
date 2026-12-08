--!strict
-- LiveGuardRules.spec: Studio test patches can never touch live data.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LiveGuardRules = require(ReplicatedStorage.Shared.LiveGuardRules)
local T = require(script.Parent.T)

return function(t: T.Context)
	local real = { Mock = {} }
	local mock = {}
	t.ok(not LiveGuardRules.isMockStore(real), "a real store carries its Mock twin")
	t.ok(LiveGuardRules.isMockStore(mock), "the Mock twin has none")
	t.ok(LiveGuardRules.mustUseRealStore(false, mock), "live + Mock -> swap")
	t.ok(not LiveGuardRules.mustUseRealStore(true, mock), "Studio may use Mock")
	t.ok(not LiveGuardRules.mustUseRealStore(false, real), "live + real store is fine")
	t.ok(LiveGuardRules.holdReceipt(false, true), "live server holds receipts for Mock profiles")
	t.ok(not LiveGuardRules.holdReceipt(true, true), "Studio grants into Mock profiles")
	t.ok(not LiveGuardRules.holdReceipt(false, false), "real profiles get receipts")
	t.ok(LiveGuardRules.mayGrantFree(true, 0), "Id 0 is free in Studio")
	t.ok(not LiveGuardRules.mayGrantFree(false, 0), "never free live")
	t.ok(not LiveGuardRules.mayGrantFree(true, 123), "real ids are never free")
	t.ok(LiveGuardRules.maySeed(true) and not LiveGuardRules.maySeed(false), "QA seeds Studio-only")
	local clean = LiveGuardRules.audit({ isStudio = false, qaSeedPresent = false, mockStore = false, zeroIdProducts = {}, zeroIdPasses = {}, flagsOff = {} })
	t.eq(#clean, 0, "clean live server: no findings")
	local dirty = LiveGuardRules.audit({ isStudio = false, qaSeedPresent = true, mockStore = true, zeroIdProducts = { "Coins500" }, zeroIdPasses = { "VIP" }, flagsOff = { "Shop" } })
	t.eq(#dirty, 5, "every live problem reported")
	local studio = LiveGuardRules.audit({ isStudio = true, qaSeedPresent = true, mockStore = false, zeroIdProducts = { "Coins500" }, zeroIdPasses = {}, flagsOff = {} })
	t.eq(#studio, 1, "Studio only gets the Id-0 reminder")
end
