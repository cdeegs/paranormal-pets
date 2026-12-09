--!strict
-- BoatController: while you sit at the boat's helm, sends your W/A/S/D (or the left stick) to the server as BoatInput(throttle, steer).
-- The client only ASKS; BoatService moves the boat. Jump (Space) gets you off the helm. Phones: use the on-screen joystick (up/down = speed,
-- left/right = steer) because the same movement input is read here.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService: any = game:GetService("UserInputService")

local Net = require(ReplicatedStorage.Shared.Net.Net)

local BoatController = {}

local player = Players.LocalPlayer
local lastThrottle, lastSteer, lastSent = 0, 0, 0

-- True while your dog sits in a VehicleSeat.
local function seated(): boolean
	local character = player.Character
	local humanoid: any = if character then character:FindFirstChildOfClass("Humanoid") else nil
	return humanoid ~= nil and humanoid.SeatPart ~= nil
end

-- Reads the keys (and the joystick) as throttle and steer, each -1..1.
local function readInput(): (number, number)
	local throttle, steer = 0, 0
	if UserInputService:IsKeyDown(Enum.KeyCode.W) or UserInputService:IsKeyDown(Enum.KeyCode.Up) then
		throttle += 1
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.S) or UserInputService:IsKeyDown(Enum.KeyCode.Down) then
		throttle -= 1
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.D) or UserInputService:IsKeyDown(Enum.KeyCode.Right) then
		steer += 1
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.A) or UserInputService:IsKeyDown(Enum.KeyCode.Left) then
		steer -= 1
	end
	if throttle == 0 and steer == 0 then
		-- touch / gamepad: the movement vector in camera space (the humanoid keeps reporting it while seated)
		local character = player.Character
		local humanoid: any = if character then character:FindFirstChildOfClass("Humanoid") else nil
		local camera = workspace.CurrentCamera
		if humanoid and camera then
			local move: Vector3 = humanoid.MoveDirection
			if move.Magnitude > 0.1 then
				local look = camera.CFrame.LookVector
				local right = camera.CFrame.RightVector
				throttle = math.clamp(move.X * look.X + move.Z * look.Z, -1, 1)
				steer = math.clamp(move.X * right.X + move.Z * right.Z, -1, 1)
			end
		end
	end
	return throttle, steer
end

-- Init: nothing to connect yet. Must not yield.
function BoatController:Init() end

-- Start: each frame while seated, sends the input when it changes (and a few times a second so the server knows you are still holding it).
function BoatController:Start()
	RunService.Heartbeat:Connect(function()
		if not seated() then
			if lastThrottle ~= 0 or lastSteer ~= 0 then
				lastThrottle, lastSteer = 0, 0
				Net.Client.fire("BoatInput", 0, 0)
			end
			return
		end
		local throttle, steer = readInput()
		local now = os.clock()
		if throttle ~= lastThrottle or steer ~= lastSteer or now - lastSent > 0.2 then
			lastThrottle, lastSteer, lastSent = throttle, steer, now
			Net.Client.fire("BoatInput", throttle, steer)
		end
	end)
end

return BoatController
