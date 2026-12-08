--!strict
-- Config/Carry: grabbing, dangling and tossing things with your mouth (Batches 2 and 3).
-- The server reads these to decide if a grab is allowed. The client only uses them for feel (aim arc, charge bar).

export type WeightClass = "Light" | "Medium" | "Heavy"
export type WeightInfo = { SpeedMultiplier: number, JumpMultiplier: number, TossMultiplier: number }

export type CarryConfig = {
	MouthAttribute: string,
	WeightAttribute: string,
	GrabRange: number,
	GrabCooldown: number,
	MaxCarrySpeedCheck: number,
	Weights: { Light: WeightInfo, Medium: WeightInfo, Heavy: WeightInfo },
	Dangle: { MaxFrictionTorque: number, TwistLimit: number, SwingLimit: number },
	DropForwardSpeed: number,
	TagName: string,
	Toss: {
		MinCharge: number,
		ChargeTime: number,
		MinSpeed: number,
		MaxSpeed: number,
		UpAngle: number,
		CatchRadius: number,
		FlightSeconds: number,
		ThrowerGrace: number,
		LandedSpeed: number,
	},
	Panic: { RunBackSpeed: number, RunBackDelay: number, StopDistance: number },
	Noise: { Interval: number },
}

local Carry: CarryConfig = {
	WeightAttribute = "CarryWeight", -- Player attribute with the held item's weight class (Light, Medium or Heavy); nil = empty mouth
	TagName = "Grabbable", -- CollectionService tag on every item model you can pick up
	DropForwardSpeed = 4, -- studs/s the item is nudged forward when dropped, so it doesn't land on your head
	MouthAttribute = "CarryingItem", -- Player attribute CarryService sets to the item's id while the mouth is full (nil = empty)
	GrabRange = 6, -- studs from the Jaw's MouthAttachment to the item; the server rejects anything further
	GrabCooldown = 0.35, -- seconds between grab or drop requests
	MaxCarrySpeedCheck = 40, -- studs/s: a player moving faster than this can't grab (speed-hack guard)

	-- How much a carried thing slows you down. Light = a Sheet Pup or a small relic.
	Weights = {
		Light = { SpeedMultiplier = 0.95, JumpMultiplier = 1.0, TossMultiplier = 1.0 },
		Medium = { SpeedMultiplier = 0.85, JumpMultiplier = 0.85, TossMultiplier = 0.8 },
		Heavy = { SpeedMultiplier = 0.7, JumpMultiplier = 0.6, TossMultiplier = 0.6 },
	},

	-- The item hangs from the Jaw on a BallSocketConstraint (Batch 2).
	Dangle = {
		MaxFrictionTorque = 8, -- higher = less wobbly swing
		TwistLimit = 45, -- degrees the item can spin around the hanging axis
		SwingLimit = 80, -- degrees the item can swing away from straight down
	},

	-- Hold to charge, let go to throw (Batch 3).
	Toss = {
		MinCharge = 0.15, -- a tap below this just drops the item
		ChargeTime = 1.0, -- seconds to reach full power
		MinSpeed = 18, -- studs/s at the smallest charge
		MaxSpeed = 55, -- studs/s at full charge (times the weight's TossMultiplier)
		UpAngle = 25, -- degrees above the dog's look direction
		CatchRadius = 4, -- studs: a thrown item is caught when it passes this close to an EMPTY mouth (mouth only, no walking into it)
		FlightSeconds = 3, -- longest an item counts as "in flight" (still catchable); then it's just a loose item
		ThrowerGrace = 0.4, -- seconds before the thrower can catch their own toss
		LandedSpeed = 2, -- studs/s: slower than this after a moment in the air = landed
	},

	-- Dropped creatures run back toward their room (Batch 3).
	Panic = {
		RunBackSpeed = 10,
		RunBackDelay = 1.5, -- seconds on the floor before they start running
		StopDistance = 3, -- studs from the home spot where they stop and settle
	},

	-- Loud creatures make noise while you carry them (Config/Creatures.Loudness is the radius).
	Noise = {
		Interval = 1.5, -- seconds between noises while a loud creature is in your mouth
	},
}

return Carry
