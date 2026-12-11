--!strict
-- BoatService: the drivable bank boat. The boat is the model Workspace.Map.Yard.Van (builder 80_house): a Hull with everything welded to it,
-- a HelmSeat (VehicleSeat, disabled so nobody sits by accident), a Wheel with a "Drive" ProximityPrompt (key G), and the BankZone disc that
-- ExpeditionService banks carried items into (the disc moves with the boat).
--   * Use the prompt: you sit at the helm. Jump (Space) to get off.
--   * The driver's W/A/S/D go to the server as BoatInput(throttle, steer). Only the seated driver counts. The SERVER moves the boat
--     (it owns the boat's physics), with the math in Pets/BoatRules and numbers in Config/Boat. A dog standing on the deck rides along.
--   * reset() puts the boat back at its berth (a new run starts there) and every dog that is in the map (attribute InMap) on the start dock.
--   * The boat's bow is the hull's LookVector, so W drives along LookVector and the helm seat faces the bow.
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
local dockParts: { any } = {} -- the solid dock and stair parts the boat must stop in front of
local startSpot: any? = nil -- Map.Yard.StartSpot: where dogs arrive from the lobby
local rookie = false -- a brand-new dog's first night: the boat waits at the lighthouse dock and dogs arrive there (Config/Onboarding.Rookie)
local Onboarding = require(ReplicatedStorage.Shared.Config.Onboarding)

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
	if prompt then
		prompt.ActionText = "Row"
		prompt.ObjectText = "Boat"
		prompt.GamepadKeyCode = Enum.KeyCode.ButtonB -- X is Bark on a gamepad: taking the helm must not bark
	end
	berth = h.CFrame
	-- The docks and the stairs are solid for the boat (it cannot be driven into them: see blockedAhead). Only their invisible dog rails
	-- are ghosts to the boat, so the hull never snags on a wall you cannot see.
	local physics: any = game:GetService("PhysicsService")
	pcall(function()
		physics:RegisterCollisionGroup("Boat")
		physics:RegisterCollisionGroup("DockWall")
	end)
	pcall(function()
		physics:CollisionGroupSetCollidable("Boat", "DockWall", false)
	end)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			(d :: any).CollisionGroup = "Boat"
		end
	end
	dockParts = {}
	if yard then
		for _, d in yard:GetChildren() do
			local n = d.Name
			if d:IsA("BasePart") then
				local isWall = string.sub(n, 1, 8) == "DockWall" or string.sub(n, 1, 9) == "StartWall"
				if isWall then
					(d :: any).CollisionGroup = "DockWall"
				elseif n == "Dock" or n == "StartDock" or string.sub(n, 1, 9) == "StairWall" or n == "StairRamp" then
					table.insert(dockParts, d)
				end
			end
		end
	end
	h:SetNetworkOwner(nil) -- the server runs the boat, so nobody can steer it from their own computer
	-- Low friction on the water so it glides; set here because builders can't make PhysicalProperties.
	h.CustomPhysicalProperties = PhysicalProperties.new(0.6, 0.15, 0, 1, 1)
	local sea: any = if yard then yard:FindFirstChild("Sea") else nil
	if sea then
		sea.CustomPhysicalProperties = PhysicalProperties.new(1, 0, 0, 100, 1)
		-- Nobody walks on water (Charlie, 2026-12-11): the sea holds up the boat and dropped pets, but dogs and the Lamplighter fall through
		-- it (a dog in the water climbs back aboard, see checkOverboard; he goes back to his route). Pathfinding labels it Water so he
		-- never plans a route across it.
		pcall(function()
			physics:RegisterCollisionGroup("Sea")
		end)
		pcall(function()
			physics:RegisterCollisionGroup("PetsDogs")
		end)
		pcall(function()
			physics:RegisterCollisionGroup("Monster")
		end)
		pcall(function()
			physics:CollisionGroupSetCollidable("Sea", "PetsDogs", false)
			physics:CollisionGroupSetCollidable("Sea", "Monster", false)
		end)
		sea.CollisionGroup = "Sea"
		if sea:FindFirstChildOfClass("PathfindingModifier") == nil then
			local modifier = Instance.new("PathfindingModifier")
			modifier.Label = "Water"
			modifier.Parent = sea
		end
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
function BoatService.placeAboard(player: Player, slot: number)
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

-- Puts a dog at a world position (facing the Lighthouse), standing, off the helm.
function BoatService.placeAt(player: Player, position: Vector3)
	local character = player.Character
	local root: any = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if root == nil or character == nil then
		return
	end
	local humanoid: any = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.Sit = false
	end
	root.AssemblyLinearVelocity = Vector3.zero
	local model: any = character
	model:PivotTo(CFrame.new(position) * CFrame.Angles(0, math.pi, 0))
	MoveGuardService.reset(player)
end

-- Puts a dog on the start dock facing the sea (a run starts here; the boat is parked alongside). `slot` spreads dogs out.
function BoatService.placeAtDock(player: Player, slot: number)
	local character = player.Character
	local root: any = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if root == nil or character == nil then
		return
	end
	if startSpot == nil then
		local map = Workspace:FindFirstChild("Map")
		local yard = if map then map:FindFirstChild("Yard") else nil
		startSpot = if yard then yard:FindFirstChild("StartSpot") else nil
	end
	local spot: any = startSpot
	if rookie then
		local map = Workspace:FindFirstChild("Map")
		local yard = if map then map:FindFirstChild("Yard") else nil
		local dock: any = if yard then yard:FindFirstChild("Dock") else nil
		if dock then
			spot = dock -- night 1: arrive on the lighthouse dock, next to the moored boat
		end
	end
	if spot == nil then
		BoatService.placeAboard(player, slot)
		return
	end
	local humanoid: any = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.Sit = false
	end
	local column = (slot % 3) - 1
	local row = math.floor(slot / 3)
	root.AssemblyLinearVelocity = Vector3.zero
	local model: any = character
	local base: Vector3 = spot.Position
	local target = Vector3.new(base.X + column * 3, base.Y + 3.5, base.Z + row * 3)
	model:PivotTo(CFrame.new(target) * CFrame.Angles(0, math.pi, 0)) -- facing +Z, toward the Lighthouse
	MoveGuardService.reset(player)
end

-- True if this dog has gone through the lobby portal (is in the map).
local function inMap(player: Player): boolean
	return player:GetAttribute("InMap") == true
end

-- Night 1 for a brand-new dog: moors the boat beside the lighthouse dock (true) or puts it back at the start berth (false).
-- Only called while nobody is on board (the first dog stepping through the portal).
function BoatService.setRookie(on: boolean)
	if not findBoat() then
		return
	end
	on = on and Onboarding.Rookie.Enabled
	rookie = on
	local h: any = hull
	local model: any = boat
	local home = berth :: CFrame
	model:PivotTo(if on then home + Onboarding.Rookie.BerthOffset else home)
	h.AssemblyLinearVelocity = Vector3.zero
	h.AssemblyAngularVelocity = Vector3.zero
	speed = 0
end

-- True while tonight is a rookie start at the lighthouse dock.
function BoatService.isRookie(): boolean
	return rookie
end

-- The lighthouse dock part (Map.Yard.Dock), or nil.
function BoatService.lighthouseDock(): BasePart?
	local map = Workspace:FindFirstChild("Map")
	local yard = if map then map:FindFirstChild("Yard") else nil
	local dock = if yard then yard:FindFirstChild("Dock") else nil
	return if dock and dock:IsA("BasePart") then dock else nil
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
	rookie = false
	local model: any = boat
	model:PivotTo(berth :: CFrame)
	h.AssemblyLinearVelocity = Vector3.zero
	h.AssemblyAngularVelocity = Vector3.zero
	speed = 0
	-- Everyone who is in the map starts the run on the start dock, next to the boat.
	local slot = 0
	for _, player in Players:GetPlayers() do
		if inMap(player) then
			BoatService.placeAtDock(player, slot)
			slot += 1
		end
	end
end

-- True if a dock or the stairs is right in front of the bow (three rays along the hull's look direction). Then the boat stops short
-- instead of pushing into it.
local function blockedAhead(h: any, forward: Vector3): boolean
	if #dockParts == 0 then
		return false
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = dockParts
	local right = Vector3.new(forward.Z, 0, -forward.X)
	local pos: Vector3 = h.Position
	for _, side in { -3, 0, 3 } do
		local origin = Vector3.new(pos.X, 0, pos.Z) + right * side
		local hit = workspace:Raycast(origin, forward * BoatConfig.BumperDistance, params)
		if hit then
			return true
		end
	end
	return false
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
	-- The bow is the hull's LookVector (builder 80_house turns the whole boat half a circle so it is).
	local look: Vector3 = h.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	local forward = if flat.Magnitude > 0.01 then flat.Unit else Vector3.new(0, 0, 1)
	if speed > 0 and blockedAhead(h, forward) then
		speed = 0 -- the bow is at a dock: stop (reverse and turning still work)
	end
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
		if root and humanoid and humanoid.Health > 0 and humanoid.SeatPart == nil and root.Position.X < 1000 and inMap(player) and ((root.Position.Y < 0.3 and player:GetAttribute("Ghost") ~= true) or root.Position.Y < -12) then
			BoatService.placeAboard(player, i - 1) -- in the water: climb back on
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
	-- A dog that respawns while it is in the map (a ghost coming back, say) starts on the start dock again. Lobby dogs spawn at the lobby spawn point.
	local function onCharacter(player: Player)
		player.CharacterAdded:Connect(function()
			task.delay(0.15, function()
				if hull ~= nil and player.Parent ~= nil and inMap(player) then
					BoatService.placeAtDock(player, #Players:GetPlayers() - 1)
				end
			end)
		end)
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
