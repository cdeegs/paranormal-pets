--!strict
-- BoatService: the drivable bank boat. The boat is the model Workspace.Map.Yard.Van (builder 80_house): a Hull with everything welded to it,
-- a HelmSeat (VehicleSeat, disabled so nobody sits by accident), a Wheel with a "Drive" ProximityPrompt (key G), and the BankZone disc that
-- ExpeditionService banks carried items into (the disc moves with the boat).
--   * Use the prompt: you sit at the helm. Jump (Space) to get off.
--   * The driver's W/A/S/D go to the server as BoatInput(throttle, steer). Only the seated driver counts. The SERVER moves the boat
--     (it owns the boat's physics), with the math in Pets/BoatRules and numbers in Config/Boat. A dog standing on the deck rides along.
--   * reset() puts the boat back at its berth (a new run starts there).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local BoatConfig = require(ReplicatedStorage.Shared.Config.Boat)
local BoatRules = require(ReplicatedStorage.Shared.Pets.BoatRules)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local MoveGuardService = require(script.Parent.MoveGuardService)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)

local BoatService = {}

type Input = { throttle: number, steer: number, at: number }

local inputs: { [Player]: Input } = {}
local boat: any? = nil
local hull: any? = nil
local seat: any? = nil
local prompt: any? = nil
local berth: CFrame? = nil
local speed = 0 -- forward speed along the hull's look direction (studs/s)

-- Finds the boat parts once. Returns false if the map has no boat yet (builder 80_house not run).
local function findBoat(): boolean
	if hull ~= nil then
		return true
	end
	local map = Workspace:FindFirstChild("Map")
	local yard = if map then map:FindFirstChild("Yard") else nil
	local model: any = if yard then yard:FindFirstChild("Van") else nil
	local h: any = if model then model:FindFirstChild("Hull") else nil
	if model == nil or h == nil then
		return false
	end
	boat = model
	hull = h
	seat = model:FindFirstChild("HelmSeat")
	prompt = model:FindFirstChildWhichIsA("ProximityPrompt", true)
	berth = h.CFrame
	h:SetNetworkOwner(nil) -- the server runs the boat, so nobody can steer it from their own computer
	-- Low friction on the water so it glides; set here because builders can't make PhysicalProperties.
	h.CustomPhysicalProperties = PhysicalProperties.new(0.6, 0.15, 0, 1, 1)
	local sea: any = if yard then yard:FindFirstChild("Sea") else nil
	if sea then
		sea.CustomPhysicalProperties = PhysicalProperties.new(1, 0, 0, 100, 1)
	end
	return true
end

-- The player sitting at the helm, or nil.
local function driver(): Player?
	local s: any = seat
	local occupant: any = if s then s.Occupant else nil
	return if occupant then Players:GetPlayerFromCharacter(occupant.Parent) else nil
end

-- Puts a dog on the boat's deck (everyone starts aboard). `slot` spreads dogs out a little.
local function placeAboard(player: Player, slot: number)
	local h: any = hull
	local character = player.Character
	local root: any = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if h == nil or root == nil or character == nil then
		return
	end
	local column = (slot % 3) - 1
	local row = math.floor(slot / 3)
	local spot: CFrame = h.CFrame * CFrame.new(column * 3, 4.5, -2 + row * 3)
	local humanoid: any = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.Sit = false
	end
	root.AssemblyLinearVelocity = Vector3.zero
	local model: any = character
	model:PivotTo(spot)
	MoveGuardService.reset(player)
end

-- Puts the boat back at its berth, stopped, and empties the helm.
function BoatService.reset()
	if not findBoat() then
		return
	end
	local h: any = hull
	local s: any = seat
	local occupant: any = if s then s.Occupant else nil
	if occupant then
		occupant.Sit = false
	end
	local model: any = boat
	model:PivotTo(berth :: CFrame)
	h.AssemblyLinearVelocity = Vector3.zero
	h.AssemblyAngularVelocity = Vector3.zero
	speed = 0
	-- Everyone starts the run aboard.
	for i, player in Players:GetPlayers() do
		placeAboard(player, i - 1)
	end
