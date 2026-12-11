--!strict
-- GhostService: caught players become ghosts who float and ping (Batch 6). No revive in the MVP: a ghost stays a ghost until the run ends.
--   * A ghost is a Player attribute (Ghost = true). It floats FloatHeight studs up, is see-through, moves at FloatSpeed, drops
--     what it carried, and can't grab, bark or be seen by the Lamplighter. CarryService, DogService and LamplighterService check isGhost.
--   * Ghosts ping: RequestPing(position) shows a marker for the whole squad for PingLifetime seconds (a cooldown applies). Ghosts only.
--   * ExpeditionService ends the run when every player is a ghost, and calls reviveAll() when the next run is about to start.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DogConfig = require(ReplicatedStorage.Shared.Config.Dog)
local LampConfig = require(ReplicatedStorage.Shared.Config.Lamplighter)
local MapPlaces = require(ReplicatedStorage.Shared.Pets.MapPlaces)
local Expedition = require(ReplicatedStorage.Shared.Config.Expedition)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local CarryService = require(script.Parent.CarryService)
local DataService = require(script.Parent.Parent.DataService)

local GhostService = {}

local lastPing: { [Player]: number } = {}

-- True if this player is a ghost right now.
function GhostService.isGhost(player: Player): boolean
	return player:GetAttribute("Ghost") == true
end

-- Gives the character the ghost look and float. Safe to call again (a respawned ghost gets it back).
local function applyLook(player: Player)
	local character = player.Character
	local humanoid: any = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if character == nil or humanoid == nil then
		return
	end
	humanoid.HipHeight = DogConfig.HipHeight + Expedition.Ghost.FloatHeight
	humanoid.WalkSpeed = Expedition.Ghost.FloatSpeed
	for _, d in character:GetDescendants() do
		if d:IsA("BasePart") and (d :: BasePart).Transparency < 1 then
			if d:GetAttribute("GhostOrigT") == nil then
				d:SetAttribute("GhostOrigT", (d :: BasePart).Transparency)
			end
			(d :: BasePart).Transparency = Expedition.Ghost.Transparency
		end
	end
end

-- Turns a player into a ghost: they let go of what they carry, and everyone sees the poof. Does nothing if they already are one.
function GhostService.makeGhost(player: Player)
	if GhostService.isGhost(player) then
		return
	end
	CarryService.dropFor(player)
	local character = player.Character
	local humanoid: any = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if humanoid and humanoid.SeatPart then
		humanoid.Sit = false -- a caught dog at the helm lets go of the boat
	end
	player:SetAttribute("Ghost", true)
	Net.Server.fireAll("BecameGhost", player.UserId)
	applyLook(player)
	-- A Revive bought earlier that couldn't be used then is spent now: back on your paws in a moment (the night waits for it).
	if GhostService.canBuyRevive(player) and GhostService.useReviveToken(player) then
		player:SetAttribute("ReviveSoon", true)
		Net.Server.fire(player, "Notify", "Using your saved Revive...", "Good")
		task.delay(LampConfig.SavedReviveDelay, function()
			player:SetAttribute("ReviveSoon", nil)
			if player.Parent == Players then
				GhostService.reviveOne(player)
			end
		end)
	end
end

-- Saved Revives (a paid Revive that had nothing to revive is kept for next time, never wasted). Saved in PlayerData.Pets.
function GhostService.reviveTokens(player: Player): number
	local data: any = DataService.Get(player)
	local pets = if data then data.Pets else nil
	return if pets and type(pets.ReviveTokens) == "number" then pets.ReviveTokens else 0
end

function GhostService.addReviveToken(player: Player): boolean
	local data: any = DataService.Get(player)
	local pets = if data then data.Pets else nil
	if pets == nil then
		return false
	end
	pets.ReviveTokens = GhostService.reviveTokens(player) + 1
	DataService.Replicate(player, "Pets")
	return true
end

function GhostService.useReviveToken(player: Player): boolean
	if player:GetAttribute("InMap") ~= true or Workspace:GetAttribute("RunState") ~= "Running" then
		return false
	end
	local have = GhostService.reviveTokens(player)
	if have <= 0 then
		return false
	end
	local data: any = DataService.Get(player)
	data.Pets.ReviveTokens = have - 1
	DataService.Replicate(player, "Pets")
	return true
end

