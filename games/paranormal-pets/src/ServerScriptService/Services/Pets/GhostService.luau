--!strict
-- GhostService: caught players become ghosts who float and ping (Batch 6).
--   * Friend rescue (Config/Expedition.Rescue): in a squad, a caught dog leaves a glowing spirit where it was caught. A friend carries it
--     to the boat (ExpeditionService banks it as a rescue) and the ghost is back on its paws on the boat.
--   * A ghost is a Player attribute (Ghost = true). It floats FloatHeight studs up, is see-through, moves at FloatSpeed, drops
--     what it carried, and can't grab, bark or be seen by the Lamplighter. CarryService, DogService and LamplighterService check isGhost.
--   * Ghosts ping: RequestPing(position) shows a marker for the whole squad for PingLifetime seconds (a cooldown applies). Ghosts only.
--   * ExpeditionService ends the run when every player is a ghost, and calls reviveAll() when the next run is about to start.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DogConfig = require(ReplicatedStorage.Shared.Config.Dog)
local LampConfig = require(ReplicatedStorage.Shared.Config.Lamplighter)
local MapPlaces = require(ReplicatedStorage.Shared.Pets.MapPlaces)
local Expedition = require(ReplicatedStorage.Shared.Config.Expedition)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local CarryService = require(script.Parent.CarryService)
local CageService = require(script.Parent.CageService)
local DataService = require(script.Parent.Parent.DataService)

local CollectionService = game:GetService("CollectionService")
local CarryConfig = require(ReplicatedStorage.Shared.Config.Carry)
local CagesConfig = require(ReplicatedStorage.Shared.Config.Cages)

local GhostService = {}

local lastPing: { [Player]: number } = {}
local spirits: { [Player]: Model } = {} -- the spirit each caught dog left behind (Config/Expedition.Rescue)

-- Removes this player's spirit (they are back on their paws some other way, or the night is over).
local function removeSpirit(player: Player)
	local spirit = spirits[player]
	spirits[player] = nil
	if spirit then
		CarryService.releaseItem(spirit)
		spirit:Destroy()
	end
end

-- How many dogs are in the map right now.
local function dogsInMap(): number
	local n = 0
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("InMap") == true then
			n += 1
		end
	end
	return n
end

-- Makes the glowing spirit a friend can carry to the boat: a little see-through ghost ball with a collar, eyes and the dog's name.
local function makeSpirit(player: Player, position: Vector3): Model?
	local live = Workspace:FindFirstChild("Live")
	local items = if live then live:FindFirstChild("Items") else nil
	if items == nil then
		return nil
	end
	local color = Expedition.Rescue.Color
	local model = Instance.new("Model")
	model.Name = "Spirit"
	local body = Instance.new("Part")
	body.Name = "Body"
	body.Shape = Enum.PartType.Ball
	body.Size = Vector3.new(2, 2, 2)
	body.Material = Enum.Material.Neon
	body.Color = color
	body.Transparency = 0.3
	body.Anchored = true -- floats where the dog was caught until someone picks it up
	body.CanCollide = true
	body.CastShadow = false
	body.CustomPhysicalProperties = PhysicalProperties.new(0.7, 1, 0, 1, 1) -- grippy: it doesn't roll away when dropped
	body.CFrame = CFrame.new(position)
	body.Parent = model
	local function stuck(part: BasePart)
		part.Anchored = false
		part.CanCollide = false
		part.CanQuery = false
		part.Massless = true
		part.CastShadow = false
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = body
		weld.Part1 = part
		weld.Parent = part
		part.Parent = model
	end
	local collar = Instance.new("Part")
	collar.Name = "Collar"
	collar.Shape = Enum.PartType.Cylinder
	collar.Size = Vector3.new(0.35, 2.15, 2.15)
	collar.Material = Enum.Material.SmoothPlastic
	collar.Color = Color3.fromRGB(235, 70, 90)
	collar.CFrame = body.CFrame * CFrame.new(0, -0.35, 0) * CFrame.Angles(0, 0, math.rad(90))
	stuck(collar)
	local tag = Instance.new("Part")
	tag.Name = "Tag"
	tag.Shape = Enum.PartType.Ball
	tag.Size = Vector3.new(0.45, 0.45, 0.45)
	tag.Material = Enum.Material.Neon
	tag.Color = Color3.fromRGB(255, 214, 90)
	tag.CFrame = body.CFrame * CFrame.new(0, -0.6, -1.05)
	stuck(tag)
	for _, side in { -1, 1 } do
		local eye = Instance.new("Part")
		eye.Name = "Eye"
		eye.Shape = Enum.PartType.Ball
		eye.Size = Vector3.new(0.35, 0.45, 0.35)
		eye.Material = Enum.Material.SmoothPlastic
		eye.Color = Color3.fromRGB(30, 40, 60)
		eye.CFrame = body.CFrame * CFrame.new(side * 0.35, 0.25, -0.88)
		stuck(eye)
	end
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 12
	light.Brightness = 1.6
	light.Parent = body
	local grab = Instance.new("Attachment")
	grab.Name = "GrabPoint"
	grab.Position = Vector3.new(0, 1, 0)
	grab.Parent = body
	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Rate = 6
	sparkle.Lifetime = NumberRange.new(1, 1.6)
	sparkle.Speed = NumberRange.new(0.5, 1.5)
	sparkle.SpreadAngle = Vector2.new(180, 180)
	sparkle.Size = NumberSequence.new(0.35, 0)
	sparkle.LightEmission = 1
	sparkle.Color = ColorSequence.new(color)
	sparkle.Parent = body
	local gui = Instance.new("BillboardGui")
	gui.Name = "SpiritLabel"
	gui.Size = UDim2.fromOffset(220, 56)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 2.6, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = Expedition.Rescue.LabelDistance
	gui.Parent = body
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
	label.TextScaled = true
	label.TextColor3 = color
	label.TextStrokeTransparency = 0.2
	label.Text = `{player.DisplayName}\nCarry me to the boat!`
	label.Parent = gui
	model.PrimaryPart = body
	model:SetAttribute(CarryConfig.ItemIdAttribute, Expedition.Rescue.ItemId)
	model:SetAttribute("SpiritOf", player.UserId)
	CollectionService:AddTag(model, CarryConfig.Tag)
	model.Parent = items
	return model
