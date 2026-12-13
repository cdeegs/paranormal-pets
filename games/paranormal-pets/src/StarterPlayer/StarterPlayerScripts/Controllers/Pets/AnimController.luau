--!strict
-- AnimController: code-driven animation, your screen only (every client animates every dog, creature and the Lamplighter itself).
-- It sets Motor6D.Transform, so nothing is sent and the physics and the server are never touched. A model that lacks the joints simply
-- stays still (no errors), so the art can be rigged one model at a time.
--   * Dogs: legs swing with speed (diagonal pairs), the tail wags (faster when running), the head bobs, the jaw dips when you grab.
--   * Creatures (joints named after each Art_ part, Part0 = Root): they bob and wiggle, hop for the Moth Bunny, and struggle when carried.
--   * Lamplighter (joints named after Art_ArmR, Art_ArmL, Art_LegR, Art_LegL, Art_Head, Art_Torso): a walk swing; when he spots a dog the lantern arm
--     goes up and the head tips back; while searching he sweeps the lantern side to side.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local AnimConfig = require(ReplicatedStorage.Shared.Config.Anim)
local Creatures = require(ReplicatedStorage.Shared.Config.Creatures)
local CarryConfig = require(ReplicatedStorage.Shared.Config.Carry)

local AnimController = {}

type Motors = { [string]: any }
local cache: { [Instance]: Motors } = {}
local phases: { [Instance]: number } = {}
local jawKick: { [Instance]: number } = {} -- os.clock() when a dog last grabbed
local raisedAt = -math.huge

local function blendAlpha(dt: number, rate: number): number
	return 1 - math.exp(-dt * rate)
end

-- Sets a joint's pose, easing toward it.
local function pose(motor: any?, target: CFrame, alpha: number)
	if motor then
		motor.Transform = motor.Transform:Lerp(target, alpha)
	end
end

-- Finds a model's Motor6Ds, keyed by joint name AND by the child part's name. Cached; re-found if it has none.
local function motorsOf(model: Instance): Motors
	local found = cache[model]
	if found and next(found) ~= nil then
		return found
	end
	local m: Motors = {}
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") then
			local motor: any = d
			m[motor.Name] = motor
			if motor.Part1 then
				m[motor.Part1.Name] = motor
			end
		end
	end
	cache[model] = m
	return m
end

-- A pet's legs (LegA_n / LegB_n parts, see Config/Anim.Legs): each with its joint, which way it swings (+1 / -1) and half its height
-- (legs pivot at the top). Cached per model; empty for pets without legs.
type Leg = { motor: any, sign: number, half: number, front: boolean }
local legCache: { [Instance]: { Leg } } = setmetatable({}, { __mode = "k" }) :: any
local function legsOf(model: Instance): { Leg }
	local found = legCache[model]
	if found then
		return found
	end
	local list: { Leg } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") then
			local motor: any = d
			local part = motor.Part1
			local group = part and part.Name:match("^Art_Leg([AB])_")
			if group then
				table.insert(list, { motor = motor, sign = if group == "A" then 1 else -1, half = part.Size.Y / 2, front = motor.C0.Position.Z < 0 })
			end
		end
	end
	legCache[model] = list
	return list
end

-- A leg turned about its top, in the leg part's own space (a plus angle swings the foot forward, to -Z). `angle` is the gait swing
-- (the two leg groups go opposite ways); `leap` > 0 reaches the front legs forward and the back legs back, as in a jump.
local function legTurn(leg: Leg, angle: number, leap: number?): CFrame
	local a = angle * leg.sign + (leap or 0) * (if leg.front then 1 else -1)
	return CFrame.new(0, leg.half, 0) * CFrame.Angles(a, 0, 0) * CFrame.new(0, -leg.half, 0)
end

local function flatSpeed(root: BasePart): number
	local v = root.AssemblyLinearVelocity
	return Vector3.new(v.X, 0, v.Z).Magnitude
end

