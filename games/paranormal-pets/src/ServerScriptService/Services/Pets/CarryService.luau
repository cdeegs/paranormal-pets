--!strict
-- CarryService: who is carrying what (Batch 2). The server decides every grab and drop.
--   * RequestGrab(model): checked by Shared/Pets/CarryRules (alive, empty mouth, a real item nobody holds, not too soon,
--     not too fast, close enough to the MouthAttachment). Refusals worth reading go back as CarryRefused(reason).
--   * A grabbed item hangs from the dog's Jaw on a BallSocketConstraint, so it swings as you run. It is made very light
--     and put in a collision group that ignores dogs, so it can't push or trip its carrier.
--   * The carrier's screen simulates the item (network owner) so the swing is smooth for them.
--   * While carrying: Player attributes CarryingItem (the item id) and CarryWeight (its weight class) are set. Dog speed
--     and jump read them (DogService, DogController); a full mouth can't bark or grab.
--   * RequestDrop(), death, respawn and leaving all drop the item where it is.
--   * Batch 3: RequestToss(charge) throws what you hold (a tiny charge just drops it). The server runs the flight. A thrown
--     item is "in flight" until it lands (or Toss.FlightSeconds); an EMPTY mouth that it passes within Toss.CatchRadius of
--     catches it (mouth only; the thrower waits Toss.ThrowerGrace). Loud creatures in your mouth call NoiseService every
--     Noise.Interval seconds, and a loud creature landing makes a noise too.
local CollectionService = game:GetService("CollectionService")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CarryConfig = require(ReplicatedStorage.Shared.Config.Carry)
local Cages = require(ReplicatedStorage.Shared.Config.Cages)
local DogConfig = require(ReplicatedStorage.Shared.Config.Dog)
local Creatures = require(ReplicatedStorage.Shared.Config.Creatures)
local CarryRules = require(ReplicatedStorage.Shared.Pets.CarryRules)
local NoiseService = require(script.Parent.NoiseService)
local ProgressionService = require(script.Parent.ProgressionService)
local ProgressionRules = require(ReplicatedStorage.Shared.Pets.ProgressionRules)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Fun = require(ReplicatedStorage.Shared.Config.Fun)
local Expedition = require(ReplicatedStorage.Shared.Config.Expedition)
local EconomyService = require(script.Parent.Parent.EconomyService)

local DOG_GROUP = "PetsDogs"
local CARRIED_GROUP = "PetsCarried"

type Held = {
	item: Model,
	socket: BallSocketConstraint,
	hang: Attachment, -- made on the item; removed on drop
	saved: { [BasePart]: { group: string, props: PhysicalProperties? } }, -- restored on drop
	nextNoise: number, -- os.clock() of the next carried-creature noise
}

type Flight = {
	item: Model,
	root: BasePart,
	thrower: Player,
	since: number,
	velocity: Vector3, -- the launch velocity, applied again if the item hasn't moved (the hand-off to the server can stall it)
	origin: Vector3,
	left: boolean, -- the item has flown clear of the thrower's mouth: only then can the thrower catch it
}

local CarryService = {}

local held: { [Player]: Held } = {}
local lastToss: { [Player]: number } = {} -- os.clock() of the last toss request
local lastAction: { [Player]: number } = {} -- os.clock() of the last accepted grab or drop
local flights: { [Model]: Flight } = {} -- items thrown and still in the air
local airCatches: { [Player]: number } = {} -- paid mid-air catches this night (reset by CarryService.resetNight)

-- A friend caught your throw in mid-air during a night: both dogs get a few coins (Config/Fun.AirCatch), a few times a night.
local function airCatchBonus(catcher: Player, thrower: Player)
	if catcher == thrower or thrower.Parent == nil or Workspace:GetAttribute("RunState") ~= "Running" then
		return
	end
	if catcher:GetAttribute("InMap") ~= true or thrower:GetAttribute("InMap") ~= true then
		return
	end
	for _, p in { catcher, thrower } do
		if (airCatches[p] or 0) < Fun.AirCatch.MaxPerNight then
			airCatches[p] = (airCatches[p] or 0) + 1
			EconomyService.AddMoney(p, Fun.AirCatch.Coins, "AirCatch")
			Net.Server.fire(p, "Notify", `Nice catch! +{Fun.AirCatch.Coins}`, "Reward")
		end
	end
