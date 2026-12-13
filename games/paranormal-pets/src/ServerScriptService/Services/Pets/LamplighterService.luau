--!strict
-- LamplighterService: the Lamplighter's brain (Batch 5): Patrol, Investigate, Chase, Search, Catch. The server owns him.
--   * Patrol: walks between the markers in Workspace.Spawns.Lamplighter (one per room).
--   * Hearing: NoiseService tells him about barks and loud creatures; if one reaches him he goes to check (Investigate).
--   * Vision: a cone (Config/Lamplighter.Vision) with a clear raycast to the dog. Seeing a dog starts a Chase.
--   * Chase: pathfinds to the dog (repath every RepathEvery). If he loses sight for LoseSightAfter seconds he Searches the last spot.
--   * Catch: within CatchDistance (and the cooldown is over) the dog drops what it carries, poofs, and becomes a ghost (Batch 6).
-- The decisions are pure and tested in Pets/LamplighterRules. ExpeditionService calls spawn() and despawn() around each run.
-- The carnival's Ringmaster (Config/Lamplighter.Ringmaster) is the same brain on another map: spawn("Carnival") uses his rig and
-- patrol, and the ring around the train is safe. His live model is still named "Lamplighter" so every client effect finds him.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local PathfindingService = (game :: any):GetService("PathfindingService")

local Config = require(ReplicatedStorage.Shared.Config.Lamplighter)
local Rules = require(ReplicatedStorage.Shared.Pets.LamplighterRules)
local MapPlaces = require(ReplicatedStorage.Shared.Pets.MapPlaces)
local MapRules = require(ReplicatedStorage.Shared.Pets.MapRules)
local Expedition = require(ReplicatedStorage.Shared.Config.Expedition)
local NoiseService = require(script.Parent.NoiseService)
local GhostService = require(script.Parent.GhostService)
local CageService = require(script.Parent.CageService)

local LamplighterService = {}

local model: Model? = nil
local mapId = "Lighthouse" -- the map he is out on (spawn)
local safeCenter: Vector3? = nil -- the carnival's safe ring around the train (Config.Ringmaster.SafeRing)
local state: Rules.State = "Patrol"
local stateSince = 0
local target: Player? = nil -- the dog he is chasing
local lastSeen = 0 -- os.clock() he last saw a dog
local lastSeenAt: Vector3? = nil
local destination: Vector3? = nil -- where he is walking
local heardAt: Vector3? = nil -- the loudest recent noise, waiting to be handled
local lastCatch = -math.huge
local safeUntil = 0 -- os.clock() until which he cannot see anyone (a calm start to the night)
local glitch = false -- the GL1TCH event is on: he is faster
local patrolIndex = 0
local lastPath = -math.huge
local probeAt = 0 -- stuck check: when we last compared his position
local probePos = Vector3.zero
local stuckCount = 0
local pathing = false
local waypoints: { Vector3 } = {}
local nextRoam = 0 -- os.clock() when he next sets out to roam the map (Config.Roam)
local farNoise: Vector3? = nil -- a loud noise he was too far away to hear properly
local farNoiseAt = -math.huge
local sidestepUntil = 0 -- stuck: he steps sideways until this time
local roamSpots: { Vector3 } = {} -- roaming: spare spots near the dog, tried in turn when he finds no way to the first
local roamSpotsAt = 0
local sidestepTo: Vector3? = nil
-- The Ringmaster's "music stops, freeze!" game (Config/Lamplighter.Ringmaster.Music): Music, Warn, Freeze, then Music again.
local ringOn = false
local phase = "Music"
local phaseStart = 0 -- os.clock()
local phaseEnds = 0 -- os.clock()
local freezes = 0 -- real silences so far this night (the first few are never a trick)
-- The Ringmaster's spotlight (Config/Lamplighter.Ringmaster.Spotlight): where it is, who it is after, and since when each dog is in it.
local spotPos: Vector3? = nil
local spotFor: Player? = nil
local spotPickAt = 0
local spotLast = 0
local spotSentAt = 0
local inSpot: { [Player]: number } = {}
-- Showtime (fun review 2026-12-13): the sweeping lights. Each sweeps a steady pattern round one of his route points.
type Sweep = { center: Vector3, shape: number, phase: number, pos: Vector3? }
local sweeps: { Sweep } = {}
local MAX_SWEEPS = 4 -- Workspace attributes RingSpot2..RingSpot5
local lastFake = false -- the last warning was a trick

-- Returns his Humanoid and root, or nil if he isn't spawned.
local function parts(): (any, BasePart?)
	local m = model
	if m == nil or m.Parent == nil then
		return nil, nil
	end
	return m:FindFirstChildOfClass("Humanoid"), m:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- True if this point is inside the safe ring around the carnival train.
local function inSafeRing(position: Vector3): boolean
	local c = safeCenter
	return c ~= nil and Vector3.new(position.X - c.X, 0, position.Z - c.Z).Magnitude <= Config.Ringmaster.SafeRing
end

-- Returns a living dog's root part, or nil (a dog in the safe ring counts as out of reach).
local function dogRoot(player: Player): BasePart?
	local character = player.Character
	local humanoid: any = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local r = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if r and r:IsA("BasePart") and inSafeRing(r.Position) then
		return nil
	end
	if character and humanoid and humanoid.Health > 0 and not GhostService.isGhost(player) then
		return character:FindFirstChild("HumanoidRootPart") :: BasePart?
	end
	return nil
end

