--!strict
-- Shared/Util/Signal: pure-Luau signal (Connect / Once / Fire / DisconnectAll). Listeners run in their own thread
-- (task.spawn), so one erroring or yielding listener never blocks the others. Safe to disconnect mid-fire.
-- From race-ducks Shared/Util/Signal. Spec: tests/Signal.spec.
export type Connection = {
	Connected: boolean,
	Disconnect: (self: Connection) -> (),
}

type Listener = {
	fn: (...any) -> (),
	connected: boolean,
}

local Signal = {}
Signal.__index = Signal

export type Signal = typeof(setmetatable({} :: { _listeners: { Listener } }, Signal))

function Signal.new(): Signal
	return setmetatable({ _listeners = {} :: { Listener } }, Signal)
end

function Signal.Connect(self: Signal, fn: (...any) -> ()): Connection
	local listener: Listener = { fn = fn, connected = true }
	table.insert(self._listeners, listener)
	local listeners = self._listeners
	local connection: Connection = {
		Connected = true,
		Disconnect = function(c: Connection)
			if not c.Connected then
				return
			end
			c.Connected = false
			listener.connected = false
			local index = table.find(listeners, listener)
			if index then
				table.remove(listeners, index)
			end
		end,
	}
	return connection
end

function Signal.Once(self: Signal, fn: (...any) -> ()): Connection
	local connection: Connection
	connection = self:Connect(function(...: any)
		connection:Disconnect()
		fn(...)
	end)
	return connection
end

function Signal.Fire(self: Signal, ...: any)
	-- Clone so listeners can disconnect themselves (or others) mid-fire.
	for _, listener in table.clone(self._listeners) do
		if listener.connected then
			task.spawn(listener.fn, ...)
		end
	end
end

function Signal.DisconnectAll(self: Signal)
	for _, listener in self._listeners do
		listener.connected = false
	end
	table.clear(self._listeners)
end

return Signal
