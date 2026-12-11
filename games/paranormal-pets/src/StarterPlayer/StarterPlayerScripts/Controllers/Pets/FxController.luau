--!strict
-- FxController: small visual helpers that only your screen shows (nothing is sent to the server).
--   * Loot sparkle: every loose creature and relic twinkles so you can spot it in the dark; the Golden Bone also glows gold.
--   (The old "Hop!" arrow over the boat is gone: the Row prompt and the first-night guide paw already show the way.)
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CarryConfig = require(ReplicatedStorage.Shared.Config.Carry)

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
	local golden = id == "GoldenBone"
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

-- Start: decorates loot as it appears. May yield.
function FxController:Start()
	for _, item in CollectionService:GetTagged(CarryConfig.Tag) do
		task.defer(decorate, item)
	end
	CollectionService:GetInstanceAddedSignal(CarryConfig.Tag):Connect(function(item: Instance)
		task.delay(0.3, decorate, item) -- let the model finish arriving (its PrimaryPart)
	end)
end

return FxController