end

-- One physics step: speed up or slow down along the look direction, turn, and stay flat on the water.
local function step(dt: number)
	if not findBoat() then
		return
	end
	local h: any = hull
	local who = driver()
	local throttle, steer = 0, 0
	if who then
		local input = inputs[who]
		if input and os.clock() - input.at < BoatConfig.InputTimeout then
			throttle, steer = input.throttle, input.steer
		end
	end
	speed = BoatRules.approach(speed, BoatRules.targetSpeed(throttle), dt)
	-- The bow points to the hull's +Z (builder 80_house), which is the opposite of the part's LookVector.
	local look: Vector3 = -h.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	local forward = if flat.Magnitude > 0.01 then flat.Unit else Vector3.new(0, 0, 1)
	local current: Vector3 = h.AssemblyLinearVelocity
	h.AssemblyLinearVelocity = Vector3.new(forward.X * speed, current.Y, forward.Z * speed)
	-- Only turn around the up axis (positive steer = right = clockwise seen from above = negative Y rotation).
	h.AssemblyAngularVelocity = Vector3.new(0, -BoatRules.turnRate(steer, speed), 0)
end

-- A dog that ends up in the water (walking on the sea) goes back aboard the boat.
local overboardTimer = 0
local function checkOverboard(dt: number)
	overboardTimer += dt
	if overboardTimer < 0.5 or hull == nil then
		return
	end
	overboardTimer = 0
	for i, player in Players:GetPlayers() do
		local character = player.Character
		local root: any = if character then character:FindFirstChild("HumanoidRootPart") else nil
		local humanoid: any = if character then character:FindFirstChildOfClass("Humanoid") else nil
		if root and humanoid and humanoid.Health > 0 and humanoid.SeatPart == nil and root.Position.Y < 0.3 and player:GetAttribute("Ghost") ~= true then
			placeAboard(player, i - 1) -- in the water: climb back on
		end
	end
end

-- Init: the key messages and the Drive prompt are connected in Start (the boat is in the map). Must not yield.
function BoatService:Init()
	Net.Server.on("BoatInput", Remotes.BoatInput, function(player: Player, throttle: number, steer: number)
		if driver() ~= player then
			return -- only the seated driver steers
		end
		inputs[player] = { throttle = throttle, steer = steer, at = os.clock() }
	end)
end

-- Start: finds the boat, wires the prompt, and runs the physics loop.
function BoatService:Start()
	if findBoat() then
		local p: any = prompt
		local s: any = seat
		if p and s then
			p.Triggered:Connect(function(player: Player)
				local character = player.Character
				local humanoid: any = if character then character:FindFirstChildOfClass("Humanoid") else nil
				if humanoid and humanoid.Health > 0 and s.Occupant == nil and player:GetAttribute("Ghost") ~= true then
					s:Sit(humanoid)
				end
			end)
			s:GetPropertyChangedSignal("Occupant"):Connect(function()
				p.Enabled = s.Occupant == nil
			end)
		else
			warn("[BoatService] the boat has no HelmSeat or Drive prompt: run builder 80_house")
		end
	else
		warn("[BoatService] no boat found: run builder 80_house")
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		inputs[player] = nil
	end)
	-- A dog that spawns (or respawns) starts aboard the boat.
	local function onCharacter(player: Player)
		player.CharacterAdded:Connect(function()
			task.delay(0.15, function()
				if hull ~= nil and player.Parent ~= nil then
					placeAboard(player, #Players:GetPlayers() - 1)
				end
			end)
		end)
		if player.Character then
			task.delay(0.15, function()
				if hull ~= nil and player.Parent ~= nil then
					placeAboard(player, 0)
				end
			end)
		end
	end
	Players.PlayerAdded:Connect(onCharacter)
	for _, player in Players:GetPlayers() do
		onCharacter(player)
	end
	RunService.Heartbeat:Connect(function(dt: number)
		step(dt)
		checkOverboard(dt)
	end)
end

return BoatService
