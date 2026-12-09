--!strict
-- LampController: spins the Lighthouse lamp. Map.House.Lighthouse.LampRotor is a model (bulb, cage, two long light beams) with a Pivot part at
-- its center; every frame we turn it around the up axis from its built position. Purely visual, so it runs on each client (nothing is sent).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local LampConfig = require(ReplicatedStorage.Shared.Config.Lamp)

local LampController = {}

local rotor: any? = nil
local axis = Vector3.zero -- the point the lamp turns around (the Pivot part, in world space)
local parts: { any } = {}
local origins: { CFrame } = {}
local angle = 0
local searchTimer = 0

-- Looks for the rotor (the map may stream in after we start). Returns true once it is found. Each part's built position is remembered;
-- every frame each one is turned around the Pivot's position (no dependence on the model's own pivot).
local function findRotor(): boolean
	if rotor ~= nil then
		return true
	end
	local map = Workspace:FindFirstChild("Map")
	local house = if map then map:FindFirstChild("House") else nil
	local lighthouse = if house then house:FindFirstChild("Lighthouse") else nil
	local found: any = if lighthouse then lighthouse:FindFirstChild("LampRotor") else nil
	local pivot: any = if found then found:FindFirstChild("Pivot") else nil
	if found == nil or pivot == nil then
		return false
	end
	axis = pivot.Position
	for _, child in found:GetChildren() do
		if child:IsA("BasePart") then
			local bp: any = child
			table.insert(parts, bp)
			table.insert(origins, bp.CFrame)
		end
	end
	rotor = found
	return true
end

-- Init: nothing to set up. Must not yield.
function LampController:Init() end

-- Start: turns the lamp every frame.
function LampController:Start()
	RunService.Heartbeat:Connect(function(dt: number)
		if rotor == nil then
			searchTimer += dt
			if searchTimer < 1 then
				return
			end
			searchTimer = 0
			if not findRotor() then
				return
			end
		end
		angle = (angle + dt * 2 * math.pi / LampConfig.SecondsPerTurn) % (2 * math.pi)
		local turn = CFrame.new(axis) * CFrame.Angles(0, angle, 0) * CFrame.new(-axis)
		for i, bp in parts do
			bp.CFrame = turn * origins[i]
		end
	end)
end

return LampController
