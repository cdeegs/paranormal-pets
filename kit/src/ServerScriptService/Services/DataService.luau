--!strict
-- DataService: the only path to saved player data. A typed adapter over ProfileStore (MadStudioRoblox, MIT; NOT
-- vendored: insert it at ReplicatedStorage/Packages/ProfileStore, see Starter Kit.md). Compact port of race-ducks
-- DataService (Tech - Data Persistence):
--   * session-locked load with Cancel; a FAILED LOAD KICKS and never writes (never play on a blank template)
--   * Reconcile, then versioned migrations on a copy (a migration that errors never reaches the save)
--   * replicated keys only (Config/Data.ReplicatedKeys): DataSnapshot once, then DataChanged DELTAS (Bible 56a):
--     Replicate(player, key) marks a key dirty; one Heartbeat flush per frame diffs each dirty key against a shadow of
--     what the client has (Shared/DataDelta) and sends ONE batch of changed paths per player. Receipts stay server-only
--   * SaveNow waits for a CONFIRMED save (PurchaseService answers PurchaseGranted only after it)
--   * LiveGuard: a Mock store never runs on a live server; QA seeds run in Studio only
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local packages = ReplicatedStorage:FindFirstChild("Packages")
if packages == nil or packages:FindFirstChild("ProfileStore") == nil then
	error("[Data] ReplicatedStorage.Packages.ProfileStore is missing. Insert ProfileStore (MadStudioRoblox) there: see kit/Starter Kit.md, 'Install ProfileStore'.")
end

local Types = require(ReplicatedStorage.Shared.Types)
local DataConfig = require(ReplicatedStorage.Shared.Config.Data)
local Migrations = require(ReplicatedStorage.Shared.Migrations)
local DataDelta = require(ReplicatedStorage.Shared.DataDelta)
local LiveGuardRules = require(ReplicatedStorage.Shared.LiveGuardRules)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local SoftShutdown = require(script.Parent.SoftShutdown)

export type Data = Types.PlayerData