end

-- Returns the dog's MouthAttachment, or nil while it has no character or no Jaw.
local function mouthOf(player: Player): Attachment?
	local character = player.Character
	local jaw = if character then character:FindFirstChild("Jaw") else nil
	local mouth = if jaw then jaw:FindFirstChild("MouthAttachment") else nil
	return if mouth and mouth:IsA("Attachment") then (mouth :: Attachment) else nil
end

-- Returns the living Humanoid of the player's dog, or nil.
local function aliveHumanoid(player: Player): Humanoid?
	local character = player.Character
	local humanoid = (if character then character:FindFirstChildOfClass("Humanoid") else nil) :: Humanoid?
	if humanoid and humanoid.Health > 0 and player:GetAttribute("Ghost") ~= true then
		return humanoid -- a ghost counts as not alive here: it can't grab, catch or toss
	end
	return nil
end

-- Returns the point an item is grabbed by: its GrabPoint attachment if it has one, else the top of its box.
local function grabPointOf(item: Model): Vector3
	local cf, size = item:GetBoundingBox()
	local point = item:FindFirstChild("GrabPoint", true)
	local at = if point and point:IsA("Attachment") then (point :: Attachment).WorldPosition else (cf * CFrame.new(0, size.Y / 2, 0)).Position
	-- a big spook is bitten low enough that it hangs clear of the floor (Config/Carry.Dangle.MaxHangHeight)
	local bottom = cf.Position.Y - size.Y / 2
	return Vector3.new(at.X, math.min(at.Y, bottom + CarryConfig.Dangle.MaxHangHeight), at.Z)
end

-- Returns the item's root part (PrimaryPart, else its first part), or nil if it has no parts.
local function rootOf(item: Model): BasePart?
	return item.PrimaryPart or (item:FindFirstChildWhichIsA("BasePart", true) :: BasePart?)
end

-- Returns how far (studs) this item can be heard when it makes noise, from Config/Creatures. Relics are silent.
local function loudnessOf(item: Model): number
	local id = item:GetAttribute(CarryConfig.ItemIdAttribute)
	local creature = if type(id) == "string" then Creatures.ById[id] else nil
	return if creature then creature.Loudness else 0
end

-- Puts every part of a thrown item back in the normal collision group (it flew in the carried group so it passes dogs).
local function restoreGroups(item: Model)
	for _, d in item:GetDescendants() do
		if d:IsA("BasePart") then
			local part = d :: BasePart
			part.CollisionGroup = "Default"
			part.CustomPhysicalProperties = nil -- the grippy flight material comes off
		end
	end
end

-- Sets the jump height from the dog's config and what it carries now (server-set, so everyone agrees).
local function applyJump(player: Player)
	local humanoid = aliveHumanoid(player)
	if humanoid then
		local _, jump = CarryRules.multipliers(player:GetAttribute(CarryConfig.WeightAttribute) :: string?)
		humanoid.UseJumpPower = true
		humanoid.JumpPower = DogConfig.JumpPower * jump
	end
end

-- Drops whatever this player holds, right where it is. Safe to call when the mouth is already empty.
local function drop(player: Player)
	local h = held[player]
	if h == nil then
		return
	end
	held[player] = nil
	h.socket:Destroy()
	h.hang:Destroy()
	for part, was in h.saved do
		if part.Parent then
			part.CollisionGroup = was.group
			part.CustomPhysicalProperties = was.props
		end
	end
	local root = rootOf(h.item)
	if root and root.Parent and not root.Anchored then
		root:SetNetworkOwnershipAuto()
	end
	h.item:SetAttribute(CarryConfig.CarriedByAttribute, nil)
	player:SetAttribute(CarryConfig.MouthAttribute, nil)
	player:SetAttribute(CarryConfig.WeightAttribute, nil)
	applyJump(player)
	Net.Server.fireAll("CarryChanged", player.UserId, nil)
end

