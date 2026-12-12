--!strict
-- SeaEelController: draws the ghost eel (Config/SeaEel) from the marker parts SeaEelService puts in Workspace.Live.SeaEel.
--   * Warning: a glowing ring on the water under the dog it picked, pulsing faster, with bubbles: "move!" (3 s, the fair warning).
--   * Leap: a see-through teal eel (a chain of glowing beads with two friendly eyes) arcs out of the ring and dives back in, with a
--     splash at each end. Cute-spooky, never a jumpscare: no sound sting, no camera shake.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.SeaEel)

local SeaEelController = {}

local SEGMENTS = 11

local function part(parent: Instance, shape: Enum.PartType, size: Vector3, color: Color3, transparency: number): BasePart
	local p = Instance.new("Part")
	p.Shape = shape
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Transparency = transparency
	p.Size = size
	p.Parent = parent
	return p
end

local function splashAt(parent: Instance, position: Vector3)
	local a = Instance.new("Attachment")
	local holder = part(parent, Enum.PartType.Block, Vector3.new(0.2, 0.2, 0.2), Config.Color, 1)
	holder.CFrame = CFrame.new(position)
	a.Parent = holder
	local e = Instance.new("ParticleEmitter")
	e.Color = ColorSequence.new(Config.Color, Color3.new(1, 1, 1))
	e.LightEmission = 0.6
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0.1) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	e.Speed = NumberRange.new(12, 22)
	e.SpreadAngle = Vector2.new(35, 35)
	e.Acceleration = Vector3.new(0, -40, 0)
	e.Lifetime = NumberRange.new(0.6, 1)
	e.EmissionDirection = Enum.NormalId.Top
	e.Rate = 0
	e.Parent = a
	e:Emit(40)
end

local function play(marker: BasePart)
	local start = marker:GetAttribute("Start")
	if type(start) ~= "number" then
		return
	end
	local warn = marker:GetAttribute("Warning")
	local warning: number = if type(warn) == "number" then warn else Config.Warning
	local center = marker.Position
	local dir = marker.CFrame.LookVector
	local model = Instance.new("Folder")
	model.Name = "EelFx"
	model.Parent = marker

	-- the warning ring: a flat glowing disc edge with a soft fill
	local ring = part(model, Enum.PartType.Cylinder, Vector3.new(0.3, Config.Radius * 2, Config.Radius * 2), Config.Color, 0.4)
	ring.CFrame = CFrame.new(center + Vector3.new(0, 0.12, 0)) * CFrame.Angles(0, 0, math.rad(90))
	local fill = part(model, Enum.PartType.Cylinder, Vector3.new(0.32, Config.Radius * 2 - 1.2, Config.Radius * 2 - 1.2), Color3.fromRGB(10, 40, 60), 0.3)
	fill.Material = Enum.Material.SmoothPlastic
	fill.CFrame = ring.CFrame
	local bubbleA = Instance.new("Attachment")
	bubbleA.Parent = fill
	local bubbles = Instance.new("ParticleEmitter")
	bubbles.Color = ColorSequence.new(Config.Color)
	bubbles.LightEmission = 0.5
	bubbles.Size = NumberSequence.new(0.35)
	bubbles.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
	bubbles.Speed = NumberRange.new(3, 6)
	bubbles.Lifetime = NumberRange.new(0.5, 0.9)
	bubbles.SpreadAngle = Vector2.new(80, 80)
	bubbles.Shape = Enum.ParticleEmitterShape.Disc
	bubbles.EmissionDirection = Enum.NormalId.Right
	bubbles.Rate = 30
	bubbles.Parent = bubbleA

	-- the eel: beads that get smaller toward the tail, a head with two eyes
	local beads: { BasePart } = {}
	for i = 1, SEGMENTS do
		local r = 2.6 * (1 - (i - 1) / (SEGMENTS + 2))
		local b = part(model, Enum.PartType.Ball, Vector3.new(r, r, r), Config.Color, 1)
		b.Material = if i % 2 == 0 then Enum.Material.Neon else Enum.Material.Glass
		table.insert(beads, b)
	end
	local eyes: { BasePart } = {}
	for _ = 1, 2 do
		table.insert(eyes, part(model, Enum.PartType.Ball, Vector3.new(0.6, 0.6, 0.6), Config.EyeColor, 1))
	end
	local light = Instance.new("PointLight")
	light.Color = Config.Color
	light.Range = 18
	light.Brightness = 1.5
	light.Parent = ring

	local span = Config.Radius * 2.6
	local height = 11
	local function pathAt(t: number): Vector3 -- t 0..1 is the head's trip from one side of the ring to the other
		return center + dir * ((t - 0.5) * span) + Vector3.new(0, math.sin(math.pi * math.clamp(t, 0, 1)) * height - (if t < 0 or t > 1 then 4 else 0), 0)
	end

	local splashed1, splashed2 = false, false
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		if marker.Parent == nil then
			conn:Disconnect()
			return
		end
		local now = Workspace:GetServerTimeNow() - start
		if now < warning then
			local k = now / warning
			local pulse = 0.5 + 0.5 * math.sin(now * (6 + k * 14))
			ring.Transparency = 0.55 - 0.4 * pulse
			ring.Size = Vector3.new(0.3, Config.Radius * 2, Config.Radius * 2)
			fill.Transparency = 0.6 - 0.3 * k
			return
		end
		bubbles.Enabled = false
		local t = (now - warning) / Config.Leap
		ring.Transparency = math.clamp(0.3 + t, 0.3, 1)
		fill.Transparency = math.clamp(0.4 + t, 0.4, 1)
		if not splashed1 then
			splashed1 = true
			splashAt(model, pathAt(0))
		end
		if t > 0.85 and not splashed2 then
			splashed2 = true
			splashAt(model, pathAt(1))
		end
		for i, b in beads do
			local bt = t * 1.4 - (i - 1) * 0.045 -- the head leads, the tail follows
			local p = pathAt(bt)
			local ahead = pathAt(bt + 0.02)
			b.CFrame = CFrame.lookAt(p, ahead + Vector3.new(0, 0.001, 0))
			local under = p.Y < center.Y - 0.3 or bt < 0 or bt > 1
			b.Transparency = if under then 1 elseif i % 2 == 0 then 0.25 else 0.45
			if i == 1 then
				for e, eye in eyes do
					local side = if e == 1 then 1 else -1
					eye.CFrame = b.CFrame * CFrame.new(side * 0.8, 0.6, -0.9)
					eye.Transparency = if under then 1 else 0
				end
			end
		end
		if t > 1.6 then
			conn:Disconnect()
			model:Destroy()
		end
	end)
