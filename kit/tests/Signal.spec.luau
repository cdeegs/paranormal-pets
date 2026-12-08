--!strict
-- Signal.spec: connect/fire/disconnect, Once, disconnect during fire, one erroring listener doesn't stop others.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local T = require(script.Parent.T)

return function(t: T.Context)
	local s = Signal.new()
	local got: { number } = {}
	local c1 = s:Connect(function(n: number)
		table.insert(got, n)
	end)
	s:Fire(1)
	t.eq(got[1], 1, "listener receives args")
	c1:Disconnect()
	t.ok(not c1.Connected, "Connected false after Disconnect")
	s:Fire(2)
	t.eq(#got, 1, "disconnected listener not called")
	local onceCount = 0
	s:Once(function()
		onceCount += 1
	end)
	s:Fire()
	s:Fire()
	t.eq(onceCount, 1, "Once fires once")
	local order: { string } = {}
	local cA: Signal.Connection
	cA = s:Connect(function()
		table.insert(order, "a")
		cA:Disconnect()
	end)
	s:Connect(function()
		table.insert(order, "b")
	end)
	s:Fire()
	s:Fire()
	t.eq(table.concat(order, ","), "a,b,b", "self-disconnect mid-fire is safe")
	-- An erroring listener runs in its own thread and never stops the others. The error is raised on purpose with the
	-- "[expected]" marker: the fake engine records it in Engine.expectedErrors instead of printing it (green output
	-- stays clean); in Studio it shows once in the Output as a known test error.
	local reached, after = false, false
	local bad = Signal.new()
	bad:Connect(function()
		reached = true
		error("[expected] boom (Signal.spec: listener isolation)")
	end)
	bad:Connect(function()
		after = true
	end)
	local fired = pcall(function()
		bad:Fire()
	end)
	t.ok(fired, "Fire itself never throws when a listener errors")
	t.ok(reached, "the erroring listener ran (and raised)")
	t.ok(after, "a listener after an erroring one still runs")
	s:DisconnectAll()
	local hit = false
	s:Connect(function()
		hit = true
	end)
	s:Fire()
	t.ok(hit, "connect works after DisconnectAll")
end