-- A dog on its feet.
local function animateDog(character: Model, dt: number)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root == nil then
		return
	end
	-- Roblox's default R15 animator (the Animate script and the Humanoid's Animator) rewrites every Motor6D each frame; remove them on this screen.
	local humanoid: any = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		local animator = humanoid:FindFirstChildOfClass("Animator")
		if animator then
			animator:Destroy()
		end
	end
	local defaultAnimate = character:FindFirstChild("Animate")
	if defaultAnimate then
		defaultAnimate:Destroy()
	end
	-- a worn pet skin hops along: bob with each step, waddle side to side, lean in when running, tip up and down in a jump
	local skin = character:FindFirstChild("FormSkin")
	local joint: any = skin and skin:FindFirstChild("FormJoint", true)
	if joint then
		local s = AnimConfig.Skin
		local a = blendAlpha(dt, s.Blend)
		local sp = flatSpeed(root)
		local ph = (phases[joint] or 0) + sp * dt * s.StrideRate
		phases[joint] = ph
		local k = math.clamp(sp / s.RunSpeed, 0, 1)
		local bob = math.abs(math.sin(ph)) * (s.WalkBob + (s.RunBob - s.WalkBob) * k) * math.min(1, sp / 4)
		local roll = math.sin(ph) * s.Waddle * math.min(1, sp / 4)
		local pitch = -s.Lean * k
		local air = humanoid and humanoid.FloorMaterial == Enum.Material.Air
		if air then
			local vy = root.AssemblyLinearVelocity.Y
			pitch = math.clamp(-vy / 40, -1, 1) * s.JumpTilt
			bob = 0
			roll = 0
		elseif sp < 1 then
			bob = (math.sin(os.clock() * s.BreathSpeed) * 0.5 + 0.5) * s.Breath
		end
		-- the skin is turned round (it faces the dog's -Z), so a forward lean is a positive pitch on its joint
		pose(joint, CFrame.new(0, bob, 0) * CFrame.Angles(-pitch, 0, roll), a)
		-- and its legs walk, run and spread out in a jump
		local L = AnimConfig.Legs
		local legAngle, leap = 0, 0
		if air then
			leap = L.JumpSpread
		elseif sp < 1 then
			legAngle = math.sin(os.clock() * L.IdleRate) * L.Idle
		else
			legAngle = math.sin(ph * 2) * L.Swing * math.clamp(sp / L.FullSpeed, 0.35, 1)
		end
		for _, leg in legsOf(skin) do
			pose(leg.motor, legTurn(leg, legAngle, leap), a)
		end
	end
	local m = motorsOf(character)
	if m.Leg_FL == nil then
		return
	end
	local cfg = AnimConfig.Dog
	local alpha = blendAlpha(dt, cfg.Blend)
	local speed = flatSpeed(root)
	local phase = (phases[character] or 0) + speed * dt * cfg.StrideRate
	phases[character] = phase
	local strength = math.clamp(speed / cfg.RunSpeedForFull, 0, 1)
	local swing = math.sin(phase * 2) * cfg.LegSwing * strength
	pose(m.Leg_FL, CFrame.Angles(swing, 0, 0), alpha)
	pose(m.Leg_BR, CFrame.Angles(swing, 0, 0), alpha)
	pose(m.Leg_FR, CFrame.Angles(-swing, 0, 0), alpha)
	pose(m.Leg_BL, CFrame.Angles(-swing, 0, 0), alpha)
	local t = os.clock()
	local wagAmp = cfg.TailIdleWag + (cfg.TailRunWag - cfg.TailIdleWag) * strength
	local wagSpeed = cfg.TailIdleSpeed + (cfg.TailRunSpeed - cfg.TailIdleSpeed) * strength
	pose(m.Tail, CFrame.Angles(0, math.sin(t * wagSpeed) * wagAmp, 0), alpha)
	pose(m.Neck, CFrame.Angles(math.abs(math.sin(phase * 2)) * cfg.HeadBob * strength, 0, 0), alpha)
	local kick = jawKick[character]
	local open = 0
	if kick and t - kick < cfg.JawSeconds then
		open = cfg.JawOpen * math.sin(math.pi * (t - kick) / cfg.JawSeconds)
	end
	pose(m.Jaw, CFrame.Angles(open, 0, 0), 1)
end

-- A loose or carried creature.
local function animateCreature(model: Model, dt: number)
	local m = motorsOf(model)
	if next(m) == nil then
		return
	end
	local id = model:GetAttribute(CarryConfig.ItemIdAttribute)
	local creature = if type(id) == "string" then Creatures.ById[id] else nil
	local cfg = AnimConfig.CreatureDefault -- a variant moves like its normal pet (Config/Creatures.BaseId)
	if creature then
		cfg = AnimConfig.Creature[creature.Id] or (if creature.BaseId then AnimConfig.Creature[creature.BaseId] else nil) or cfg
	end
	local carried = model:GetAttribute(CarryConfig.CarriedByAttribute) ~= nil
	local thrown = model:GetAttribute("Thrown") == true
	local scale = if carried then cfg.StruggleScale else 1
	local t = os.clock() + (model:GetAttribute("AnimSeed") or (#model.Name * 0.37))
	local bob = math.sin(t * cfg.BobSpeed * scale) * cfg.BobHeight
	local hop = 0
	if cfg.Hop > 0 and not carried then
		hop = math.max(0, math.sin(t * cfg.BobSpeed * 0.8)) ^ 3 * cfg.Hop
	end
	local roll = math.sin(t * cfg.RollSpeed * scale) * cfg.Roll * scale
	local spin = if thrown then (t * 8) % (math.pi * 2) else 0
	local target = CFrame.new(0, bob + hop, 0) * CFrame.Angles(0, spin, roll)
	local alpha = blendAlpha(dt, 12)
	-- legs: kick when carried, spread when thrown, walk when it moves, a little shuffle when it stands
	local L = AnimConfig.Legs
	local legs = legsOf(model)
	local legAngle, leap = 0, 0
	if #legs > 0 then
		local root = model.PrimaryPart
		local sp = if root then flatSpeed(root) else 0
		if thrown then
			leap = L.JumpSpread
		elseif carried then
			legAngle = math.sin(t * L.KickRate) * L.Kick
		elseif sp > 0.5 then
			local ph = (phases[model] or 0) + sp * dt * L.StrideRate
			phases[model] = ph
			legAngle = math.sin(ph) * L.Swing * math.clamp(sp / L.FullSpeed, 0.35, 1)
		else
			legAngle = math.sin(t * L.IdleRate) * L.Idle
		end
	end
	local legOf: { [any]: Leg } = {}
	for _, leg in legs do
		legOf[leg.motor] = leg
	end
	local seen: { [any]: boolean } = {}
	for _, motor in m do
		if not seen[motor] and motor.Part0 and motor.Part0.Name == "Root" then
			seen[motor] = true
			-- the whole pet bobs and rolls round its middle (not each part round its own), so the legs stay on
			local c0: CFrame = motor.C0
			local goal = c0:Inverse() * target * c0
			local leg = legOf[motor]
			if leg then
				goal *= legTurn(leg, legAngle, leap)
			end
			motor.Transform = motor.Transform:Lerp(goal, alpha)
		end
	end
end

-- The Lamplighter: walk swing, lantern raise when he spots you.
local function animateLamplighter(model: Model, dt: number)
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	local m = motorsOf(model)
	if root == nil or m.Art_ArmR == nil then
		return
	end
	local cfg = AnimConfig.Lamplighter
	local alpha = blendAlpha(dt, cfg.Blend)
	local state = Workspace:GetAttribute("LamplighterState")
	local speed = flatSpeed(root)
	local phase = (phases[model] or 0) + speed * dt * cfg.WalkRate
	phases[model] = phase
	local strength = math.clamp(speed / 12, 0, 1)
	local swing = math.sin(phase * 2) * cfg.WalkSwing * strength
	pose(m.Art_LegR, CFrame.Angles(swing, 0, 0), alpha)
	pose(m.Art_LegL, CFrame.Angles(-swing, 0, 0), alpha)
	pose(m.Art_ArmL, CFrame.Angles(swing * 0.8, 0, 0), alpha)
	local armRaise = 0.25 + math.sin(phase * 2) * 0.08 * strength -- the lantern hangs forward a little and sways
	local sweep = 0
	local headBack = 0
	local lean = 0
	if state == "Chase" or state == "Catch" then
		local since = os.clock() - raisedAt
		local up = math.clamp(since / cfg.RaiseSeconds, 0, 1)
		armRaise = armRaise + (cfg.LanternRaise - armRaise) * up
		headBack = -0.25 * up
		lean = -0.12 * up
	elseif state == "Search" then
		armRaise = cfg.LanternRaise * 0.65
		sweep = math.sin(os.clock() * 2.2) * cfg.SearchSweep
	elseif state == "Investigate" then
		armRaise = 1.0
	end
	pose(m.Art_ArmR, CFrame.Angles(armRaise, 0, sweep), alpha)
	-- The lantern hangs from the hand and stays upright however far the arm swings.
	local upright = CFrame.Angles(-armRaise, 0, -sweep)
	pose(m.Art_Lantern, upright, alpha)
	pose(m.Art_Glow_ffc850, upright, alpha)
	pose(m.Art_Head, CFrame.Angles(headBack, sweep * 0.8, 0), alpha)
	pose(m.Art_Torso, CFrame.Angles(lean, 0, 0), alpha)
end

local function lamplighterModel(): Model?
	local live = Workspace:FindFirstChild("Live")
	local l: any = if live then live:FindFirstChild("Lamplighter") else nil
	return if l and l:IsA("Model") then (l :: Model) else nil
end

-- Only creatures (not relics) animate: keeps the loop cheap.
local function isCreature(model: Model): boolean
	local id = model:GetAttribute(CarryConfig.ItemIdAttribute)
	return type(id) == "string" and Creatures.ById[id] ~= nil
end

local lastLampState = ""

local function onFrame(dt: number)
	for _, p in Players:GetPlayers() do
		local character = p.Character
		if character then
			animateDog(character, dt)
		end
	end
	local camera = Workspace.CurrentCamera
	local origin = if camera then camera.CFrame.Position else Vector3.zero
	for _, item in CollectionService:GetTagged(CarryConfig.Tag) do
		local model = item :: Model
		local root = model.PrimaryPart
		if root and isCreature(model) and (root.Position - origin).Magnitude < AnimConfig.CreatureRange then
			animateCreature(model, dt)
		end
	end
	local lamp = lamplighterModel()
	if lamp then
		local state = Workspace:GetAttribute("LamplighterState")
		if state == "Chase" and lastLampState ~= "Chase" then
			raisedAt = os.clock()
		end
		lastLampState = if type(state) == "string" then state else ""
		animateLamplighter(lamp, dt)
	end
end

-- Start: watches grabs (the jaw dips) and runs the animation loop.
function AnimController:Start()
	local function watch(p: Player)
		p:GetAttributeChangedSignal(CarryConfig.MouthAttribute):Connect(function()
			if p:GetAttribute(CarryConfig.MouthAttribute) ~= nil and p.Character then
				jawKick[p.Character] = os.clock()
			end
		end)
	end
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	Players.PlayerAdded:Connect(watch)
	RunService.RenderStepped:Connect(onFrame)
end

return AnimController