-- The rare-grab alarm (Config/Expedition.Alarm): the first time a rare spook (or the jackpot) is grabbed in a night, the squad's screens
-- show "RUN!" and ring a bell (Workspace attributes AlarmBy / AlarmItem / AlarmStamp, read by Pets/EscapeController) and the Lamplighter
-- hears a noise there. Sheet Pups stay quiet.
local function maybeAlarm(player: Player, item: Model, itemId: string)
	if Workspace:GetAttribute("RunState") ~= "Running" or item:GetAttribute("WasCarried") == true then
		return
	end
	local creature = Creatures.ById[itemId]
	if creature == nil then
		return -- relics never ring
	end
	local jackpot = item:GetAttribute(Fun.Jackpot.Attribute) == true
	local radius = Expedition.Alarm.Noise[creature.Rarity]
	if creature.Variant ~= nil then
		radius = math.max(radius or 0, Expedition.Alarm.Noise.Rare or 0) -- a Moonlit or Rainbow pet always rings, even a Common one
	end
	if radius == nil and not jackpot then
		return -- a Common spook: quiet
	end
	radius = radius or 0
	if jackpot then
		radius = math.max(radius, Expedition.Alarm.JackpotNoise)
	end
	if Workspace:GetAttribute("RunRookie") == true then
		radius *= Expedition.Alarm.RookieNoiseScale
	end
	Workspace:SetAttribute("AlarmBy", player.UserId)
	Workspace:SetAttribute("AlarmItem", itemId)
	Workspace:SetAttribute("AlarmJackpot", jackpot)
	Workspace:SetAttribute("AlarmStamp", Workspace:GetServerTimeNow())
	local root = rootOf(item)
	if root and radius > 0 then
		NoiseService.Emit(root.Position, radius, "Alarm")
	end
end

-- Puts the item in the dog's mouth: moves it under the jaw, joins it with a BallSocket, and marks who holds it.
local function attach(player: Player, item: Model, mouth: Attachment, itemId: string, weight: string)
	-- The hang point sits RopeLength above the grab point, so the item dangles a little below the mouth.
	local root = rootOf(item) :: BasePart
	local hang = Instance.new("Attachment")
	hang.Name = "CarryHang"
	hang.Parent = root
	hang.WorldPosition = grabPointOf(item) + Vector3.new(0, CarryConfig.Dangle.RopeLength, 0)

	-- Line the hang point up with the mouth before joining, so it doesn't snap across the room.
	local offset = mouth.WorldPosition - hang.WorldPosition
	item:PivotTo(item:GetPivot() + offset)

	local saved: { [BasePart]: { group: string, props: PhysicalProperties? } } = {}
	for _, d in item:GetDescendants() do
		if d:IsA("BasePart") then
			local part = d :: BasePart
			saved[part] = { group = part.CollisionGroup, props = part.CustomPhysicalProperties }
			part.Anchored = false
			part.CollisionGroup = CARRIED_GROUP
			part.CustomPhysicalProperties = PhysicalProperties.new(CarryConfig.CarriedDensity, 0.3, 0.2)
		end
	end

	flights[item] = nil -- caught in the air: no longer in flight
	item:SetAttribute("Thrown", nil)
	local socket = Instance.new("BallSocketConstraint")
	socket.Name = "CarrySocket"
	socket.Attachment0 = mouth
	socket.Attachment1 = hang
	socket.LimitsEnabled = true
	socket.UpperAngle = 75 -- swings, but never flips up over the dog's head
	socket.TwistLimitsEnabled = true
	socket.TwistLowerAngle = -CarryConfig.Dangle.TwistLimit
	socket.TwistUpperAngle = CarryConfig.Dangle.TwistLimit
	socket.MaxFrictionTorque = CarryConfig.Dangle.MaxFrictionTorque
	socket.Parent = hang

	root:SetNetworkOwner(player)
	held[player] = { item = item, socket = socket, hang = hang, saved = saved, nextNoise = os.clock() + CarryConfig.Noise.Interval }
	item:SetAttribute(CarryConfig.CarriedByAttribute, player.UserId)
	maybeAlarm(player, item, itemId)
	item:SetAttribute("WasCarried", true) -- only carried things can bank by landing at the boat (ExpeditionService)
	player:SetAttribute(CarryConfig.MouthAttribute, itemId)
	player:SetAttribute(CarryConfig.WeightAttribute, weight)
	applyJump(player)
	Net.Server.fireAll("CarryChanged", player.UserId, itemId)
