--!strict
-- LobbyService: the lobby and its portal. Dogs spawn in the lobby (Map.Lobby.LobbySpawn, builder 75_lobby). Walking into the glowing
-- portal (Map.Lobby.PortalTrigger) sends you into the map: the player attribute InMap becomes true and you appear on the start dock next to the
-- boat. Only dogs that are InMap count for the run (ExpeditionService), the ghost check, the Lamplighter and the boat. When the run's results
-- are over, returnAll() sends everyone back to the lobby.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Net = require(ReplicatedStorage.Shared.Net.Net)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local BoatService = require(script.Parent.BoatService)
local MoveGuardService = require(script.Parent.MoveGuardService)

local LobbyService = {}

-- True if this dog is in the map (went through the portal).
function LobbyService.isInMap(player: Player): boolean
	return player:GetAttribute("InMap") == true
end

-- How many dogs are in the map.
function LobbyService.inMapCount(): number
	local count = 0
	for _, player in Players:GetPlayers() do
		if LobbyService.isInMap(player) then
			count += 1
		end
	end
	return count
end

-- Sends one dog through the portal: it is in the map now and starts on the start dock.
function LobbyService.enter(player: Player)
	if LobbyService.isInMap(player) then
		return
	end
	local runState = Workspace:GetAttribute("RunState")
	if runState ~= "Lobby" and runState ~= "Countdown" then
		return -- a night is already on: wait in the lobby for the next one
	end
	local character = player.Character
	local humanoid: any = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if humanoid == nil or humanoid.Health <= 0 then
		return
	end
	player:SetAttribute("InMap", true)
	BoatService.placeAtDock(player, LobbyService.inMapCount() - 1)
end

-- Everyone in the map goes back to the lobby (a fresh spawn at the lobby point).
function LobbyService.returnAll()
	for _, player in Players:GetPlayers() do
		if LobbyService.isInMap(player) then
			player:SetAttribute("InMap", nil)
			player:SetAttribute("Ghost", nil)
			local p: any = player
			p:LoadCharacter()
		end
	end
end

-- Studio only (Admin bar, F2): spots the teleport buttons go to. Carnival = map 2's station platform (Workspace.Map2.MoonlightCarnival.SpawnPoint).
local function studioSpot(place: string): BasePart?
	if place == "Carnival" then
		local map2 = Workspace:FindFirstChild("Map2")
		local carnival = if map2 then map2:FindFirstChild("MoonlightCarnival") else nil
		local spot = if carnival then carnival:FindFirstChild("SpawnPoint") else nil
		return if spot and spot:IsA("BasePart") then spot else nil
	end
	local map = Workspace:FindFirstChild("Map")
	local lobby = if map then map:FindFirstChild("Lobby") else nil
	local spot = if lobby then lobby:FindFirstChild("LobbySpawn") else nil
	return if spot and spot:IsA("BasePart") then spot else nil
end

-- Init: the Studio-only teleport (the portal is wired in Start). Must not yield.
function LobbyService:Init()
	Net.Server.on("RequestStudioTeleport", Remotes.RequestStudioTeleport, function(player: Player, place: string)
		if not RunService:IsStudio() then
			return -- a test tool: never on a live server
		end
		local character: any = player.Character
		local spot = studioSpot(place)
		if character == nil or spot == nil then
			warn(`[LobbyService] no spot for Studio teleport "{place}"`)
			return
		end
		character:PivotTo(CFrame.new(spot.Position + Vector3.new(0, 3.5, 0)) * CFrame.Angles(0, math.pi, 0))
		MoveGuardService.reset(player) -- the server moved the dog on purpose: not a teleport hack
	end)
end

-- Start: listens for dogs touching the portal.
function LobbyService:Start()
	local map = Workspace:FindFirstChild("Map")
	local lobby = if map then map:FindFirstChild("Lobby") else nil
	local trigger: any = if lobby then lobby:FindFirstChild("PortalTrigger") else nil
	if trigger == nil then
		warn("[LobbyService] no lobby portal found: run builder 75_lobby")
		return
	end
	trigger.Touched:Connect(function(other: BasePart)
		local model = other:FindFirstAncestorOfClass("Model")
		local player = if model then Players:GetPlayerFromCharacter(model) else nil
		if player then
			LobbyService.enter(player)
		end
	end)
end

return LobbyService
