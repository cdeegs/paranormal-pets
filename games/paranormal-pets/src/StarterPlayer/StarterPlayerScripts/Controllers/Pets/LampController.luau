--!strict
-- LampController: spins the Lighthouse lamp. Map.House.Lighthouse.LampRotor is a model (bulb, cage, two long light beams) with a Pivot part at
-- its center; every frame we turn it around the up axis from its built position. Purely visual, so it runs on each client (nothing is sent).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local LampConfig = require(ReplicatedStorage.Shared.Config.Lamp)

local LampController = {}

local rotor: any? = nil
local base: CFrame? = nil
local angle = 0
local searchTimer = 0

-- Looks for the rotor (the map may stream in after we start). Returns true once it is found.
local function findRotor(): boolean
	if rotor ~= nil then
		return true
	end
	local map = Workspace:FindFirstChild("Map")
	local house = if map then map:FindFirstChild("House") else nil
	local lighthouse = if house then house:FindFirstChild("Lighthouse") else nil
	local found: any = if lighthouse then lighthouse:FindFirstChild("LampRotor") else nil
	if found == nil then
		return false
	end
	rotor = found
	base = found:GetPivot()
	return true
end

-- Init: nothing to set up. Must not yield.
function LampController:Init() end

-- Start: turns the lamp every frame.
function LampController:Start()
	RunService.Heartbeat:Connect(function(dt: number)
		if rotor == nil then
			searchTimer += dt
			if searchTimer < 1 or not findRotor() then
				if searchTimer >= 1 then
					searchTimer = 0
				end
				return
			end
		end
		angle = (angle + dt * 2 * math.pi / LampConfig.SecondsPerTurn) % (2 * math.pi)
		local r: any = rotor
		local origin: CFrame = base :: CFrame
		r:PivotTo(origin * CFrame.Angles(0, angle, 0))
	end)
end

return LampController
