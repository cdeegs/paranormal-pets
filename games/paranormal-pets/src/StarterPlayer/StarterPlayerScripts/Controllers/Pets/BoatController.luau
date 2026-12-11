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
				-- flatten the camera so a tilted camera doesn't cap the throttle near 70%
				local l = camera.CFrame.LookVector
				local r = camera.CFrame.RightVector
				local look = Vector3.new(l.X, 0, l.Z)
				local right = Vector3.new(r.X, 0, r.Z)
				look = if look.Magnitude > 1e-3 then look.Unit else Vector3.new(0, 0, -1)
				right = if right.Magnitude > 1e-3 then right.Unit else Vector3.new(1, 0, 0)
				throttle = math.clamp(move.X * look.X + move.Z * look.Z, -1, 1)
				steer = math.clamp(move.X * right.X + move.Z * right.Z, -1, 1)
			end
		end
	end
	-- round to 0.1 so a moving camera doesn't make every frame a "new" value (that flooded BoatInput on phones and got players kicked)
	return math.round(throttle * 10) / 10, math.round(steer * 10) / 10
end

-- Init: nothing to connect yet. Must not yield.
-- Oars: the jon boat's two oars are Motor6Ds named "OarMotor_L" / "OarMotor_R" under the Hull (joint at the oarlock). While the boat moves
-- they row (sweep back and forth, blade lifts on the way back); when it stops they ease back to rest. Purely visual, every client.
local ROW_SWEEP = 0.5 -- radians each way
local ROW_LIFT = 0.3 -- radians the blade rises on the return
local ROW_RATE = 0.28 -- stroke cycles per stud travelled
local oarPhase = 0
local oarAmount = 0 -- 0 rest .. 1 full rowing
local oarMotors: { any }? = nil

local function findOars(): { any }?
	local map: any = workspace:FindFirstChild("Map")
	local yard: any = if map then map:FindFirstChild("Yard") else nil
	local van: any = if yard then yard:FindFirstChild("Van") else nil
	local hull: any = if van then van:FindFirstChild("Hull") else nil
	if hull == nil then
		return nil
	end
	local list: { any } = {}
	for _, name in { "OarMotor_L", "OarMotor_R" } do
		local m: any = hull:FindFirstChild(name)
		if m then
			table.insert(list, m)
		end
	end
	return if #list > 0 then list else nil
end

local function rowOars(dt: number)
	if oarMotors == nil or oarMotors[1].Parent == nil then
		oarMotors = findOars()
	end
	local motors = oarMotors
	if motors == nil then
		return
	end
	local hull: any = motors[1].Part0
	if hull == nil then
		return
	end
	local forward: number = hull.AssemblyLinearVelocity:Dot(hull.CFrame.LookVector)
	local speed = math.abs(forward)
	local target = math.clamp(speed / 6, 0, 1)
	oarAmount += (target - oarAmount) * math.min(1, dt * 4)
	oarPhase += dt * speed * ROW_RATE * 2 * math.pi * (if forward >= 0 then 1 else -1)
	for _, m in motors do
		local side = if m.Name == "OarMotor_L" then -1 else 1
		local sweep = math.sin(oarPhase) * ROW_SWEEP * oarAmount
		local lift = math.max(0, math.cos(oarPhase)) * ROW_LIFT * oarAmount * side
		m.Transform = CFrame.Angles(0, sweep * side, lift)
	end
end

function BoatController:Init() end

-- Start: each frame while seated, sends the (rounded) input when it changes, at most 10 times a second, plus a resend every 0.2 s so the
-- server knows you are still holding it. Stays well under the BoatInput rate limit on every device.
function BoatController:Start()
	RunService.RenderStepped:Connect(rowOars)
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
		local changed = throttle ~= lastThrottle or steer ~= lastSteer
		if (changed and now - lastSent >= 0.1) or now - lastSent > 0.2 then
			lastThrottle, lastSteer, lastSent = throttle, steer, now
			Net.Client.fire("BoatInput", throttle, steer)
		end
	end)
end

return BoatController
