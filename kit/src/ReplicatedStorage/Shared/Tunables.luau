--!strict
-- Shared/Tunables: per-player live values (Creator Hub Configs) that Experiments can vary, with typed defaults from
-- Config/Tunables. Spec: tests/Tunables.spec (pure parts: coerce, validateDefs, resolve).
--
-- Server: Tunables.Get(player, key) calls ConfigService:GetConfigForPlayerAsync(player) and snapshot:GetValue(key)
-- the first time that player reaches the feature, then caches the value for the session. Call it at the moment the
-- player reaches the feature, never "just in case" at join: the first GetValue(key) on a player snapshot is what
-- enrolls the player in an experiment on that key, and early calls enroll players who never see the change.
-- Plain GetConfigAsync() does NOT apply experiments, so this module never uses it.
-- Every live value is checked against its Def (type, clamp, options). A missing key, a wrong type, or a failed load
-- gives the Default, so the game always runs. After a failed load the player gets defaults (not cached) and the next
-- try waits Config.RetrySeconds.
-- Client: ConfigService is server-only. Defs with Replicate = true are mirrored to the player attribute
-- Tunable_<Key> (display only; servers decide); read them with Tunables.ClientGet(key).
-- Exposure: Defs with Exposure = true fire Tunables.OnExposed(player, key, value) once per player per session. Wire
-- it to analytics in your server boot, e.g.
--   Tunables.OnExposed(function(p, k) AnalyticsService.Custom(p, Tunables.exposureName(k)) end)
-- Verified 2026-11-02: create.roblox.com/docs/reference/engine/classes/ConfigService.md
-- (GetConfigForPlayerAsync(player: Player): ConfigSnapshot, yields, server-only, throws if no config ever loaded;
-- GetValue returns nil for a missing key) and create.roblox.com/docs/en-us/production/experiments.md.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config.Tunables)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)

export type Def = Config.Def
-- How Get got its value: the live config, a default because the key is missing / the live value was rejected /
-- the load failed, or this session's cache.
export type Source = "config" | "missing" | "invalid" | "error" | "cache"
export type Fetch = (key: string) -> (boolean, any)
export type Store = {
	values: { [any]: { [string]: any } },
	failedAt: { [any]: number },
}

-- The engine snapshot type (kit/tests/stubs/Roblox.luau mirrors ConfigService and ConfigSnapshot for check.py).
type Snapshot = ConfigSnapshot

local MAX_KEYS = 100 -- keys per config repository (Open Cloud configs guide)
local MAX_KEY_LENGTH = 256

local Tunables = {}

-- Pure ---------------------------------------------------------------------------------------------------------------

-- A live value checked against its Def. Returns (value to use, problem or nil). Numbers are clamped/rounded rather
-- than rejected; anything of the wrong type (or a non-finite number, an unknown option, a too-long string) gives the
-- Default.
function Tunables.coerce(def: Def, raw: unknown): (any, string?)
	local default = def.Default
	local kind = type(default)
	if type(raw) ~= kind then
		return default, `expected {kind}, got {type(raw)}`
	end
	if kind == "number" then
		local n = raw :: number
		if n ~= n or n == math.huge or n == -math.huge then
			return default, "not a finite number"
		end
		local problem: string? = nil
		if def.Integer and n ~= math.floor(n) then
			n = math.floor(n + 0.5)
			problem = "rounded to an integer"
		end
		local min, max = def.Min, def.Max
		if min ~= nil and n < min then
			return min, `clamped up to Min {min}`
		elseif max ~= nil and n > max then
			return max, `clamped down to Max {max}`
		end
		return n, problem
	elseif kind == "string" then
		local s = raw :: string
		local maxLen, options = def.MaxLen, def.Options
		if maxLen ~= nil and #s > maxLen then
			return default, `longer than MaxLen {maxLen}`
		end
		if options ~= nil and table.find(options, s) == nil then
			return default, "not one of Options"
		end
		return s, nil
	end
	return raw, nil
end

-- Problems with a Defs table (empty = valid). The shipped Config is checked by the spec.
function Tunables.validateDefs(defs: { [string]: Def }): { string }
	local problems: { string } = {}
	local count = 0
	for key, def in defs do
		count += 1
		local kind = type(def.Default)
		if #key == 0 or #key > MAX_KEY_LENGTH then
			table.insert(problems, `{key}: key must be 1-{MAX_KEY_LENGTH} characters`)
		end
		if kind ~= "number" and kind ~= "boolean" and kind ~= "string" then
			table.insert(problems, `{key}: Default must be a number, boolean or string`)
			continue
		end
		local min, max = def.Min, def.Max
		if kind ~= "number" and (min ~= nil or max ~= nil or def.Integer ~= nil) then
			table.insert(problems, `{key}: Min/Max/Integer only apply to numbers`)
		end
		if kind ~= "string" and (def.Options ~= nil or def.MaxLen ~= nil) then
			table.insert(problems, `{key}: Options/MaxLen only apply to strings`)
		end
		if kind == "number" then
			local n = def.Default :: number
			if min ~= nil and max ~= nil and min > max then
				table.insert(problems, `{key}: Min is above Max`)
			end
			if (min ~= nil and n < min) or (max ~= nil and n > max) then
				table.insert(problems, `{key}: Default is outside Min..Max`)
			end
			if def.Integer and n ~= math.floor(n) then
				table.insert(problems, `{key}: Default must be an integer`)
			end
		elseif kind == "string" then
			local s = def.Default :: string
			local options, maxLen = def.Options, def.MaxLen
			if options ~= nil and table.find(options, s) == nil then
				table.insert(problems, `{key}: Default is not one of Options`)
			end
			if maxLen ~= nil and #s > maxLen then
				table.insert(problems, `{key}: Default is longer than MaxLen`)
			end
		end
	end
	if count > MAX_KEYS then
		table.insert(problems, `{count} keys: a config repository holds at most {MAX_KEYS}`)
	end
	table.sort(problems)
	return problems
