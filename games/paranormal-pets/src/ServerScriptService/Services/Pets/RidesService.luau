--!strict
-- RidesService: the Moonlight Carnival's own rule, THE RIDES MOVE (Config/MapRules.Rides, fun review 2026-12-13).
--   * On a carnival night the Ferris wheel and the carousel turn (Pets/Rides: the same maths and clock on every screen; Workspace
--     attribute RideT0 is the server time they started).
--   * A few of the night's cages ride them: WheelCages in gondolas (you open one as it comes down past the boarding deck) and
--     CarouselCages on the carousel deck (they spin past you). Riding cages don't collide, so a ride never shoves a dog.
--   * A pet let out of a riding cage hops down to the ground by the ride (CageService asks us where: setHopResolver).
--   * A pet that goes back into its cage (a caught dog's pet, CageService.relock) goes back onto its ride.
-- Cage attribute RideSlot ("Wheel:3", "Carousel:1") and pet attributes RideSlot + RideRel let every screen move them smoothly
-- (Pets/RidesController); the server moves them too, Step times a second, so its locks are where you see them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.MapRules)
local Cages = require(ReplicatedStorage.Shared.Config.Cages)
local MapPlaces = require(ReplicatedStorage.Shared.Pets.MapPlaces)
local Rides = require(ReplicatedStorage.Shared.Pets.Rides)
local CageService = require(script.Parent.CageService)

local RidesService = {}

type Rider = { cage: any, item: any, slot: string, rel: CFrame }

local active = false
local set: Rides.Set = { wheel = nil, carousel = nil }
local t0 = 0 -- server time the rides started
local riders: { [any]: Rider } = {} -- by cage
local nextStep = 0

local function now(): number
	return Workspace:GetServerTimeNow() - t0
end

-- Puts a closed cage (and the pet in it) on a ride slot.
local function mount(cage: any, item: any, slot: string)
	local cf = Rides.slot(set, slot, now())
	if cf == nil or cage.Parent == nil or item.Parent == nil then
		return
	end
	local rel = cage:GetPivot():ToObjectSpace(item:GetPivot())
	for _, d in cage:GetDescendants() do
		if d:IsA("BasePart") then
			(d :: BasePart).CanCollide = false -- a ride never shoves a dog
		end
	end
	cage:SetAttribute("RideSlot", slot)
	item:SetAttribute("RideSlot", slot)
	item:SetAttribute("RideRel", rel)
	cage:PivotTo(cf)
	item:PivotTo(cf * rel)
	riders[cage] = { cage = cage, item = item, slot = slot, rel = rel }
end

-- True if this cage fits a ride slot (a gondola is about 5 studs inside).
local function fits(cage: any): boolean
	local _, size = cage:GetBoundingBox()
	return size.Y <= Config.Rides.CageHeight and math.max(size.X, size.Z) <= 6.5
end

-- The pet that is in this cage (its LockSpot's lock record knows it).
local function petIn(cage: any): any
	local l: any = CageService.lockOf(cage)
	return if l then l.item else nil
end

local function shuffle<T>(list: { T }): { T }
	for i = #list, 2, -1 do
		local j = math.random(1, i)
		list[i], list[j] = list[j], list[i]
	end
	return list
end

local function step()
	if not active then
		return
	end
	local clock = os.clock()
	if clock < nextStep then
		return
	end
	nextStep = clock + Config.Rides.Step
	local t = now()
	Rides.pose(set, t)
	for cage, r in riders do
		if cage.Parent == nil then
			riders[cage] = nil
			continue
		end
		local cf = Rides.slot(set, r.slot, t)
		if cf then
			cage:PivotTo(cf)
			if r.item.Parent and r.item:GetAttribute(Cages.CagedAttribute) == true then
				r.item:PivotTo(cf * r.rel)
			end
		end
	end
end

-- A night starts (ExpeditionService, after the pets are caged): on the carnival, the rides turn and some cages climb aboard.
function RidesService.startNight(mapId: string)
	RidesService.endNight()
	if not Config.Rides.Enabled or mapId ~= Config.Rides.Map then
		return
	end
	local model = MapPlaces.landModel(mapId)
	if model == nil then
		return
	end
	set = Rides.find(model, true)
	if set.wheel == nil and set.carousel == nil then
		warn("[RidesService] no ride pieces (RotatePivot / HangPivot) in the carnival: run CarnivalArt.apply()")
		return
	end
	active = true
	t0 = Workspace:GetServerTimeNow()
	Workspace:SetAttribute("RideT0", t0)
	-- which cages ride, picked at random: a gondola only takes a cage that fits inside it; the carousel's open deck takes any
	-- (playtest 2026-12-16: every carnival cage is taller than a gondola, so none rode at all)
	local candidates: { any } = {}
	for _, cage in CageService.closedCages() do
		if petIn(cage) ~= nil then
			table.insert(candidates, cage)
		end
	end
	shuffle(candidates)
	table.sort(candidates, function(a, b)
		return fits(a) and not fits(b) -- the ones that fit a gondola go first
	end)
	local wheelSlots: { number } = {}
	for i = 1, Rides.count(set, "Wheel") do
		table.insert(wheelSlots, i)
	end
	shuffle(wheelSlots)
	local k = 1
	for i = 1, math.min(Config.Rides.WheelCages, #wheelSlots) do
		local cage = candidates[k]
		if cage == nil or not fits(cage) then
			break
		end
		k += 1
		mount(cage, petIn(cage), `Wheel:{wheelSlots[i]}`)
	end
	for i = 1, math.min(Config.Rides.CarouselCages, Rides.count(set, "Carousel")) do
		local cage = candidates[k]
		if cage == nil then
			break
		end
		k += 1
		mount(cage, petIn(cage), `Carousel:{i}`)
	end
end

-- The night is over: the rides go back to where they rest.
function RidesService.endNight()
	if active then
		Rides.pose(set, 0)
	end
	active = false
	table.clear(riders)
	Workspace:SetAttribute("RideT0", nil)
end

-- Init: nothing to set up. Must not yield.
function RidesService:Init() end

-- Start: the ride loop, where riding pets hop to when let out, and riding pets that go back in their cage.
function RidesService:Start()
	RunService.Heartbeat:Connect(step)
	CageService.setHopResolver(function(cage: any): Vector3?
		local slot = cage:GetAttribute("RideSlot")
		if not active or type(slot) ~= "string" then
			return nil
		end
		return Rides.drop(set, slot, now())
	end)
	CageService.onRelock(function(cage: any, item: any)
		local slot = item:GetAttribute("RideSlot")
		if active and type(slot) == "string" then
			mount(cage, item, slot)
		end
	end)
end

return RidesService
