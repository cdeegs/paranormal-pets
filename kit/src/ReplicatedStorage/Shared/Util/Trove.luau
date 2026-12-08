--!strict
-- Shared/Util/Trove ("Trove-lite"): owns cleanup for connections, instances, functions, threads and objects with
-- Disconnect/Destroy/Clean. Clean() runs them newest first. Use one per player / per open screen so nothing leaks.
-- From race-ducks Shared/Util/Trove. Spec: tests/Trove.spec.
local Trove = {}
Trove.__index = Trove

-- any: a trove owns heterogeneous cleanup targets (connections, instances, functions, threads, objects).
export type Trove = typeof(setmetatable({} :: { _items: { any } }, Trove))

function Trove.new(): Trove
	return setmetatable({ _items = {} :: { any } }, Trove)
end

function Trove.Add<T>(self: Trove, item: T): T
	table.insert(self._items, item)
	return item
end

function Trove.Connect(self: Trove, signal: RBXScriptSignal, fn: (...any) -> ()): RBXScriptConnection
	return self:Add(signal:Connect(fn))
end

-- A child trove cleaned together with this one (and cleanable on its own).
function Trove.Extend(self: Trove): Trove
	local child = Trove.new()
	self:Add(function()
		child:Clean()
	end)
	return child
end

local function cleanItem(item: any)
	local kind = typeof(item)
	if kind == "RBXScriptConnection" then
		item:Disconnect()
	elseif kind == "Instance" then
		item:Destroy()
	elseif kind == "function" then
		item()
	elseif kind == "thread" then
		if coroutine.status(item) ~= "dead" then
			pcall(task.cancel, item)
		end
	elseif kind == "table" then
		local members: { [string]: unknown } = item
		if type(members.Disconnect) == "function" then
			item:Disconnect()
		elseif type(members.Destroy) == "function" then
			item:Destroy()
		elseif type(members.Clean) == "function" then
			item:Clean()
		end
	end
end

function Trove.Clean(self: Trove)
	local items = self._items
	for i = #items, 1, -1 do
		cleanItem(items[i])
	end
	table.clear(items)
end

Trove.Destroy = Trove.Clean

return Trove