-- True when a paid Revive can actually be used right now: you are a ghost in a running night and another dog is still in the map
-- (a lone dog is revived for free after a few seconds).
function GhostService.canBuyRevive(player: Player): boolean
	if not GhostService.isGhost(player) or player:GetAttribute("InMap") ~= true or Workspace:GetAttribute("RunState") ~= "Running" then
		return false
	end
	local dogs = 0
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("InMap") == true then
			dogs += 1
		end
	end
	return dogs > 1
end

-- A revived dog that floats right next to the Lamplighter wakes up at the nearest loot spot at least ReviveDistance from him
-- (so it isn't caught again on the spot). Loot spots are on real floors inside the map (Pets/MapPlaces).
local function moveAwayFromHim(character: any)
	local live = Workspace:FindFirstChild("Live")
	local lamp: any = if live then live:FindFirstChild("Lamplighter") else nil
	local root: any = character.PrimaryPart
	local lampRoot: any = if lamp then (lamp.PrimaryPart or lamp:FindFirstChildWhichIsA("BasePart")) else nil
	if root == nil or lampRoot == nil or (root.Position - lampRoot.Position).Magnitude >= LampConfig.ReviveDistance then
		return
	end
	local spawns = MapPlaces.spawns(MapPlaces.runMap())
	local best: any = nil
	local bestD = math.huge
	for _, folderName in { "Creature", "Relic" } do
		local folder = if spawns then spawns:FindFirstChild(folderName) else nil
		if folder then
			for _, child in folder:GetChildren() do
				local p: any = child
				if p:IsA("BasePart") then
					local fromHim = (p.Position - lampRoot.Position).Magnitude
					local fromMe = (p.Position - root.Position).Magnitude
					if fromHim >= LampConfig.ReviveDistance and fromMe < bestD then
						best, bestD = p.Position, fromMe
					end
				end
			end
		end
	end
	if best then
		local spot: Vector3 = best
		character:PivotTo(CFrame.new(spot + Vector3.new(0, 3, 0)) * root.CFrame.Rotation)
	end
end

-- A paid revive: a ghost in a running night becomes a dog again where it floats. Returns false if there was nothing to revive.
function GhostService.reviveOne(player: Player): boolean
	if not GhostService.isGhost(player) or player:GetAttribute("InMap") ~= true or Workspace:GetAttribute("RunState") ~= "Running" then
		return false
	end
	local character = player.Character
	local humanoid: any = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if character == nil or humanoid == nil then
		return false
	end
	player:SetAttribute("Ghost", nil)
	humanoid.HipHeight = DogConfig.HipHeight
	for _, d in character:GetDescendants() do
		local original = d:GetAttribute("GhostOrigT")
		if d:IsA("BasePart") and type(original) == "number" then
			(d :: BasePart).Transparency = original
			d:SetAttribute("GhostOrigT", nil)
		end
	end
	player:SetAttribute("GraceUntil", Workspace:GetServerTimeNow() + LampConfig.ReviveGrace) -- he can't see you for a few seconds
	moveAwayFromHim(character)
	Net.Server.fire(player, "Notify", "Back on your paws!", "Good")
	return true
end

-- True if at least one dog is in the map and every dog in the map is a ghost (dogs still in the lobby do not count).
function GhostService.everyoneIsGhost(): boolean
	local any = false
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("InMap") == true then
			any = true
			if not GhostService.isGhost(player) or player:GetAttribute("ReviveSoon") == true then
				return false -- a dog about to use a saved Revive keeps the night going
			end
		end
	end
	return any
end

-- Brings everyone back as a normal dog: clears the ghost flag. (LobbyService.returnAll then respawns everyone in the lobby.)
function GhostService.reviveAll()
	for _, player in Players:GetPlayers() do
		if GhostService.isGhost(player) then
			player:SetAttribute("Ghost", nil)
		end
	end
end

-- Init: ping requests and ghost respawns. Must not yield.
function GhostService:Init()
	Net.Server.on("RequestPing", Remotes.RequestPing, function(player: Player, position: Vector3)
		if not GhostService.isGhost(player) then
			return
		end
		local now = os.clock()
		if now - (lastPing[player] or -math.huge) < Expedition.Ghost.PingCooldown then
			return
		end
		lastPing[player] = now
		Net.Server.fireAll("PingPlaced", position, player.UserId)
	end)
	local function track(player: Player)
		player.CharacterAdded:Connect(function()
			if GhostService.isGhost(player) then
				task.defer(applyLook, player) -- after DogService has set the dog up
			end
		end)
	end
	Players.PlayerAdded:Connect(track)
	for _, player in Players:GetPlayers() do
		track(player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		lastPing[player] = nil
	end)
end

-- Start: nothing to start.
function GhostService:Start() end

return GhostService