end

-- True if this player is a ghost right now.
function GhostService.isGhost(player: Player): boolean
	return player:GetAttribute("Ghost") == true
end

-- Gives the character the ghost look and float. Safe to call again (a respawned ghost gets it back).
local function applyLook(player: Player)
	local character = player.Character
	local humanoid: any = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if character == nil or humanoid == nil then
		return
	end
	humanoid.HipHeight = DogConfig.HipHeight + Expedition.Ghost.FloatHeight
	humanoid.WalkSpeed = Expedition.Ghost.FloatSpeed
	for _, d in character:GetDescendants() do
		if d:IsA("BasePart") and (d :: BasePart).Transparency < 1 then
			if d:GetAttribute("GhostOrigT") == nil then
				d:SetAttribute("GhostOrigT", (d :: BasePart).Transparency)
			end
			(d :: BasePart).Transparency = Expedition.Ghost.Transparency
		end
	end
end

-- Turns a player into a ghost: they let go of what they carry, and everyone sees the poof. Does nothing if they already are one.
function GhostService.makeGhost(player: Player)
	if GhostService.isGhost(player) then
		return
	end
	local held = CarryService.carriedItem(player)
	CarryService.dropFor(player)
	if held and Workspace:GetAttribute("RunState") == "Running" then
		CageService.relock(held) -- the pet goes back into its cage (Config/MapRules.RecageOnCatch): a catch costs you the pet
	end
	local character = player.Character
	local humanoid: any = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if humanoid and humanoid.SeatPart then
		humanoid.Sit = false -- a caught dog at the helm lets go of the boat
	end
	local root: any = if character then character:FindFirstChild("HumanoidRootPart") else nil
	local caughtAt: Vector3? = if root then root.Position else nil
	player:SetAttribute("Ghost", true)
	Net.Server.fireAll("BecameGhost", player.UserId)
	applyLook(player)
	-- In a squad, leave a spirit a friend can carry to the boat (a lone dog is back on its paws by itself in a few seconds).
	if caughtAt and dogsInMap() > 1 and Workspace:GetAttribute("RunState") == "Running" then
		removeSpirit(player)
		local spirit = makeSpirit(player, caughtAt + Vector3.new(0, 0.5, 0))
		if spirit then
			spirits[player] = spirit
			Net.Server.fire(player, "Notify", "Caught! A friend can carry your spirit to the boat.", "Info")
			for _, p in Players:GetPlayers() do
				if p ~= player and p:GetAttribute("InMap") == true and not GhostService.isGhost(p) then
					Net.Server.fire(p, "Notify", `Carry {player.DisplayName}'s spirit to the boat!`, "Info")
				end
			end
		end
	end
	-- A Revive bought earlier that couldn't be used then is spent now: back on your paws in a moment (the night waits for it).
	if GhostService.canBuyRevive(player) and GhostService.useReviveToken(player) then
		player:SetAttribute("ReviveSoon", true)
		Net.Server.fire(player, "Notify", "Using your saved Revive...", "Good")
		task.delay(LampConfig.SavedReviveDelay, function()
			player:SetAttribute("ReviveSoon", nil)
			if player.Parent == Players then
				GhostService.reviveOne(player)
			end
		end)
	end
