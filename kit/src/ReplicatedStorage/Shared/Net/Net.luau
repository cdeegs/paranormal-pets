--!strict
-- Shared/Net/Net: the only code that touches RemoteEvent / UnreliableRemoteEvent / RemoteFunction instances.
-- Server: every client message runs the ladder (Tech - Networking and Remotes §2):
--   registered name -> token bucket (rate/burst per player per remote) -> profile loaded -> argument count ->
--   validators (type/finite/length/range) -> spec.check (ownership/state) -> handler in pcall.
-- Rate-limit hits count as a violation at most once per second per remote (lag flushes queued bursts); bad
-- arguments always count; a failed `check` is ignored, not punished (stale clicks from lag look the same).
-- Config/Net.KickAfter violations inside WindowSeconds kicks. Never InvokeClient.
-- Remotes are AUTHORED (kit/tools/build_remotes.luau). Net.Server.boot() ERRORS when one is missing.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Ladder = require(ReplicatedStorage.Shared.Net.Ladder)
local Validate = require(ReplicatedStorage.Shared.Util.Validate)
local RateLimiter = require(ReplicatedStorage.Shared.Util.RateLimiter)
local NetConfig = require(ReplicatedStorage.Shared.Config.Net)

export type Validator = Validate.Validator
export type Spec = {
	args: { Validator },
	rate: number?,
	burst: number?,
	check: ((player: Player, ...any) -> (boolean, string?))?,
	beforeLoad: boolean?,
}
type Def = Remotes.RemoteDef
-- What Net.Server.on / handle accept: an inline Spec, or the registry entry itself (Remotes.X).
type SpecLike = Spec | Def

local FOLDER = "Remotes"
local CLASS_FOR: { [string]: string } = { Event = "RemoteEvent", Unreliable = "UnreliableRemoteEvent", Function = "RemoteFunction" }
local REGISTRY = Remotes :: { [string]: Def? }

local function defOf(name: string, dir: "ToServer" | "ToClient", caller: string): Def
	local def = REGISTRY[name]
	if def == nil then
		error(`[Net] {caller}("{name}"): not in Shared/Net/Remotes. Add it there, re-run build_remotes, save the place.`, 3)
	end
	if def.dir ~= dir then
		error(`[Net] {caller}("{name}"): {name} is {def.dir}, this call needs {dir}`, 3)
	end
	return def
end

-- Server ----------------------------------------------------------------------------------------------------------

local Server = {}

local folder: Instance? = nil
local handled: { [string]: boolean } = {}
local buckets: { [Player]: { [string]: RateLimiter.Bucket } } = {}
local lastFlag: { [Player]: { [string]: number } } = {}
local strikes: { [Player]: Ladder.Strikes } = {}
local warnedSpec: { [string]: boolean } = {}
local readyCheck: (Player) -> boolean = function(_player: Player): boolean
	return true
end

-- Verifies every registered remote is authored with the right class. Main.server calls this before any service.
-- Errors (stopping the boot loudly) when the folder or any remote is missing: never creates stand-ins.
function Server.boot()
	if folder ~= nil then
		return
	end
	assert(RunService:IsServer(), "[Net] Net.Server.boot() runs on the server only")
	local found = ReplicatedStorage:FindFirstChild(FOLDER)
	if found == nil then
		error("[Net] ReplicatedStorage.Remotes is missing. Author it at edit time: run kit/tools/build_remotes.luau (Studio MCP execute_luau or the command bar, Edit mode), then save the place.")
	end
	local problems: { string } = {}
	for name, def in Remotes do
		local inst = found:FindFirstChild(name)
		local want = CLASS_FOR[def.kind]
		if inst == nil then
			table.insert(problems, `{name} ({want}) is missing`)
		elseif inst.ClassName ~= want then
			table.insert(problems, `{name} is a {inst.ClassName}, expected {want}`)
		end
	end
	if #problems > 0 then
		table.sort(problems)
		error(`[Net] authored remotes don't match Shared/Net/Remotes: {table.concat(problems, "; ")}. Re-run kit/tools/build_remotes.luau in Edit mode and save.`)
	end
	for _, child in found:GetChildren() do
		if REGISTRY[child.Name] == nil then
			warn(`[Net] ReplicatedStorage.Remotes.{child.Name} is not in Shared/Net/Remotes, so nothing handles it`)
		end
	end
	folder = found
	-- Clients have no reason to fire server -> client remotes: count it. Listening also avoids queue warnings.
	for name, def in Remotes do
		if def.dir == "ToClient" and def.kind ~= "Function" then
			local inst = found:FindFirstChild(name) :: RemoteEvent
			inst.OnServerEvent:Connect(function(player: Player)
				Server.violation(player, `fired server->client remote {name}`)
			end)
		end
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		buckets[player] = nil
		lastFlag[player] = nil
		strikes[player] = nil
	end)
	task.delay(NetConfig.HandlerCheckDelay, function()
		for name, def in Remotes do
			if def.dir == "ToServer" and not handled[name] then
				warn(`[Net] {name} has no handler (Net.Server.on / Net.Server.handle)`)
			end
		end
	end)
