--!strict
-- Pets/Rides: where the carnival's rides are at any moment (Config/MapRules.Rides, fun review 2026-12-13: "the rides move").
-- The server (Pets/RidesService) and every screen (Pets/RidesController) use this same code with the same clock (Workspace attribute
-- RideT0, server time), so the gondola you see is where the server thinks it is. The ride art is placed by CarnivalArt with
-- attributes: RotateAxis ("y" or "z") + RotatePivot on Wheel_Rotor, Carousel_Rotor, Carousel_Horses; HangPivot on Wheel_Gondola_NN.
-- The first time the server reads a piece it writes its resting CFrame as attribute RideOrigin, so a screen that joins late (the
-- piece already turned) still knows where it started.
-- Slots are named "Wheel:N" (gondola N) and "Carousel:N" (cage spot N on the deck).
local Config = require(script.Parent.Parent.Config.MapRules)
local MapRules = require(script.Parent.MapRules)

local Rides = {}

export type Piece = { part: BasePart, origin: CFrame }
export type Gondola = { part: BasePart, origin: CFrame, hang: Vector3 }
export type Ride = { pivot: Vector3, axis: Vector3, pieces: { Piece }, gondolas: { Gondola } }
export type Set = { wheel: Ride?, carousel: Ride? }

local function axisOf(name: any): Vector3
	if name == "z" then
		return Vector3.new(0, 0, 1)
	elseif name == "x" then
		return Vector3.new(1, 0, 0)
	end
	return Vector3.new(0, 1, 0)
end

-- Reads the rides under the carnival model. `remember` (server): write RideOrigin on pieces that have none yet.
function Rides.find(model: Instance, remember: boolean): Set
	local set: Set = { wheel = nil, carousel = nil }
	local gondolas: { Gondola } = {}
	for _, d in model:GetDescendants() do
		if not d:IsA("BasePart") then
			continue
		end
		local part = d :: BasePart
		local origin = part:GetAttribute("RideOrigin")
		if typeof(origin) ~= "CFrame" then
			if not remember then
				if part:GetAttribute("RotatePivot") ~= nil or part:GetAttribute("HangPivot") ~= nil then
					return { wheel = nil, carousel = nil } -- the server hasn't started the rides yet
				end
				continue
			end
			origin = part.CFrame
		end
		local pivot = part:GetAttribute("RotatePivot")
		local hang = part:GetAttribute("HangPivot")
		if typeof(pivot) == "Vector3" then
			if remember and part:GetAttribute("RideOrigin") == nil then
				part:SetAttribute("RideOrigin", origin)
			end
			local which = if string.find(part.Name, "Wheel") then "wheel" elseif string.find(part.Name, "Carousel") then "carousel" else nil
			if which then
				local ride: Ride? = (set :: any)[which]
				if ride == nil then
					ride = { pivot = pivot, axis = axisOf(part:GetAttribute("RotateAxis")), pieces = {}, gondolas = {} };
					(set :: any)[which] = ride
				end
				table.insert((ride :: Ride).pieces, { part = part, origin = origin :: CFrame })
			end
		elseif typeof(hang) == "Vector3" then
			if remember and part:GetAttribute("RideOrigin") == nil then
				part:SetAttribute("RideOrigin", origin)
			end
			table.insert(gondolas, { part = part, origin = origin :: CFrame, hang = hang })
		end
	end
	table.sort(gondolas, function(a: Gondola, b: Gondola): boolean
		return a.part.Name < b.part.Name
	end)
	if set.wheel then
		(set.wheel :: Ride).gondolas = gondolas
	end
	return set
end

-- The turn of each ride `t` seconds after RideT0.
function Rides.angles(t: number): (number, number)
	local R = Config.Rides
	return MapRules.rideAngle(t, R.WheelSeconds), MapRules.rideAngle(t, R.CarouselSeconds)
end

local function turn(ride: Ride, angle: number): CFrame
	return CFrame.new(ride.pivot) * CFrame.fromAxisAngle(ride.axis, angle) * CFrame.new(-ride.pivot)
end

-- Where gondola `g` hangs at this turn (it turns round the wheel and stays upright).
local function hangAt(ride: Ride, g: Gondola, angle: number): Vector3
	return turn(ride, angle) * g.hang
end

-- Puts every ride piece where it is `t` seconds after RideT0.
function Rides.pose(set: Set, t: number)
	local wheelA, carouselA = Rides.angles(t)
	local list: { { any } } = { { set.wheel, wheelA }, { set.carousel, carouselA } }
	for _, pair in list do
		local ride: Ride? = pair[1] :: any
		local angle: number = pair[2] :: any
		if ride == nil then
			continue
		end
		local spin = turn(ride, angle)
		for _, p in ride.pieces do
			p.part.CFrame = spin * p.origin
		end
		for _, g in ride.gondolas do
			g.part.CFrame = g.origin + (hangAt(ride, g, angle) - g.hang)
		end
	end
end

-- How many slots each ride has.
function Rides.count(set: Set, rideName: string): number
	if rideName == "Wheel" then
		return if set.wheel then #(set.wheel :: Ride).gondolas else 0
	end
	return if set.carousel then Config.Rides.CarouselCages else 0
end

-- The CFrame of a slot's floor (upright, facing out of the ride) `t` seconds after RideT0, or nil if that ride is missing.
function Rides.slot(set: Set, slot: string, t: number): CFrame?
	local rideName, nText = string.match(slot, "^(%a+):(%d+)$")
	local n = tonumber(nText)
	if rideName == nil or n == nil then
		return nil
	end
	local wheelA, carouselA = Rides.angles(t)
	local R = Config.Rides
	if rideName == "Wheel" and set.wheel then
		local ride = set.wheel :: Ride
		local g = ride.gondolas[n :: number]
		if g == nil then
			return nil
		end
		local floor = hangAt(ride, g, wheelA) - Vector3.new(0, R.GondolaFloor, 0)
		return CFrame.lookAt(floor, floor + Vector3.new(1, 0, 0)) -- the door faces the boarding deck's side (+X)
	elseif rideName == "Carousel" and set.carousel then
		local ride = set.carousel :: Ride
		local a = math.rad(R.CarouselSlotAngle) + ((n :: number) - 1) * 2 * math.pi / math.max(R.CarouselCages, 1)
		local outward = Vector3.new(math.cos(a), 0, math.sin(a))
		local rest = ride.pivot + outward * R.CarouselRadius + Vector3.new(0, R.CarouselDeck, 0)
		local at = turn(ride, carouselA) * rest
		local out = turn(ride, carouselA):VectorToWorldSpace(outward)
		return CFrame.lookAt(at, at + out) -- the door faces out, toward the dogs on the plaza
	end
	return nil
end

-- Where a pet let out of a riding cage hops to (on the ground by the ride) `t` seconds after RideT0.
function Rides.drop(set: Set, slot: string, t: number): Vector3?
	local rideName = string.match(slot, "^(%a+):")
	local R = Config.Rides
	if rideName == "Wheel" and set.wheel then
		return (set.wheel :: Ride).pivot + R.WheelDrop
	elseif rideName == "Carousel" and set.carousel then
		local cf = Rides.slot(set, slot, t)
		local ride = set.carousel :: Ride
		if cf == nil then
			return nil
		end
		local out = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
		out = if out.Magnitude > 0.01 then out.Unit else Vector3.new(1, 0, 0)
		return Vector3.new(ride.pivot.X, ride.pivot.Y + 0.5, ride.pivot.Z) + out * R.CarouselDrop
	end
	return nil
end

return Rides
