--!strict
-- GardenerService: map 3's monster (the Overgrown Greenhouse), her watering circle and the vine walls. Config/Greenhouse.
--   HER ONE TRICK: SHE WATERS THE GARDEN. She walks a loop between the greenhouse wings and stops to water at each stop. A glowing green
--   circle on the floor in front of her is her watering circle (bigger while she waters). A dog that stands in it for Cone.SpotSeconds is
--   spotted and she chases it; a dog she walks into is caught.
--   * Vine walls (Greenhouse.Vines, one Model each) block the shortcuts. They shrink away while a dog stands near a lantern post (the
--     lanterns hang on posts, Greenhouse.Lanterns.PostNN, and cannot be carried) and grow back a few seconds after the dog leaves, but
--     never while a dog is behind them (the vine's InsideCenter / InsideSize box).
--   * THE GARDEN GROWS (Config/MapRules.Grow and .Sprinklers, fun review 2026-12-13): the walls in the map's GrowVines folder start the
--     night open and grow shut at their GrowAt share of the night, so the map shrinks as the night goes on (a lantern still opens them).
--     At Sprinklers.At the sprinklers come on: every wall still to grow grows at once, and for Sprinklers.Seconds an opened vine grows
--     back almost at once. Workspace attributes VinesGrowAt (server time of the next wall) and Sprinklers ("Warn", "On", "Done") tell
--     every screen (Pets/VineController).
-- Her live model is Workspace.Live.Lamplighter with the attribute Monster = "Gardener", and she publishes LamplighterState (Patrol, Chase,
-- Catch), so every client effect made for the other two monsters (the "!" mark, steps, music, speech bubbles) works for her too.
-- ExpeditionService calls spawn() and despawn() around a Greenhouse night.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")
local PathfindingService = (game :: any):GetService("PathfindingService")

local Config = require(ReplicatedStorage.Shared.Config.Greenhouse)
local MapPlaces = require(ReplicatedStorage.Shared.Pets.MapPlaces)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local MapRulesConfig = require(ReplicatedStorage.Shared.Config.MapRules)
local MapRules = require(ReplicatedStorage.Shared.Pets.MapRules)
local Expedition = require(ReplicatedStorage.Shared.Config.Expedition)
local GhostService = require(script.Parent.GhostService)

local G = Config.Gardener
local MAP = "Greenhouse"

type Lantern = { model: Model, body: BasePart, post: Vector3 }
type Vine = { model: Model, center: Vector3, insideCenter: Vector3, insideSize: Vector3, open: boolean, litAt: number, parts: { BasePart }, growAt: number? }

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
local vineAt = 0
local cone: Part? = nil
local coneRadius = 0
local waterUntil = 0
local inCone: { [Player]: number } = {}
local sprinkler = "" -- "", "Warn", "On", "Done"
local sprinklerEnds = 0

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
	m.PrimaryPart = body
	m.Parent = parent
	return { model = m, body = body, post = at.Position }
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

-- How far through tonight we are (0..1).
local function nightShare(): number
	local endsAt = Workspace:GetAttribute("RunEndsAt")
	return if type(endsAt) == "number" then MapRules.nightShare(endsAt, Workspace:GetServerTimeNow(), Expedition.DawnSeconds) else 0
end

-- The growing garden: walls that grow shut through the night, and the sprinklers.
local function stepGrowth(now: number)
	if Workspace:GetAttribute("RunState") ~= "Running" then
		return
	end
	local share = nightShare()
	local S = MapRulesConfig.Sprinklers
	if S.Enabled then
		local warnShare = S.Warn / Expedition.DawnSeconds
		if sprinkler == "" and share >= S.At - warnShare then
			sprinkler = "Warn"
			Workspace:SetAttribute("Sprinklers", "Warn")
		elseif sprinkler == "Warn" and share >= S.At then
			sprinkler = "On"
			sprinklerEnds = now + S.Seconds
			Workspace:SetAttribute("Sprinklers", "On")
			for _, v in vines do
				v.growAt = nil -- every wall still waiting grows now
			end
		elseif sprinkler == "On" and now >= sprinklerEnds then
			sprinkler = "Done"
			Workspace:SetAttribute("Sprinklers", "Done")
		end
	end
	-- the next wall to grow, so screens can warn "The vines are growing!"
	local nextShare = math.huge
	for _, v in vines do
		local g = v.growAt
		if g then
			if share >= g then
				v.growAt = nil
			elseif g < nextShare then
				nextShare = g
			end
		end
	end
	local nextAt = if nextShare < math.huge then Workspace:GetServerTimeNow() + (nextShare - share) * Expedition.DawnSeconds else nil
	if nextAt == nil or math.abs(((Workspace:GetAttribute("VinesGrowAt") :: number?) or 0) - nextAt) > 1 then
		Workspace:SetAttribute("VinesGrowAt", nextAt)
	end
end

local function stepVines(now: number)
	stepGrowth(now)
	local regrow = if sprinkler == "On" then MapRulesConfig.Sprinklers.RegrowSeconds else Config.Vines.RegrowSeconds
	for _, v in vines do
		if v.growAt then
			continue -- not grown yet: stays open
		end
		local lit = false
		for _, l in lanterns do
			if l.model.Parent and flat(l.body.Position, v.center) <= Config.Vines.Range then
				for _, player in Players:GetPlayers() do
					local root = dogRoot(player)
					if root and flat(root.Position, l.body.Position) <= Config.Lantern.OpenRadius then
						lit = true
						break
					end
				end
			end
			if lit then
				break
			end
		end
		if lit then
			v.litAt = now
			setVine(v, true)
		elseif v.open and now - v.litAt > regrow and not dogBehind(v) then
			setVine(v, false)
		end
	end
end

-- Her watering circle: a glowing disc on the floor in front of her, bigger while she waters. Returns its centre.
local function placeCone(rootPart: BasePart, now: number): Vector3
	local C = Config.Cone
	local radius = if now < waterUntil then C.WaterRadius else C.Radius
	local look = rootPart.CFrame.LookVector
	look = Vector3.new(look.X, 0, look.Z)
	look = if look.Magnitude > 0.01 then look.Unit else Vector3.new(0, 0, -1)
	local floorY = rootPart.Position.Y - rootPart.Size.Y / 2 - G.HipHeight + 0.2
	local centre = Vector3.new(rootPart.Position.X, floorY, rootPart.Position.Z) + look * C.Ahead
	local disc = cone
	if disc then
		if radius ~= coneRadius then
			coneRadius = radius
			disc.Size = Vector3.new(0.2, radius * 2, radius * 2)
		end
		disc.CFrame = CFrame.new(centre) * CFrame.Angles(0, 0, math.pi / 2)
	end
	return centre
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
	local centre = placeCone(rootPart, now)
	-- A dog standing in her circle (or right beside her) for Cone.SpotSeconds is spotted.
	local seen = noticed
	local seenRoot = if seen then dogRoot(seen) else nil
	if seenRoot and flat(seenRoot.Position, here) > G.LoseRadius then
		noticed = nil
		seenRoot = nil
	end
	if seenRoot == nil then
		noticed = nil
		for _, player in Players:GetPlayers() do
			local root = dogRoot(player)
			if root and math.abs(root.Position.Y - here.Y) < 8
				and (flat(root.Position, centre) <= coneRadius or flat(root.Position, here) <= G.NoticeRadius) then
				local since = inCone[player] or now
				inCone[player] = since
				if now - since >= Config.Cone.SpotSeconds then
					noticed = player
					seenRoot = root
					break
				end
			else
				inCone[player] = nil
			end
		end
	end
	if seenRoot then
		setState("Chase")
		speed = G.ChaseSpeed
		goal = seenRoot.Position
	else
		setState("Patrol")
		if now < waterUntil then
			speed = 0 -- she stops to water
		elseif #patrol > 0 then
			if flat(here, patrol[patrolIndex]) < 4 then
				patrolIndex = patrolIndex % #patrol + 1
				waterUntil = now + Config.Cone.WaterSeconds
				speed = 0
			else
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
	local folders: { Instance } = {}
	for _, name in { "Vines", MapRulesConfig.Grow.Folder } do
		local f = map:FindFirstChild(name)
		if f then
			table.insert(folders, f)
		end
	end
	for _, vineFolder in folders do
		local growing = vineFolder.Name == MapRulesConfig.Grow.Folder and MapRulesConfig.Grow.Enabled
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
					growAt = if growing and type(child:GetAttribute("GrowAt")) == "number" then child:GetAttribute("GrowAt") :: number else nil,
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
	-- the growing garden: walls still to grow start the night open
	sprinkler = ""
	Workspace:SetAttribute("Sprinklers", nil)
	for _, v in vines do
		if v.growAt then
			v.open = false
			setVine(v, true)
		end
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
	local disc = Instance.new("Part")
	disc.Name = "WateringCircle"
	disc.Shape = Enum.PartType.Cylinder
	disc.Material = Enum.Material.Neon
	disc.Color = Config.Cone.Color
	disc.Transparency = Config.Cone.Transparency
	disc.Anchored = true
	disc.CanCollide = false
	disc.CanQuery = false
	disc.CanTouch = false
	disc.CastShadow = false
	disc.Parent = copy
	cone = disc
	model = copy :: Model
	state = ""
	setState("Patrol")
	noticed = nil
	inCone = {}
	waterUntil = 0
	coneRadius = 0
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
			Net.Server.fire(player, "Notify", "Stay out of her glowing circle! Lanterns open the vines.", "Info")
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
	cone = nil
	for _, l in lanterns do
		if l.model.Parent then
			l.model:Destroy()
		end
	end
	lanterns = {}
	for _, v in vines do
		setVine(v, false)
	end
	sprinkler = ""
	Workspace:SetAttribute("Sprinklers", nil)
	Workspace:SetAttribute("VinesGrowAt", nil)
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
	for _, name in { "Vines", MapRulesConfig.Grow.Folder } do
		local vineFolder = if map then map:FindFirstChild(name) else nil
		if vineFolder then
			for _, d in vineFolder:GetDescendants() do
				if d:IsA("BasePart") then
					(d :: any).CollisionGroup = "Vine"
				end
			end
		end
	end
	RunService.Heartbeat:Connect(onFrame)
end

return GardenerService
