--!strict
-- PetFollowService: your equipped pet (Pets.Pet, set in the Doghouse Pets tab) trots behind you as a small copy of the creature.
-- Purely visual: it is anchored, has no collision and cannot be grabbed. The bonus it gives is in ProgressionService.perksOf.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CollectionService = game:GetService("CollectionService")
local CarryConfig = require(ReplicatedStorage.Shared.Config.Carry)
local PetGrow = require(ReplicatedStorage.Shared.Config.PetGrow)
local Rules = require(ReplicatedStorage.Shared.Pets.ProgressionRules)
local DataService = require(script.Parent.Parent.DataService)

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
	-- a grown pet (Config/PetGrow) is bigger, and sparkles from Glowing
	local data: any = DataService.Get(player)
	local grow = if data and data.Pets and data.Pets.Grow then data.Pets.Grow[id] or 0 else 0
	local stage = PetGrow.Stages[math.clamp(math.floor(grow), 0, #PetGrow.Stages)]
	pcall(function()
		copy:ScaleTo(SCALE * (if stage then stage.Scale else 1))
	end)
	local core: any = copy.PrimaryPart or copy:FindFirstChildWhichIsA("BasePart", true)
	if stage and stage.Sparkle and core then
		local sparkle: any = Instance.new("ParticleEmitter")
		sparkle.Name = "GrowSparkle"
		sparkle.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		sparkle.Color = ColorSequence.new(PetGrow.SparkleColor)
		sparkle.LightEmission = 1
		sparkle.Size = NumberSequence.new(0.35, 0)
		sparkle.Lifetime = NumberRange.new(0.6, 1)
		sparkle.Rate = 6
		sparkle.Speed = NumberRange.new(0.5, 1.5)
		sparkle.SpreadAngle = Vector2.new(180, 180)
		sparkle.Parent = core
	end
	-- its name (Config/PetNames, given in the Doghouse) floats over it
	local petName = Rules.petName(if data and data.Pets then data.Pets.Names else nil, id :: string)
	if petName and core then
		local _, size = copy:GetBoundingBox()
		local tag = Instance.new("BillboardGui")
		tag.Name = "NameTag"
		tag.Size = UDim2.fromOffset(150, 26)
		tag.StudsOffsetWorldSpace = Vector3.new(0, size.Y / 2 + 0.9, 0)
		tag.MaxDistance = PetGrow.NameTagDistance
		tag.Adornee = core
		local text = Instance.new("TextLabel")
		text.BackgroundTransparency = 1
		text.Size = UDim2.fromScale(1, 1)
		text.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
		text.TextSize = 18
		text.TextColor3 = Color3.fromRGB(255, 246, 210)
		text.TextStrokeTransparency = 0.2
		text.TextStrokeColor3 = Color3.fromRGB(30, 20, 50)
		text.Text = petName
		text.Parent = tag
		tag.Parent = core
	end
	copy.Parent = Workspace
	followers[player] = copy
end

-- Rebuilds a player's follower (after it grows).
function PetFollowService.refresh(player: Player)
	spawnFor(player)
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
			-- pet art faces +Z (pets_template.lua): point +Z where the dog is going (playtest 2026-12-12: the Moon Seal walked backwards)
			local face = CFrame.lookAt(nextPos, nextPos - look)
			pet:PivotTo(face)
		end
	end)
end

return PetFollowService
