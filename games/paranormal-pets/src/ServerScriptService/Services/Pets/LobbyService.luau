--!strict
-- LobbyService: the lobby and its portal. Dogs spawn in the lobby (Map.Lobby.LobbySpawn, builder 75_lobby). Walking into the glowing
-- portal (Map.Lobby.PortalTrigger) sends you into the map: the player attribute InMap becomes true and you appear on the start dock next to the
-- boat. Only dogs that are InMap count for the run (ExpeditionService), the ghost check, the Lamplighter and the boat. When the run's results
-- are over, returnAll() sends everyone back to the lobby.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local BoatService = require(script.Parent.BoatService)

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

-- Init: nothing to set up (the portal is wired in Start). Must not yield.
function LobbyService:Init() end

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
