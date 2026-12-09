--!strict
-- FxController: small visual helpers that only your screen shows (nothing is sent to the server).
--   * Loot sparkle: every loose creature and relic twinkles so you can spot it in the dark; the Golden Bone also glows gold.
--   * "Hop!" arrow: a bouncing arrow over the boat's bow while you are near it on foot, so it is obvious you can jump aboard from the front.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CarryConfig = require(ReplicatedStorage.Shared.Config.Carry)

local FxController = {}

local player = Players.LocalPlayer
local GOLD = Color3.fromRGB(255, 214, 90)
local HOP_SHOW_DISTANCE = 32 -- studs from the bow
local HOP_HIDE_DISTANCE = 7 -- you are already there
local HOP_MAX_BOAT_SPEED = 8
local arrowPart: any? = nil
local arrowGui: any? = nil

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

-- The boat model's bow position (forward = the hull's LookVector), or nil (also nil at the carnival: no boat there).
local function bowAndSpeed(): (Vector3?, number)
	if Workspace:GetAttribute("RunMap") == "Carnival" then
		return nil, 0
	end
	local map = Workspace:FindFirstChild("Map")
	local yard = if map then map:FindFirstChild("Yard") else nil
	local van = if yard then yard:FindFirstChild("Van") else nil
	local hull = if van then van:FindFirstChild("Hull") else nil
	if hull == nil or not hull:IsA("BasePart") then
		return nil, 0
	end
	local h = hull :: BasePart
	local length = math.max(h.Size.X, h.Size.Z)
	return h.Position + h.CFrame.LookVector * (length / 2) + Vector3.new(0, 7, 0), h.AssemblyLinearVelocity.Magnitude
end

local function makeArrow(): ()
	local part = Instance.new("Part")
	part.Name = "HopArrowAnchor"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.one
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(90, 70)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 80
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Text = "Hop!\nv"
	text.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
	text.TextSize = 24
	text.TextColor3 = GOLD
	text.TextStrokeTransparency = 0.2
	text.Parent = gui
	gui.Enabled = false
	gui.Parent = part
	part.Parent = Workspace.CurrentCamera
	arrowPart = part
	arrowGui = gui
end

local function onFrame()
	local part, gui = arrowPart, arrowGui
	if part == nil or gui == nil then
		return
	end
	local character = player.Character
	local root = if character then character.PrimaryPart else nil
	local humanoid: any = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local state = Workspace:GetAttribute("RunState")
	local bow, speed = bowAndSpeed()
	local show = false
	if bow and root and humanoid and humanoid.SeatPart == nil and (state == "Countdown" or state == "Running") and speed < HOP_MAX_BOAT_SPEED then
		local d = (Vector3.new(root.Position.X, 0, root.Position.Z) - Vector3.new(bow.X, 0, bow.Z)).Magnitude
		show = d < HOP_SHOW_DISTANCE and d > HOP_HIDE_DISTANCE
	end
	gui.Enabled = show
	if show and bow then
		part.Position = bow + Vector3.new(0, math.sin(os.clock() * 4) * 0.8, 0)
	end
end

-- Start: decorates loot as it appears and runs the arrow. May yield.
function FxController:Start()
	for _, item in CollectionService:GetTagged(CarryConfig.Tag) do
		task.defer(decorate, item)
	end
	CollectionService:GetInstanceAddedSignal(CarryConfig.Tag):Connect(function(item: Instance)
		task.delay(0.3, decorate, item) -- let the model finish arriving (its PrimaryPart)
	end)
	makeArrow()
	RunService.Heartbeat:Connect(onFrame)
end

return FxController
