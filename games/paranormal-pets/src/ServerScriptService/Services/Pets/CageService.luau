--!strict
-- CageService: spooks start the night locked in cages (Config/Cages). The server owns every lock:
--   * lock(item): CreatureService calls it for each creature it spawns. Clones ReplicatedStorage.Models.Cage, scales it to fit the
--     spook, turns the door toward open floor, sits the spook on the plinth (anchored, attribute Caged = true, so it can't be grabbed).
--   * Hold E on the padlock (the cage's UnlockPrompt): PromptButtonHoldBegan/Ended tell us who is working on which lock. Every frame,
--     dogs still in range and alive add progress (more dogs = faster). Let go and the progress stays.
--   * Every ClickEvery seconds of work the lock clicks: NoiseService.Emit, so the Lamplighter can hear it. Each tumbler is a louder
--     clunk. Cage attributes Progress (0..1), Dogs (how many are on it) and Tumbler let CageController show the dial, bar and gem.
--   * At 1: the door swings open, the padlock falls off with a CLANK (loudest noise) and the spook hops out in front of the door.
-- If the template is missing (not installed yet) spooks are simply not caged, and the game plays like before.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Cages = require(ReplicatedStorage.Shared.Config.Cages)
local Creatures = require(ReplicatedStorage.Shared.Config.Creatures)
local CarryConfig = require(ReplicatedStorage.Shared.Config.Carry)
local CageRules = require(ReplicatedStorage.Shared.Pets.CageRules)
local MapRulesConfig = require(ReplicatedStorage.Shared.Config.MapRules)
local MapRules = require(ReplicatedStorage.Shared.Pets.MapRules)
local RosterRules = require(ReplicatedStorage.Shared.Pets.RosterRules)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local NoiseService = require(script.Parent.NoiseService)

local CageService = {}

type Lock = {
	cage: any,
	item: any,
	rarity: string,
	progress: number,
	holders: { [Player]: boolean },
	nextClick: number,
	tumbler: number,
	spot: any,
	conns: { any },
	-- each map opens its cages its own way (Config/MapRules.LockByMap, fun review 2026-12-13): "Hold" the lamp crank (lighthouse),
	-- "Prize" tap on the gold (carnival), "Dig" tap to dig (greenhouse). Tap locks count taps instead of held seconds.
	kind: string,
	taps: number,
	needed: number,
	prizeT0: number, -- server time the prize marker started
	zone: number, -- the gold zone's centre (0..1)
	width: number,
	missUntil: number, -- os.clock(): a missed prize tap locks the game until then
	lastTap: { [Player]: number },
	recent: { number }, -- os.clock() of recent dig taps (fast digging is loud)
}

-- Where a pet was caged (so a caught dog's pet can go back in: Config/MapRules.RecageOnCatch).
type Home = { pivot: CFrame, mapId: string?, marker: BasePart? }

local locks: { [any]: Lock } = {} -- by cage
local homes: { [any]: Home } = {} -- by pet
local openedCage: { [any]: any } = {} -- pet -> the open cage it came out of
local lastWorked: { [Player]: number } = {} -- os.clock() of a dog's last tap on a tap lock (the Ringmaster counts it as moving)
local relockHooks: { (cage: any, item: any) -> () } = {}
local hopResolver: ((cage: any) -> Vector3?)? = nil -- RidesService: where a pet let out of a riding cage hops to
local warned = false

local function folder(): any
	local live = Workspace:FindFirstChild("Live")
	if live == nil then
		return nil
	end
	local f: any = live:FindFirstChild(Cages.FolderName)
	if f == nil then
		f = Instance.new("Folder")
		f.Name = Cages.FolderName
		f.Parent = live
	end
	return f
end

local function template(style: string?): any
	local models = ReplicatedStorage:FindFirstChild("Models")
	local fancy = if models and style then models:FindFirstChild(style) else nil
	if fancy and fancy:IsA("Model") then
		return fancy :: any -- this pet's own cage look (Config/Cages.Styles)
	end
	local t = if models then models:FindFirstChild(Cages.TemplateName) else nil
	if t and t:IsA("Model") then
		return t :: any
	end
	if not warned then
		warned = true
		warn("[CageService] ReplicatedStorage.Models.Cage is missing (run tools/blender/cage_template.lua): spooks are not caged")
	end
	return nil
end

-- The flat direction from `at` with the most open floor (so the door never faces a wall). Falls back to `fallback`.
local function openDirection(at: Vector3, ignore: { Instance }, fallback: Vector3): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	local best, bestDist = fallback, -1
	for i = 0, 7 do
		local a = i * math.pi / 4
		local dir = Vector3.new(math.sin(a), 0, math.cos(a))
		local hit = Workspace:Raycast(at + Vector3.new(0, 2, 0), dir * 20, params)
		local d = if hit then hit.Distance else 20
		if d > bestDist + 0.5 then
			best, bestDist = dir, d
		end
	end
	return best
end

-- Moves a cage centre away from walls that are closer than `half` studs (two passes), so the cage doesn't sink into a wall.
local function nudgeFromWalls(at: Vector3, half: number, ignore: { Instance }): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	for _ = 1, 2 do
		local push = Vector3.zero
		for i = 0, 7 do
			local a = i * math.pi / 4
			local dir = Vector3.new(math.sin(a), 0, math.cos(a))
			local hit = Workspace:Raycast(at + Vector3.new(0, 1.5, 0), dir * half, params)
			if hit and hit.Instance.CanCollide then
				push -= dir * (half - hit.Distance)
			end
		end
		if push.Magnitude < 0.05 then
			break
		end
		local moved = at + push * 0.6
		if Workspace:Raycast(moved + Vector3.new(0, 1, 0), Vector3.new(0, -4, 0), params) == nil then
			break -- no floor there (a ledge): stay put
		end
		at = moved
	end
	return at
end

-- For a FixedFacing marker (Config/Cages): slides a cage centre sideways (left or right of `look`) until the cage's side, `half` studs
-- out, rests against the nearest wall within reach. No wall in reach: it stays where the marker is.
local function snugToWall(at: Vector3, look: Vector3, half: number, ignore: { Instance }): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	local right = Vector3.new(-look.Z, 0, look.X)
	local bestSide: Vector3? = nil
	local bestDist = math.huge
	for _, side in { right, -right } do
		local hit = Workspace:Raycast(at + Vector3.new(0, 1.5, 0), side * (half + Cages.SnugReach), params)
		if hit and hit.Instance.CanCollide and hit.Distance < bestDist then
			bestSide, bestDist = side, hit.Distance
		end
	end
	if bestSide == nil then
		return at
	end
	return at + bestSide * (bestDist - half - Cages.SnugGap)
end

-- How far a dog is from a lock: from the padlock or from the middle of the cage, whichever is nearer, so you can work it from any
-- side (playtest 2026-12-12: "you shouldn't have to face the lock every time, if you're next to the crate it should just prompt you").
local function reach(l: any, position: Vector3): number
	local d = (position - l.spot.Position).Magnitude
	local cage = l.cage
	if cage and cage.Parent then
		d = math.min(d, (position - cage:GetPivot().Position).Magnitude)
	end
	return d
end

local function aliveIn(player: Player): any
	local character: any = player.Character
	local humanoid: any = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if character == nil or humanoid == nil or humanoid.Health <= 0 or player:GetAttribute("Ghost") == true then
		return nil
	end
	return character.PrimaryPart
end

-- Puts a freshly spawned creature in a cage (the cage style fits its rarity, map and variant: RosterRules.cageStyle). Returns the cage,
-- or nil (cages off, template missing, not a creature). `marker` is the spawn marker the pet was put on (for FixedFacing).
function CageService.lock(item: any, mapId: string?, marker: BasePart?): any
	local id = item:GetAttribute(CarryConfig.ItemIdAttribute)
	local creature = if type(id) == "string" then Creatures.ById[id] else nil
	local t = template(if creature then RosterRules.cageStyle(creature.Id, mapId) else nil)
	local into = folder()
	if not Cages.Enabled or creature == nil or t == nil or into == nil or item.PrimaryPart == nil then
		return nil
	end
	-- where the spook stands: the floor under it
	local cf, ext = item:GetBoundingBox()
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { item, into }
	local hit = Workspace:Raycast(cf.Position, Vector3.new(0, -(ext.Y + 6), 0), params)
	local floor = if hit then hit.Position else cf.Position - Vector3.new(0, ext.Y / 2, 0)

	local cage = t:Clone()
	local scale = CageRules.scaleFor(ext, t:GetAttribute("InnerWidth") or 5, t:GetAttribute("InnerHeight") or 5)
	cage:ScaleTo(scale)
	local look: Vector3
	local markerLook = if marker and marker:GetAttribute(Cages.FixedFacingAttribute) == true then marker.CFrame.LookVector else nil
	if markerLook and Vector3.new(markerLook.X, 0, markerLook.Z).Magnitude > 0.1 then
		-- a narrow place: stand as the marker points, side-on against the wall (v163 walk test: cages in the middle of the outer deck blocked it)
		look = Vector3.new(markerLook.X, 0, markerLook.Z).Unit
		local _, cageSize = cage:GetBoundingBox()
		floor = snugToWall(floor, look, cageSize.X / 2, { item, into })
	else
		look = openDirection(floor, { item, into }, Vector3.new(0, 0, -1))
		floor = nudgeFromWalls(floor, (t:GetAttribute("InnerWidth") or 5) * scale / 2 + 0.6 * scale, { item, into })
	end
	cage:PivotTo(CFrame.lookAt(floor, floor + look))
	cage.Name = `Cage_{id}`
	cage:SetAttribute("Rarity", creature.Rarity)
	cage:SetAttribute("Progress", 0)
	cage:SetAttribute("Dogs", 0)
	cage:SetAttribute("Tumbler", 0)
	cage.Parent = into

	-- the spook sits on the plinth, facing the door, held still until the cage opens
	local plinth = (t:GetAttribute("Plinth") or 0.5) * scale
	local itemPivot = item:GetPivot()
	local bottomToPivot = itemPivot.Position.Y - (cf.Position.Y - ext.Y / 2)
	local yaw = math.atan2(look.X, look.Z) -- turns +Z (where the pet art's face is, pets_template.lua) toward `look`, the door
	item:PivotTo(CFrame.new(floor + Vector3.new(0, plinth + bottomToPivot + 0.05, 0)) * CFrame.Angles(0, yaw, 0) * itemPivot.Rotation)
	item.PrimaryPart.Anchored = true
	item:SetAttribute(Cages.CagedAttribute, true)
	item:SetAttribute("Home", nil) -- CreatureService sets home where it is when it is let out

	homes[item] = { pivot = item:GetPivot(), mapId = mapId, marker = marker }
	local kind = (mapId and MapRulesConfig.LockByMap[mapId :: string]) or "Hold"
	local spot: any = cage:FindFirstChild("LockSpot")
	local prompt: any = if spot then spot:FindFirstChildOfClass("ProximityPrompt") else nil
	local lockData: Lock = {
		cage = cage,
		item = item,
		rarity = creature.Rarity,
		progress = 0,
		holders = {},
		nextClick = 0,
		tumbler = 0,
		spot = spot,
		conns = {},
		kind = kind,
		taps = 0,
		needed = if kind == "Prize" then MapRules.taps(MapRulesConfig.Prize.Taps, creature.Rarity)
			elseif kind == "Dig" then MapRules.taps(MapRulesConfig.Dig.Taps, creature.Rarity)
			else 0,
		prizeT0 = Workspace:GetServerTimeNow() - math.random() * MapRulesConfig.Prize.Period,
		zone = 0.5,
		width = MapRules.taps(MapRulesConfig.Prize.Zone, creature.Rarity),
		missUntil = 0,
		lastTap = {},
		recent = {},
	}
	cage:SetAttribute("LockKind", kind)
	if kind == "Prize" then
		lockData.zone = MapRules.prizeZone(lockData.width, math.random())
		cage:SetAttribute("PrizeT0", lockData.prizeT0)
		cage:SetAttribute("PrizePeriod", MapRulesConfig.Prize.Period)
		cage:SetAttribute("PrizeZone", lockData.zone)
		cage:SetAttribute("PrizeWidth", lockData.width)
		cage:SetAttribute("PrizeTaps", lockData.needed)
	end
	if prompt and kind ~= "Hold" then
		-- a tap lock: every press is one tap (the key, the phone's Action button, a pad button)
		prompt.HoldDuration = 0
		prompt.ObjectText = creature.DisplayName
		prompt.ActionText = if kind == "Prize" then "Tap on the gold" else "Dig"
		lockData.conns[#lockData.conns + 1] = (prompt.Triggered:Connect(function(player: Player)
			CageService.tap(lockData, player)
		end))
	elseif prompt then
		prompt.HoldDuration = 600
		prompt.ObjectText = creature.DisplayName
		lockData.conns[#lockData.conns + 1] = (prompt.PromptButtonHoldBegan:Connect(function(player: Player)
			if aliveIn(player) then
				lockData.holders[player] = true
			end
		end))
		lockData.conns[#lockData.conns + 1] = (prompt.PromptButtonHoldEnded:Connect(function(player: Player)
			lockData.holders[player] = nil
		end))
	end
	locks[cage] = lockData
	return cage
end

-- Swings the door open around its hinge over `seconds` (server, anchored parts, so every screen sees the same).
local function swingDoor(cage: any, seconds: number)
	local base = cage.PrimaryPart
	local hingeAtt = if base then base:FindFirstChild("Hinge") else nil
	local door = cage:FindFirstChild("Door")
	if hingeAtt == nil or door == nil or not door:IsA("BasePart") or not hingeAtt:IsA("Attachment") then
		return
	end
	local doorPart: any = door
	local hinge: CFrame = (hingeAtt :: any).WorldCFrame
	local start = hinge:ToObjectSpace(doorPart.CFrame)
	local t0 = os.clock()
	local conn: any = nil
	conn = RunService.Heartbeat:Connect(function()
		local f = math.clamp((os.clock() - t0) / seconds, 0, 1)
		local eased = 1 - (1 - f) ^ 3
		if doorPart.Parent == nil then
			conn:Disconnect()
			return
		end
		doorPart.CFrame = hinge * CFrame.Angles(0, math.rad(105) * eased, 0) * start
		if f >= 1 then
			conn:Disconnect()
		end
	end)
end

-- The lock is cracked: door open, padlock off, spook out.
local function open(l: Lock)
	locks[l.cage] = nil
	for _, c in l.conns do
		c:Disconnect()
	end
	local cage = l.cage
	cage:SetAttribute("Progress", 1)
	cage:SetAttribute("Dogs", 0)
	cage:SetAttribute("Open", true)
	local spot = cage:FindFirstChild("LockSpot")
	local prompt: any = if spot then spot:FindFirstChildOfClass("ProximityPrompt") else nil
	if prompt then
		prompt:Destroy()
	end
	local block = cage:FindFirstChild("DoorBlock")
	if block then
		block:Destroy()
	end
	NoiseService.Emit(l.spot.Position, CageRules.noise(l.rarity, Cages.OpenNoiseMultiplier), "CageOpen")
	swingDoor(cage, 0.45)
	-- the padlock pops off and clatters to the floor
	for _, name in { "Lock", "Dial", "Gem" } do
		local p: any = cage:FindFirstChild(name)
		if p and p:IsA("BasePart") then
			p.Anchored = false
			p.CanCollide = true
			p.CollisionGroup = "Prop"
			p.AssemblyLinearVelocity = (cage:GetPivot().LookVector * 6) + Vector3.new(0, 10, 0)
			p.AssemblyAngularVelocity = Vector3.new(math.random() * 8 - 4, math.random() * 8 - 4, 6)
		end
	end
	-- the spook hops out in front of the door
	local item = l.item
	openedCage[item] = cage
	if item.Parent and item.PrimaryPart then
		local front = cage:GetPivot()
		local width = (cage:GetAttribute("InnerWidth") or 5) * (cage:GetScale())
		local pivot = item:GetPivot()
		local resolve = hopResolver
		local hopTo = if resolve then resolve(cage) else nil -- a cage riding a carnival ride: the pet hops down to the ground by it
		if hopTo then
			item:PivotTo(CFrame.new(hopTo + Vector3.new(0, 1.5, 0)) * pivot.Rotation)
		else
			item:PivotTo(pivot + front.LookVector * (width / 2 + Cages.HopOut) + Vector3.new(0, 0.5, 0))
		end
		item:SetAttribute(Cages.CagedAttribute, nil)
		item.PrimaryPart.Anchored = false
		item.PrimaryPart.AssemblyLinearVelocity = Vector3.new(0, 10, 0) + front.LookVector * 2
		item:SetAttribute("FreedAt", os.clock()) -- CreatureService: a freed jackpot waits a moment before it runs
	end
end

-- One frame of every lock somebody is working on.
local function step(dt: number)
	local now = os.clock()
	for _, l in locks do
		if l.cage.Parent == nil or l.item.Parent == nil then
			-- the spook is gone (banked, cleared) or the cage was removed: no lock left to work on, and no empty cage left behind
			locks[l.cage] = nil
			for _, c in l.conns do
				c:Disconnect()
			end
			if l.cage.Parent then
				l.cage:Destroy()
			end
			continue
		end
		if l.kind ~= "Hold" then
			continue -- tap locks move on each tap (CageService.tap)
		end
		if l.cage:GetAttribute("Underwater") == true then
			table.clear(l.holders) -- the tide is over it (TideService): nobody can work it
			if l.cage:GetAttribute("Dogs") ~= 0 then
				l.cage:SetAttribute("Dogs", 0)
			end
			continue
		end
		local dogs = 0
		for player in l.holders do
			local root = if player.Parent then aliveIn(player) else nil
			if root and reach(l, root.Position) <= Cages.Range then
				dogs += 1
			else
				l.holders[player] = nil -- caught, left, or wandered off: they stop unlocking
			end
		end
		if l.cage:GetAttribute("Dogs") ~= dogs then
			l.cage:SetAttribute("Dogs", dogs)
		end
		if dogs == 0 then
			continue
		end
		l.progress = math.min(1, l.progress + CageRules.rate(l.rarity, dogs) * dt)
		l.cage:SetAttribute("Progress", l.progress)
		if now >= l.nextClick then
			l.nextClick = now + Cages.ClickEvery
			NoiseService.Emit(l.spot.Position, CageRules.noise(l.rarity), "CageClick")
		end
		local tumbler = CageRules.tumbler(l.progress)
		if tumbler > l.tumbler then
			l.tumbler = tumbler
			l.cage:SetAttribute("Tumbler", tumbler)
			if tumbler < Cages.Tumblers then
				NoiseService.Emit(l.spot.Position, CageRules.noise(l.rarity, Cages.TumblerNoiseMultiplier), "CageClunk")
			end
		end
		if l.progress >= 1 then
			open(l)
		end
	end
end

-- One tap on a tap lock (Prize or Dig) by this dog. The server judges it: in reach, alive, not too fast, and (prize) on the gold.
function CageService.tap(l: Lock, player: Player)
	if locks[l.cage] ~= l or l.kind == "Hold" or l.progress >= 1 then
		return
	end
	local root = aliveIn(player)
	if root == nil or reach(l, root.Position) > Cages.Range or l.cage:GetAttribute("Underwater") == true then
		return
	end
	local now = os.clock()
	local gap = if l.kind == "Prize" then MapRulesConfig.Prize.MinGap else MapRulesConfig.Dig.MinGap
	if now - (l.lastTap[player] or -math.huge) < gap then
		return
	end
	l.lastTap[player] = now
	lastWorked[player] = now
	local at = l.spot.Position
	if l.kind == "Prize" then
		local P = MapRulesConfig.Prize
		if now < l.missUntil then
			return
		end
		local t = Workspace:GetServerTimeNow() - l.prizeT0
		local hit = MapRules.prizeHit(MapRules.prizeMarker(t, P.Period), l.zone, l.width, P.Grace)
			or MapRules.prizeHit(MapRules.prizeMarker(t - P.Latency, P.Period), l.zone, l.width, P.Grace)
		if not hit then
			l.missUntil = now + P.MissLock
			l.cage:SetAttribute("PrizeMiss", Workspace:GetServerTimeNow()) -- every screen: the bell, the red flash, "Missed!"
			NoiseService.Emit(at, P.MissNoise, "PrizeMiss")
			return
		end
		l.taps += 1
		l.zone = MapRules.prizeZone(l.width, math.random()) -- the gold jumps somewhere new
		l.cage:SetAttribute("PrizeZone", l.zone)
		l.cage:SetAttribute("PrizeHit", Workspace:GetServerTimeNow())
		NoiseService.Emit(at, P.HitNoise, "PrizeHit")
	else
		local D = MapRulesConfig.Dig
		table.insert(l.recent, now)
		while #l.recent > 0 and now - l.recent[1] > D.FastWindow do
			table.remove(l.recent, 1)
		end
		l.taps += 1
		l.cage:SetAttribute("DigAt", Workspace:GetServerTimeNow()) -- every screen: a spray of dirt
		l.cage:SetAttribute("DigFast", #l.recent >= D.FastTaps)
		NoiseService.Emit(at, MapRules.digNoise(#l.recent), "Dig")
	end
	l.progress = math.min(1, l.taps / math.max(l.needed, 1))
	l.cage:SetAttribute("Progress", l.progress)
	local tumbler = CageRules.tumbler(l.progress)
	if tumbler > l.tumbler then
		l.tumbler = tumbler
		l.cage:SetAttribute("Tumbler", tumbler)
	end
	if l.progress >= 1 then
		open(l)
	end
end

-- A caught dog's pet goes back into its cage where it started (Config/MapRules.RecageOnCatch, fun review: "the pet you dropped is
-- lying right there to grab again"). A fresh closed cage replaces the open one. Returns true if it was caged again.
function CageService.relock(item: any): boolean
	local home = homes[item]
	if not MapRulesConfig.RecageOnCatch or home == nil or item.Parent == nil or item.PrimaryPart == nil then
		return false
	end
	if item:GetAttribute(Cages.CagedAttribute) == true or item:GetAttribute(CarryConfig.CarriedByAttribute) ~= nil then
		return false
	end
	local old = openedCage[item]
	openedCage[item] = nil
	if old and old.Parent then
		old:Destroy()
	end
	item.PrimaryPart.Anchored = true
	item.PrimaryPart.AssemblyLinearVelocity = Vector3.zero
	item:PivotTo(home.pivot + Vector3.new(0, 1, 0))
	item:SetAttribute("FreedAt", nil)
	local cage = CageService.lock(item, home.mapId, home.marker)
	if cage == nil then
		item.PrimaryPart.Anchored = false
		return false
	end
	for _, hook in relockHooks do
		task.spawn(hook, cage, item)
	end
	return true
end

-- Called with (cage, pet) each time a pet goes back into a cage (RidesService puts a riding pet back on its ride).
function CageService.onRelock(hook: (cage: any, item: any) -> ())
	table.insert(relockHooks, hook)
end

-- RidesService tells us where a pet let out of a riding cage hops to (nil = in front of the door as usual).
function CageService.setHopResolver(fn: (cage: any) -> Vector3?)
	hopResolver = fn
end

-- The closed lock record for a cage (RidesService, TideService), or nil.
function CageService.lockOf(cage: any): Lock?
	return locks[cage]
end

-- Every closed cage this night (TideService: which ones are under water, the storm's lightning).
function CageService.closedCages(): { any }
	local list = {}
	for cage in locks do
		table.insert(list, cage)
	end
	return list
end

-- True while this dog is working a lock (LamplighterService: the Ringmaster counts it as moving when the music stops).
function CageService.isWorking(player: Player): boolean
	if os.clock() - (lastWorked[player] or -math.huge) < 1 then
		return true -- a tap on a prize or dig lock in the last second
	end
	for _, l in locks do
		if l.holders[player] then
			return true
		end
	end
	return false
end

-- Removes every cage (CreatureService.clearRun calls it with the items).
function CageService.clear()
	for _, l in locks do
		for _, c in l.conns do
			c:Disconnect()
		end
	end
	table.clear(locks)
	table.clear(homes)
	table.clear(openedCage)
	table.clear(lastWorked)
	local f = folder()
	if f then
		f:ClearAllChildren()
	end
end

-- Init: nothing to connect. Must not yield.
function CageService:Init() end

-- Start: the lock loop, and leaving players stop unlocking.
function CageService:Start()
	RunService.Heartbeat:Connect(step)
	Players.PlayerRemoving:Connect(function(player: Player)
		for _, l in locks do
			l.holders[player] = nil
			l.lastTap[player] = nil
		end
		lastWorked[player] = nil
	end)
	-- The phone Action button, and E when the padlock is off screen: Roblox only takes a hold on a prompt it is showing, so the client
	-- asks and the server picks the nearest closed lock in reach (v163 review: a cage behind the camera could not be opened). The
	-- lock loop above still checks the distance every frame.
	Net.Server.on("RequestCageHold", Remotes.RequestCageHold, function(player: Player, hold: boolean)
		for _, l in locks do
			l.holders[player] = nil
		end
		local root = if hold then aliveIn(player) else nil
		if root == nil then
			return
		end
		local best: Lock? = nil
		local bestD = Cages.Range
		for _, l in locks do
			local d = if l.spot then reach(l, root.Position) else math.huge
			if d <= bestD and l.progress < 1 then
				best, bestD = l, d
			end
		end
		if best and best.kind ~= "Hold" then
			CageService.tap(best, player) -- a tap lock: the Action button (or E off screen) is one tap
		elseif best then
			best.holders[player] = true
		end
	end)
end

return CageService
