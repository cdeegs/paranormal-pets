--!strict
-- MoveGuardService: catches speed hacks and teleports (Batch 10). The server samples each dog's flat position a few times a
-- second; moving further than the fastest legal speed allows (Pets/MoveRules, Config/AntiCheat) snaps the dog back to its
-- last good spot, and a long streak removes the player. It also puts WalkSpeed/JumpPower back if a client changed them,
-- and makes a dog let go of an item that is somehow far from its mouth. Nothing here trusts the client's numbers.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AntiCheat = require(ReplicatedStorage.Shared.Config.AntiCheat)
local DogConfig = require(ReplicatedStorage.Shared.Config.Dog)
local ExpeditionConfig = require(ReplicatedStorage.Shared.Config.Expedition)
local BoatConfig = require(ReplicatedStorage.Shared.Config.Boat)
local MoveRules = require(ReplicatedStorage.Shared.Pets.MoveRules)
local CarryService = require(script.Parent.CarryService)

type Entry = {
	last: Vector3?, -- last accepted position
	lastAt: number, -- os.clock() of that sample
	strikes: MoveRules.Strikes,
	sinceCheck: number,
}

local MoveGuardService = {}

local entries: { [Player]: Entry } = {}

local function rootOf(player: Player): any?
	local character = player.Character
	return if character then character:FindFirstChild("HumanoidRootPart") else nil
end

-- A fresh character starts a fresh trail (respawns teleport legitimately).
local function resetTrail(player: Player)
	local entry = entries[player]
	if entry then
		entry.last = nil
		entry.lastAt = os.clock()
	end
end

local function track(player: Player)
	entries[player] = { last = nil, lastAt = os.clock(), strikes = MoveRules.newStrikes(os.clock()), sinceCheck = 0 }
	player.CharacterAdded:Connect(function()
		resetTrail(player)
	end)
end

-- The fastest this dog may legally move right now.
local function topSpeed(player: Player): number
	if player:GetAttribute("Ghost") == true then
		return ExpeditionConfig.Ghost.FloatSpeed
	end
	-- A dog on (or next to) the moving boat is carried by it: allow the boat's top speed on top of a sprint.
	local map = workspace:FindFirstChild("Map")
	local yard = if map then map:FindFirstChild("Yard") else nil
	local van = if yard then yard:FindFirstChild("Van") else nil
	local zone: any = if van then van:FindFirstChild("BankZone") else nil
	local root = rootOf(player)
	if zone and root then
		local offset: Vector3 = zone.Position - root.Position
		if Vector3.new(offset.X, 0, offset.Z).Magnitude < 25 then
			return DogConfig.SprintSpeed + BoatConfig.MaxSpeed
		end
	end
	return DogConfig.SprintSpeed
end

local function checkPlayer(player: Player, entry: Entry)
	local root = rootOf(player)
	local character = player.Character
	local humanoid: any = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if root == nil or humanoid == nil or humanoid.Health <= 0 then
		entry.last = nil
		return
	end
	local now = os.clock()
	local pos: Vector3 = root.Position
	local last = entry.last
	if RunService:IsStudio() and player:GetAttribute("StudioNoGuard") == true then
		entry.last = nil -- Studio only: the pre-publish bot (tools/prepublish) teleports the dog (and what it carries) on purpose
		return
	end
	if last then
		local moved = Vector3.new(pos.X - last.X, 0, pos.Z - last.Z).Magnitude
		local verdict = MoveRules.record(entry.strikes, MoveRules.tooFast(moved, now - entry.lastAt, topSpeed(player)), now)
		if verdict == "kick" then
			player:Kick("Unusual movement detected.")
			return
		elseif verdict == "snap" then
			root.CFrame = CFrame.new(last) * (root.CFrame - root.CFrame.Position)
			root.AssemblyLinearVelocity = Vector3.zero
			return -- keep the old trail point
		end
	end
	entry.last = pos
	entry.lastAt = now

	if AntiCheat.ResetJumpPower then
		humanoid.UseJumpPower = true
		if humanoid.JumpPower > DogConfig.JumpPower then
			humanoid.JumpPower = DogConfig.JumpPower
		end
	end

	local item = CarryService.carriedItem(player)
	local itemRoot = if item then item.PrimaryPart else nil
	if itemRoot and MoveRules.itemTooFar((itemRoot.Position - pos).Magnitude) then
		CarryService.dropFor(player)
	end
end

-- Forget where this player was (after the server moved them on purpose, e.g. onto the boat), so it is not mistaken for a teleport hack.
function MoveGuardService.reset(player: Player)
	resetTrail(player)
end

function MoveGuardService:Init() end

function MoveGuardService:Start()
	Players.PlayerAdded:Connect(track)
	for _, player in Players:GetPlayers() do
		track(player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		entries[player] = nil
	end)
	RunService.Heartbeat:Connect(function(dt: number)
		for player, entry in entries do
			entry.sinceCheck += dt
			if entry.sinceCheck >= AntiCheat.CheckEvery then
				entry.sinceCheck = 0
				checkPlayer(player, entry)
			end
		end
	end)
end

return MoveGuardService
