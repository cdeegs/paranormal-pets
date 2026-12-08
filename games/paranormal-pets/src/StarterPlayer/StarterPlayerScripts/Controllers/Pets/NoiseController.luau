--!strict
-- NoiseController: draws a ring that spreads out wherever something made a noise (Batch 3). Effects run on the
-- client only. The server sends NoiseMade(position, radius) for barks and loud creatures; here we clone the authored
-- ring (ReplicatedStorage.Models.Effects.NoiseRing, made by builders/70_effects), grow it to the noise radius and fade it
-- out over RING_SECONDS. One slow expansion, never a flash, so it is fine for the Reduce Flashing rule.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Net = require(ReplicatedStorage.Shared.Net.Net)

local RING_SECONDS = 0.7
local MAX_RINGS = 8 -- never more than this on screen at once (phones)
local RING_HEIGHT = 0.25 -- studs thick

type Ring = { part: any, startedAt: number, radius: number }

local NoiseController = {}

local rings: { Ring } = {}
local template: any? = nil

-- Starts a ring at `position` that grows to `radius` studs.
local function spawnRing(position: Vector3, radius: number)
	local source = template
	if source == nil or #rings >= MAX_RINGS then
		return
	end
	local part: any = source:Clone()
	part.CFrame = CFrame.new(position) * CFrame.Angles(0, 0, math.pi / 2) -- lay the cylinder flat
	part.Size = Vector3.new(RING_HEIGHT, 1, 1)
	part.Parent = Workspace
	table.insert(rings, { part = part, startedAt = os.clock(), radius = radius })
end

-- Moves every ring forward one frame and removes the finished ones.
local function onFrame()
	local now = os.clock()
	for i = #rings, 1, -1 do
		local ring = rings[i]
		local t = (now - ring.startedAt) / RING_SECONDS
		if t >= 1 then
			ring.part:Destroy()
			table.remove(rings, i)
		else
			local diameter = math.max(1, ring.radius * 2 * t)
			ring.part.Size = Vector3.new(RING_HEIGHT, diameter, diameter)
			ring.part.Transparency = 0.4 + 0.6 * t
		end
	end
end

-- Init: listens for noises. Must not yield.
function NoiseController:Init()
	Net.Client.on("NoiseMade", function(position: Vector3, radius: number)
		spawnRing(position, radius)
	end)
end

-- Start: finds the ring template and starts the frame loop. May yield.
function NoiseController:Start()
	local models = ReplicatedStorage:FindFirstChild("Models")
	local effects: any = if models then (models :: any):FindFirstChild("Effects") else nil
	template = if effects then effects:FindFirstChild("NoiseRing") else nil
	if template == nil then
		warn("[NoiseController] no Models/Effects/NoiseRing: noises show no ring (run builders/70_effects)")
	end
	RunService.Heartbeat:Connect(onFrame)
end

return NoiseController
