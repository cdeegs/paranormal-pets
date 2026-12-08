--!strict
-- SoftShutdown: when a live server closes (an update, or "Shut down all servers"), every client gets ServerClosing
-- (the "Updating" toast), profiles save as players leave, and everyone is teleported together to a reserved holding
-- server, which sends them back to a fresh public server a few seconds later. Holding servers never open profiles
-- (DataService asks ArrivedFromShutdown), so the session lock is free when players land back.
-- Port of race-ducks ShutdownService (Game Bible 54). TeleportOptions is invisible plumbing, allowed at runtime.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

local LiveOps = require(ReplicatedStorage.Shared.Config.LiveOps)
local FlagsConfig = require(ReplicatedStorage.Shared.Config.Flags)
local Net = require(ReplicatedStorage.Shared.Net.Net)

local CONFIG = LiveOps.Shutdown

local SoftShutdown = {}

-- A Studio Team Test server also looks like an ownerless reserved server, so only players who arrive with our
-- SoftShutdown teleport data count (race-ducks lesson, Julian 09-28).
function SoftShutdown.ArrivedFromShutdown(player: Player): boolean
	local ok, joinData = pcall(function(): { [string]: any }
		return player:GetJoinData()
	end)
	local data: unknown = if ok and type(joinData) == "table" then joinData.TeleportData else nil
	return type(data) == "table" and (data :: { [string]: any }).SoftShutdown == true
end

function SoftShutdown.IsHoldingServer(): boolean
	return game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0
end

local inFlight: { [Player]: boolean } = {}

-- Teleports with retries; anyone still here after MaxTries is kicked with a friendly message, never stuck.
local function teleport(list: { Player }, options: TeleportOptions?)
	for _ = 1, CONFIG.MaxTries do
		local present, toSend = 0, {}
		for _, p in list do
			if p.Parent == Players then
				present += 1
				if not inFlight[p] then
					table.insert(toSend, p)
				end
			end
		end
		if present == 0 then
			return
		end
		if #toSend > 0 then
			local ok, err = pcall(function()
				TeleportService:TeleportAsync(game.PlaceId, toSend, options)
			end)
			if ok then
				for _, p in toSend do
					inFlight[p] = true
				end
			else
				warn("[SoftShutdown] teleport failed:", err)
			end
		end
		task.wait(CONFIG.RetrySeconds)
	end
	for _, p in list do
		if p.Parent == Players and not inFlight[p] then
			p:Kick(CONFIG.KickMessage)
		end
	end
end

local function flagOn(): boolean
	local value: unknown = ReplicatedStorage:GetAttribute("Flag_SoftShutdown")
	if value == nil then
		return FlagsConfig.Defaults.SoftShutdown == true
	end
	return value == true
end

local function onClose()
	if RunService:IsStudio() or SoftShutdown.IsHoldingServer() or #Players:GetPlayers() == 0 or not flagOn() then
		return
	end
	Net.Server.fireAll("ServerClosing")
	task.wait(CONFIG.NoticeSeconds)
	local options = Instance.new("TeleportOptions") :: TeleportOptions -- allowed at runtime: invisible plumbing, not UI/world
	-- ReservedServerId replaces the deprecated ShouldReserveServer / ReserveServerAsync (API 0.749, docs: projects/teleport).
	-- One GUID for the whole server: the first teleport creates the holding server, late joiners land in the same one.
	options.ReservedServerId = HttpService:GenerateGUID(false)
	options:SetTeleportData({ SoftShutdown = true })
	Players.PlayerAdded:Connect(function(player: Player)
		Net.Server.fire(player, "ServerClosing")
		teleport({ player }, options)
	end)
	teleport(Players:GetPlayers(), options)
	while #Players:GetPlayers() > 0 do
		task.wait(1)
	end
end

-- Holding server: show the notice, wait HoldSeconds so old servers are gone, send everyone back (late arrivals too).
local function holdAndReturn()
	local holding, released = false, false
	local function onArrive(player: Player)
		if not SoftShutdown.ArrivedFromShutdown(player) then
			return
		end
		Net.Server.fire(player, "ServerClosing")
		if released then
			task.wait(1)
			teleport({ player }, nil)
			return
		elseif holding then
			return
		end
		holding = true
		task.wait(CONFIG.HoldSeconds)
		released = true
		local back = {}
		for _, p in Players:GetPlayers() do
			if SoftShutdown.ArrivedFromShutdown(p) then
				table.insert(back, p)
			end
		end
		teleport(back, nil)
	end
	Players.PlayerAdded:Connect(onArrive)
	for _, player in Players:GetPlayers() do
		task.spawn(onArrive, player)
	end
end

function SoftShutdown.Init(_self: any) end

function SoftShutdown.Start(_self: any)
	if RunService:IsStudio() then
		return
	end
	TeleportService.TeleportInitFailed:Connect(function(player: Player)
		inFlight[player] = nil -- a teleport that failed after the call is retried
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		inFlight[player] = nil
	end)
	if SoftShutdown.IsHoldingServer() then
		task.spawn(holdAndReturn)
		return
	end
	game:BindToClose(onClose)
end

return SoftShutdown
