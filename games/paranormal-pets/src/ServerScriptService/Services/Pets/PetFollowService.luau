--!strict
-- PetFollowService: your equipped pet (Pets.Pet, set in the Doghouse Pets tab) trots behind you as a small copy of the creature.
-- Purely visual: it is anchored, has no collision and cannot be grabbed. The bonus it gives is in ProgressionService.perksOf.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CollectionService = game:GetService("CollectionService")
local CarryConfig = require(ReplicatedStorage.Shared.Config.Carry)

local PetFollowService = {}

local followers: { [Player]: any } = {}
local SCALE = 0.55

local function clear(player: Player)
	local f = followers[player]
	if f then
		f:Destroy()
		followers[player] = nil
	end
end

local function spawnFor(player: Player)
	clear(player)
	local id = player:GetAttribute("PetId")
	local models = ReplicatedStorage:FindFirstChild("Models")
	local folder = if models then models:FindFirstChild("Creatures") else nil
	local template = if type(id) == "string" and folder then folder:FindFirstChild(id) else nil
	if template == nil or not template:IsA("Model") then
		return
	end
	local copy: any = template:Clone()
	CollectionService:RemoveTag(copy, CarryConfig.Tag)
	for _, d in copy:GetDescendants() do
		CollectionService:RemoveTag(d, CarryConfig.Tag)
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
		end
	end
	copy.Name = `Pet_{player.UserId}`
	pcall(function()
		copy:ScaleTo(SCALE)
	end)
	copy.Parent = Workspace
	followers[player] = copy
end

-- Init: nothing to set up. Must not yield.
function PetFollowService:Init() end

-- Start: rebuilds the follower when the equipped pet changes, and moves every follower each frame.
function PetFollowService:Start()
	local function watch(player: Player)
		player:GetAttributeChangedSignal("PetId"):Connect(function()
			spawnFor(player)
		end)
		player.CharacterAdded:Connect(function()
			task.defer(spawnFor, player)
		end)
		spawnFor(player)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(clear)
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	RunService.Heartbeat:Connect(function(dt: number)
		for player, pet in followers do
			local character = player.Character
			local root: any = if character then character:FindFirstChild("HumanoidRootPart") else nil
			if root == nil or pet.Parent == nil then
				continue
			end
			local look: Vector3 = root.CFrame.LookVector
			local right: Vector3 = root.CFrame.RightVector
			local base: Vector3 = root.Position
			local goal = base - look * 4.5 + right * 2.5 + Vector3.new(0, -0.5, 0)
			local current: CFrame = pet:GetPivot()
			local from: Vector3 = current.Position
			local alpha = math.clamp(dt * 6, 0, 1)
			local nextPos = from:Lerp(goal, alpha)
			local face = CFrame.lookAt(nextPos, nextPos + look)
			pet:PivotTo(face)
		end
	end)
end

return PetFollowService