end

local function instanceOf(name: string): Instance
	Server.boot()
	return (folder :: Instance):FindFirstChild(name) :: Instance
end

-- Counts a violation; kicks past Config/Net.KickAfter inside WindowSeconds. Call it from a handler for a definite
-- cheat (e.g. buying something that was never offered); never for lag-shaped failures.
function Server.violation(player: Player, reason: string)
	local s, count, kick = Ladder.strike(strikes[player], os.clock(), NetConfig.WindowSeconds, NetConfig.KickAfter)
	strikes[player] = s
	warn(`[Net] {player.Name} ({player.UserId}): {reason} [{count}/{NetConfig.KickAfter}]`)
	if kick and player.Parent == Players then
		player:Kick(NetConfig.KickMessage)
	end
end

-- DataService installs this so requests wait for a loaded profile (spec.beforeLoad opts out).
function Server.setReadyCheck(check: (Player) -> boolean)
	readyCheck = check
end

-- Rungs 1-5 of the ladder. nil = pass, else a short reason (already logged when it is a violation).
local function gate(player: Player, name: string, spec: SpecLike, args: Ladder.Args): string?
	local now = os.clock()
	local perPlayer = buckets[player] or {}
	buckets[player] = perPlayer
	local allowed, bucket = RateLimiter.take(perPlayer[name], now, spec.rate or NetConfig.DefaultRate, spec.burst or NetConfig.DefaultBurst)
	perPlayer[name] = bucket
	if not allowed then
		local flags = lastFlag[player] or {}
		lastFlag[player] = flags
		if now - (flags[name] or -math.huge) >= 1 then
			flags[name] = now
			Server.violation(player, `rate limit {name}`)
		end
		return "Slow down!"
	end
	if not spec.beforeLoad and not readyCheck(player) then
		return "Still loading..."
	end
	local ok, reason = Ladder.checkArgs(spec.args or {}, args)
	if not ok then
		Server.violation(player, `{name}: {reason}`)
		return "Invalid request."
	end
	local check = spec.check
	if check ~= nil then
		local ran, passed, why = pcall(check, player, table.unpack(args, 1, args.n))
		if not ran then
			warn(`[Net] {name} check errored for {player.Name}: {passed}`)
			return "Something went wrong."
		end
		if not passed then
			if RunService:IsStudio() then
				print(`[Net] {name} refused for {player.Name}: {why or "check failed"}`)
			end
			return why or "Not now."
		end
	end
	return nil
end

local function claim(name: string, spec: SpecLike, def: Def)
	if handled[name] then
		error(`[Net] {name} already has a handler (one handler per remote)`, 3)
	end
	handled[name] = true
	if def.args ~= nil and (spec :: any) ~= def and not warnedSpec[name] then
		warnedSpec[name] = true
		warn(`[Net] {name}: the spec passed to Net.Server differs from Remotes.{name}; using the passed one. Pass Remotes.{name} to keep one source of truth.`)
	end
end

-- The one handler for a client -> server event. Annotate the handler's parameters with the validated types.
function Server.on(name: string, spec: SpecLike, handler: (player: Player, ...any) -> ())
	local def = defOf(name, "ToServer", "Net.Server.on")
	if def.kind == "Function" then
		error(`[Net] {name} is a RemoteFunction: use Net.Server.handle`, 2)
	end
	claim(name, spec, def)
	local function onEvent(player: Player, ...: any)
		local args = table.pack(...)
		if gate(player, name, spec, args) ~= nil then
			return
		end
		local ok, err = pcall(function(): any
			handler(player, table.unpack(args, 1, args.n))
			return nil
		end)
		if not ok then
			warn(`[Net] {name} handler failed for {player.Name}: {err}`)
		end
	end
	local inst = instanceOf(name)
	if def.kind == "Unreliable" then
		(inst :: UnreliableRemoteEvent).OnServerEvent:Connect(onEvent)
	else
		(inst :: RemoteEvent).OnServerEvent:Connect(onEvent)
	end
