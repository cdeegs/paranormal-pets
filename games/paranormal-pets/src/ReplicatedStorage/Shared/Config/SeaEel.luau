--!strict
-- Config/SeaEel: the ghost eel of the lighthouse sea (Charlie, 2026-12-11: "no chase outside the lighthouse... do 1 and 2").
-- Now and then it picks a dog down at sea level (the water, the docks, under the lighthouse, the shipwreck island), shows a glowing
-- ring under it for Warning seconds, then leaps out in an arc. A dog still in the ring is splashed: it drops what it carries, gets
-- bumped away, and the splash is loud enough to call the Lamplighter. Never a catch, never a jumpscare: the ring is the fair warning
-- (3 s+, the house rule), and walking out of it is enough. SeaEelService decides; Pets/SeaEelController draws it.

export type SeaEelConfig = {
	Enabled: boolean,
	Maps: { string }, -- the maps it lives on (MapPlaces ids)
	StartAfter: number, -- seconds after his calm start (LamplighterSafeUntil) before the first leap
	Every: { number }, -- {min, max} seconds between leaps
	Warning: number, -- seconds the ring glows before it leaps
	Leap: number, -- seconds the leap lasts (the client animation)
	Radius: number, -- studs: the ring; a dog inside it when it leaps is splashed
	SeaLevel: number, -- a dog whose feet are below this height is "down at sea level" and can be picked
	BoatSafe: number, -- studs: dogs this close to the boat's hull are never picked (the boat is safe)
	Knock: number, -- sideways push of a splash (studs/s)
	Lift: number, -- upward push of a splash (studs/s)
	Noise: number, -- noise radius of a splash (calls the Lamplighter: Pets/NoiseService)
	NoRookie: boolean, -- no eel on a brand-new dog's first night
	Rookie: { Every: { number }, Warning: number }, -- a first night (when NoRookie is off): rarer, longer warning
	Color: Color3,
	EyeColor: Color3,
	Tentacles: { Path: { string }, Sway: number, SwaySpeed: number, Rise: number }, -- the sea tentacles (map art) sway, and rear up while the eel strikes
}

local SeaEel: SeaEelConfig = {
	Enabled = true,
	Maps = { "Lighthouse" },
	StartAfter = 15,
	Every = { 9, 16 }, -- playtest 2026-12-12: the lower floors were free, nothing happened down there (was 14..24)
	Warning = 3,
	Leap = 1.8,
	Radius = 7,
	-- playtest 2026-12-12: "there should be a reason not to go down": the bottom floor of the house (floor at 14) is in reach now
	SeaLevel = 17, -- the shipwreck rock tops out near 9, the house floor starts at 14
	BoatSafe = 14,
	Knock = 45,
	Lift = 35,
	Noise = 70,
	-- playtest 2026-12-12: "where are the glowing circles?" A first night never had the eel, and every Studio test is a first night.
	-- Now a first night has it too, after the first pet is home (his calm start), rarer and with a longer warning.
	NoRookie = false,
	Rookie = { Every = { 16, 26 }, Warning = 4 },
	Color = Color3.fromRGB(90, 230, 210),
	EyeColor = Color3.fromRGB(255, 240, 160),
	-- playtest 2026-12-12: "the tentacle guys don't do anything": they sway all night and rear up out of the sea at every strike
	Tentacles = { Path = { "Map", "SeaExtras", "Sea", "Sea_Tentacles" }, Sway = 6, SwaySpeed = 0.7, Rise = 4 },
}

return SeaEel