end

function SeaEelController:Init() end

-- The sea tentacles (map art, Config/SeaEel.Tentacles): a slow sway all night, and they rear up while a strike is on. Your screen only.
local riseUntil = 0
local function tentacles()
	local t = Config.Tentacles
	local node: Instance? = Workspace
	for _, name in t.Path do
		node = if node then node:WaitForChild(name, 20) else nil
	end
	if node == nil or not node:IsA("BasePart") then
		return
	end
	local mesh = node :: BasePart
	local home = mesh.CFrame
	local base = home * CFrame.new(0, -mesh.Size.Y / 2, 0) -- sway round the bottom, like something under the water
	local up = 0
	RunService.RenderStepped:Connect(function(dt: number)
		local now = os.clock()
		up += ((if now < riseUntil then 1 else 0) - up) * math.min(1, dt * 3)
		local a = math.rad(t.Sway) * math.sin(now * t.SwaySpeed * math.pi * 2)
		local b = math.rad(t.Sway * 0.6) * math.sin(now * t.SwaySpeed * 1.7 + 1.3)
		mesh.CFrame = (base * CFrame.Angles(a, 0, b) * CFrame.new(0, mesh.Size.Y / 2, 0)) + Vector3.new(0, up * t.Rise, 0)
	end)
end

function SeaEelController:Start()
	task.spawn(tentacles)
	task.spawn(function()
		local live = Workspace:WaitForChild("Live")
		local function strike(child: Instance)
			if child:IsA("BasePart") and child.Name == "EelStrike" and child:FindFirstChild("EelFx") == nil then
				local w = child:GetAttribute("Warning")
				riseUntil = os.clock() + (if type(w) == "number" then w else Config.Warning) + Config.Leap
				task.defer(play, child)
			end
		end
		local function watch(f: Instance)
			f.ChildAdded:Connect(strike)
			-- the folder arrives together with the first ring of the night (playtest 2026-12-12: "where are the glowing circles?"),
			-- so a ring already inside it is drawn too
			for _, child in f:GetChildren() do
				strike(child)
			end
		end
		local f = live:FindFirstChild("SeaEel")
		if f then
			watch(f)
		end
		live.ChildAdded:Connect(function(child)
			if child.Name == "SeaEel" then
				watch(child)
			end
		end)
	end)
end

return SeaEelController
