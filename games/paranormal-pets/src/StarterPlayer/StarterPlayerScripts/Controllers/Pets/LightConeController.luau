--!strict
-- LightConeController: "Stay out of his light." Draws the Lamplighter's vision as a beam of lantern light that reaches out from his
-- lamp onto the floor, cut off by walls (Config/Lamplighter.Cone). It is the same size as his real vision (Vision.Range and
-- Vision.HalfAngle around where he faces), so if the light is on you, he can see you.
--   * A fan of rays from his eye, each stopped by the first solid wall. The ends make a pool of light on his floor (flat glowing
--     triangles) and a see-through beam from the lamp down to that pool, so it looks like a real cone of light.
--   * A SpotLight lights the floor and walls in front of him, and little dust motes drift in the beam.
--   * Warm yellow while he walks; red-orange when he has spotted someone (LamplighterState = Chase); faint during the calm start of a
--     night (LamplighterSafeUntil), when he can't see anyone yet.
-- Client only: the parts live in a local folder, nothing is sent to the server.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.Lamplighter)

local LightConeController = {}

local Cone = Config.Cone
local THICK = 0.05

local folder: Folder? = nil
local floorWedges: { WedgePart } = {}
local beamWedges: { WedgePart } = {}
local lamp: Part? = nil -- an invisible part that carries the SpotLight and the motes
local spot: SpotLight? = nil
local motes: ParticleEmitter? = nil
local shown = 0 -- 0..1, fades the cone in and out
local tint = Cone.Color
local lastDraw = 0

-- Makes one glowing wedge for the cone.
local function newWedge(parent: Instance): WedgePart
	local w = Instance.new("WedgePart")
	w.Anchored = true
	w.CanCollide = false
	w.CanQuery = false
	w.CanTouch = false
	w.CastShadow = false
	w.Material = Enum.Material.Neon
	w.Color = Cone.Color
	w.Transparency = 1
	w.Size = Vector3.new(THICK, 0.1, 0.1)
	w.Parent = parent
	return w
end

-- Builds the parts once: two wedges per triangle, for the floor pool and for the beam.
local function build()
	local f = Instance.new("Folder")
	f.Name = "LamplighterLight"
	local segments = Cone.Rays - 1
	for _ = 1, segments * 2 + 2 do -- floor: one triangle per segment (+ spare)
		table.insert(floorWedges, newWedge(f))
	end
	for _ = 1, (segments + 2) * 2 do -- beam: the top of the cone plus its two sides
		table.insert(beamWedges, newWedge(f))
	end
	local p = Instance.new("Part")
	p.Name = "LampLight"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.new(0.2, 0.2, 0.2)
	p.Parent = f
	local s = Instance.new("SpotLight")
	s.Face = Enum.NormalId.Front
	s.Angle = Config.Vision.HalfAngle * 2
	s.Range = Config.Vision.Range * 0.9
	s.Brightness = 0
	s.Shadows = true
	s.Color = Cone.Color
	s.Parent = p
	local m = Instance.new("ParticleEmitter")
	m.EmissionDirection = Enum.NormalId.Front
	m.Rate = 10
	m.Lifetime = NumberRange.new(2.5, 3.5)
	m.Speed = NumberRange.new(4, 8)
	m.SpreadAngle = Vector2.new(Config.Vision.HalfAngle * 0.8, 12)
	m.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.12), NumberSequenceKeypoint.new(1, 0.25) })
	m.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.4), NumberSequenceKeypoint.new(1, 1) })
	m.LightEmission = 1
	m.Color = ColorSequence.new(Cone.Color)
	m.Enabled = false
	m.Parent = p
	f.Parent = Workspace
	folder, lamp, spot, motes = f, p, s, m
end

-- Draws triangle a-b-c with two wedges (the usual right-angle split). Hides them if the triangle is too thin.
local function triangle(a: Vector3, b: Vector3, c: Vector3, w1: WedgePart, w2: WedgePart, transparency: number, color: Color3)
	local ab, ac, bc = b - a, c - a, c - b
	local abd, acd, bcd = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
	if abd > acd and abd > bcd then
		c, a = a, c
	elseif acd > bcd and acd > abd then
		a, b = b, a
	end
	ab, ac, bc = b - a, c - a, c - b
	local cross = ac:Cross(ab)
	if cross.Magnitude < 1e-3 or bc.Magnitude < 1e-3 then
		w1.Transparency, w2.Transparency = 1, 1
		return
	end
	local right = cross.Unit
	local up = bc:Cross(right).Unit
	local back = bc.Unit
	local height = math.abs(ab:Dot(up))
	w1.Size = Vector3.new(THICK, height, math.abs(ab:Dot(back)))
	w1.CFrame = CFrame.fromMatrix((a + b) / 2, right, up, back)
	w2.Size = Vector3.new(THICK, height, math.abs(ac:Dot(back)))
	w2.CFrame = CFrame.fromMatrix((a + c) / 2, -right, up, -back)
	w1.Transparency, w2.Transparency = transparency, transparency
	w1.Color, w2.Color = color, color
end

local function hideAll()
	for _, w in floorWedges do
		w.Transparency = 1
	end
	for _, w in beamWedges do
		w.Transparency = 1
	end
	if spot then
		spot.Brightness = 0
	end
	if motes then
		motes.Enabled = false
	end