end

-- Handles one grab request: every rule is checked here, whatever the client already checked.
local function onGrab(player: Player, item: Model)
	local humanoid = aliveHumanoid(player)
	local mouth = mouthOf(player)
	local now = os.clock()
	local valid = item:IsDescendantOf(Workspace) and CollectionService:HasTag(item, CarryConfig.Tag) and rootOf(item) ~= nil
	local itemId = if valid then item:GetAttribute(CarryConfig.ItemIdAttribute) else nil
	local root = if humanoid then (humanoid.Parent :: Model).PrimaryPart else nil
	-- Your screen picked this item a moment ago; since then you (and maybe it) moved. Forgive that much, so a highlighted item is never "too far".
	local itemRoot = if valid then rootOf(item) else nil
	local moved = (if root then root.AssemblyLinearVelocity.Magnitude else 0) + (if itemRoot then itemRoot.AssemblyLinearVelocity.Magnitude else 0)
	local rawDistance = if mouth and valid then (grabPointOf(item) - mouth.WorldPosition).Magnitude else math.huge
	local distance = math.max(0, rawDistance - moved * CarryConfig.LagGrace)

	if valid and item:GetAttribute(Cages.CagedAttribute) == true then
		return -- still locked in its cage: unlock it first (CageService)
	end
	local ok, reason = CarryRules.canGrab({
		alive = humanoid ~= nil and mouth ~= nil,
		mouthFull = held[player] ~= nil,
		sinceLast = now - (lastAction[player] or -math.huge),
		speed = if root then root.AssemblyLinearVelocity.Magnitude else 0,
		distance = distance,
		itemId = if type(itemId) == "string" then itemId else nil,
		carriedBy = if valid then item:GetAttribute(CarryConfig.CarriedByAttribute) :: number? else nil,
	})
	if not ok then
		if CarryRules.shouldShow(reason) then
			Net.Server.fire(player, "CarryRefused", reason)
		end
		return
	end
	lastAction[player] = now
	local id = itemId :: string
	attach(player, item, mouth :: Attachment, id, (CarryRules.weightOf(id) :: any) :: string)
end

-- Handles RequestToss(charge 0..1): a tiny charge drops the item, a bigger one throws it ahead and up.
local function onToss(player: Player, charge: number)
	local h = held[player]
	local now = os.clock()
	-- A toss right after a grab is fine (a short hold, or Q pressed as you grab): only a double toss is ignored.
	if h == nil or now - (lastToss[player] or -math.huge) < 0.2 then
		return
	end
	lastToss[player] = now
	lastAction[player] = now
	if not CarryRules.isThrow(charge) then
		drop(player)
		return
	end
	local character = player.Character
	local dogRoot = if character then character.PrimaryPart else nil
	local root = rootOf(h.item)
	if dogRoot == nil or root == nil then
		drop(player)
		return
	end
	local item = h.item
	local flatSpeed, upSpeed = CarryRules.tossComponents(charge, player:GetAttribute(CarryConfig.WeightAttribute) :: string?)
	local look = dogRoot.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	local dir = if flat.Magnitude > 0.01 then flat.Unit else look
	local mouth = mouthOf(player)
	local launch = if mouth then mouth.WorldPosition else dogRoot.Position
	-- Walking: the server sees the dog a little behind where its screen is, and a walking dog outruns a slow lob. So the throw starts a
	-- little ahead and keeps the dog's own forward speed (never less than standing still).
	local dogVelocity: Vector3 = dogRoot.AssemblyLinearVelocity
	local carried = math.max(0, dogVelocity.X * dir.X + dogVelocity.Z * dir.Z)
	launch = launch + dir * math.min(carried, 30) * CarryConfig.Toss.WalkLead
	drop(player) -- lets go of the item (restores its physics); we then fling it
	-- Throw from the mouth: lift the item so its grab point sits just ahead of the mouth, still. A big item hangs low and swinging,
	-- so without this a Heavy toss started from below the dog's chin, mid-swing, and the aim arc didn't match.
	local pivot: any = item
	pivot:PivotTo(pivot:GetPivot() + (launch + dir * 1.2 - grabPointOf(item)))
	root.AssemblyAngularVelocity = Vector3.zero
	-- In the air it passes through dogs (it can only be CAUGHT by a mouth) but still hits the world.
	for _, d in item:GetDescendants() do
		if d:IsA("BasePart") then
			local part = d :: BasePart
			part.CollisionGroup = "PetsCarried"
		end
	end
	-- Grippy and not bouncy in the air, so a heavy item lands where the arc ends instead of rolling off (taken off at the landing).
	for _, d in item:GetDescendants() do
		if d:IsA("BasePart") then
			(d :: BasePart).CustomPhysicalProperties = PhysicalProperties.new(0.7, 1.5, 0.05)
		end
	end
	local velocity = dir * (flatSpeed + carried) + Vector3.new(0, upSpeed, 0)
	root.AssemblyLinearVelocity = velocity
	root:SetNetworkOwner(nil) -- the server runs the flight, so nobody can steer or cheat it
	item:SetAttribute("Thrown", true)
	flights[item] = { item = item, root = root, thrower = player, since = now, velocity = velocity, origin = root.Position, left = false }
