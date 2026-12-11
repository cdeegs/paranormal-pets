--!strict
-- Config/Creatures: the 4 MVP creatures. Each one you bank unlocks a Form (a skin you wear) of the same id.
-- Rarity colors come from the house rarity ladder (Decision Register D11).

export type Rarity = "Common" | "Rare" | "Epic" | "Secret"
export type Creature = {
	Id: string,
	DisplayName: string,
	Rarity: Rarity,
	Weight: "Light" | "Medium" | "Heavy",
	Loudness: number, -- noise radius (studs) while carried; 0 = silent
	BankValue: number, -- coins added to the squad pool when banked
	SpawnWeight: number, -- relative chance per spawn point (0 = never from a normal spawn point)
	Order: number, -- position in the Collection Book
	Scale: number, -- size in the world, times the art's size (1 = as made in Blender). Cages grow to fit. 2026-12-11: about 60% of the dog's height
}

export type CreatureConfig = {
	RarityColors: { [Rarity]: Color3 },
	List: { Creature },
	ById: { [string]: Creature },
}

local List: { Creature } = {
	{ Id = "SheetPup", DisplayName = "Sheet Pup", Rarity = "Common", Weight = "Light", Loudness = 0, BankValue = 25, SpawnWeight = 70, Order = 1, Scale = 2.0 },
	{ Id = "MothBunny", DisplayName = "Moth Bunny", Rarity = "Rare", Weight = "Light", Loudness = 15, BankValue = 60, SpawnWeight = 25, Order = 2, Scale = 1.5 },
	{ Id = "PumpkinHound", DisplayName = "Pumpkin Hound", Rarity = "Epic", Weight = "Heavy", Loudness = 35, BankValue = 150, SpawnWeight = 5, Order = 3, Scale = 1.7 },
	-- The Secret never comes from a normal spawn point: the GL1TCH event places it (Batch 8).
	{ Id = "GlitchKitten", DisplayName = "GL1TCH Kitten", Rarity = "Secret", Weight = "Medium", Loudness = 50, BankValue = 500, SpawnWeight = 0, Order = 4, Scale = 1.7 },
}

-- Builds the lookup table by Id so other code can do Creatures.ById.SheetPup.
local function index(list: { Creature }): { [string]: Creature }
	local byId: { [string]: Creature } = {}
	for _, creature in list do
		byId[creature.Id] = creature
	end
	return byId
end

local Creatures: CreatureConfig = {
	RarityColors = {
		Common = Color3.fromRGB(184, 184, 184), -- #B8B8B8
		Rare = Color3.fromRGB(47, 155, 255), -- #2F9BFF
		Epic = Color3.fromRGB(179, 71, 240), -- #B347F0
		Secret = Color3.fromRGB(20, 20, 31), -- #14141F (black card, white text)
	},
	List = List,
	ById = index(List),
}

return Creatures
