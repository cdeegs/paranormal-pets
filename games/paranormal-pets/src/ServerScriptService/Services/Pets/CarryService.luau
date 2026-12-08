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
-- Batch 3 adds toss and catch on top of grab and drop.
local CollectionService = game:GetService("CollectionService")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CarryConfig = require(ReplicatedStorage.Shared.Config.Carry)
local DogConfig = require(ReplicatedStorage.Shared.Config.Dog)
local CarryRules = require(ReplicatedStorage.Shared.Pets.CarryRules)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)

local DOG_GROUP = "PetsDogs"
local CARRIED_GROUP = "PetsCarried"

type Held = {
	item: Model,
	socket: BallSocketConstraint,
	hang: Attachment, -- made on the item; removed on drop
	saved: { [BasePart]: { group: string, props: PhysicalProperties? } }, -- restored on drop
}

local CarryService = {}

local held: { [Player]: Held } = {}
local lastAction: { [Player]: number } = {} -- os.clock() of the last accepted grab or drop

-- Returns the dog's MouthAttachment, or nil while it has no character or no Jaw.
local function mouthOf(player: Player): Attachment?
	local character = player.Character
	local jaw = if character then character:FindFirstChild("Jaw") else nil
	local mouth = if jaw then jaw:FindFirstChild("MouthAttachment") else nil
	return if mouth and mouth:IsA("Attachment") then mouth else nil
end

-- Returns the living Humanoid of the player's dog, or nil.
local function aliveHumanoid(player: Player): Humanoid?
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if humanoid and humanoid.Health > 0 then
		return humanoid
	end
	return nil
end

-- Returns the point an item is grabbed by: its GrabPoint attachment if it has one, else the top of its box.
local function grabPointOf(item: Model): Vector3
	local point = item:FindFirstChild("GrabPoint", true)
	if point and point:IsA("Attachment") then
		return point.WorldPosition
	end
	local cf, size = item:GetBoundingBox()
	return (cf * CFrame.new(0, size.Y / 2, 0)).Position
end

-- Returns the item's root part (PrimaryPart, else its first part), or nil if it has no parts.
local function rootOf(item: Model): BasePart?
	return item.PrimaryPart or item:FindFirstChildWhichIsA("BasePart", true)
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
			saved[d] = { group = d.CollisionGroup, props = d.CustomPhysicalProperties }
			d.Anchored = false
			d.CollisionGroup = CARRIED_GROUP
			d.CustomPhysicalProperties = PhysicalProperties.new(CarryConfig.CarriedDensity, 0.3, 0.2)
		end
	end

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
	held[player] = { item = item, socket = socket, hang = hang, saved = saved }
	item:SetAttribute(CarryConfig.CarriedByAttribute, player.UserId)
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

	local ok, reason = CarryRules.canGrab({
		alive = humanoid ~= nil and mouth ~= nil,
		mouthFull = held[player] ~= nil,
		sinceLast = now - (lastAction[player] or -math.huge),
		speed = if root then root.AssemblyLinearVelocity.Magnitude else 0,
		distance = if mouth and valid then (grabPointOf(item) - mouth.WorldPosition).Magnitude else math.huge,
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
	attach(player, item, mouth :: Attachment, id, CarryRules.weightOf(id) :: string)
end

-- Puts a fresh dog's parts in the dog collision group, so carried items never push their carrier.
local function groupCharacter(character: Model)
	for _, d in character:GetDescendants() do
		if d:IsA("BasePart") then
			d.CollisionGroup = DOG_GROUP
		end
	end
end

-- Starts watching one player: drop on death or respawn, group their dog's parts.
local function track(player: Player)
	player.CharacterAdded:Connect(function(character: Model)
		drop(player) -- the old body is gone; whatever it held falls where it was
		groupCharacter(character)
		local humanoid = character:WaitForChild("Humanoid", 10)
		if humanoid and humanoid:IsA("Humanoid") then
			humanoid.Died:Connect(function()
				drop(player)
			end)
		end
	end)
	if player.Character then
		groupCharacter(player.Character)
	end
end

-- Init: collision groups and the two remotes. Must not yield.
function CarryService:Init()
	PhysicsService:RegisterCollisionGroup(DOG_GROUP)
	PhysicsService:RegisterCollisionGroup(CARRIED_GROUP)
	PhysicsService:CollisionGroupSetCollidable(DOG_GROUP, CARRIED_GROUP, false)

	Net.Server.on("RequestGrab", Remotes.RequestGrab, onGrab)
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

-- Start: tracks everyone, and drops for players who leave. May yield.
function CarryService:Start()
	Players.PlayerAdded:Connect(track)
	for _, player in Players:GetPlayers() do
		track(player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		drop(player)
		lastAction[player] = nil
	end)
end

-- True if this player has something in their mouth (for other services, e.g. banking in Batch 4).
function CarryService.isCarrying(player: Player): boolean
	return held[player] ~= nil
end

return CarryService