end

-- Runs every frame: catches items in flight with an empty mouth, ends flights that landed, makes carried noise.
local function onFrame(dt: number)
	local now = os.clock()
	for item, flight in flights do
		local root = flight.root
		if root.Parent == nil then
			flights[item] = nil
		else
			local time = now - flight.since
			local caught = false
			-- The hand-off of the item's physics from the thrower to the server can freeze it for a moment: push it again.
			if time < 0.8 and (root.Position - flight.origin).Magnitude < 1.5 and root.AssemblyLinearVelocity.Magnitude < 8 then
				root.AssemblyLinearVelocity = flight.velocity
			end
			-- Heavy things must not roll away: a quick brake while it is on the ground, and limited spin in the air.
			local av = root.AssemblyAngularVelocity
			if av.Magnitude > 8 then
				root.AssemblyAngularVelocity = av.Unit * 8
			end
			if time > 0.25 then
				local params = RaycastParams.new()
				params.FilterType = Enum.RaycastFilterType.Exclude
				params.FilterDescendantsInstances = { item :: any }
				if Workspace:Raycast(root.Position, Vector3.new(0, -(root.Size.Y / 2 + 0.8), 0), params) then
					local brake = math.exp(-6 * dt)
					local v = root.AssemblyLinearVelocity
					root.AssemblyLinearVelocity = Vector3.new(v.X * brake, v.Y, v.Z * brake)
					root.AssemblyAngularVelocity = root.AssemblyAngularVelocity * brake
				end
			end
			local id = item:GetAttribute(CarryConfig.ItemIdAttribute)
			local weight = if type(id) == "string" then CarryRules.weightOf(id) else nil
			if weight then
				for _, player in Players:GetPlayers() do
					local mouth = mouthOf(player)
					if mouth and held[player] == nil and aliveHumanoid(player) then
						local distance = (root.Position - mouth.WorldPosition).Magnitude
						local isThrower = player == flight.thrower
						if isThrower and distance > CarryConfig.Toss.CatchRadius + 2 then
							flight.left = true -- it has flown clear of the thrower's own mouth
						end
						-- The thrower can't catch their own toss until it has left their mouth (not just after a fixed time).
						local flightTime = if isThrower and not flight.left then 0 else time
						if CarryRules.canCatch({ mouthFull = false, distance = distance, flightTime = flightTime, isThrower = isThrower }) then
							restoreGroups(item) -- attach saves the groups it finds, so put them right first
							attach(player, item, mouth, id :: string, weight)
							caught = true
							airCatchBonus(player, flight.thrower)
							break
						end
					end
				end
			end
			if not caught and CarryRules.hasLanded(root.AssemblyLinearVelocity.Magnitude, time) then
				flights[item] = nil
				item:SetAttribute("Thrown", nil)
				restoreGroups(item)
				root:SetNetworkOwnershipAuto()
				NoiseService.Emit(root.Position, loudnessOf(item), tostring(id)) -- a loud creature hits the floor
			end
		end
	end
	for player, h in held do
		if now >= h.nextNoise then
			h.nextNoise = now + CarryConfig.Noise.Interval
			local character = player.Character
			local dogRoot = if character then character.PrimaryPart else nil
			if dogRoot then
				NoiseService.Emit(dogRoot.Position, loudnessOf(h.item) * ProgressionRules.noise(ProgressionService.perksOf(player)), tostring(h.item:GetAttribute(CarryConfig.ItemIdAttribute)))
			end
		end
	end
