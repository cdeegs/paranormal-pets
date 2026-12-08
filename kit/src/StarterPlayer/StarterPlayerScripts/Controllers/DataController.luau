--!strict
-- DataController: the client's read-only mirror of the replicated profile keys (Config/Data.ReplicatedKeys).
-- DataSnapshot arrives once when the profile loads; then DataChanged(changes) batches of path deltas (one per frame at
-- most, Shared/DataDelta, Bible 56a) are applied to the mirror. UI reads Get(key) and OnChanged(key, fn): fn gets the
-- merged top-level value once per batch that touched the key. The server is the only writer: nothing is sent back.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local DataDelta = require(ReplicatedStorage.Shared.DataDelta)

local DataController = {}

-- any: replicated values are whatever shape their key has in Shared/Types.PlayerData.
local data: { [string]: any } = {}
local signals: { [string]: Signal.Signal } = {}
local loaded = false
local loadedSignal = Signal.new()

local function signalFor(key: string): Signal.Signal
	local existing: Signal.Signal? = signals[key]
	if existing ~= nil then
		return existing
	end
	local created = Signal.new()
	signals[key] = created
	return created
end

function DataController.Get(key: string): any
	return data[key]
end

function DataController.IsLoaded(): boolean
	return loaded
end

-- fn(value) on every change of `key` (also called right away when the key already has a value).
function DataController.OnChanged(key: string, fn: (value: any) -> ()): Signal.Connection
	if data[key] ~= nil then
		task.defer(fn, data[key])
	end
	return signalFor(key):Connect(fn)
end

-- fn() once the snapshot has arrived (right away if it already has).
function DataController.OnLoaded(fn: () -> ()): Signal.Connection
	if loaded then
		task.defer(fn)
	end
	return loadedSignal:Connect(fn)
end

function DataController.Init(_self: any)
	-- Connected in Init: remote events that arrive before a listener exists are queued by Roblox, not lost.
	Net.Client.on("DataSnapshot", function(snapshot: { [string]: any })
		for key, value in snapshot do
			data[key] = value
			signalFor(key):Fire(value)
		end
		if not loaded then
			loaded = true
			loadedSignal:Fire()
		end
	end)
	Net.Client.on("DataChanged", function(changes: { DataDelta.Change })
		if type(changes) ~= "table" then
			return
		end
		for _, key in DataDelta.apply(data, changes) do
			signalFor(key):Fire(data[key])
		end
	end)
end

function DataController.Start(_self: any) end

return DataController
