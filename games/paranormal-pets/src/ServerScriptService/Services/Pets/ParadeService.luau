--!strict
-- ParadeService: the Moonlight Carnival's big moment, THE MIDNIGHT PARADE (Config/MapRules.Parade, fun review 2026-12-13).
-- At Parade.At of a carnival night (after a Warn-second warning) a few voxel floats roll round the Ringmaster's route for
-- Parade.Seconds. It is a fast lane, never a hiding place (Charlie: no hiding spots): jump on and it carries you faster than you walk
-- without using stamina, but his lights see you there like anywhere else, and it only goes where it goes. Walking floats also take up
-- the midway, so you dodge them. Player attribute OnFloat says who is riding (your screen's line).
-- The floats are anchored parts moved every frame with their velocity set, so a dog standing on one rides along (a moving-platform
-- trick), and Workspace attribute Parade ("Warn", "On", "Done") tells every screen.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.MapRules)
local Expedition = require(ReplicatedStorage.Shared.Config.Expedition)
local MapRules = require(ReplicatedStorage.Shared.Pets.MapRules)
local MapPlaces = require(ReplicatedStorage.Shared.Pets.MapPlaces)

local ParadeService = {}

local P = Config.Parade
local active = false
local state = "" -- "", "Warn", "On", "Done"
local startedAt = 0
local route: { Vector3 } = {}
local lengths: { number } = {} -- cumulative distance to each route point
local total = 0
local floats: { Model } = {}
local decks: { BasePart } = {}