end

-- A client -> server RemoteFunction. Return (true, payload) or (false, message). The server never calls
-- InvokeClient: a client that never answers would hang a server thread forever.
function Server.handle(name: string, spec: SpecLike, handler: (player: Player, ...any) -> (boolean, any))
	local def = defOf(name, "ToServer", "Net.Server.handle")
	if def.kind ~= "Function" then
		error(`[Net] {name} is not a RemoteFunction: use Net.Server.on`, 2)
	end
	claim(name, spec, def)
	local rf = instanceOf(name) :: RemoteFunction
	rf.OnServerInvoke = function(player: Player, ...: any): (boolean, any)
		local args = table.pack(...)
		local refused = gate(player, name, spec, args)
		if refused ~= nil then
			return false, refused
		end
		local ok, success, payload = pcall(handler, player, table.unpack(args, 1, args.n))
		if not ok then
			warn(`[Net] {name} handler failed for {player.Name}: {success}`)
			return false, "Something went wrong."
		end
		return success == true, payload
	end
end

function Server.fire(player: Player, name: string, ...: any)
	local def = defOf(name, "ToClient", "Net.Server.fire")
	local inst = instanceOf(name)
	if def.kind == "Unreliable" then
		(inst :: UnreliableRemoteEvent):FireClient(player, ...)
	else
		(inst :: RemoteEvent):FireClient(player, ...)
	end
end

function Server.fireAll(name: string, ...: any)
	local def = defOf(name, "ToClient", "Net.Server.fireAll")
	local inst = instanceOf(name)
	if def.kind == "Unreliable" then
		(inst :: UnreliableRemoteEvent):FireAllClients(...)
	else
		(inst :: RemoteEvent):FireAllClients(...)
	end
end

function Server.fireList(players: { Player }, name: string, ...: any)
	for _, player in players do
		Server.fire(player, name, ...)
	end
end

-- Client ----------------------------------------------------------------------------------------------------------

local Client = {}

local clientFolder: Instance? = nil

local function clientInstance(name: string): Instance
	if clientFolder == nil then
		clientFolder = ReplicatedStorage:WaitForChild(FOLDER, NetConfig.ClientWaitSeconds)
		if clientFolder == nil then
			error("[Net] ReplicatedStorage.Remotes never arrived: author it with kit/tools/build_remotes.luau and save")
		end
	end
	local inst = (clientFolder :: Instance):WaitForChild(name, NetConfig.ClientWaitSeconds)
	if inst == nil then
		error(`[Net] Remotes.{name} never arrived: author it with kit/tools/build_remotes.luau and save`)
	end
	return inst
end

function Client.fire(name: string, ...: any)
	local def = defOf(name, "ToServer", "Net.Client.fire")
	local inst = clientInstance(name)
	if def.kind == "Unreliable" then
		(inst :: UnreliableRemoteEvent):FireServer(...)
	elseif def.kind == "Event" then
		(inst :: RemoteEvent):FireServer(...)
	else
		error(`[Net] {name} is a RemoteFunction: use Net.Client.invoke`, 2)
	end
end

-- Yields until the server answers: (ok, payloadOrMessage). Call from a task, never from a render loop.
function Client.invoke(name: string, ...: any): (boolean, any)
	local def = defOf(name, "ToServer", "Net.Client.invoke")
	if def.kind ~= "Function" then
		error(`[Net] {name} is not a RemoteFunction: use Net.Client.fire`, 2)
	end
	local ok, success, payload = pcall((clientInstance(name) :: RemoteFunction).InvokeServer, clientInstance(name) :: RemoteFunction, ...)
	if not ok then
		return false, "Couldn't reach the server."
	end
	return success == true, payload
end

function Client.on(name: string, fn: (...any) -> ()): RBXScriptConnection
	local def = defOf(name, "ToClient", "Net.Client.on")
	local inst = clientInstance(name)
	if def.kind == "Unreliable" then
		return (inst :: UnreliableRemoteEvent).OnClientEvent:Connect(fn)
	end
	return (inst :: RemoteEvent).OnClientEvent:Connect(fn)
end

local Net = {
	Server = Server,
	Client = Client,
}

return Net
