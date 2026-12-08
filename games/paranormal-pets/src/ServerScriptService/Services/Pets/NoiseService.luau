--!strict
-- NoiseService: one place for "something made a noise" (Batch 3). Barks, loud creatures in your mouth and thrown
-- creatures landing all call NoiseService.Emit(position, radius, source). It tells every client (so they can draw a
-- ring, effects are client-only) and lets server code listen with OnNoise. The Lamplighter listens in Batch 5 and
-- comes to check anything inside its hearing radius.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local Net = require(ReplicatedStorage.Shared.Net.Net)

local MAX_RADIUS = 200 -- no noise is bigger than this, whatever a caller asks for

local NoiseService = {}

local noiseSignal = Signal.new() -- (position: Vector3, radius: number, source: string)

-- Makes a noise at `position` that can be heard `radius` studs away. `source` is for logs ("Bark", "SheetPup").
function NoiseService.Emit(position: Vector3, radius: number, source: string)
	if radius <= 0 then
		return
	end
	radius = math.min(radius, MAX_RADIUS)
	noiseSignal:Fire(position, radius, source)
	Net.Server.fireAll("NoiseMade", position, radius)
end

-- Calls fn(position, radius, source) for every noise. Returns the connection.
function NoiseService.OnNoise(fn: (position: Vector3, radius: number, source: string) -> ()): Signal.Connection
	return noiseSignal:Connect(fn)
end

-- Init: nothing to set up. Must not yield.
function NoiseService:Init() end

-- Start: nothing to start.
function NoiseService:Start() end

return NoiseService