end

-- Puts a fresh dog's parts in the dog collision group, so carried items never push their carrier.
local function groupCharacter(character: Model)
	for _, d in character:GetDescendants() do
		if d:IsA("BasePart") then
			local part = d :: BasePart
			part.CollisionGroup = DOG_GROUP
		end
	end
end

-- Starts watching one player: drop on death or respawn, group their dog's parts.
local function track(player: Player)
	player.CharacterAdded:Connect(function(character: Model)
		drop(player) -- the old body is gone; whatever it held falls where it was
		groupCharacter(character)
		local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
		if humanoid then
			humanoid.Died:Connect(function()
				drop(player)
			end)
		end
	end)
	if player.Character then
		groupCharacter(player.Character)
	end
end

-- Init: collision groups and the three remotes. Must not yield.
function CarryService:Init()
	PhysicsService:RegisterCollisionGroup(DOG_GROUP)
	PhysicsService:RegisterCollisionGroup(CARRIED_GROUP)
	PhysicsService:CollisionGroupSetCollidable(DOG_GROUP, CARRIED_GROUP, false)

	Net.Server.on("RequestGrab", Remotes.RequestGrab, onGrab)
	Net.Server.on("RequestToss", Remotes.RequestToss, onToss)
	Net.Server.on("RequestDrop", Remotes.RequestDrop, function(player: Player)
		if held[player] == nil then
			return
		end
		local now = os.clock()
		if now - (lastAction[player] or -math.huge) < CarryConfig.GrabCooldown then
			return -- a double tap right after grabbing: ignore, don't spit it straight out
		end
		lastAction[player] = now
		drop(player)
	end)
end

-- Start: tracks everyone, drops for players who leave, and runs the per-frame catch and noise loop. May yield.
function CarryService:Start()
	RunService.Heartbeat:Connect(onFrame)
	Players.PlayerAdded:Connect(track)
	for _, player in Players:GetPlayers() do
		track(player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		airCatches[player] = nil
		drop(player)
		lastAction[player] = nil
		lastToss[player] = nil
	end)
end

-- Returns the item in this player's mouth, or nil.
-- A new night: everyone's mid-air catch bonus count starts again.
function CarryService.resetNight()
	table.clear(airCatches)
end

function CarryService.carriedItem(player: Player): Model?
	local h = held[player]
	return if h then h.item else nil
end

-- Banking: lets go of the item in this player's mouth and removes it from the world. Returns its id, or nil if the mouth was empty.
function CarryService.consume(player: Player): string?
	local h = held[player]
	if h == nil then
		return nil
	end
	local item = h.item
	local id = item:GetAttribute(CarryConfig.ItemIdAttribute)
	drop(player)
	item:Destroy()
	return if type(id) == "string" then id else nil
end

-- Makes one player let go of what they carry, where they are (the Lamplighter caught them).
function CarryService.dropFor(player: Player)
	drop(player)
end

-- Whoever holds this item lets go of it (a friend's spirit that is about to vanish because they were revived another way).
function CarryService.releaseItem(item: Instance)
	for player, h in held do
		if h.item == item then
			drop(player)
		end
	end
	flights[item :: any] = nil
end

-- Everyone lets go (the end of a run, before items are cleared).
function CarryService.dropEveryone()
	for player in held do
		drop(player)
	end
end

-- True if this player has something in their mouth (for other services, e.g. banking in Batch 4).
function CarryService.isCarrying(player: Player): boolean
	return held[player] ~= nil
end

return CarryService
