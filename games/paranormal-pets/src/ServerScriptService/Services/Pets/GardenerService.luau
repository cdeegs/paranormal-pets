--!strict
-- GardenerService: map 3's monster (the Overgrown Greenhouse) and the two things she cares about: lanterns and vines. Config/Greenhouse.
--   HER ONE TRICK: she follows the lantern.
--   * Lanterns hang on posts (Greenhouse.Lanterns.PostNN). A dog can carry one in its mouth like a pet (ItemId "Lantern"): lantern or
--     pet, never both. A lantern never banks.
--   * Vine walls (Greenhouse.Vines, one Model each) shrink away while a lit lantern is within Vines.Range, carried or lying on the floor.
--     They grow back a moment after the light leaves, but never while a dog is behind them (the vine's InsideCenter / InsideSize box).
--   * She walks her round until a lantern leaves its post. Then she goes to it: a lantern on the floor she picks up and carries back
--     to its post; a lantern in a dog's mouth she follows, and she catches the dog if she reaches it. She does not look for dogs: on
--     her round she only notices one that is within Gardener.NoticeRadius, and while a lantern is out she notices nobody (she still
--     catches any dog she walks into).
-- Her live model is Workspace.Live.Lamplighter with the attribute Monster = "Gardener", and she publishes LamplighterState, so every
-- client effect made for the other two monsters (the "!" mark, steps, music, speech bubbles) works for her too.
-- ExpeditionService calls spawn() and despawn() around a Greenhouse night.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")
local PathfindingService = (game :: any):GetService("PathfindingService")

local Config = require(ReplicatedStorage.Shared.Config.Greenhouse)
local CarryConfig = require(ReplicatedStorage.Shared.Config.Carry)
local MapPlaces = require(ReplicatedStorage.Shared.Pets.MapPlaces)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local GhostService = require(script.Parent.GhostService)

local G = Config.Gardener
local MAP = "Greenhouse"
local HELD_BY_HER = -1 -- the CarriedBy value on a lantern in her hand (no dog can grab it)

type Lantern = { model: Model, body: BasePart, post: Vector3, postCFrame: CFrame, told: boolean }
type Vine = { model: Model, center: Vector3, insideCenter: Vector3, insideSize: Vector3, open: boolean, litAt: number, parts: { BasePart } }

local GardenerService = {}

local model: Model? = nil
local lanterns: { Lantern } = {}
local vines: { Vine } = {}
local state = "Patrol"
local safeUntil = 0
local lastCatch = -math.huge
local patrol: { Vector3 } = {}
local patrolIndex = 1
local destination: Vector3? = nil
local waypoints: { Vector3 } = {}
local pathing = false
local lastPath = 0
local probeAt = 0
local probePos = Vector3.zero
local stuckCount = 0
local noticed: Player? = nil
local inHand: Lantern? = nil
local handWeld: WeldConstraint? = nil
local vineAt = 0

local function flat(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

local function parts(): (any, BasePart?)
	local m = model
	if m == nil or m.Parent == nil then
		return nil, nil
	end
	return m:FindFirstChildOfClass("Humanoid"), m:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- A living dog's root part (in the map, not a ghost), or nil.
local function dogRoot(player: Player): BasePart?
	if player:GetAttribute("InMap") ~= true or GhostService.isGhost(player) then
		return nil
	end
	local character = player.Character
	local humanoid: any = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function setState(new: string)
	if new ~= state then
		state = new
		Workspace:SetAttribute("LamplighterState", new)
	end
end

-- Builds one lantern a dog can carry: an iron frame round a glowing core, hanging at `at`.
local function makeLantern(at: CFrame, parent: Instance): Lantern
	local m = Instance.new("Model")
	m.Name = Config.LanternName
	local body = Instance.new("Part")
	body.Name = "Body"
	body.Size = Vector3.new(1.2, 1.8, 1.2)
	body.Material = Enum.Material.Metal
	body.Color = Color3.fromRGB(40, 44, 40)
	body.Transparency = 1 -- the frame is the bars below; the body is only the collision box
	body.Anchored = true
	body.CFrame = at
	body.Parent = m
	local function piece(name: string, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = color
		p.Material = material
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.CastShadow = false
		p.Anchored = false
		p.CFrame = at * offset
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = body
		weld.Part1 = p
		weld.Parent = p
		p.Parent = m
		return p
	end
	local iron = Color3.fromRGB(40, 44, 40)
	piece("Base", Vector3.new(1.2, 0.3, 1.2), CFrame.new(0, -0.75, 0), iron, Enum.Material.Metal)
	piece("Cap", Vector3.new(1.2, 0.3, 1.2), CFrame.new(0, 0.6, 0), iron, Enum.Material.Metal)
	piece("Top", Vector3.new(0.6, 0.3, 0.6), CFrame.new(0, 0.9, 0), iron, Enum.Material.Metal)
	for _, c in { Vector3.new(0.5, 0, 0.5), Vector3.new(-0.5, 0, 0.5), Vector3.new(0.5, 0, -0.5), Vector3.new(-0.5, 0, -0.5) } do
		piece("Bar", Vector3.new(0.2, 1.1, 0.2), CFrame.new(c.X, -0.05, c.Z), iron, Enum.Material.Metal)
	end
	local glow = piece("Glow", Vector3.new(0.7, 0.9, 0.7), CFrame.new(0, -0.1, 0), Config.Lantern.Color, Enum.Material.Neon)
	local light = Instance.new("PointLight")
	light.Color = Config.Lantern.Color
	light.Range = Config.Lantern.LightRange
	light.Brightness = Config.Lantern.LightBrightness
	light.Shadows = false
	light.Parent = glow
	local grab = Instance.new("Attachment")
	grab.Name = "GrabPoint"
	grab.Position = Vector3.new(0, 0.9, 0)
	grab.Parent = body
	m.PrimaryPart = body
	m:SetAttribute(CarryConfig.ItemIdAttribute, Config.ItemId)
	CollectionService:AddTag(m, CarryConfig.Tag)
	m.Parent = parent
	return { model = m, body = body, post = at.Position, postCFrame = at, told = false }
end

-- Hangs a lantern back on its post.
local function hang(l: Lantern)
	if l.model.Parent == nil then
		return
	end
	if handWeld then
		handWeld:Destroy()
		handWeld = nil
	end
	l.body.AssemblyLinearVelocity = Vector3.zero
	l.body.AssemblyAngularVelocity = Vector3.zero
	l.body.Anchored = true
	l.body.CanCollide = true
	l.model:PivotTo(l.postCFrame)
	l.model:SetAttribute(CarryConfig.CarriedByAttribute, nil)
	l.model:SetAttribute("WasCarried", nil)
	l.told = false
end

-- She takes a lantern off the floor: it rides in her hand until she reaches its post.
local function pickUp(l: Lantern, rootPart: BasePart)
	local m = model
	local hand: any = if m then (m:FindFirstChild("Art_ArmR") or rootPart) else rootPart
	l.model:SetAttribute(CarryConfig.CarriedByAttribute, HELD_BY_HER)
	l.body.Anchored = false
	l.body.CanCollide = false
	l.body.AssemblyLinearVelocity = Vector3.zero
	l.model:PivotTo(hand.CFrame * CFrame.new(0, -hand.Size.Y / 2 - 1, -0.8))
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = hand
	weld.Part1 = l.body
	weld.Parent = l.body
	handWeld = weld
	inHand = l
end

local function offPost(l: Lantern): boolean
	return l.model.Parent ~= nil and (l.body.Position - l.post).Magnitude > Config.Lantern.OffPost
end

-- Starts walking toward `point`: computes a path (async) and follows it; falls back to a straight walk.
local function walkTo(point: Vector3, force: boolean?)
	destination = point
	local _, rootPart = parts()
	if rootPart == nil or pathing then
		return
	end
	local now = os.clock()
	if not force and now - lastPath < G.RepathEvery then
		return
	end
	lastPath = now
	pathing = true
	local start = rootPart.Position
	task.spawn(function()
		local path: any = PathfindingService:CreatePath({ AgentRadius = G.Path.AgentRadius, AgentHeight = G.Path.AgentHeight, AgentCanJump = false, WaypointSpacing = 4 })
		local ok = pcall(function()
			path:ComputeAsync(start, point)
		end)
		local list: { Vector3 } = {}
		if ok and path.Status.Name == "Success" then
			for _, wp in path:GetWaypoints() do
				table.insert(list, wp.Position)
			end
		end
		if #list == 0 then
			list = { point }
		end
		waypoints = list
		pathing = false
	end)
end

local function follow(humanoid: any, rootPart: BasePart)
	local dest = destination
	if dest == nil then
		return
	end
	while #waypoints > 1 and flat(rootPart.Position, waypoints[1]) < 2.5 do
		table.remove(waypoints, 1)
	end
	humanoid:MoveTo(if #waypoints > 0 then waypoints[1] else dest)
end

-- Opens or closes one vine wall. The server owns the collision; each screen plays the shrink (Pets/VineController reads Open).
local function setVine(v: Vine, open: boolean)
	if v.open == open then
		return
	end
	v.open = open
	for _, p in v.parts do
		p.CanCollide = not open
	end
	v.model:SetAttribute("Open", open)
end

local function dogBehind(v: Vine): boolean
	local half = v.insideSize / 2 + Vector3.new(Config.Vines.InsidePad, 4, Config.Vines.InsidePad)
	for _, player in Players:GetPlayers() do
		local root = dogRoot(player)
		if root then
			local d = root.Position - v.insideCenter
			if math.abs(d.X) <= half.X and math.abs(d.Y) <= half.Y and math.abs(d.Z) <= half.Z then
				return true
			end
			if (root.Position - v.center).Magnitude < 6 then
				return true -- standing in the gap itself
			end
		end
	end
	return false
end

local function stepVines(now: number)
	for _, v in vines do
		local lit = false
		for _, l in lanterns do
			if l.model.Parent and (l.body.Position - v.center).Magnitude <= Config.Vines.Range then
				lit = true
				break
			end
		end
		if lit then
			v.litAt = now
			setVine(v, true)
		elseif v.open and now - v.litAt > Config.Vines.RegrowSeconds and not dogBehind(v) then
			setVine(v, false)
		end
	end
end

local function catchDog(player: Player)
	lastCatch = os.clock()
	setState("Catch")
	GhostService.makeGhost(player)
	if noticed == player then
		noticed = nil
	end
end

local function onFrame()
	local humanoid, rootPart = parts()
	if humanoid == nil or rootPart == nil then
		return
	end
	local now = os.clock()
	if now - vineAt >= Config.Vines.Step then
		vineAt = now
		stepVines(now)
		for _, l in lanterns do
			-- a lantern thrown out of the world goes back to its post
			if l.model.Parent and l.body.Position.Y < l.post.Y - 40 then
				hang(l)
			end
			local by = l.model:GetAttribute(CarryConfig.CarriedByAttribute)
			if type(by) == "number" and by > 0 and not l.told then
				l.told = true
				local who = Players:GetPlayerByUserId(by)
				if who then
					Net.Server.fire(who, "Notify", "Vines shrink from the light. She follows it!", "Info")
				end
			end
		end
	end
	if now < safeUntil then
		humanoid.WalkSpeed = 0
		return
	end
	local here = rootPart.Position
	-- Catch: any living dog she can reach.
	if now - lastCatch > G.CatchCooldown then
		for _, player in Players:GetPlayers() do
			local root = dogRoot(player)
			if root and flat(root.Position, here) <= G.CatchDistance and math.abs(root.Position.Y - here.Y) < 8 then
				catchDog(player)
				break
			end
		end
	end
	if state == "Catch" and now - lastCatch < 1.2 then
		humanoid.WalkSpeed = 0 -- the "Caught!" beat
		return
	end
	local goal: Vector3? = nil
	local speed = G.PatrolSpeed
	local held = inHand
	if held and held.model.Parent == nil then
		held = nil
		inHand = nil
	end
	if held then
		-- She is taking a lantern home.
		setState("Search")
		speed = G.CarrySpeed
		goal = held.post
		if flat(here, held.post) <= G.PostDistance then
			inHand = nil
			hang(held)
			goal = nil
		end
	else
		-- The nearest lantern that is off its post; with every lantern at home, a dog she has noticed (very close).
		local anyOff = false
		for _, l in lanterns do
			if offPost(l) then
				anyOff = true
				break
			end
		end
		local seen = noticed
		local seenRoot = if seen then dogRoot(seen) else nil
		if anyOff then
			noticed = nil -- a lantern is out: she has eyes for nothing else (so a dog in a nook is safe unless she bumps into it)
			seenRoot = nil
		elseif seenRoot == nil or flat(seenRoot.Position, here) > G.LoseRadius then
			noticed = nil
			seenRoot = nil
			local best = G.NoticeRadius
			for _, player in Players:GetPlayers() do
				local root = dogRoot(player)
				if root and math.abs(root.Position.Y - here.Y) < 8 then
					local d = flat(root.Position, here)
					if d <= best then
						best = d
						noticed = player
						seenRoot = root
					end
				end
			end
		end
		local nearest: Lantern? = nil
		local nearestD = math.huge
		for _, l in lanterns do
			if offPost(l) then
				local d = flat(l.body.Position, here)
				if d < nearestD then
					nearest, nearestD = l, d
				end
			end
		end
		local by = if nearest then nearest.model:GetAttribute(CarryConfig.CarriedByAttribute) else nil
		local carrier = if type(by) == "number" and by > 0 then Players:GetPlayerByUserId(by) else nil
		local carrierRoot = if carrier then dogRoot(carrier) else nil
		if seenRoot then
			setState("Chase")
			speed = G.ChaseSpeed
			goal = seenRoot.Position
		elseif nearest and carrierRoot then
			-- the lantern is in a dog's mouth: she comes for it (a chase once she is close)
			local close = nearestD < 30
			setState(if close then "Chase" else "Investigate")
			speed = if close then G.ChaseSpeed else G.FetchSpeed
			goal = carrierRoot.Position
		elseif nearest then
			setState("Investigate")
			speed = G.FetchSpeed
			goal = nearest.body.Position
			if nearestD <= G.PickUpDistance and nearest.model:GetAttribute("Thrown") ~= true then
				pickUp(nearest, rootPart)
				goal = nil
			end
		else
			setState("Patrol")
			if #patrol > 0 then
				if flat(here, patrol[patrolIndex]) < 4 then
					patrolIndex = patrolIndex % #patrol + 1
				end
				goal = patrol[patrolIndex]
			end
		end
	end
	humanoid.WalkSpeed = speed
	if goal then
		walkTo(goal, destination == nil)
		follow(humanoid, rootPart)
	else
		destination = nil
	end
	-- Stuck: path again, and after a few tries step onto the path's next point.
	if now - probeAt >= G.StuckSeconds then
		if destination and flat(here, probePos) < 1.5 then
			stuckCount += 1
			if stuckCount >= 3 then
				stuckCount = 0
				local hop = if #waypoints > 0 then waypoints[1] else patrol[patrolIndex]
				local m = model
				if hop and m then
					m:PivotTo(CFrame.new(hop + Vector3.new(0, 4, 0)))
				end
			else
				walkTo(destination, true)
			end
		else
			stuckCount = 0
		end
		probeAt = now
		probePos = here
	end
end

-- Reads the map: her round, the lantern posts and the vine walls. Returns false if the map is not placed.
local function readMap(): boolean
	local map = MapPlaces.landModel(MAP)
	local spawns = MapPlaces.spawns(MAP)
	local round = if spawns then spawns:FindFirstChild("Patrol") else nil
	if map == nil or round == nil then
		return false
	end
	local list: { BasePart } = {}
	for _, child in round:GetChildren() do
		if child:IsA("BasePart") then
			table.insert(list, child :: BasePart)
		end
	end
	table.sort(list, function(a: BasePart, b: BasePart): boolean
		return a.Name < b.Name
	end)
	patrol = {}
	for _, p in list do
		table.insert(patrol, p.Position)
	end
	vines = {}
	local vineFolder = map:FindFirstChild("Vines")
	if vineFolder then
		for _, child in vineFolder:GetChildren() do
			if child:IsA("Model") then
				local vineParts: { BasePart } = {}
				for _, d in child:GetDescendants() do
					if d:IsA("BasePart") then
						table.insert(vineParts, d :: BasePart)
					end
				end
				local center = child:GetPivot().Position
				local ic = child:GetAttribute("InsideCenter")
				local is = child:GetAttribute("InsideSize")
				table.insert(vines, {
					model = child :: Model,
					center = center,
					insideCenter = if typeof(ic) == "Vector3" then ic else center,
					insideSize = if typeof(is) == "Vector3" then is else Vector3.new(8, 8, 8),
					open = child:GetAttribute("Open") == true,
					litAt = 0,
					parts = vineParts,
				})
			end
		end
	end
	return #patrol > 0
end

-- Puts her and the lanterns on the map. Returns false if her model or the map is missing.
function GardenerService.spawn(): boolean
	GardenerService.despawn()
	local storage = ServerStorage:FindFirstChild("Monsters")
	local template = if storage then storage:FindFirstChild("Gardener") else nil
	if template == nil or not template:IsA("Model") or not readMap() then
		warn("[GardenerService] no Gardener model or greenhouse map: run GreenhouseArt.apply() (ServerStorage)")
		return false
	end
	local live = Workspace:FindFirstChild("Live")
	local items = if live then live:FindFirstChild("Items") else nil
	local map = MapPlaces.landModel(MAP) :: Instance
	local posts = map:FindFirstChild("Lanterns")
	if posts then
		for _, post in posts:GetChildren() do
			if post:IsA("BasePart") then
				table.insert(lanterns, makeLantern(CFrame.new(post.Position), items or live or Workspace))
			end
		end
	end
	local copy: any = template:Clone()
	copy.Name = "Lamplighter" -- every client effect finds the night's monster by this name
	copy:SetAttribute("Monster", "Gardener")
	for _, d in copy:GetDescendants() do
		if d:IsA("BasePart") then
			(d :: any).Anchored = false
			(d :: any).CollisionGroup = "Monster"
		end
	end
	patrolIndex = 1
	copy:PivotTo(CFrame.new(patrol[1] + Vector3.new(0, 4, 0)))
	copy.Parent = live or Workspace
	local root = copy:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		root:SetNetworkOwner(nil) -- the server drives her
	end
	model = copy :: Model
	state = ""
	setState("Patrol")
	noticed = nil
	inHand = nil
	destination = nil
	waypoints = {}
	pathing = false
	stuckCount = 0
	probeAt = os.clock()
	probePos = patrol[1]
	lastCatch = -math.huge
	safeUntil = os.clock() + G.SafeSeconds
	Workspace:SetAttribute("LamplighterSafeUntil", Workspace:GetServerTimeNow() + G.SafeSeconds)
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("InMap") == true then
			Net.Server.fire(player, "Notify", "Carry a lantern to shrink the vines!", "Info")
		end
	end
	return true
end

-- A revived dog gets a few seconds before she can catch anyone again.
function GardenerService.grantGrace()
	if model then
		lastCatch = os.clock()
	end
end

-- Removes her and the lanterns, and every vine wall grows back (the end of a night).
function GardenerService.despawn()
	if handWeld then
		handWeld:Destroy()
		handWeld = nil
	end
	inHand = nil
	for _, l in lanterns do
		if l.model.Parent then
			l.model:Destroy()
		end
	end
	lanterns = {}
	for _, v in vines do
		setVine(v, false)
	end
	local m = model
	if m then
		model = nil
		m:Destroy()
		Workspace:SetAttribute("LamplighterState", nil)
	end
end

-- Init: nothing to set up. Must not yield.
function GardenerService:Init() end

-- Start: she walks through her own vines; the per-frame brain.
function GardenerService:Start()
	local physics: any = game:GetService("PhysicsService")
	pcall(function()
		physics:RegisterCollisionGroup("Monster")
		physics:RegisterCollisionGroup("Vine")
	end)
	pcall(function()
		physics:CollisionGroupSetCollidable("Monster", "Vine", false)
	end)
	local map = MapPlaces.landModel(MAP)
	local vineFolder = if map then map:FindFirstChild("Vines") else nil
	if vineFolder then
		for _, d in vineFolder:GetDescendants() do
			if d:IsA("BasePart") then
				(d :: any).CollisionGroup = "Vine"
			end
		end
	end
	RunService.Heartbeat:Connect(onFrame)
end

return GardenerService
