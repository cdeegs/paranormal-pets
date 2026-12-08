--!strict
-- CarryService: who is carrying what (Batch 2). The server decides everything:
--   * RequestGrab(model): refused unless the item is real, free, within GrabRange of YOUR mouth, your mouth is empty,
--     you are not moving faster than a dog can, and you are not spamming (Shared/Pets/CarryRules).
--   * The item hangs from the Jaw's MouthAttachment on its own BallSocketConstraint (authored disabled in the item model
--     by builders/60_placeholder_items; this service only points it at your mouth and turns it on).
--   * A full mouth is the Player attribute Config/Carry.MouthAttribute (item id). The weight class goes in
--     Config/Carry.WeightAttribute, which DogService (server) and DogController (your screen) turn into a slowdown.
--   * Dropping, dying, respawning or leaving all let go of the item.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CarryConfig = require(ReplicatedStorage.Shared.Config.Carry)
local Creatures = require(ReplicatedStorage.Shared.Config.Creatures)
local Relics = require(ReplicatedStorage.Shared.Config.Relics)
local CarryRules = require(ReplicatedStorage.Shared.Pets.CarryRules)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)

type Held = { item: any, constraint: any, body: any }

local CarryService = {}

local held: { [Player]: Held } = {}
local lastAction: { [Player]: number } = {}

-- Returns the weight class of an item model from Config (the model's own attributes are never trusted), or nil.
local function weightOf(item: any): string?
	local id = item:GetAttribute("ItemId")
	if type(id) ~= "string" then
		return nil
	end
	local creature = Creatures.ById[id]
	if creature then
		return creature.Weight
	end
	for _, relic in Relics.List do
		if relic.Id == id then
			return relic.Weight
		end
	end
	return nil
end

-- Returns the player's MouthAttachment (on the Jaw), or nil without a character.
local function mouthOf(player: Player): any?
	local character = player.Character
	local jaw = if character then character:FindFirstChild("Jaw") else nil
	return if jaw then (jaw :: any):FindFirstChild("MouthAttachment") else nil
end

-- Lets go of whatever this player carries. forwardNudge pushes it a little ahead of the dog.
local function release(player: Player, forwardNudge: boolean)
	local entry = held[player]
	if entry == nil then
		return
	end
	held[player] = nil
	entry.constraint.Enabled = false
	entry.constraint.Attachment1 = nil
	entry.item:SetAttribute("CarrierUserId", nil)
	if entry.body.Parent then
		entry.body.CanCollide = true
		entry.body:SetNetworkOwnershipAuto()
		local root = if player.Character then player.Character:FindFirstChild("HumanoidRootPart") else nil
		if forwardNudge and root then
			entry.body.AssemblyLinearVelocity = (root :: any).CFrame.LookVector * CarryConfig.DropForwardSpeed
		end
	end
	player:SetAttribute(CarryConfig.MouthAttribute, nil)
	player:SetAttribute(CarryConfig.WeightAttribute, nil)
	Net.Server.fireAll("CarryChanged", player.UserId, nil)
end

-- Puts the item in the player's mouth: moves it under the Jaw, points its constraint at the mouth, hands physics to
-- the carrier so the swing is smooth on their screen, and tells everyone.
local function attach(player: Player, item: any, mouth: any, weight: string)
	local body = item.PrimaryPart
	local constraint = item:FindFirstChild("Dangle", true)
	local grabPoint = item:FindFirstChild("GrabPoint", true)
	if body == nil or constraint == nil or grabPoint == nil then
		warn(`[CarryService] {item:GetFullName()} needs a PrimaryPart, a GrabPoint attachment and a Dangle constraint`)
		return
	end
	body.CFrame = CFrame.new((mouth.WorldPosition - grabPoint.Position) :: Vector3) -- hang straight down from the mouth
	body.AssemblyLinearVelocity = Vector3.zero
	body.CanCollide = false
	constraint.Attachment0 = grabPoint
	constraint.Attachment1 = mouth
	constraint.LimitsEnabled = true
	constraint.UpperAngle = CarryConfig.Dangle.SwingLimit
	constraint.TwistLimitsEnabled = true
	constraint.TwistLowerAngle = -CarryConfig.Dangle.TwistLimit
	constraint.TwistUpperAngle = CarryConfig.Dangle.TwistLimit
	constraint.MaxFrictionTorque = CarryConfig.Dangle.MaxFrictionTorque
	constraint.Enabled = true
	body:SetNetworkOwner(player)

	held[player] = { item = item, constraint = constraint, body = body }
	item:SetAttribute("CarrierUserId", player.UserId)
	player:SetAttribute(CarryConfig.MouthAttribute, item:GetAttribute("ItemId"))
	player:SetAttribute(CarryConfig.WeightAttribute, weight)
	Net.Server.fireAll("CarryChanged", player.UserId, item:GetAttribute("ItemId"))
end

-- Handles RequestGrab: every rule is checked here, never on the client.
local function onGrab(player: Player, target: any)
	local now = os.clock()
	local since = now - (lastAction[player] or -math.huge)
	lastAction[player] = now

	local mouth = mouthOf(player)
	local root = if player.Character then player.Character:FindFirstChild("HumanoidRootPart") else nil
	if mouth == nil or root == nil or target.PrimaryPart == nil then
		return
	end
	local weight = weightOf(target)
	local grabbable = target.Parent ~= nil and CollectionService:HasTag(target, CarryConfig.TagName)
	local distance = (target.PrimaryPart.Position - mouth.WorldPosition).Magnitude
	local ok, reason = CarryRules.canGrab({
		itemKnown = grabbable and weight ~= nil,
		itemCarried = target:GetAttribute("CarrierUserId") ~= nil,
		mouthFull = held[player] ~= nil,
		distance = distance,
		speed = (root :: any).AssemblyLinearVelocity.Magnitude,
		sinceLastAction = since,
	}, CarryConfig)
	if not ok then
		-- Too far or too fast from a normal client means lag; only a clearly impossible grab counts against the player.
		if reason == "too_far" and distance > CarryConfig.GrabRange * 3 then
			Net.Server.violation(player, "grab far away item")
		end
		return
	end
	attach(player, target, mouth, weight :: string)
end

-- Handles RequestDrop.
local function onDrop(player: Player)
	local now = os.clock()
	if now - (lastAction[player] or -math.huge) < CarryConfig.GrabCooldown then
		return
	end
	lastAction[player] = now
	release(player, true)
end

-- Starts watching a player so their item is let go if they die, respawn or leave.
local function track(player: Player)
	player.CharacterRemoving:Connect(function()
		release(player, false)
	end)
end

-- Init: connects the remotes. Must not yield.
function CarryService:Init()
	Net.Server.on("RequestGrab", Remotes.RequestGrab, onGrab)
	Net.Server.on("RequestDrop", Remotes.RequestDrop, onDrop)
end

-- Start: tracks everyone who is here or arrives later.
function CarryService:Start()
	Players.PlayerAdded:Connect(track)
	for _, player in Players:GetPlayers() do
		track(player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		release(player, false)
		lastAction[player] = nil
	end)
end

return CarryService
