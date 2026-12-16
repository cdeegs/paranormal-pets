--!strict
-- Config/Carry: grabbing, dangling and tossing things with your mouth (Batches 2 and 3).
-- The server reads these to decide if a grab is allowed. The client only uses them for feel (aim arc, charge bar).

export type WeightClass = "Light" | "Medium" | "Heavy"
export type WeightInfo = { SpeedMultiplier: number, JumpMultiplier: number, TossMultiplier: number }

export type CarryConfig = {
	MouthAttribute: string,
	WeightAttribute: string,
	Tag: string,
	ItemIdAttribute: string,
	CarriedByAttribute: string,
	CarriedDensity: number,
	TargetSlack: number,
	PetFirst: number,
	LagGrace: number,
	GrabRange: number,
	GrabCooldown: number,
	MaxCarrySpeedCheck: number,
	Weights: { Light: WeightInfo, Medium: WeightInfo, Heavy: WeightInfo },
	Dangle: { RopeLength: number, MaxFrictionTorque: number, TwistLimit: number, MaxHangHeight: number },
	Toss: {
		MinCharge: number,
		ChargeTime: number,
		MinSpeed: number,
		MaxSpeed: number,
		UpAngle: number,
		CatchRadius: number,
		FlightSeconds: number,
		ThrowerGrace: number,
		WalkLead: number,
		LandedSpeed: number,
		PreviewDots: number,
		PreviewStep: number,
	},
	Panic: { RunBackEnabled: boolean, RunBackSpeed: number, RunBackDelay: number, StopDistance: number },
	Noise: { Interval: number },
}

local Carry: CarryConfig = {
	MouthAttribute = "CarryingItem", -- Player attribute CarryService sets to the item's id while the mouth is full (nil = empty)
	WeightAttribute = "CarryWeight", -- Player attribute: "Light" | "Medium" | "Heavy" while carrying (speed and jump)
	Tag = "Grabbable", -- CollectionService tag on every creature and relic Model you can pick up
	ItemIdAttribute = "ItemId", -- the Model's id in Config/Creatures or Config/Relics
	CarriedByAttribute = "CarriedBy", -- the Model's carrier UserId while it is in someone's mouth
	CarriedDensity = 0.05, -- a carried item is made this light so it swings without yanking the dog's head
	TargetSlack = 1.5, -- your screen only offers (highlights) items this much closer than GrabRange, so lag can't make the server say "too far"
	PetFirst = 3, -- playtest 2026-12-16: E by an open cage grabbed a chew toy, not the pet. A pet counts this many studs closer than loot
	LagGrace = 0.15, -- seconds of movement the server forgives when it measures a grab (the dog and the item both moved since your screen looked)
	GrabRange = 9, -- (was 7.5: on a phone a pet right beside the dog was "too far" because the mouth points forward) studs from the Jaw's MouthAttachment to the item; the server rejects anything further
	GrabCooldown = 0.35, -- seconds between grab or drop requests
	MaxCarrySpeedCheck = 40, -- studs/s: a player moving faster than this can't grab (speed-hack guard)

	-- How much a carried thing slows you down. Light = a Sheet Pup or a small relic.
	Weights = {
		Light = { SpeedMultiplier = 0.95, JumpMultiplier = 1.0, TossMultiplier = 1.0 },
		Medium = { SpeedMultiplier = 0.85, JumpMultiplier = 0.85, TossMultiplier = 0.9 },
		Heavy = { SpeedMultiplier = 0.7, JumpMultiplier = 0.6, TossMultiplier = 0.8 },
	},

	-- The item hangs from the Jaw on a BallSocketConstraint (Batch 2).
	Dangle = {
		RopeLength = 0.3, -- gap between the mouth and the top of the item (bigger = swings lower, may drag)
		MaxFrictionTorque = 8, -- higher = less wobbly swing
		TwistLimit = 45, -- degrees the item can spin around the hanging axis
		MaxHangHeight = 1.1, -- a big spook is bitten at most this high above its feet, so it hangs clear of the floor (mouth is 1.75 up)
	},

	-- Hold to charge, let go to throw (Batch 3).
	Toss = {
		MinCharge = 0.15, -- a tap below this just drops the item
		ChargeTime = 1.0, -- seconds to reach full power
		MinSpeed = 25, -- studs/s at the smallest charge
		MaxSpeed = 90, -- studs/s at full charge (times the weight's TossMultiplier)
		UpAngle = 50, -- degrees above the dog's look direction: a high lob, like a grenade
		CatchRadius = 4, -- studs: a thrown item is caught when it passes this close to an EMPTY mouth (mouth only, no walking into it)
		FlightSeconds = 3, -- longest an item counts as "in flight" (still catchable); then it's just a loose item
		WalkLead = 0.15, -- seconds of the dog's forward walking speed the throw starts ahead by (the server sees a walking dog slightly behind its screen)
		ThrowerGrace = 0.4, -- seconds before the thrower can catch their own toss
		PreviewDots = 24, -- dots in the aim arc shown while charging (your screen only)
		PreviewStep = 0.05, -- seconds of flight between dots
		LandedSpeed = 2, -- studs/s: slower than this after a moment in the air = landed
	},

	-- Dropped creatures run back toward their room (Batch 3).
	Panic = {
		RunBackEnabled = false, -- off (Charlie): dropped creatures stay where they land. true = they walk back home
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