end

-- Saved Revives (a paid Revive that had nothing to revive is kept for next time, never wasted). Saved in PlayerData.Pets.
function GhostService.reviveTokens(player: Player): number
	local data: any = DataService.Get(player)
	local pets = if data then data.Pets else nil
	return if pets and type(pets.ReviveTokens) == "number" then pets.ReviveTokens else 0
end

function GhostService.addReviveToken(player: Player): boolean
	local data: any = DataService.Get(player)
	local pets = if data then data.Pets else nil
	if pets == nil then
		return false
	end
	pets.ReviveTokens = GhostService.reviveTokens(player) + 1
	DataService.Replicate(player, "Pets")
	return true
end

function GhostService.useReviveToken(player: Player): boolean
	if player:GetAttribute("InMap") ~= true or Workspace:GetAttribute("RunState") ~= "Running" then
		return false
	end
	local have = GhostService.reviveTokens(player)
	if have <= 0 then
		return false
	end
	local data: any = DataService.Get(player)
	data.Pets.ReviveTokens = have - 1
	DataService.Replicate(player, "Pets")
	return true
end

-- True when a paid Revive can actually be used right now: you are a ghost in a running night and another dog is still in the map
-- (a lone dog is revived for free after a few seconds).
function GhostService.canBuyRevive(player: Player): boolean
	if not GhostService.isGhost(player) or player:GetAttribute("InMap") ~= true or Workspace:GetAttribute("RunState") ~= "Running" then
		return false
	end
	local dogs = 0
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("InMap") == true then
			dogs += 1
		end
	end
	return dogs > 1
end

-- Returns the cage standing over this point, or nil. Cages stand on the same pet spots a revived dog wakes at, and a ghost can float
-- into one, so a dog must be checked before it is back on its paws (v163 review: a dog woke up locked inside a cage until sunrise).
local function cageOver(position: Vector3): any
	local live = Workspace:FindFirstChild("Live")
	local cages = if live then live:FindFirstChild(CagesConfig.FolderName) else nil
	if cages == nil then
		return nil
	end
	for _, cage in cages:GetChildren() do
		if cage:IsA("Model") then
			local at = cage:GetPivot().Position
			if Vector3.new(position.X - at.X, 0, position.Z - at.Z).Magnitude < CagesConfig.KeepClear and math.abs(position.Y - at.Y) < 12 then
				return cage
			end
		end
	end
	return nil
end

-- If the dog is inside a cage, puts it down in front of the cage door instead.
local function stepOutOfCage(character: any)
	local root: any = character.PrimaryPart
	local cage: any = if root then cageOver(root.Position) else nil
	if cage == nil then
		return
	end
	local front: CFrame = cage:GetPivot()
	local width = (cage:GetAttribute("InnerWidth") or 5) * cage:GetScale()
	local spot = front.Position + front.LookVector * (width / 2 + CagesConfig.KeepClear)
	character:PivotTo(CFrame.new(spot.X, front.Position.Y + 3, spot.Z) * root.CFrame.Rotation)
end

