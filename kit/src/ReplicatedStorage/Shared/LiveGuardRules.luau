--!strict
-- Shared/LiveGuardRules: pure rules that keep Studio test patches away from live players (Game Bible 5, 54).
-- From race-ducks Shared/LiveGuard (release 10-06, after a QA Mock patch sat in Team Create while a publish happened).
-- Services ask these with RunService:IsStudio() and act on the answer; Services/LiveGuard runs the boot audit.
-- Spec: tests/LiveGuardRules.spec.
local LiveGuardRules = {}

-- A real ProfileStore store carries its `Mock` twin; the Mock twin doesn't have one of its own.
function LiveGuardRules.isMockStore(store: any): boolean
	return type(store) ~= "table" or rawget(store, "Mock") == nil
end

-- True when a live (non-Studio) server must swap `store` for the real one.
function LiveGuardRules.mustUseRealStore(isStudio: boolean, store: any): boolean
	return not isStudio and LiveGuardRules.isMockStore(store)
end

-- Robux receipts: a live server never grants into a Mock profile (answer NotProcessedYet, Roblox retries later).
function LiveGuardRules.holdReceipt(isStudio: boolean, isMockProfile: boolean): boolean
	return isMockProfile and not isStudio
end

-- Products with Id 0 are granted free ONLY in Studio (testing). Live: never prompted, never granted.
function LiveGuardRules.mayGrantFree(isStudio: boolean, productId: number): boolean
	return isStudio and productId == 0
end

-- Test seeds (ServerStorage.__QASeed) only run in Studio.
function LiveGuardRules.maySeed(isStudio: boolean): boolean
	return isStudio
end

-- What the boot audit knows about this server.
export type Facts = {
	isStudio: boolean,
	qaSeedPresent: boolean, -- ServerStorage.__QASeed exists
	mockStore: boolean, -- DataService opened a Mock store
	zeroIdProducts: { string }, -- Config/Products keys still at Id 0
	zeroIdPasses: { string },
	flagsOff: { string }, -- flags whose default is false (unfinished features)
}

-- Pure: the warnings a live server must print at boot (Studio only gets the reminders). Empty = clean.
function LiveGuardRules.audit(facts: Facts): { string }
	local out: { string } = {}
	if facts.isStudio then
		if #facts.zeroIdProducts > 0 then
			table.insert(out, `Studio: {#facts.zeroIdProducts} product(s) still Id 0 (granted free here, hidden live): {table.concat(facts.zeroIdProducts, ", ")}`)
		end
		return out
	end
	if facts.mockStore then
		table.insert(out, "LIVE: a ProfileStore Mock store reached a live server; DataService swapped in the real store")
	end
	if facts.qaSeedPresent then
		table.insert(out, "LIVE: ServerStorage.__QASeed is in the published place (ignored live; remove it)")
	end
	if #facts.zeroIdProducts > 0 then
		table.insert(out, `LIVE: products not created yet (hidden): {table.concat(facts.zeroIdProducts, ", ")}`)
	end
	if #facts.zeroIdPasses > 0 then
		table.insert(out, `LIVE: passes not created yet (hidden): {table.concat(facts.zeroIdPasses, ", ")}`)
	end
	if #facts.flagsOff > 0 then
		table.insert(out, `LIVE: flags off by default: {table.concat(facts.flagsOff, ", ")}`)
	end
	return out
end

return LiveGuardRules
