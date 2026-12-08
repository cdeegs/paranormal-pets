--!strict
-- Remotes.spec: the registry is well-formed (names, kinds, directions, ToServer specs, rate/burst sanity) and every
-- remote the kit's own code uses is registered.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Products = require(ReplicatedStorage.Shared.Config.Products)
local T = require(script.Parent.T)

local KINDS = { Event = true, Unreliable = true, Function = true }
local USED = { "DataSnapshot", "DataChanged", "Notify", "PurchaseGranted", "ServerClosing", "RequestPurchase", "ReportStep", "AdminCommand" }

return function(t: T.Context)
	local count = 0
	for name, def in Remotes do
		count += 1
		t.ok(string.match(name, "^%u%w+$") ~= nil, `{name}: PascalCase name`)
		t.ok(KINDS[def.kind] == true, `{name}: known kind`)
		t.ok(def.dir == "ToServer" or def.dir == "ToClient", `{name}: direction`)
		if def.dir == "ToServer" then
			t.ok(def.args ~= nil, `{name}: a ToServer remote declares its argument validators`)
			t.ok(def.rate == nil or (def.rate > 0 and def.rate <= 60), `{name}: sane rate`)
			t.ok(def.burst == nil or def.burst >= 1, `{name}: sane burst`)
		else
			t.ok(def.kind ~= "Function", `{name}: never a server->client RemoteFunction (no InvokeClient)`)
			t.ok(def.args == nil, `{name}: server->client remotes take no client validators`)
		end
	end
	t.ok(count >= #USED, "registry not empty")
	for _, name in USED do
		t.ok(Remotes[name] ~= nil, `{name} is registered`)
	end
	-- Any game's Config/Products works here (kit/tools/check.py --game reruns this spec on a game's overrides).
	for key in Products.Items do
		local ok = Remotes.RequestPurchase.args and (Remotes.RequestPurchase.args :: any)[1](key)
		t.ok(ok == true, `RequestPurchase accepts the Config/Products key {key}`)
	end
	local refused = Remotes.RequestPurchase.args and (Remotes.RequestPurchase.args :: any)[1]("FreeRobux")
	t.ok(refused == false, "and refuses an unknown one")
end
