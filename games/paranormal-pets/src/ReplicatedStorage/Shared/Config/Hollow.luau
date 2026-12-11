--!strict
-- Config/Hollow: Pawprint Hollow (v135 review add 3). Every dog's lobby plot is their pet home: every kind of pet they have ever
-- rescued lives there and wanders around, so friends walking past see your collection. The server lists the pets on each plot
-- (ShowcaseService, plot attribute HollowPets); every client animates the plots near its camera (HollowController).

export type HollowConfig = {
	MaxPets: number,
	Scale: number,
	Speed: number,
	Pause: { number },
	HopHeight: number,
	ViewDistance: number,
	EdgeMargin: number,
	PedestalClear: number,
	Title: string,
}

local Hollow: HollowConfig = {
	MaxPets = 16, -- pets out at once on one plot (the newest kinds first are not tracked, so it is the rarest first)
	Scale = 2, -- the size of a pet in the hollow, times its model in ReplicatedStorage.Models.Creatures (about 1 stud)
	Speed = 3.5, -- studs per second while it trots
	Pause = { 1, 4 }, -- seconds it stops at each spot (random in this range)
	HopHeight = 0.35, -- studs: the little hop while it trots
	ViewDistance = 150, -- studs from your camera: plots further away put their pets away (cheap on phones)
	EdgeMargin = 2.5, -- studs kept clear of the fence
	PedestalClear = 3.5, -- studs kept clear of each relic pedestal
	Title = "Pawprint Hollow", -- the sign: "Charlie's Pawprint Hollow"
}

return Hollow
