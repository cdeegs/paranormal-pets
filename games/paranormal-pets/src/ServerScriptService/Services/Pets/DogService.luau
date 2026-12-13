--!strict
-- DogService: the server owns the dog's stamina, sprint speed and bark cooldown (Batch 1).
-- The client only ASKS: RequestSprint(wantsSprint) and RequestBark(). Each frame the server runs the same stamina
-- math as the player's own screen (Shared/Pets/Stamina), sets WalkSpeed, and sends its stamina number 10 times a
-- second so the client can correct itself if it drifted (client prediction, server correction).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local DogConfig = require(ReplicatedStorage.Shared.Config.Dog)
local ExpeditionConfig = require(ReplicatedStorage.Shared.Config.Expedition)
local CarryConfig = require(ReplicatedStorage.Shared.Config.Carry)
local Stamina = require(ReplicatedStorage.Shared.Pets.Stamina)
local ProgressionRules = require(ReplicatedStorage.Shared.Pets.ProgressionRules)
local ProgressionService = require(script.Parent.ProgressionService)
local CarryRules = require(ReplicatedStorage.Shared.Pets.CarryRules)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local NoiseService = require(script.Parent.NoiseService)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)

type Entry = {
	state: Stamina.State,
	wantsSprint: boolean,
	lastBark: number, -- os.clock() of the last accepted bark
	sinceSend: number, -- seconds since the last StaminaSync
}

local DogService = {}

local entries: { [Player]: Entry } = {}

-- Returns this player's Humanoid, or nil while they have no character.
local function humanoidOf(player: Player): any?
	local character = player.Character
	if character == nil then
		return nil
	end
	return character:FindFirstChildOfClass("Humanoid")
end

-- Sets the starting numbers on a fresh character (speed, jump, hip height).
local function setupCharacter(player: Player)
	local humanoid = humanoidOf(player)
	if humanoid == nil then
		return
	end
	humanoid.UseJumpPower = true
	humanoid.WalkSpeed = DogConfig.WalkSpeed
	humanoid.JumpPower = DogConfig.JumpPower
	humanoid.HipHeight = DogConfig.HipHeight
	local entry = entries[player]
	if entry then
		entry.state = Stamina.new(DogConfig.Stamina) -- a respawned dog starts fresh
		entry.wantsSprint = false
	end
end

-- Starts tracking a player: stamina state, and a fresh setup whenever their character spawns.
local function track(player: Player)
	entries[player] = {
		state = Stamina.new(DogConfig.Stamina),
		wantsSprint = false,
		lastBark = -math.huge,
		sinceSend = 0,
	}
	player.CharacterAdded:Connect(function()
		task.defer(setupCharacter, player)
	end)
	if player.Character then
		task.defer(setupCharacter, player)
	end
end

-- True when the dog's mouth holds something (Batch 2 sets the attribute). A full mouth can't bark.
local function mouthFull(player: Player): boolean
	return player:GetAttribute(CarryConfig.MouthAttribute) ~= nil
end

-- Runs one frame for one player: stamina math, WalkSpeed, and the 10-per-second sync to their screen.
local function stepPlayer(player: Player, entry: Entry, dt: number)
	local humanoid = humanoidOf(player)
	if humanoid == nil or humanoid.Health <= 0 then
		return
	end
	local moving = humanoid.MoveDirection.Magnitude > 0.1
	Stamina.step(entry.state, DogConfig.Stamina, entry.wantsSprint, moving, dt)
	-- Carrying something heavy slows you down (Config/Carry.Weights; CarryService sets the weight attribute).
	local carrySpeed = CarryRules.multipliers(player:GetAttribute(CarryConfig.WeightAttribute) :: string?)
	local perks = ProgressionService.perksOf(player) -- Doghouse perks: Strong Jaw lessens the slowdown, Fast Paws adds speed
	carrySpeed = ProgressionRules.jaw(perks, carrySpeed)
	humanoid.WalkSpeed = Stamina.speed(entry.state, DogConfig.WalkSpeed, DogConfig.SprintSpeed) * carrySpeed * ProgressionRules.speed(perks)
	-- a map rule can slow a dog (Config/MapRules: wading through the high tide). TideService sets the Player attribute SpeedMult.
	local mapSlow = player:GetAttribute("SpeedMult")
	if type(mapSlow) == "number" and mapSlow > 0 and mapSlow < 1 then
		humanoid.WalkSpeed *= mapSlow
	end
	if player:GetAttribute("Ghost") == true then
		humanoid.WalkSpeed = ExpeditionConfig.Ghost.FloatSpeed -- ghosts float at their own speed (GhostService)
	end

	entry.sinceSend += dt
	if entry.sinceSend >= DogConfig.Stamina.SendEvery then
		entry.sinceSend = 0
		Net.Server.fire(player, "StaminaSync", entry.state.value, entry.state.sprinting)
	end
end

-- Init: connects the remotes. Must not yield.
-- True while this dog is sprinting (PetTraitService: a sleepy greenhouse pet wakes if you sprint the whole way).
function DogService.isSprinting(player: Player): boolean
	local entry = entries[player]
	local humanoid = humanoidOf(player)
	return entry ~= nil and entry.state.sprinting and humanoid ~= nil and humanoid.MoveDirection.Magnitude > 0.1
end

function DogService:Init()
	Net.Server.on("RequestSprint", Remotes.RequestSprint, function(player: Player, wants: boolean)
		local entry = entries[player]
		if entry then
			entry.wantsSprint = wants
		end
	end)

	Net.Server.on("RequestBark", Remotes.RequestBark, function(player: Player)
		local entry = entries[player]
		if entry == nil or mouthFull(player) or player:GetAttribute("Ghost") == true then
			return -- a full mouth can't bark
		end
		local now = os.clock()
		if now - entry.lastBark < DogConfig.Bark.Cooldown then
			return -- too soon: ignored, not punished (a laggy double tap looks the same)
		end
		entry.lastBark = now
		Net.Server.fireAll("BarkPlayed", player.UserId)
		local root: any = if player.Character then player.Character:FindFirstChild("HumanoidRootPart") else nil
		if root then
			NoiseService.Emit(root.Position, DogConfig.Bark.Loudness * (if ProgressionService.roleOf(player) == "Decoy" then 2 else 1), "Bark") -- the Lamplighter hears this (Batch 5)
		end
	end)
end

-- Start: tracks everyone who is here or arrives later, and runs the per-frame loop.
function DogService:Start()
	Players.PlayerAdded:Connect(track)
	for _, player in Players:GetPlayers() do
		track(player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		entries[player] = nil
	end)
	RunService.Heartbeat:Connect(function(dt: number)
		for player, entry in entries do
			stepPlayer(player, entry, dt)
		end
	end)
end

return DogService