-- The Ringmaster's route (Spawns.Patrol on the carnival), in order.
local function readRoute(): boolean
	local spawns = MapPlaces.spawns(P.Map)
	local folder = if spawns then spawns:FindFirstChild("Patrol") else nil
	local list: { BasePart } = {}
	if folder then
		for _, c in folder:GetChildren() do
			if c:IsA("BasePart") then
				table.insert(list, c :: BasePart)
			end
		end
	end
	table.sort(list, function(a: BasePart, b: BasePart): boolean
		return a.Name < b.Name
	end)
	route, lengths, total = {}, {}, 0
	for i, p in list do
		route[i] = p.Position
	end
	if #route < 2 then
		return false
	end
	lengths[1] = 0
	for i = 2, #route + 1 do
		local a, b = route[i - 1], route[(i - 1) % #route + 1]
		total += (Vector3.new(b.X - a.X, 0, b.Z - a.Z)).Magnitude
		lengths[i] = total
	end
	return total > 0
end

-- The point and heading `d` studs along the looped route.
local function along(d: number): (Vector3, Vector3)
	d = d % total
	for i = 2, #lengths do
		if d <= lengths[i] then
			local a, b = route[i - 1], route[(i - 1) % #route + 1]
			local seg = lengths[i] - lengths[i - 1]
			local f = if seg > 0 then (d - lengths[i - 1]) / seg else 0
			local dir = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
			return a:Lerp(b, f), if dir.Magnitude > 0.01 then dir.Unit else Vector3.new(0, 0, -1)
		end
	end
	return route[1], Vector3.new(0, 0, -1)
end

local function block(parent: Instance, name: string, size: Vector3, offset: CFrame, color: Color3, collide: boolean): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = offset
	p.Anchored = true
	p.CanCollide = collide
	p.CanQuery = collide
	p.CanTouch = false
	p.Material = Enum.Material.SmoothPlastic
	p.Color = color
	p.Parent = parent
	return p
end

-- One voxel float: a striped deck with a low rail, a big glowing moon on a post, and bunting.
local function makeFloat(i: number, parent: Instance): Model
	local m = Instance.new("Model")
	m.Name = string.format("ParadeFloat%d", i)
	local color = P.Colors[(i - 1) % #P.Colors + 1]
	local w, h, l = P.Size.X, P.Size.Y, P.Size.Z
	local deck = block(m, "Deck", P.Size, CFrame.new(), color, true)
	for k = 1, math.floor(l / 2) - 2 do
		if k % 2 == 1 then
			-- cream stripes on the skirt (a hair outside the deck's sides, no z-fighting)
			block(m, "Stripe", Vector3.new(w + 0.1, h * 0.6, 2), CFrame.new(0, -h * 0.1, -l / 2 + 1 + k * 2), Color3.fromRGB(240, 230, 200), false)
		end
	end
	block(m, "Skirt", Vector3.new(w - 0.6, P.DeckHeight - h, l - 0.6), CFrame.new(0, -h / 2 - (P.DeckHeight - h) / 2 - 0.02, 0), color:Lerp(Color3.new(0, 0, 0), 0.4), false)
	block(m, "Post", Vector3.new(0.6, 6, 0.6), CFrame.new(0, h / 2 + 3, l / 2 - 1.5), Color3.fromRGB(200, 170, 80), false)
	local moon = block(m, "Moon", Vector3.new(2.5, 2.5, 0.6), CFrame.new(0, h / 2 + 6.5, l / 2 - 1.5), Color3.fromRGB(255, 240, 190), false)
	moon.Material = Enum.Material.Neon
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 16
	light.Brightness = 1.5
	light.Parent = moon
	m.PrimaryPart = deck
	m.Parent = parent
	table.insert(decks, deck)
	return m
end

local function clearFloats()
	for _, f in floats do
		f:Destroy()
	end
	floats, decks = {}, {}
end

-- Which dogs stand on a float right now.
local function markRiders()
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = decks
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root: any = if character then character:FindFirstChild("HumanoidRootPart") else nil
		local on = false
		if root and #decks > 0 then
			on = Workspace:Raycast(root.Position, Vector3.new(0, -8, 0), params) ~= nil
		end
		if (player:GetAttribute("OnFloat") == true) ~= on then
			player:SetAttribute("OnFloat", if on then true else nil)
		end
	end
end

local function step()
	if not active or Workspace:GetAttribute("RunState") ~= "Running" then
		return
	end
	local now = os.clock()
	local endsAt = Workspace:GetAttribute("RunEndsAt")
	local share = if type(endsAt) == "number" then MapRules.nightShare(endsAt, Workspace:GetServerTimeNow(), Expedition.DawnSeconds) else 0
	if state == "" and share >= P.At - P.Warn / Expedition.DawnSeconds then
		state = "Warn"
		Workspace:SetAttribute("Parade", "Warn")
	elseif state == "Warn" and share >= P.At then
		state = "On"
		startedAt = now
		Workspace:SetAttribute("Parade", "On")
		local live = Workspace:FindFirstChild("Live") or Workspace
		for i = 1, P.Floats do
			table.insert(floats, makeFloat(i, live))
		end
	elseif state == "On" and now - startedAt >= P.Seconds then
		state = "Done"
		Workspace:SetAttribute("Parade", "Done")
		clearFloats()
		markRiders()
	end
	if state ~= "On" then
		return
	end
	local d0 = (now - startedAt) * P.Speed
	for i, f in floats do
		local at, dir = along(d0 - (i - 1) * P.Spacing)
		local cf = CFrame.lookAt(at, at + dir) + Vector3.new(0, P.DeckHeight - P.Size.Y / 2, 0)
		f:PivotTo(cf)
		local deck = f.PrimaryPart
		if deck then
			deck.AssemblyLinearVelocity = dir * P.Speed -- a dog standing on it rides along
		end
	end
	markRiders()
end

-- A night starts (ExpeditionService): the parade rolls on carnival nights.
function ParadeService.startNight(mapId: string)
	ParadeService.endNight()
	if not P.Enabled or mapId ~= P.Map or not readRoute() then
		return
	end
	active = true
	state = ""
end

function ParadeService.endNight()
	active = false
	state = ""
	clearFloats()
	Workspace:SetAttribute("Parade", nil)
	for _, player in Players:GetPlayers() do
		player:SetAttribute("OnFloat", nil)
	end
end

-- Init: nothing to set up. Must not yield.
function ParadeService:Init() end

function ParadeService:Start()
	RunService.Heartbeat:Connect(step)
end

return ParadeService