end

function Tunables.newStore(): Store
	return { values = {}, failedAt = {} }
end

-- The whole Get decision with the engine call injected (fetch(key) -> (ok, raw value)), so it is testable.
-- `who` is the cache owner (a Player in the game). Unknown keys are programmer errors and raise.
function Tunables.resolve(
	store: Store,
	defs: { [string]: Def },
	who: any,
	key: string,
	fetch: Fetch,
	now: number,
	retrySeconds: number
): (any, Source)
	local def = defs[key]
	if def == nil then
		error(`Tunables: unknown key "{key}" (add it to Config/Tunables.Defs)`, 2)
	end
	local cache = store.values[who]
	if cache ~= nil and cache[key] ~= nil then
		return cache[key], "cache"
	end
	local failed = store.failedAt[who]
	if failed ~= nil and now - failed < retrySeconds then
		return def.Default, "error"
	end
	local ok, raw = fetch(key)
	if not ok then
		store.failedAt[who] = now
		return def.Default, "error"
	end
	store.failedAt[who] = nil
	local value: any = def.Default
	local source: Source = "missing"
	if raw ~= nil then
		local coerced, problem = Tunables.coerce(def, raw)
		value = coerced
		source = if problem ~= nil then "invalid" else "config"
	end
	local mine: { [string]: any } = cache or {}
	mine[key] = value
	store.values[who] = mine
	return value, source
end

function Tunables.forget(store: Store, who: any)
	store.values[who] = nil
	store.failedAt[who] = nil
end

function Tunables.attributeName(key: string): string
	return Config.AttributePrefix .. key
end

function Tunables.exposureName(key: string): string
	return Config.ExposurePrefix .. key
end

-- Engine shell ---------------------------------------------------------------------------------------------------------
local store = Tunables.newStore()
local snapshots: { [Player]: Snapshot } = {}
local exposed = Signal.new()
local started = false

-- Looked up on first use (server only): Shared modules also load on the client, where ConfigService has no data.
local function configService(): ConfigService
	return game:GetService("ConfigService")
end

local function startServer()
	if started then
		return
	end
	started = true
	Players.PlayerRemoving:Connect(function(player: Player)
		Tunables.forget(store, player)
		snapshots[player] = nil
	end)
end

local function fetcher(player: Player): Fetch
	return function(key: string): (boolean, any)
		return pcall(function(): any
			local snap = snapshots[player]
			if snap == nil then
				local fresh = configService():GetConfigForPlayerAsync(player)
				snapshots[player] = fresh
				snap = fresh
			end
			return (snap :: Snapshot):GetValue(key)
		end)
	end
end

local function defFor(key: string): Def
	local def = Config.Defs[key]
	if def == nil then
		error(`Tunables: unknown key "{key}" (add it to Config/Tunables.Defs)`, 3)
	end
	return def
end

-- Server only. Yields the first time per player (loads the player's config snapshot).
function Tunables.Get(player: Player, key: string): any
	if not RunService:IsServer() then
		error("Tunables.Get is server-only (ConfigService); on the client use Tunables.ClientGet", 2)
	end
	local def = defFor(key)
	startServer()
	local value, source = Tunables.resolve(store, Config.Defs, player, key, fetcher(player), os.clock(), Config.RetrySeconds)
	if source == "cache" or source == "error" then
		return value
	end
	if source == "invalid" then
		warn(`[Tunables] {key}: live value rejected or adjusted for {player.Name}; using {tostring(value)}`)
	end
	if def.Replicate then
		player:SetAttribute(Tunables.attributeName(key), value)
	end
	if def.Exposure then
		exposed:Fire(player, key, value)
	end
	return value
end

-- The in-code default (never enrolls anyone). Use it for previews, tooltips and tests.
function Tunables.Default(key: string): any
	return defFor(key).Default
end

-- Client: the value the server resolved for this player (Defs with Replicate = true), else the Default.
function Tunables.ClientGet(key: string): any
	local def = defFor(key)
	if not def.Replicate then
		error(`Tunables: {key} has no Replicate = true, so the client never receives it`, 2)
	end
	local player = Players.LocalPlayer
	local raw = if player then player:GetAttribute(Tunables.attributeName(key)) else nil
	if raw == nil then
		return def.Default
	end
	local value = Tunables.coerce(def, raw)
	return value
end

function Tunables.OnExposed(fn: (player: Player, key: string, value: any) -> ()): Signal.Connection
	return exposed:Connect(fn)
end

return Tunables