-- The documented ProfileStore API this game uses, typed here (the module's own generics are loose in strict mode).
type Connection = { Disconnect: (self: Connection) -> () }
type ProfileSignal = { Connect: (self: ProfileSignal, fn: (...any) -> ()) -> Connection }
export type Profile = {
	Data: Data,
	LastSavedData: Data,
	IsActive: (self: Profile) -> boolean,
	Reconcile: (self: Profile) -> (),
	AddUserId: (self: Profile, userId: number) -> (),
	Save: (self: Profile) -> (),
	EndSession: (self: Profile) -> (),
	OnSave: ProfileSignal,
	OnLastSave: ProfileSignal,
	OnAfterSave: ProfileSignal,
	OnSessionEnd: ProfileSignal,
}
type Store = {
	StartSessionAsync: (self: Store, key: string, params: { Cancel: (() -> boolean)? }?) -> Profile?,
	Mock: Store?,
}
type ProfileStoreModule = {
	New: (name: string, template: any) -> Store,
	IsClosing: boolean,
	DataStoreState: string,
}

-- any: third-party module; cast once to the documented shape above.
local ProfileStore = (require(ReplicatedStorage.Packages.ProfileStore) :: any) :: ProfileStoreModule

local DataService = {}

local loadedSignal = Signal.new() -- (player, data)
local releasingSignal = Signal.new() -- (player, data)
local store: Store? = nil
local storeIsMock = false -- Studio QA patch: ProfileStore.New(...).Mock
local mockReachedLive = false -- a Mock store was found on a live server (and replaced)
local profiles: { [Player]: Profile } = {}
local mockProfiles: { [Player]: boolean } = {}
local lastSeenAtJoin: { [Player]: number } = {}
local lastSessionAtJoin: { [Player]: number } = {} -- the previous session's length (D37 offline cap)
local sessionStart: { [Player]: number } = {} -- os.clock() when this session loaded
local released: { [Player]: boolean } = {} -- OnReleasing fires once per session (shutdown + leave both trigger it)
local replicated: { [string]: boolean } = {}
for _, key in DataConfig.ReplicatedKeys do
	replicated[key] = true
end
-- Delta replication: what each client already has (a deep copy, updated as changes go out) and the keys that changed
-- since the last flush. More than MAX_PATHS_PER_KEY changed paths in one key are sent as the whole key instead.
local MAX_PATHS_PER_KEY = DataConfig.DeltaMaxPaths
local shadows: { [Player]: { [string]: any } } = {}
local dirty: { [Player]: { [string]: boolean } } = {}

-- any: copies whatever shape it is given (save data, replicated values).
local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local out = {}
	for k, v in value do
		out[k] = deepCopy(v)
	end
	return out
end

function DataService.Get(player: Player): Data?
	local profile = profiles[player]
	return if profile then profile.Data else nil
end

function DataService.GetProfile(player: Player): Profile?
	local profile = profiles[player]
	if profile and profile:IsActive() then
		return profile
	end
	return nil
end

function DataService.IsLoaded(player: Player): boolean
	return profiles[player] ~= nil
end

-- True when the player's profile came from a Mock store (Studio QA). Live servers never hold one.
function DataService.IsMock(player: Player): boolean
	return mockProfiles[player] == true
end

function DataService.IsMockStore(): boolean
	return storeIsMock
end

-- True when boot found a Mock store on a live server (LiveGuard reports it).
function DataService.MockReachedLive(): boolean
	return mockReachedLive
end

-- LastSeen as it was when this session loaded (0 for a first join): feed it to Shared/OfflineEarnings.
function DataService.LastSeenAtJoin(player: Player): number
	return lastSeenAtJoin[player] or 0
end

-- Seconds the PREVIOUS session lasted (0 for a first join): the D37 half-session cap in Shared/OfflineEarnings.
function DataService.LastSessionAtJoin(player: Player): number
	return lastSessionAtJoin[player] or 0
end

-- fn(player, data) for every profile that loads, and right away (deferred) for profiles already loaded.
function DataService.OnLoaded(fn: (player: Player, data: Data) -> ()): Signal.Connection
	for player, profile in profiles do
		task.defer(fn, player, profile.Data)
	end
	return loadedSignal:Connect(fn)
end

-- fn(player, data) just before the final save (leave or shutdown): write last state into data here, don't yield.
function DataService.OnReleasing(fn: (player: Player, data: Data) -> ()): Signal.Connection
	return releasingSignal:Connect(fn)
end

-- Marks one top-level key as changed. The Heartbeat flush sends only the changed paths under it, batched with every
-- other change of this frame into ONE DataChanged(changes) for the owner. Call after each state change.
function DataService.Replicate(player: Player, key: string)
	local data = DataService.Get(player)
	if data == nil then
		return
	end
	if not replicated[key] then
		warn(`[Data] {key} is not in Config/Data.ReplicatedKeys; not sent`)
		return
	end
	local keys = dirty[player]
	if keys == nil then
		keys = {}
		dirty[player] = keys
	end
	keys[key] = true
end

local function flushPlayer(player: Player)
	local keys = dirty[player]
	dirty[player] = nil
	local data = DataService.Get(player)
	local shadow = shadows[player]
	if keys == nil or data == nil or shadow == nil then
		return
	end
	local batch: { DataDelta.Change } = {}
	for _, key in DataConfig.ReplicatedKeys do -- registry order: deterministic batches
		if keys[key] then
			local changes = DataDelta.diffKey(key, shadow[key], (data :: any)[key], MAX_PATHS_PER_KEY)
			DataDelta.apply(shadow, changes)
			table.move(changes, 1, #changes, #batch + 1, batch)
		end
	end
	if #batch > 0 then
		Net.Server.fire(player, "DataChanged", batch)
	end
end

-- Sends pending changes now (one player, or everyone) instead of at the next Heartbeat. PurchaseService calls it
-- before PurchaseGranted, so the client sees the grant before the celebration.
function DataService.Flush(player: Player?)
	if player ~= nil then
		flushPlayer(player)
		return
	end
	for p in table.clone(dirty) do
		flushPlayer(p)
	end
end

-- Forces a save and yields until ProfileStore confirms it (OnAfterSave) and `confirm(saved)` holds (e.g. "the saved
-- copy contains this PurchaseId"), up to Config/Data.SaveTimeoutSeconds. False on timeout or a closed session.
function DataService.SaveNow(player: Player, confirm: ((saved: any) -> boolean)?): boolean
	local profile = DataService.GetProfile(player)
	if profile == nil then
		return false
	end
	if confirm ~= nil and confirm(profile.LastSavedData) then
		return true
	end
	local confirmed = false
	local conn = profile.OnAfterSave:Connect(function(saved: any)
		if confirm == nil or (type(saved) == "table" and confirm(saved)) then
			confirmed = true
		end
	end)
	profile:Save()
	local deadline = os.clock() + DataConfig.SaveTimeoutSeconds
	while not confirmed and os.clock() < deadline and profile:IsActive() do
		task.wait(0.1)
	end
	conn:Disconnect()
	return confirmed
end

local function release(player: Player, data: Data)
	if released[player] then
		return
	end
	released[player] = true
	-- D37: offline earnings count at most half of the LAST session's length; record it before the final save.
	local started = sessionStart[player]
	sessionStart[player] = nil
	if started ~= nil then
		data.LastSessionSeconds = math.max(0, math.floor(os.clock() - started))
	end
	releasingSignal:Fire(player, data)
end

local function snapshot(data: Data): { [string]: any }
	local out: { [string]: any } = {}
	for _, key in DataConfig.ReplicatedKeys do
		out[key] = deepCopy((data :: any)[key])
	end
	return out
end

local function runQaSeed(player: Player, data: Data)
	local seed = ServerStorage:FindFirstChild("__QASeed")
	if seed == nil or not seed:IsA("ModuleScript") or not LiveGuardRules.maySeed(RunService:IsStudio()) then
		return
	end
	local ok, err = pcall(function()
		local loaded: unknown = select(2, pcall(require, seed))
		if type(loaded) == "function" then
			(loaded :: (Data, Player) -> ())(data, player)
		end
	end)
	if not ok then
		warn("[Data] Studio __QASeed failed:", err)
	end
end

local function onPlayerAdded(player: Player)
	-- Players parked on the soft-shutdown holding server never open profiles, so the session lock is free by the
	-- time they land back on a fresh server.
	if SoftShutdown.ArrivedFromShutdown(player) then
		return
	end
	local activeStore = store
	if activeStore == nil then
		player:Kick(DataConfig.LoadFailMessage)
		return
	end
	local profile = activeStore:StartSessionAsync(DataConfig.KeyPrefix .. player.UserId, {
		Cancel = function(): boolean
			return player.Parent ~= Players -- stop waiting for the lock if they left
		end,
	})
	if profile == nil then
		if player.Parent == Players then
			player:Kick(DataConfig.LoadFailMessage) -- never play on (and later save) a blank template
		end
		return
	end
	profile:AddUserId(player.UserId) -- lets Roblox's right-to-erasure find the key
	profile:Reconcile()
	-- Migrate a copy: a step that errors leaves the profile untouched, then the player is kicked.
	local migrated = deepCopy(profile.Data)
	local ok, err = pcall(Migrations.migrate, migrated :: any)
	if not ok then
		warn(`[Data] migration failed for {player.UserId}: {err}`)
		profile:EndSession()
		if player.Parent == Players then
			player:Kick(DataConfig.LoadFailMessage)
		end
		return
	end
	profile.Data = migrated
	if player.Parent ~= Players then
		profile:EndSession() -- left while loading: store nothing for them (no per-player state may outlive the session)
		return
	end
	lastSeenAtJoin[player] = profile.Data.LastSeen
	lastSessionAtJoin[player] = profile.Data.LastSessionSeconds
	sessionStart[player] = os.clock()
	profile.Data.Stats.Joins += 1
	if storeIsMock then
		mockProfiles[player] = true
	end
	runQaSeed(player, profile.Data)
	profile.OnSave:Connect(function()
		profile.Data.LastSeen = os.time()
	end)
	profile.OnLastSave:Connect(function(reason: string)
		if reason == "Shutdown" then
			release(player, profile.Data)
		end
	end)
	profile.OnSessionEnd:Connect(function()
		-- Still ours when it ended = another server took the session (not a normal leave): kick, never keep playing
		-- on a profile that can no longer save.
		if profiles[player] == profile then
			profiles[player] = nil
			if player.Parent == Players and not ProfileStore.IsClosing then
				player:Kick(DataConfig.SessionLostMessage)
			end
		end
	end)
	profiles[player] = profile
	player:SetAttribute("Returning", profile.Data.Stats.Joins > 1)
	local first = snapshot(profile.Data)
	shadows[player] = DataDelta.copy(first) -- the client starts from exactly this; deltas are diffed against it
	Net.Server.fire(player, "DataSnapshot", first)
	loadedSignal:Fire(player, profile.Data)
end

local function onPlayerRemoving(player: Player)
	local profile = profiles[player]
	lastSeenAtJoin[player] = nil
	lastSessionAtJoin[player] = nil
	mockProfiles[player] = nil
	shadows[player] = nil
	dirty[player] = nil
	if profile == nil then
		released[player] = nil
		sessionStart[player] = nil
		return
	end
	release(player, profile.Data)
	released[player] = nil
	profile.Data.LastSeen = os.time()
	profiles[player] = nil -- before EndSession, so OnSessionEnd knows this is a normal leave
	profile:EndSession() -- final save + releases the session lock
end

function DataService.Init(_self: any)
	local opened = ProfileStore.New(DataConfig.StoreName, DataConfig.Template)
	-- LiveGuard: a Studio test patch (`.Mock` on the line above) must never reach players.
	if LiveGuardRules.mustUseRealStore(RunService:IsStudio(), opened) then
		warn("[Data] LIVE SAFETY: a ProfileStore Mock store reached a live server; using the real store")
		opened = ProfileStore.New(DataConfig.StoreName, DataConfig.Template)
		mockReachedLive = true -- reported by LiveGuard's boot audit
	end
	store = opened
	storeIsMock = LiveGuardRules.isMockStore(opened)
	Net.Server.setReadyCheck(function(player: Player): boolean
		return profiles[player] ~= nil
	end)
end

function DataService.Start(_self: any)
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	RunService.Heartbeat:Connect(function()
		if next(dirty) ~= nil then
			DataService.Flush() -- one batch per player per frame (Bible 55: one loop for the service)
		end
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
end

-- Specs: how many per-player entries the service holds (0 extra after a player left, even mid-load).
function DataService._stateCount(): number
	local n = 0
	for _, map in { profiles, mockProfiles, lastSeenAtJoin, lastSessionAtJoin, sessionStart, released, shadows, dirty } :: { { [Player]: any } } do
		for _ in map do
			n += 1
		end
	end
	return n
end

return DataService