-- Flat distance between two points.
local function flat(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

-- True if he has a clear line to this dog (nothing but the dog's own body in the way).
local function clearLine(from: Vector3, root: BasePart): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { model :: any }
	local result = Workspace:Raycast(from, root.Position - from, params)
	return result == nil or (root.Parent ~= nil and result.Instance:IsDescendantOf(root.Parent))
end

-- Returns the dog he sees right now (the nearest in the cone with a clear line) and how far it is, or nil.
local function look(rootPart: BasePart): (Player?, number)
	local best: Player? = nil
	local bestDistance = math.huge
	local facing = rootPart.CFrame.LookVector
	local flatFacing = Vector3.new(facing.X, 0, facing.Z)
	if flatFacing.Magnitude < 0.01 then
		return nil, math.huge
	end
	flatFacing = flatFacing.Unit
	local eye = rootPart.Position + Vector3.new(0, 2, 0)
	for _, player in Players:GetPlayers() do
		local graceUntil = player:GetAttribute("GraceUntil")
		local inGrace = type(graceUntil) == "number" and Workspace:GetServerTimeNow() < graceUntil -- just revived: he can't see you yet
		local root = if player:GetAttribute("InMap") == true and not inGrace then dogRoot(player) else nil -- dogs in the lobby are not hunted
		if root then
			local offset = Vector3.new(root.Position.X - rootPart.Position.X, 0, root.Position.Z - rootPart.Position.Z)
			local distance = offset.Magnitude
			local sameFloor = math.abs(root.Position.Y - rootPart.Position.Y) <= Config.Vision.MaxHeight -- never through a floor (v163 review)
			if distance < bestDistance and sameFloor then
				local angle = if distance < 0.1 then 0 else math.deg(math.acos(math.clamp(flatFacing:Dot(offset.Unit), -1, 1)))
				if Rules.inVision(distance, angle) and clearLine(eye, root) then
					best = player
					bestDistance = distance
				end
			end
		end
	end
	return best, bestDistance
end

-- Returns the patrol marker positions, in name order.
local function patrolPoints(): { Vector3 }
	local spawns = MapPlaces.spawns(mapId)
	local folder = if spawns then spawns:FindFirstChild(if mapId == "Carnival" then "Patrol" else "Lamplighter") else nil
	local list: { BasePart } = {}
	if folder then
		for _, child in folder:GetChildren() do
			if child:IsA("BasePart") then
				table.insert(list, child :: BasePart)
			end
		end
	end
	table.sort(list, function(a: BasePart, b: BasePart): boolean
		return a.Name < b.Name
	end)
	local points: { Vector3 } = {}
	for _, p in list do
		table.insert(points, p.Position)
	end
	return points
end

-- Patrol: walk straight to the next route point (no pathfinding; the route is built so straight lines are clear).
local function walkDirect(point: Vector3)
	destination = point
	waypoints = { point }
	pathing = false
end

-- Starts walking toward `point`: computes a path (async) and follows its waypoints; falls back to a straight walk.
local function walkTo(point: Vector3, force: boolean?)
	destination = point
	local _, rootPart = parts()
	if rootPart == nil or pathing then
		return
	end
	local now = os.clock()
	if not force and now - lastPath < Config.RepathEvery then
		return
	end
	lastPath = now
	pathing = true
	local start = rootPart.Position
	task.spawn(function()
		local path: any = PathfindingService:CreatePath({ AgentRadius = Config.Path.AgentRadius, AgentHeight = Config.Path.AgentHeight, AgentCanJump = Config.Path.CanJump, WaypointSpacing = 4, Costs = { Water = math.huge, NoGo = math.huge } })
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
			-- No path (the stories are joined by ramps pathfinding does not always like). On the same floor walk straight; between floors
			-- follow the patrol route one node toward the goal (those straight segments are checked clear in builder 80_house).
			local points = patrolPoints()
			if math.abs(start.Y - point.Y) < 6 or #points == 0 then
				list = { point }
			elseif state == "Investigate" then
				-- Somewhere he cannot walk to. A roam has spare spots (roamGoal): he tries the next one. With none left (a noise out
				-- on the sea) he gives up and looks around; he used to shuffle along his route and get put back on it by the stuck check.
				if destination == point then
					local spare = if os.clock() - roamSpotsAt < 5 then table.remove(roamSpots, 1) else nil
					if spare then
						pathing = false
						walkTo(spare, true)
						return
					end
					destination = nil
				end
			else
				local selfI, goalI, selfD, goalD = 1, 1, math.huge, math.huge
				for i, p in points do
					local ds = (p - start).Magnitude
					if ds < selfD then
						selfD = ds
						selfI = i
					end
					local dg = (p - point).Magnitude
					if dg < goalD then
						goalD = dg
						goalI = i
					end
				end
				local n = #points
				local forward = (goalI - selfI) % n
				local nextI = if selfI == goalI then goalI elseif forward <= n - forward then selfI % n + 1 else (selfI - 2) % n + 1
				list = { points[nextI] }
			end
		end
		waypoints = list
		pathing = false
	end)
end

-- Moves one step along the current waypoints (called every frame). Returns true when he has arrived at the destination.
local function follow(humanoid: any, rootPart: BasePart): boolean
	local dest = destination
	if dest == nil then
		return true
	end
	if flat(rootPart.Position, dest) < (if state == "Patrol" then Config.PatrolArrive else 3) then
		waypoints = {}
		return true
	end
	while #waypoints > 1 and flat(rootPart.Position, waypoints[1]) < 2.5 do
		table.remove(waypoints, 1)
	end
	local nextPoint = if #waypoints > 0 then waypoints[1] else dest
	if os.clock() < sidestepUntil and sidestepTo then
		nextPoint = sidestepTo -- stuck: a step to the side first
	end
	humanoid:MoveTo(nextPoint)
	return false
end

-- Where he sets out to when he roams (Config.Roam): the last loud far-away noise, else a spot near a random dog, on the ground.
local function roamGoal(rootPart: BasePart): Vector3?
	local now = os.clock()
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { model :: any }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	-- The ground under a spot, or nil over the sea (he does not walk on water: a dog out on the sea is safe from his roaming).
	local function ground(at: Vector3): Vector3?
		local hit = Workspace:Raycast(at + Vector3.new(0, 6, 0), Vector3.new(0, -30, 0), params)
		if hit == nil or hit.Instance.Name == "Sea" then
			return nil
		end
		return hit.Position
	end
	if farNoise and now - farNoiseAt <= Config.Roam.NoiseMemory then
		local spot = ground(farNoise)
		farNoise = nil
		return if spot then spot + Vector3.new(0, 3, 0) else nil
	end
	local dogs: { BasePart } = {}
	for _, player in Players:GetPlayers() do
		local root = if player:GetAttribute("InMap") == true then dogRoot(player) else nil
		local away = if root then flat(root.Position, rootPart.Position) else 0
		if root and away > Config.Vision.Range and away <= Config.Roam.MaxDistance then
			table.insert(dogs, root)
		end
	end
	if #dogs == 0 then
		return nil
	end
	-- A few spots around the dog, each on ground at about the height the dog stands on. One random try used to land on a wreck wall,
	-- a cage roof or the shore edge, and then he set out, found no way there and stood looking around instead. He walks to the first;
	-- the rest are spares for walkTo, and the last spare is where the dog itself stands.
	local root = dogs[math.random(#dogs)]
	local under = ground(root.Position)
	local base = if under then under.Y else root.Position.Y - 2
	local spots: { Vector3 } = {}
	for _ = 1, Config.Roam.Tries do
		local angle = math.random() * math.pi * 2
		local spot = ground(root.Position + Vector3.new(math.cos(angle), 0, math.sin(angle)) * Config.Roam.Offset)
		if spot and math.abs(spot.Y - base) <= Config.Roam.MaxStep then
			table.insert(spots, spot + Vector3.new(0, 3, 0))
		end
	end
	if #spots == 0 then
		return nil
	end
	if under then
		table.insert(spots, under + Vector3.new(0, 3, 0))
	end
	local first = table.remove(spots, 1)
	roamSpots = spots
	roamSpotsAt = now
	return first
end

-- His lantern flares red-white and settles back: the tell that he has spotted a dog.
local function flare()
	local m = model
	local lantern = if m then m:FindFirstChild("Lantern", true) else nil
	if lantern == nil or not lantern:IsA("BasePart") then
		return
	end
	local found: any = lantern:FindFirstChildOfClass("PointLight")
	if found == nil then
		found = Instance.new("PointLight")
		found.Parent = lantern
	end
	local l: any = found
	local oldColor, oldBrightness, oldRange = l.Color, l.Brightness, l.Range
	l.Color = Color3.fromRGB(255, 70, 50)
	l.Brightness = Config.Flare.Brightness
	l.Range = Config.Flare.Range
	task.delay(Config.Flare.Hold, function() -- stays red a moment so you actually see it, then fades back
		TweenService:Create(l, TweenInfo.new(Config.Flare.Seconds), { Color = oldColor, Brightness = oldBrightness, Range = oldRange }):Play()
	end)
end

-- Changes state and publishes it (the client shows "He heard something...").
local function setState(new: Rules.State)
	if new == state then
		return
	end
	state = new
	stateSince = os.clock()
	if new == "Chase" then
		flare()
	end
	Workspace:SetAttribute("LamplighterState", state)
	if new == "Patrol" then
		destination = nil
		waypoints = {}
		-- Resume the route at the point nearest to where he is now (not the one that happens to be next in the list).
		local _, rootPart = parts()
		local points = patrolPoints()
		if rootPart and #points > 0 then
			local best, bestD = 1, math.huge
			for i, p in points do
				local d = (p - rootPart.Position).Magnitude
				if d < bestD then
					bestD = d
					best = i
				end
			end
			patrolIndex = (best - 2) % #points + 1 -- the next step picks `best`
		end
	end
end

-- Catches a dog: it becomes a ghost (GhostService drops what it carries and plays the poof, no gore).
local function catchDog(player: Player)
	lastCatch = os.clock()
	flare() -- the lantern flashes as he catches you: the "Caught!" beat (v135 review F8)
	GhostService.makeGhost(player)
	target = nil
end

-- Publishes the music phase for every screen (RingPhase, RingPhaseEnds in server time).
local function publishPhase(now: number)
	Workspace:SetAttribute("RingPhase", phase)
	Workspace:SetAttribute("RingPhaseEnds", Workspace:GetServerTimeNow() + (phaseEnds - now))
end

local function playSeconds(): number
	local range = Config.Ringmaster.Music.Play
	return range[1] + math.random() * (range[2] - range[1])
end

-- Moves the spotlight toward the dog it is after (the nearest in reach, picked again every Repick seconds). During his calm start it
-- rests at his feet. Every SendEvery seconds the screens get its place (RingSpot) and whether it is awake (RingSpotOn).
local function spotStep(now: number)
	local sp = Config.Ringmaster.Spotlight
	local _, rootPart = parts()
	if rootPart == nil then
		return
	end
	if phase ~= "Spot" then
		phase = "Spot"
		phaseStart = now
		phaseEnds = now + 1e6
		publishPhase(now)
	end
	local pos = spotPos or rootPart.Position
	local dt = math.clamp(now - spotLast, 0, 0.2)
	spotLast = now
	local goal = rootPart.Position
	local awake = now >= safeUntil
	if awake then
		local current = spotFor
		if now >= spotPickAt or current == nil or dogRoot(current) == nil or current:GetAttribute("InMap") ~= true then
			spotPickAt = now + sp.Repick
			local best, bestD = nil, math.huge
			for _, player in Players:GetPlayers() do
				local r = if player:GetAttribute("InMap") == true then dogRoot(player) else nil
				if r and flat(r.Position, rootPart.Position) <= sp.Reach then
					local d = flat(r.Position, pos)
					if d < bestD then
						best, bestD = player, d
					end
				end
			end
			spotFor = best
		end
		local r = if spotFor then dogRoot(spotFor :: Player) else nil
		if r then
			goal = r.Position
		end
	end
	local rookie = Workspace:GetAttribute("RunRookie") == true
	local endsAt = Workspace:GetAttribute("RunEndsAt")
	local share = if type(endsAt) == "number" then MapRules.nightShare(endsAt, Workspace:GetServerTimeNow(), Expedition.DawnSeconds) else 0
	local hunt = sp.Speed + (sp.EndSpeed - sp.Speed) * share -- showtime: the light speeds up through the night
	local speed = (if rookie then sp.RookieSpeed else hunt) * (Workspace:GetAttribute("RushMult") or 1)
	-- the sweeping lights: Early of them, Late after LateAt of the night, their patterns quicker as dawn comes
	local sw = sp.Sweeps
	local count = if rookie then sw.RookieCount elseif share >= sw.LateAt then sw.Late else sw.Early
	local period = sw.Period + (sw.EndPeriod - sw.Period) * share
	for k, s in sweeps do
		if k > count or not awake then
			s.pos = if awake then nil else s.center
			continue
		end
		s.phase = (s.phase + dt / math.max(period, 0.5)) % 1
		local a = s.phase * 2 * math.pi
		local offset: Vector3
		if s.shape == 0 then
			offset = Vector3.new(math.sin(a), 0, 0) * sw.Span -- side to side
		elseif s.shape == 1 then
			offset = Vector3.new(0, 0, math.sin(a)) * sw.Span -- up and down the midway
		elseif s.shape == 2 then
			offset = Vector3.new(math.cos(a), 0, math.sin(a)) * sw.Span * 0.7 -- round and round
		else
			offset = Vector3.new(math.sin(a), 0, math.sin(2 * a) * 0.5) * sw.Span -- a figure eight
		end
		s.pos = s.center + offset
	end
	local to = Vector3.new(goal.X - pos.X, 0, goal.Z - pos.Z)
	local step = speed * dt
	local move = if to.Magnitude <= step then to else to.Unit * step
	-- the height follows the ground it is over: snap to the goal's floor (one story at a time)
	pos = Vector3.new(pos.X + move.X, pos.Y + (goal.Y - pos.Y) * math.min(1, dt * 4), pos.Z + move.Z)
	spotPos = pos
	if now - spotSentAt >= sp.SendEvery then
		spotSentAt = now
		Workspace:SetAttribute("RingSpot", pos - Vector3.new(0, 3, 0))
		Workspace:SetAttribute("RingSpotOn", awake)
		for k = 1, MAX_SWEEPS do
			local s = sweeps[k]
			local p = if s then s.pos else nil
			Workspace:SetAttribute(`RingSpot{k + 1}`, if p then p - Vector3.new(0, 3, 0) else nil)
		end
	end
end

-- Moves the music game on when a phase is over. During his calm start the music just plays.
local function ringStep(now: number)
	if Config.Ringmaster.Spotlight.Enabled then
		spotStep(now)
		return
	end
	local music = Config.Ringmaster.Music
	if now < safeUntil then
		if phase ~= "Music" or phaseEnds < safeUntil then
			phase = "Music"
			phaseStart = now
			phaseEnds = safeUntil + playSeconds()
			publishPhase(now)
		end
		return
	end
	if now < phaseEnds then
		return
	end
	phaseStart = now
	local rookie = Workspace:GetAttribute("RunRookie") == true
	if phase == "Music" then
		phase = "Warn"
		phaseEnds = now + (if rookie then music.RookieWarn else music.Warn)
	elseif phase == "Warn" then
		if Rules.ringFake(freezes, lastFake, rookie, math.random()) then
			-- a trick: the music picks up again (RingFakes counts them so every screen can say "Just kidding!")
			lastFake = true
			phase = "Music"
			phaseEnds = now + playSeconds()
			Workspace:SetAttribute("RingFakes", ((Workspace:GetAttribute("RingFakes") :: number?) or 0) + 1)
		else
			lastFake = false
			freezes += 1
			phase = "Freeze"
			phaseEnds = now + (if rookie then music.RookieFreeze else music.Freeze[1] + math.random() * (music.Freeze[2] - music.Freeze[1]))
		end
	else
		phase = "Music"
		phaseEnds = now + playSeconds()
	end
	publishPhase(now)
end

-- What the Ringmaster sees. The dog he is already chasing stays seen. While the music plays: only a dog right next to him
-- (NearNotice studs, on his floor). When it stops (after React seconds): any dog in Range he has a clear line to that still moves
-- or works a lock, the nearest first.
local function ringLook(rootPart: BasePart, seen: Player?, seenDistance: number, now: number): (Player?, number)
	local music = Config.Ringmaster.Music
	if seen and seen == target and state == "Chase" then
		return seen, seenDistance
	end
	if now < safeUntil then
		return nil, math.huge
	end
	local silent = phase == "Freeze" and now - phaseStart >= music.React
	local sp = Config.Ringmaster.Spotlight
	local lit = sp.Enabled and spotPos ~= nil
	local best: Player? = nil
	local bestDistance = math.huge
	local eye = rootPart.Position + Vector3.new(0, 2, 0)
	for _, player in Players:GetPlayers() do
		local graceUntil = player:GetAttribute("GraceUntil")
		local inGrace = type(graceUntil) == "number" and Workspace:GetServerTimeNow() < graceUntil
		local onFloat = player:GetAttribute("OnFloat") == true -- riding a parade float (ParadeService): his lights can't see you
		local root = if player:GetAttribute("InMap") == true and not inGrace and not onFloat then dogRoot(player) else nil
		if root then
			local humanoid: any = root.Parent and root.Parent:FindFirstChildOfClass("Humanoid")
			local v = root.AssemblyLinearVelocity
			local speed = Vector3.new(v.X, 0, v.Z).Magnitude
			local distance = flat(root.Position, rootPart.Position)
			local noticed = false
			local spotted = false
			local function inLight(at: Vector3?): boolean
				return at ~= nil and flat(root.Position, at) <= sp.Radius and math.abs(root.Position.Y - at.Y) <= Config.Vision.MaxHeight
			end
			local litHere = inLight(spotPos)
			for _, s in sweeps do
				litHere = litHere or inLight(s.pos)
			end
			if lit and litHere then
				local since = inSpot[player] or now
				inSpot[player] = since
				spotted = now - since >= sp.React
				player:SetAttribute("InSpotlight", true)
			elseif lit then
				inSpot[player] = nil
				player:SetAttribute("InSpotlight", nil)
			end
			if spotted then
				noticed = true
			elseif silent then
				-- moving on purpose: the dog is being steered (MoveDirection) and is really going somewhere. Speed alone is not
				-- enough: he bumps a dog that holds still in his way, and that push must not count as the dog moving.
				local steering = humanoid ~= nil and humanoid.MoveDirection.Magnitude > 0.1
				local moving = (steering and speed > music.MoveSpeed) or (music.LockCounts and CageService.isWorking(player))
				noticed = moving and distance <= music.Range
			else
				noticed = distance <= music.NearNotice and math.abs(root.Position.Y - rootPart.Position.Y) <= Config.Vision.MaxHeight
			end
			-- the spotlight is light from above: it needs no clear line from his eyes
			if noticed and distance < bestDistance and (humanoid == nil or humanoid.SeatPart == nil) and (spotted or clearLine(eye, root)) then
				best = player
				bestDistance = distance
			end
		end
	end
	return best, bestDistance
end

-- Runs every frame while he is out: senses, state change, movement.
local function onFrame()
	local humanoid, rootPart = parts()
	if humanoid == nil or rootPart == nil then
		return
	end
	local now = os.clock()
	-- Stuck check (every second): if he is meant to be walking but has barely moved, first try again (jump and a fresh path from where
	-- he is); after 4 tries in a row skip him to the next patrol point, so he always keeps moving and visits every story.
	if now - probeAt >= 1 then
		local moved = flat(rootPart.Position, probePos)
		probeAt = now
		probePos = rootPart.Position
		local walking = (state == "Patrol" or state == "Investigate" or state == "Chase") and destination ~= nil
		if walking and moved < 0.8 then
			stuckCount += 1
			humanoid.Jump = true
			if stuckCount == 2 then
				-- a step to the side (left or right of where he is heading) usually frees him from a post or a door frame
				local dest = destination or rootPart.Position
				local ahead = Vector3.new(dest.X - rootPart.Position.X, 0, dest.Z - rootPart.Position.Z)
				local side = if ahead.Magnitude > 0.1 then Vector3.new(-ahead.Unit.Z, 0, ahead.Unit.X) else Vector3.xAxis
				sidestepTo = rootPart.Position + side * (if math.random() < 0.5 then 5 else -5) - (if ahead.Magnitude > 0.1 then ahead.Unit * 2 else Vector3.zero)
				sidestepUntil = now + 0.9
			end
			if stuckCount % 2 == 0 then
				waypoints = {}
				pathing = false
				lastPath = -math.huge
				local dest = destination
				if dest then
					walkTo(dest, true)
				end
			end
			if stuckCount >= 3 and state == "Chase" then
				-- Stuck mid-chase (a ramp or slab edge between him and the dog): if the dog is close he lunges and catches it,
				-- otherwise he gives up and searches, so a chase never freezes.
				stuckCount = 0
				local chased = target
				local chasedRoot = if chased then dogRoot(chased) else nil
				if chased and chasedRoot and flat(chasedRoot.Position, rootPart.Position) <= 6 and math.abs(chasedRoot.Position.Y - rootPart.Position.Y) < 6 and now - lastCatch >= Config.CatchCooldown and now - stateSince >= (if Workspace:GetAttribute("RunRookie") == true then Config.RookieCatchWarning else Config.CatchWarning) then
					catchDog(chased)
				else
					lastSeen = now - Config.Vision.LoseSightAfter - 0.1
					destination = nil
					waypoints = {}
					pathing = false
				end
			end
			if stuckCount >= 5 and state ~= "Chase" then
				stuckCount = 0
				local points = patrolPoints()
				if #points > 0 then
					patrolIndex = patrolIndex % #points + 1
					local model2: any = model
					if model2 then
						model2:PivotTo(CFrame.new(points[patrolIndex] + Vector3.new(0, 4, 0)))
					end
					destination = nil
					waypoints = {}
					pathing = false
				end
			end
		else
			stuckCount = 0
		end
	end
	if rootPart.Position.Y < -6 then
		-- he stepped off a walkway into the sea (he cannot walk on water): back to his route
		local points = patrolPoints()
		local model2: any = model
		if #points > 0 and model2 then
			model2:PivotTo(CFrame.new(points[patrolIndex] + Vector3.new(0, 4, 0)))
			rootPart.AssemblyLinearVelocity = Vector3.zero
		end
		target = nil
		setState("Patrol") -- publishes it too: "RUN!" must go off on every screen (v163 review: it stayed on for the rest of the night)
		destination = nil
		waypoints = {}
		pathing = false
		return
	end
	local seen, seenDistance = look(rootPart)
	if now < safeUntil then
		seen = nil
	end
	if ringOn then
		ringStep(now)
		seen, seenDistance = ringLook(rootPart, seen, seenDistance, now)
	end
	if seen then
		target = seen
		lastSeen = now
		local seenRoot = dogRoot(seen)
		lastSeenAt = if seenRoot then seenRoot.Position else lastSeenAt
	end
	-- Distance to whoever he is chasing (even without a clear line, if they are right next to him).
	local chaseRoot = if target then dogRoot(target) else nil
	local targetDistance = if chaseRoot then flat(rootPart.Position, chaseRoot.Position) else math.huge
	if seen then
		targetDistance = seenDistance
	end
	-- No destination left counts as arrived (the stuck check clears it when it puts him back on his route), so Investigate always ends.
	local arrived = state == "Investigate" and (destination == nil or flat(rootPart.Position, destination) < 3)
	local nextState = Rules.nextState({
		state = state,
		stateTime = now - stateSince,
		seesTarget = seen ~= nil,
		heardNoise = heardAt ~= nil,
		sinceSeen = now - lastSeen,
		atDestination = arrived,
		targetDistance = targetDistance,
		canCatch = now - lastCatch >= Config.CatchCooldown,
		warning = if Workspace:GetAttribute("RunRookie") == true then Config.RookieCatchWarning else Config.CatchWarning,
	})
	local fresh = nextState ~= state
	if nextState == "Catch" and target then
		catchDog(target)
	end
	if nextState == "Investigate" and heardAt then
		walkTo(heardAt, true)
		heardAt = nil
	end
	setState(nextState :: Rules.State)
	local base = Rules.speedFor(state, glitch)
	if state == "Chase" and now - stateSince < Config.ChaseBurst.Seconds then
		base = math.max(base, Config.ChaseBurst.Speed * (if glitch then Config.GlitchSpeedMultiplier else 1)) -- the lunge
	end
	if ringOn and phase == "Freeze" and state ~= "Chase" and base > 0 then
		base = math.min(base, Config.Ringmaster.Music.ProwlSpeed) -- the music stopped: he prowls on, slowly, and looks
	end
	humanoid.WalkSpeed = base * (Workspace:GetAttribute("RunSpeedMult") or 1) * (Workspace:GetAttribute("RushMult") or 1)

	if state == "Patrol" and Config.Roam.Enabled and now >= nextRoam and now >= safeUntil then
		nextRoam = now + math.random(Config.Roam.Every[1], Config.Roam.Every[2])
		local goal = roamGoal(rootPart)
		if goal then
			heardAt = goal -- next frame he turns to Investigate it ("He heard something...")
		end
	end

	if state == "Patrol" then
		local points = patrolPoints()
		if #points > 0 and (destination == nil or follow(humanoid, rootPart)) then
			patrolIndex = patrolIndex % #points + 1
			if (points[patrolIndex] - rootPart.Position).Magnitude > 40 then
				walkTo(points[patrolIndex], true) -- far from his route (he roamed outside): find the way back
			else
				walkDirect(points[patrolIndex])
			end
		elseif destination then
			follow(humanoid, rootPart)
		end
	elseif state == "Investigate" then
		follow(humanoid, rootPart)
	elseif state == "Chase" then
		local goal = if chaseRoot and seen then chaseRoot.Position else lastSeenAt
		if goal then
			walkTo(goal, fresh)
			follow(humanoid, rootPart)
		end
	elseif state == "Search" then
		humanoid:MoveTo(rootPart.Position) -- stands still and turns on the spot
		rootPart.CFrame = rootPart.CFrame * CFrame.Angles(0, math.rad(60) / 60, 0)
	end
end

-- The carnival's safe ring: a circle of small glowing voxel blocks on the ground around the train (Config.Ringmaster.SafeRing).
local function buildSafeRing(center: Vector3, parent: Instance)
	local folder = Instance.new("Folder")
	folder.Name = "SafeRing"
	local radius = Config.Ringmaster.SafeRing
	local count = math.floor(radius * 2 * math.pi / 3)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { MapPlaces.carnival() :: any }
	for i = 1, count do
		local a = i / count * math.pi * 2
		local at = center + Vector3.new(math.cos(a) * radius, 0, math.sin(a) * radius)
		local hit = Workspace:Raycast(at + Vector3.new(0, 3, 0), Vector3.new(0, -12, 0), params) -- from just above the ground: not onto roofs
		local block: any = Instance.new("Part")
		block.Name = "Ring"
		block.Size = Vector3.new(1, 0.4, 1)
		block.CFrame = CFrame.new((if hit then hit.Position else Vector3.new(at.X, center.Y - 1.5, at.Z)) + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, -a, 0)
		block.Color = Config.Ringmaster.RingColor
		block.Material = Enum.Material.Neon
		block.Transparency = 0.25
		block.Anchored = true
		block.CanCollide = false
		block.CanQuery = false
		block.CanTouch = false
		block.CastShadow = false
		block.Parent = folder
	end
	folder.Parent = parent
end

-- Puts him on the map (default the lighthouse) at his start marker. Returns false if his model or the markers are missing.
function LamplighterService.spawn(onMap: string?): boolean
	LamplighterService.despawn()
	mapId = onMap or "Lighthouse"
	local carnival = mapId == "Carnival"
	local storage = ServerStorage:FindFirstChild(if carnival then "Monsters" else "Pets")
	local template = if storage then storage:FindFirstChild(if carnival then "Ringmaster" else "Lamplighter") else nil
	local points = patrolPoints()
	if template == nil or not template:IsA("Model") or #points == 0 then
		warn(`[LamplighterService] no monster model or patrol markers for {mapId}`)
		return false
	end
	local live = Workspace:FindFirstChild("Live")
	local copy: any = template:Clone()
	copy.Name = "Lamplighter" -- every client effect (cone, "!", steps, anim) finds him by this name
	copy:SetAttribute("Monster", if carnival then "Ringmaster" else "Lamplighter")
	safeCenter = nil
	if carnival then
		-- He has no lantern: an invisible "Lantern" at his eyes carries the red light that flares when he spots you (and the cone's tip).
		local head = copy:FindFirstChild("Art_Head")
		if head and head:IsA("BasePart") then
			local eye: any = Instance.new("Part")
			eye.Name = "Lantern"
			eye.Size = Vector3.new(0.4, 0.4, 0.4)
			eye.Transparency = 1
			eye.CanCollide = false
			eye.CanQuery = false
			eye.CanTouch = false
			eye.Massless = true
			eye.CFrame = head.CFrame * CFrame.new(0, 0.4, -head.Size.Z / 2 - 0.3)
			local light = Instance.new("PointLight")
			light.Color = Config.Ringmaster.GlowColor
			light.Parent = eye
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = head
			weld.Part1 = eye
			weld.Parent = eye
			eye.Parent = copy
		end
		local zone = MapPlaces.bankZone("Carnival")
		if zone then
			safeCenter = zone.Position
			buildSafeRing(zone.Position, live or Workspace)
		end
	end
	if Config.ModelScale ~= 1 then
		copy:ScaleTo(copy:GetScale() * Config.ModelScale)
	end
	-- Legs to step with (Config.Legs): shorten the root box from below, hold it up by the same amount. He stands where he did.
	local legs = Config.Legs * copy:GetScale()
	local legRoot: any = copy:FindFirstChild("HumanoidRootPart")
	local legHumanoid: any = copy:FindFirstChildOfClass("Humanoid")
	if legs > 0 and legRoot and legHumanoid and legRoot.Size.Y > legs * 2 + 1 then
		legRoot.Size -= Vector3.new(0, legs * 2, 0)
		legHumanoid.HipHeight += legs
	end
	-- He starts on story 1 near the door and nothing in him may be anchored, or he cannot walk.
	local startIndex = math.clamp(if carnival then Config.Ringmaster.StartPoint else Config.StartPoint, 1, #points) -- the top story, far from the door (Config/Lamplighter.StartPoint)
	copy:PivotTo(CFrame.new(points[startIndex] + Vector3.new(0, 4, 0)))
	for _, d in copy:GetDescendants() do
		if d:IsA("BasePart") then
			(d :: any).Anchored = false
			(d :: any).CollisionGroup = "Monster"
		end
	end
	-- His lantern light shines down the ramps into the floor below: keep it modest and let walls and floors block it.
	local lanternPart: any = copy:FindFirstChild("Lantern", true)
	local lanternLight: any = if lanternPart then lanternPart:FindFirstChildOfClass("PointLight") else nil
	if lanternLight then
		lanternLight.Range = 18
		lanternLight.Brightness = 1.4
		lanternLight.Shadows = true
	end
	copy.Parent = live or Workspace
	local root = copy:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		root:SetNetworkOwner(nil) -- the server drives him
	end
	model = copy :: Model
	state = "Patrol"
	stateSince = os.clock()
	patrolIndex = startIndex
	destination = nil
	waypoints = {}
	target = nil
	probeAt = os.clock()
	probePos = points[startIndex]
	heardAt = nil
	lastCatch = -math.huge
	lastSeen = -math.huge
	safeUntil = os.clock() + Config.SafeSeconds
	nextRoam = os.clock() + Config.SafeSeconds + math.random(Config.Roam.Every[1], Config.Roam.Every[2]) * 0.5
	farNoise = nil
	sidestepUntil = 0
	Workspace:SetAttribute("LamplighterSafeUntil", Workspace:GetServerTimeNow() + Config.SafeSeconds) -- his light is faint until then
	Workspace:SetAttribute("LamplighterState", "Patrol")
	ringOn = carnival and (Config.Ringmaster.Music.Enabled or Config.Ringmaster.Spotlight.Enabled)
	spotPos = nil
	spotFor = nil
	spotPickAt = 0
	spotLast = os.clock()
	inSpot = {}
	sweeps = {}
	if ringOn and Config.Ringmaster.Spotlight.Enabled then
		local route = patrolPoints()
		local most = math.min(MAX_SWEEPS, math.max(Config.Ringmaster.Spotlight.Sweeps.Late, Config.Ringmaster.Spotlight.Sweeps.Early))
		for k = 1, if #route > 0 then most else 0 do
			-- spread along his route, away from where he starts
			local index = (Config.Ringmaster.StartPoint - 1 + math.floor(k * #route / (most + 1))) % #route + 1
			table.insert(sweeps, { center = route[index], shape = (k - 1) % 4, phase = math.random(), pos = nil })
		end
	end
	if ringOn and Config.Ringmaster.Spotlight.Enabled then
		phase = "Spot"
		phaseStart = os.clock()
		phaseEnds = os.clock() + 1e6
		publishPhase(os.clock())
	elseif ringOn then
		freezes = 0
		lastFake = false
		phase = "Music"
		phaseStart = os.clock()
		phaseEnds = safeUntil + playSeconds()
		publishPhase(os.clock())
	end
	return true
end

-- Turns the GL1TCH speed-up on or off (Config/Lamplighter.GlitchSpeedMultiplier).
function LamplighterService.setGlitch(on: boolean)
	glitch = on
end

-- Removes him (the end of a run).
-- Rookie nights: he stays blind a little longer (seconds added to the calm start).
function LamplighterService.extendSafe(seconds: number)
	safeUntil = math.max(safeUntil, os.clock() + seconds)
	Workspace:SetAttribute("LamplighterSafeUntil", Workspace:GetServerTimeNow() + (safeUntil - os.clock()))
end

-- Ends the calm start early: he can see again in `seconds` (the first night's calm lasts until the first rescue).
function LamplighterService.endSafeIn(seconds: number)
	local now = os.clock()
	if safeUntil <= now + seconds then
		return
	end
	safeUntil = now + seconds
	nextRoam = safeUntil + math.random(Config.Roam.Every[1], Config.Roam.Every[2]) * 0.5
	Workspace:SetAttribute("LamplighterSafeUntil", Workspace:GetServerTimeNow() + seconds)
	if phase == "Music" then
		phaseEnds = safeUntil + playSeconds()
	end
end

-- A revived dog gets a few seconds of peace: he cannot catch anyone until the catch cooldown has run again.
function LamplighterService.grantGrace()
	lastCatch = os.clock()
	target = nil -- he lets go of the chase: the revived dog (GraceUntil, Config/Lamplighter.ReviveGrace) gets a head start
	if state == "Chase" or state == "Catch" then
		setState("Search")
	end
end

function LamplighterService.despawn()
	if model then
		model:Destroy()
		model = nil
	end
	local live = Workspace:FindFirstChild("Live")
	local ring = if live then live:FindFirstChild("SafeRing") else nil
	if ring then
		ring:Destroy()
	end
	safeCenter = nil
	Workspace:SetAttribute("LamplighterState", "")
	ringOn = false
	Workspace:SetAttribute("RingPhase", nil)
	Workspace:SetAttribute("RingFakes", nil)
	Workspace:SetAttribute("RingPhaseEnds", nil)
	Workspace:SetAttribute("RingSpot", nil)
	Workspace:SetAttribute("RingSpotOn", nil)
	for k = 1, MAX_SWEEPS do
		Workspace:SetAttribute(`RingSpot{k + 1}`, nil)
	end
	sweeps = {}
	for _, p in Players:GetPlayers() do
		p:SetAttribute("InSpotlight", nil)
	end
	glitch = false
end

-- Init: listens for noise. Must not yield.
function LamplighterService:Init()
	NoiseService.OnNoise(function(position: Vector3, radius: number, _source: string)
		local _, rootPart = parts()
		if rootPart and Rules.hears(flat(position, rootPart.Position), radius) then
			heardAt = position
		elseif radius >= Config.Roam.MinNoise then
			farNoise = position -- too far to hear it properly, but he will come this way when he next roams
			farNoiseAt = os.clock()
		end
	end)
end

-- Start: the per-frame brain.
function LamplighterService:Start()
	-- Furniture and props do not block HIM (he used to snag on every crate and chair); walls, floors and ramps still do. Dogs still collide with props.
	local physics: any = game:GetService("PhysicsService")
	pcall(function()
		physics:RegisterCollisionGroup("Monster")
		physics:RegisterCollisionGroup("Prop")
	end)
	pcall(function()
		physics:CollisionGroupSetCollidable("Monster", "Prop", false)
	end)
	local propPrefixes = { "Crate", "Barrel", "Table", "Desk", "Chair", "Shelf", "Stove", "Bunk", "Closet", "Chest", "Coil", "Rug", "Telescope", "Oil", "LampPedestal", "Sconce", "Painting", "Lamp" }
	local map = Workspace:FindFirstChild("Map")
	local house = if map then map:FindFirstChild("House") else nil
	if house then
		for _, d in house:GetDescendants() do
			if d:IsA("BasePart") then
				for _, prefix in propPrefixes do
					if string.sub(d.Name, 1, #prefix) == prefix then
						(d :: any).CollisionGroup = "Prop"
						break
					end
				end
			end
		end
	end
	RunService.Heartbeat:Connect(onFrame)
end

return LamplighterService
