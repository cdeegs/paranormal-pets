--!strict
-- FxController: small visual helpers that only your screen shows (nothing is sent to the server).
--   * Loot sparkle: every loose creature and relic twinkles so you can spot it in the dark; the Golden Bone also glows gold.
--   (The old "Hop!" arrow over the boat is gone: the Row prompt and the first-night guide paw already show the way.)
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CarryConfig = require(ReplicatedStorage.Shared.Config.Carry)
local Fun = require(ReplicatedStorage.Shared.Config.Fun)

local FxController = {}

local GOLD = Color3.fromRGB(255, 214, 90)

-- Puts a sparkle on one loot model (and a gold glow on the Golden Bone). It switches off while the item is in someone's mouth.
local function decorate(item: Instance)
	if not item:IsA("Model") or item:FindFirstChild("LootSparkle", true) then
		return
	end
	local model = item :: Model
	local root = model.PrimaryPart
	if root == nil then
		return
	end
	local id = model:GetAttribute(CarryConfig.ItemIdAttribute)
	local golden = id == "GoldenBone" or model:GetAttribute(Fun.Jackpot.Attribute) == true -- the Golden Bone and the night's jackpot creature
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "LootSparkle"
	emitter.Rate = if golden then 9 else 4
	emitter.Lifetime = NumberRange.new(0.8, 1.4)
	emitter.Speed = NumberRange.new(0.5, 2)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.4, if golden then 0.7 else 0.4), NumberSequenceKeypoint.new(1, 0) })
	emitter.Transparency = NumberSequence.new(0.1, 1)
	emitter.LightEmission = 1
	emitter.Color = ColorSequence.new(if golden then GOLD else Color3.fromRGB(255, 244, 200))
	emitter.Parent = root
	local light: any? = nil
	if golden then
		local l = Instance.new("PointLight")
		l.Name = "LootGlow"
		l.Color = GOLD
		l.Brightness = 1.6
		l.Range = 14
		l.Parent = root
		light = l
	end
	if model:GetAttribute(Fun.Jackpot.Attribute) == true then
		local h = Instance.new("Highlight") -- the jackpot creature looks gold all over
		h.Name = "JackpotGold"
		h.FillColor = GOLD
		h.FillTransparency = 0.55
		h.OutlineColor = GOLD
		h.OutlineTransparency = 0.2
		h.DepthMode = Enum.HighlightDepthMode.Occluded
		h.Parent = model
	end
	local function refresh()
		local loose = model:GetAttribute(CarryConfig.CarriedByAttribute) == nil
		emitter.Enabled = loose
		if light then
			light.Enabled = loose
		end
	end
	model:GetAttributeChangedSignal(CarryConfig.CarriedByAttribute):Connect(refresh)
	refresh()
end

-- The star moment (Config/Fun.StarMoment): the star pet turns gold and a tall golden beam of light rises from it (it follows the pet,
-- also in a dog's mouth), until it is brought home.
local beams: { [Model]: any } = {}
local function starBeam(model: Model)
	if beams[model] then
		return
	end
	local root = model.PrimaryPart
	if root == nil then
		return
	end
	if model:FindFirstChild("JackpotGold") == nil then
		local h = Instance.new("Highlight")
		h.Name = "JackpotGold"
		h.FillColor = GOLD
		h.FillTransparency = 0.55
		h.OutlineColor = GOLD
		h.OutlineTransparency = 0.2
		h.DepthMode = Enum.HighlightDepthMode.Occluded
		h.Parent = model
	end
	local height = Fun.StarMoment.BeamHeight
	local beam: any = Instance.new("Part")
	beam.Name = "StarBeam"
	beam.Size = Vector3.new(1.6, height, 1.6)
	beam.Color = GOLD
	beam.Material = Enum.Material.Neon
	beam.Transparency = 0.55
	beam.Anchored = true
	beam.CanCollide = false
	beam.CanQuery = false
	beam.CanTouch = false
	beam.CastShadow = false
	local sparkles = Instance.new("ParticleEmitter")
	sparkles.Rate = 18
	sparkles.Lifetime = NumberRange.new(1.2, 2)
	sparkles.Speed = NumberRange.new(4, 8)
	sparkles.EmissionDirection = Enum.NormalId.Top
	sparkles.SpreadAngle = Vector2.new(12, 12)
	sparkles.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.6), NumberSequenceKeypoint.new(1, 0) })
	sparkles.Transparency = NumberSequence.new(0.1, 1)
	sparkles.LightEmission = 1
	sparkles.Color = ColorSequence.new(GOLD)
	sparkles.Parent = beam
	beam.Parent = Workspace -- not inside the pet: carrying changes the pet's parts, and the beam must stay anchored
	beams[model] = beam
	local conn: RBXScriptConnection? = nil
	conn = RunService.Heartbeat:Connect(function()
		if model.Parent == nil or root.Parent == nil then -- brought home (or gone at dawn)
			beam:Destroy()
			beams[model] = nil
			if conn then
				conn:Disconnect()
			end
			return
		end
		beam.CFrame = CFrame.new(root.Position + Vector3.new(0, height / 2, 0))
		beam.Transparency = 0.5 + 0.15 * math.sin(os.clock() * 3)
	end)
end

local function findStarPets()
	local live = Workspace:FindFirstChild("Live")
	local items = if live then live:FindFirstChild("Items") else nil
	if items == nil then
		return
	end
	for _, item in items:GetChildren() do
		if item:IsA("Model") and item:GetAttribute(Fun.StarMoment.Attribute) == true then
			starBeam(item)
		end
	end
end

-- Start: decorates loot as it appears. May yield.
function FxController:Start()
	for _, item in CollectionService:GetTagged(CarryConfig.Tag) do
		task.defer(decorate, item)
	end
	CollectionService:GetInstanceAddedSignal(CarryConfig.Tag):Connect(function(item: Instance)
		task.delay(0.3, decorate, item) -- let the model finish arriving (its PrimaryPart)
	end)
	Workspace:GetAttributeChangedSignal("StarPetAt"):Connect(function()
		task.delay(0.2, findStarPets)
	end)
	findStarPets()
end

return FxController
