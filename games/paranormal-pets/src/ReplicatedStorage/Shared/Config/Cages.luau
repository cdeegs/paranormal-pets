--!strict
-- Config/Cages: every spook (creature) starts the night locked in a cage (Charlie, 2026-12-11). A dog holds E (phone: hold the
-- plate, gamepad: hold R1) on the padlock to crack it like a vault. It takes time, the lock clicks while you work, and every click is
-- a noise the Lamplighter can hear (NoiseService). Each quarter of the way a tumbler drops with a louder CLUNK. Let go and the
-- progress stays; a second dog on the same lock makes it go faster. When it opens, the door swings, the padlock falls off and the
-- spook hops out in front of the door, ready to grab. Relics are not caged. The GL1TCH Kitten (an event) is not caged.
-- Change numbers here only. CageService (server) decides; CageController (client) only shows it.
export type PerRarity = { Common: number, Rare: number, Epic: number, Legendary: number, Secret: number }
export type CageStyles = {
	ByRarity: { [string]: string },
	ByMap: { [string]: { [string]: string } },
	ByVariant: { [string]: string },
	Rank: { [string]: number },
}

export type CagesConfig = {
	Enabled: boolean,
	TemplateName: string,
	Styles: CageStyles,
	FolderName: string,
	CagedAttribute: string,
	UnlockSeconds: PerRarity,
	HelperBoost: number,
	Range: number,
	KeepClear: number,
	FixedFacingAttribute: string,
	SnugReach: number,
	SnugGap: number,
	ClickEvery: number,
	ClickNoise: PerRarity,
	Tumblers: number,
	TumblerNoiseMultiplier: number,
	OpenNoiseMultiplier: number,
	Margin: number,
	MinScale: number,
	MaxScale: number,
	HopOut: number,
	FreedCalm: number,
}

local Cages: CagesConfig = {
	Enabled = true, -- false = spooks sit loose on the floor like before
	TemplateName = "Cage", -- ReplicatedStorage.Models.Cage (made by tools/blender/cage_template.lua from the Blender art)

	-- Pets pass (2026-12-11): the cage shows how rare the pet inside is. Each name is a template in ReplicatedStorage.Models
	-- (tools/blender/cages_template.lua makes the Cage_* ones from make_cages.py). A missing template falls back to TemplateName.
	Styles = {
		ByRarity = { Common = "Cage_Crate", Rare = "Cage", Epic = "Cage_Crystal", Legendary = "Cage_Golden", Secret = "Cage_Golden" },
		ByMap = { Carnival = { Common = "Cage_Circus" } }, -- a map's own look for some rarities
		ByVariant = { Moonlit = "Cage_Crystal", Rainbow = "Cage_Golden" }, -- a variant gets at least this cage
		Rank = { Cage_Crate = 1, Cage_Circus = 1, Cage = 2, Cage_Crystal = 3, Cage_Golden = 4 }, -- fancier = higher
	},
	FolderName = "Cages", -- Workspace.Live.Cages holds this night's cages (cleared with the items)
	CagedAttribute = "Caged", -- true on a creature Model while it is locked in (it can't be grabbed)

	-- Seconds one dog needs to crack a lock, by the spook's rarity (rarer = longer = more clicks for him to hear).
	UnlockSeconds = { Common = 4, Rare = 6, Epic = 9, Legendary = 10, Secret = 12 },
	HelperBoost = 0.75, -- each extra dog on the same lock adds this much speed (2 dogs = 1.75x)
	Range = 10, -- studs from the padlock a dog may be while unlocking (further = he stops unlocking)
	KeepClear = 6, -- studs from a cage's middle: a revived dog is never put down closer than this (it would be inside the bars)
	-- A spawn marker with this attribute (true) is in a narrow place (the lighthouse's outer deck): the cage stands the way the marker
	-- points and slides sideways until it rests against the wall beside it, so the walkway on the other side stays as wide as it can.
	FixedFacingAttribute = "FixedFacing",
	SnugReach = 4, -- studs past the cage's side to look for that wall
	SnugGap = 0.1, -- studs left between the cage and the wall (no z-fighting, no clipping)

	ClickEvery = 0.9, -- seconds between lock clicks while someone is unlocking
	ClickNoise = { Common = 11, Rare = 15, Epic = 20, Legendary = 23, Secret = 26 }, -- noise radius (studs) of one click
	Tumblers = 4, -- the lock drops a tumbler at each 1/Tumblers of the way: a louder clunk
	TumblerNoiseMultiplier = 1.8, -- a tumbler clunk is this much louder than a click
	OpenNoiseMultiplier = 2.2, -- the padlock falling off is this much louder than a click

	Margin = 0.6, -- studs of room around the spook inside the cage
	MinScale = 0.8, -- the cage art is never smaller than this (times its Blender size) ...
	MaxScale = 3.0, -- ... or bigger than this
	HopOut = 2.5, -- studs in front of the door the spook hops to when the cage opens
	FreedCalm = 3, -- seconds a freed jackpot spook stays put before it starts running away
}

return Cages