-- A revived dog that floats right next to the Lamplighter wakes up at the nearest loot spot at least ReviveDistance from him
-- (so it isn't caught again on the spot). Loot spots are on real floors inside the map (Pets/MapPlaces). Spots with a cage on them are skipped.
local function moveAwayFromHim(character: any)
	local live = Workspace:FindFirstChild("Live")
	local lamp: any = if live then live:FindFirstChild("Lamplighter") else nil
	local root: any = character.PrimaryPart
	local lampRoot: any = if lamp then (lamp.PrimaryPart or lamp:FindFirstChildWhichIsA("BasePart")) else nil
	if root == nil or lampRoot == nil or (root.Position - lampRoot.Position).Magnitude >= LampConfig.ReviveDistance then
		return
	end
	local spawns = MapPlaces.spawns(MapPlaces.runMap())
	local best: any = nil
	local bestD = math.huge
	for _, folderName in { "Creature", "Relic" } do
		local folder = if spawns then spawns:FindFirstChild(folderName) else nil
		if folder then
			for _, child in folder:GetChildren() do
				local p: any = child
				if p:IsA("BasePart") then
					local fromHim = (p.Position - lampRoot.Position).Magnitude
					local fromMe = (p.Position - root.Position).Magnitude
					if fromHim >= LampConfig.ReviveDistance and fromMe < bestD and cageOver(p.Position) == nil then
						best, bestD = p.Position, fromMe
					end
				end
			end
		end
	end
	if best then
		local spot: Vector3 = best
		character:PivotTo(CFrame.new(spot + Vector3.new(0, 3, 0)) * root.CFrame.Rotation)
	end
end

-- A paid revive: a ghost in a running night becomes a dog again where it floats. Returns false if there was nothing to revive.
function GhostService.reviveOne(player: Player): boolean
	if not GhostService.isGhost(player) or player:GetAttribute("InMap") ~= true or Workspace:GetAttribute("RunState") ~= "Running" then
		return false
	end
	local character = player.Character
	local humanoid: any = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if character == nil or humanoid == nil then
		return false
	end
	player:SetAttribute("Ghost", nil)
	removeSpirit(player)
	humanoid.HipHeight = DogConfig.HipHeight
	for _, d in character:GetDescendants() do
		local original = d:GetAttribute("GhostOrigT")
		if d:IsA("BasePart") and type(original) == "number" then
			(d :: BasePart).Transparency = original
			d:SetAttribute("GhostOrigT", nil)
		end
	end
	player:SetAttribute("GraceUntil", Workspace:GetServerTimeNow() + LampConfig.ReviveGrace) -- he can't see you for a few seconds
	moveAwayFromHim(character)
	stepOutOfCage(character)
	Net.Server.fire(player, "Notify", "Back on your paws!", "Good")
	return true
end

-- A friend carried this ghost's spirit to the boat: the ghost is back on its paws on the boat. Returns the rescued player, or nil.
function GhostService.rescue(userId: number, boat: Vector3): Player?
	local player = Players:GetPlayerByUserId(userId)
	if player == nil then
		return nil
	end
	spirits[player] = nil -- already used up (the item is gone)
	if not GhostService.reviveOne(player) then
		return nil
	end
	local character: any = player.Character
	if character then
		character:PivotTo(CFrame.new(boat + Vector3.new(0, 4, 0)) * character:GetPivot().Rotation)
	end
	return player
end

-- True if at least one dog is in the map and every dog in the map is a ghost (dogs still in the lobby do not count).
function GhostService.everyoneIsGhost(): boolean
	local any = false
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("InMap") == true then
			any = true
			if not GhostService.isGhost(player) or player:GetAttribute("ReviveSoon") == true then
				return false -- a dog about to use a saved Revive keeps the night going
			end
		end
	end
	return any
end

-- Brings everyone back as a normal dog: clears the ghost flag. (LobbyService.returnAll then respawns everyone in the lobby.)
function GhostService.reviveAll()
	for player in spirits do
		removeSpirit(player)
	end
	for _, player in Players:GetPlayers() do
		if GhostService.isGhost(player) then
			player:SetAttribute("Ghost", nil)
		end
	end
end

-- Init: ping requests and ghost respawns. Must not yield.
function GhostService:Init()
	Net.Server.on("RequestPing", Remotes.RequestPing, function(player: Player, position: Vector3)
		if not GhostService.isGhost(player) then
			return
		end
		local now = os.clock()
		if now - (lastPing[player] or -math.huge) < Expedition.Ghost.PingCooldown then
			return
		end
		lastPing[player] = now
		Net.Server.fireAll("PingPlaced", position, player.UserId)
	end)
	local function track(player: Player)
		player.CharacterAdded:Connect(function()
			if GhostService.isGhost(player) then
				task.defer(applyLook, player) -- after DogService has set the dog up
			end
		end)
	end
	Players.PlayerAdded:Connect(track)
	for _, player in Players:GetPlayers() do
		track(player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		lastPing[player] = nil
		removeSpirit(player)
	end)
end

-- Start: nothing to start.
function GhostService:Start() end

return GhostService
