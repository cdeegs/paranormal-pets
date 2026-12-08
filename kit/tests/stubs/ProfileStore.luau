--!strict
-- tests/stubs/ProfileStore: a typed, in-memory stand-in for ProfileStore (MadStudioRoblox, MIT) so DataService can be
-- analyzed and simulated outside Studio. NOT the real module: insert the real one at
-- ReplicatedStorage/Packages/ProfileStore (Starter Kit.md, "Install ProfileStore"). Members follow the documented API
-- (https://madstudioroblox.github.io/ProfileStore/api/): New, StartSessionAsync (Cancel), Mock, DataStoreState,
-- IsClosing; Profile.Data / LastSavedData / IsActive / Reconcile / AddUserId / Save / EndSession / OnSave /
-- OnLastSave / OnAfterSave / OnSessionEnd.
-- Test knobs (Engine-backed): Stub.failKeys[key] = true makes StartSessionAsync return nil; Stub.saveDelay (s);
-- Stub.saveFails = true makes saves never confirm; Stub.saved[store][key] = the last saved data; Stub.loadDelay (s)
-- makes StartSessionAsync yield that long and THEN return the profile even if the player left meanwhile (the session
-- lock landed just as they left: DataService must store nothing for them).
local Engine = require("./Engine")

export type Connection = { Disconnect: (self: Connection) -> () }
export type Signal<T...> = { Connect: (self: Signal<T...>, fn: (T...) -> ()) -> Connection }
export type Profile = {
	Data: any,
	LastSavedData: any,
	Key: string,
	IsActive: (self: Profile) -> boolean,
	Reconcile: (self: Profile) -> (),
	AddUserId: (self: Profile, userId: number) -> (),
	Save: (self: Profile) -> (),
	EndSession: (self: Profile) -> (),
	OnSave: Signal<()>,
	OnLastSave: Signal<string>,
	OnAfterSave: Signal<any>,
	OnSessionEnd: Signal<()>,
}
export type SessionParams = { Cancel: (() -> boolean)?, Steal: boolean? }
export type Store = {
	Name: string,
	Mock: Store?,
	StartSessionAsync: (self: Store, key: string, params: SessionParams?) -> Profile?,
}

type Any = any

local function deepCopy(value: Any): Any
	if type(value) ~= "table" then
		return value
	end
	local out = {}
	for k, v in value do
		out[k] = deepCopy(v)
	end
	return out
end

local function reconcile(target: Any, template: Any)
	for k, v in template do
		if type(k) == "string" then
			if target[k] == nil then
				target[k] = deepCopy(v)
			elseif type(target[k]) == "table" and type(v) == "table" then
				reconcile(target[k], v)
			end
		end
	end
end

local Stub: Any = {
	DataStoreState = "Access",
	IsClosing = false,
	failKeys = {} :: { [string]: boolean },
	saveDelay = 0.5,
	saveFails = false,
	loadDelay = 0,
	saved = {} :: { [string]: { [string]: Any } },
	active = {} :: { [string]: Any },
}

local function newStore(name: string, template: Any, isMock: boolean): Any
	local store: Any = { Name = name, is_mock = isMock }
	local savedKey = if isMock then name .. "#mock" else name
	Stub.saved[savedKey] = Stub.saved[savedKey] or {}
	function store.StartSessionAsync(_self: Any, key: string, params: SessionParams?): Any
		if Stub.failKeys[key] then
			return nil
		end
		local cancel = if params then params.Cancel else nil
		if cancel ~= nil and cancel() then
			return nil
		end
		if Stub.loadDelay > 0 then
			Engine.task.wait(Stub.loadDelay)
		end
		local stored = Stub.saved[savedKey][key]
		local profile: Any = {
			Key = key,
			Data = if stored then deepCopy(stored) else deepCopy(template),
			is_mock = isMock,
			_active = true,
			OnSave = Engine.newSignal(),
			OnLastSave = Engine.newSignal(),
			OnAfterSave = Engine.newSignal(),
			OnSessionEnd = Engine.newSignal(),
		}
		profile.LastSavedData = deepCopy(profile.Data)
		function profile.IsActive(p: Any): boolean
			return p._active
		end
		function profile.Reconcile(p: Any)
			reconcile(p.Data, template)
		end
		function profile.AddUserId(p: Any, userId: number)
			p.UserIds = p.UserIds or {}
			table.insert(p.UserIds, userId)
		end
		local function writeNow(p: Any)
			p.OnSave:Fire()
			if Stub.saveFails then
				return
			end
			Stub.saved[savedKey][key] = deepCopy(p.Data)
			p.LastSavedData = deepCopy(p.Data)
			p.OnAfterSave:Fire(p.LastSavedData)
		end
		function profile.Save(p: Any)
			if not p._active then
				return
			end
			Engine.task.delay(Stub.saveDelay, function()
				if p._active then
					writeNow(p)
				end
			end)
		end
		function profile.EndSession(p: Any)
			if not p._active then
				return
			end
			p.OnLastSave:Fire("Manual")
			writeNow(p)
			p._active = false
			Stub.active[key] = nil
			p.OnSessionEnd:Fire()
		end
		Stub.active[key] = profile
		return profile
	end
	return store
end

-- The documented constructor. The returned store carries its `.Mock` twin (the twin has none of its own).
function Stub.New(name: string, template: Any?): Store
	local store = newStore(name, template or {}, false)
	store.Mock = newStore(name, template or {}, true)
	return store :: Store
end

return Stub
