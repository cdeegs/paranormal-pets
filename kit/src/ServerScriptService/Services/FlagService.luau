--!strict
-- FlagService: live kill switches (Game Bible 5, 54). Defaults live in Config/Flags; overrides are saved in a DataStore
-- key, re-read every RefreshSeconds, and pushed to every server over MessagingService when one changes. Services ask
-- FlagService.On(name) before running a feature. Every flag is mirrored to clients as the ReplicatedStorage attribute
-- `Flag_<Name>` (display only: hide switched-off buttons). Studio never touches the live DataStore.
-- Port of race-ducks FlagService; the untrusted-input rules are Shared/FlagRules (spec'd).
local DataStoreService = game:GetService("DataStoreService")
local MessagingService = game:GetService("MessagingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FlagsConfig = require(ReplicatedStorage.Shared.Config.Flags)
local FlagRules = require(ReplicatedStorage.Shared.FlagRules)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)

local FlagService = {}

local changedSignal = Signal.new() -- (name, on)
local overrides: FlagRules.Overrides = {}
local store: DataStore? = nil

function FlagService.On(name: string): boolean
	if FlagsConfig.Defaults[name] == nil then
		warn(`[Flags] unknown flag {name} (add it to Config/Flags.Defaults); treated as off`)
	end
	return FlagRules.effective(name, FlagsConfig.Defaults, overrides)
end

-- fn(name, on) whenever a flag's effective value changes on this server.
function FlagService.OnChanged(fn: (name: string, on: boolean) -> ()): Signal.Connection
	return changedSignal:Connect(fn)
end

local function apply(newOverrides: FlagRules.Overrides)
	local before: { [string]: boolean } = {}
	for name in FlagsConfig.Defaults do
		before[name] = FlagRules.effective(name, FlagsConfig.Defaults, overrides)
	end
	overrides = newOverrides
	for name in FlagsConfig.Defaults do
		local now = FlagRules.effective(name, FlagsConfig.Defaults, overrides)
		ReplicatedStorage:SetAttribute("Flag_" .. name, now)
		if now ~= before[name] then
			print(`[Flags] {name} -> {if now then "on" else "off"}`)
			changedSignal:Fire(name, now)
		end
	end
end

local function refresh()
	local ds = store
	if ds == nil then
		return
	end
	local ok, raw = pcall(function(): any
		return ds:GetAsync(FlagsConfig.DataStoreKey)
	end)
	if ok then
		apply(FlagRules.sanitize(raw, FlagsConfig.Defaults))
	end
end

-- Sets a flag for every server (admin panel). Callers do their own auth. False for an unknown flag.
-- In Studio it applies to this server only (no DataStore, no broadcast).
function FlagService.Set(name: string, on: boolean, by: string): boolean
	if FlagsConfig.Defaults[name] == nil then
		return false
	end
	local merged = FlagRules.with(overrides, FlagsConfig.Defaults, name, on)
	local ds = store
	if ds ~= nil then
		local ok, result = pcall(function(): any
			return ds:UpdateAsync(FlagsConfig.DataStoreKey, function(old: any): any
				return FlagRules.with(FlagRules.sanitize(old, FlagsConfig.Defaults), FlagsConfig.Defaults, name, on)
			end)
		end)
		if ok then
			merged = FlagRules.sanitize(result, FlagsConfig.Defaults)
		else
			warn("[Flags] save failed, applying to this server only:", result)
		end
	end
	apply(merged)
	print(`[Flags] {by} set {name} {if on then "on" else "off"}`)
	if ds ~= nil then
		task.spawn(pcall, function()
			MessagingService:PublishAsync(FlagsConfig.MessagingTopic, merged)
		end)
	end
	return true
end

function FlagService.Init(_self: any)
	if not RunService:IsStudio() then
		local ok, result = pcall(function(): DataStore
			return DataStoreService:GetDataStore(FlagsConfig.DataStoreName)
		end)
		store = if ok then result else nil
	end
	apply({}) -- attributes first, so clients read defaults before the DataStore answers
end

function FlagService.Start(_self: any)
	task.spawn(function()
		refresh()
		while true do
			task.wait(FlagsConfig.RefreshSeconds)
			refresh()
		end
	end)
	if store ~= nil then
		task.spawn(pcall, function()
			MessagingService:SubscribeAsync(FlagsConfig.MessagingTopic, function(message: { Data: any, Sent: number })
				apply(FlagRules.sanitize(message.Data, FlagsConfig.Defaults))
			end)
		end)
	end
end

return FlagService
