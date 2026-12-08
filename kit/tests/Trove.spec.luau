--!strict
-- Trove.spec: cleans functions, objects and child troves newest first.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Trove = require(ReplicatedStorage.Shared.Util.Trove)
local T = require(script.Parent.T)

return function(t: T.Context)
	local trove = Trove.new()
	local log: { string } = {}
	trove:Add(function()
		table.insert(log, "fn1")
	end)
	trove:Add({
		Disconnect = function()
			table.insert(log, "disconnect")
		end,
	})
	trove:Add({
		Destroy = function()
			table.insert(log, "destroy")
		end,
	})
	local child = trove:Extend()
	child:Add(function()
		table.insert(log, "child")
	end)
	trove:Clean()
	t.eq(table.concat(log, ","), "child,destroy,disconnect,fn1", "newest first, child trove included")
	trove:Clean()
	t.eq(#log, 4, "cleaning twice does nothing more")
	local value = trove:Add(42)
	t.eq(value, 42, "Add returns the item")
end
