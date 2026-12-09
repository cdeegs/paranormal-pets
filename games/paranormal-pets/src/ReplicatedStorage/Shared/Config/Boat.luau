--!strict
-- Config/Boat: the drivable bank boat. Units: studs and seconds. BoatService drives it; BoatController sends the keys.

export type BoatConfig = {
	MaxSpeed: number, -- studs/s going forward (a dog sprints at 24, so you can jump off and keep up)
	ReverseFactor: number, -- share of MaxSpeed when going backwards
	Accel: number, -- how fast it speeds up and slows down (bigger = quicker)
	TurnRate: number, -- radians per second at full steering
	TurnNeedsSpeed: number, -- studs/s below which steering has less effect (no spinning on the spot)
	BumperDistance: number, -- studs from the hull centre at which a dock or stairs dead ahead stops the boat (the bow tip is about 13: a smaller number leaves a smaller gap)
	InputTimeout: number, -- seconds without a key message before the boat coasts
	PromptKey: string, -- shown on the prompt only; the key is set on the helm prompt by builder 80_house
}

local Boat: BoatConfig = {
	MaxSpeed = 20,
	ReverseFactor = 0.5,
	Accel = 1.6,
	TurnRate = 1.5,
	TurnNeedsSpeed = 4,
	BumperDistance = 14.8, -- the bow stops about 1 stud from a dock: close enough to hop across from the front
	InputTimeout = 0.5,
	PromptKey = "G",
}

return Boat