end

-- Returns his live model, root and lantern, or nil when he is not out.
local function findHim(): (Model?, BasePart?, BasePart?)
	local live = Workspace:FindFirstChild("Live")
	local model = if live then live:FindFirstChild("Lamplighter") else nil
	if model == nil or not model:IsA("Model") then
		return nil, nil, nil
	end
	local root = model:FindFirstChild("HumanoidRootPart")
	local lantern = model:FindFirstChild("Art_Lantern", true) or model:FindFirstChild("Lantern", true)
	return model, if root and root:IsA("BasePart") then root else nil, if lantern and lantern:IsA("BasePart") then lantern else nil
end

local function draw(dt: number)
	local model, root, lantern = findHim()
	local now = Workspace:GetServerTimeNow()
	local sleepy = now < ((Workspace:GetAttribute("LamplighterSafeUntil") :: number?) or 0)
	local chasing = Workspace:GetAttribute("LamplighterState") == "Chase"
	if model and model:GetAttribute("Monster") == "Gardener" then
		model = nil -- the Gardener does not look for you: she follows the lantern. No cone.
	end
	if Workspace:GetAttribute("RingPhase") ~= nil and not chasing then
		model = nil -- the Ringmaster watches for movement when the music stops, not with a light: no cone unless he chases
	end
	shown = math.clamp(shown + (if model and root then dt * 2 else -dt * 4), 0, 1)
	if model == nil or root == nil or shown <= 0 then
		hideAll()
		return
	end
	local goal = if chasing then Cone.ChaseColor else Cone.Color
	tint = tint:Lerp(goal, math.min(1, dt * 6))
	local facing = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	if facing.Magnitude < 0.01 then
		hideAll()
		return
	end
	facing = facing.Unit
	local eye = root.Position + Vector3.new(0, 2, 0) -- the same eye LamplighterService looks from
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	local ignore: { Instance } = { model, folder :: any }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	local live = Workspace:FindFirstChild("Live")
	local items = if live then live:FindFirstChild("Items") else nil
	if items then
		table.insert(ignore, items)
	end
	params.FilterDescendantsInstances = ignore
	-- his floor: straight down from his middle
	local down = Workspace:Raycast(root.Position, Vector3.new(0, -14, 0), params)
	local floorY = (if down then down.Position.Y else root.Position.Y - 4) + 0.12
	local apex = if lantern then lantern.Position else eye
	local base = Vector3.new(apex.X, floorY, apex.Z)
	local points: { Vector3 } = {}
	local rays = Cone.Rays
	local half = math.rad(Config.Vision.HalfAngle)
	for i = 1, rays do
		local angle = -half + (2 * half) * (i - 1) / (rays - 1)
		local dir = (CFrame.fromAxisAngle(Vector3.yAxis, angle) * facing)
		local hit = Workspace:Raycast(eye, dir * Config.Vision.Range, params)
		local reach = if hit then (hit.Position - eye).Magnitude else Config.Vision.Range
		local p = eye + dir * reach
		table.insert(points, Vector3.new(p.X, floorY, p.Z))
	end
	-- fade: faint while he is still "asleep", a soft pulse so it feels alive
	local pulse = 0.02 * math.sin(os.clock() * 3)
	local function fade(t: number): number
		local target = if sleepy then math.max(t, Cone.SleepyTransparency) else t + pulse
		return 1 - (1 - target) * shown
	end
	local floorT, beamT = fade(Cone.FloorTransparency), fade(Cone.BeamTransparency)
	local fw, bw = 1, 1
	for i = 1, rays - 1 do
		triangle(base, points[i], points[i + 1], floorWedges[fw], floorWedges[fw + 1], floorT, tint)
		fw += 2
		triangle(apex, points[i], points[i + 1], beamWedges[bw], beamWedges[bw + 1], beamT, tint)
		bw += 2
	end
	-- the two sides of the beam
	triangle(apex, base, points[1], beamWedges[bw], beamWedges[bw + 1], beamT, tint)
	bw += 2
	triangle(apex, base, points[rays], beamWedges[bw], beamWedges[bw + 1], beamT, tint)
	bw += 2
	for j = fw, #floorWedges do
		floorWedges[j].Transparency = 1
	end
	for j = bw, #beamWedges do
		beamWedges[j].Transparency = 1
	end
	local l, s, m = lamp, spot, motes
	if l and s and m then
		l.CFrame = CFrame.lookAt(apex, apex + facing * 10 + Vector3.new(0, -3, 0))
		s.Color = tint
		s.Brightness = (if sleepy then Cone.SpotBrightness * 0.3 else Cone.SpotBrightness) * shown
		m.Color = ColorSequence.new(tint)
		m.Enabled = not sleepy
	end
end

function LightConeController:Init() end

function LightConeController:Start()
	build()
	RunService.RenderStepped:Connect(function(_dt: number)
		local now = os.clock()
		if now - lastDraw < 1 / Cone.UpdateHz then
			return
		end
		local step = now - lastDraw
		lastDraw = now
		draw(math.min(step, 0.2))
	end)
end

return LightConeController
