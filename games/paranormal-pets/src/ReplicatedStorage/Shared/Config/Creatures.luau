--!strict
-- Config/Creatures: every pet you can rescue. Each one you bank unlocks a Form (a skin you wear) of the same id.
-- Rarity colors come from the house rarity ladder (Decision Register D11), plus Legendary (pets pass, 2026-12-11).
-- Pets pass (Charlie, 2026-12-11: "a lot more pets and rare variants made in Blender"): 14 new pets, 7 for the lighthouse and 7 for the
-- carnival (Maps), and two rare variants of every pet but the Secret: Moonlit (icy blue, sparkles) and Rainbow (rare!). A variant is
-- never picked straight from a spawn point: when a pet is picked, it may turn into its variant (Variants.Chance), worth more and in a
-- fancier cage (Config/Cages.Styles). Art: tools/blender/make_pets.py (new pets + variants), make_creatures.py (the first four).

export type Rarity = "Common" | "Rare" | "Epic" | "Legendary" | "Secret"
export type Creature = {
	Id: string,
	DisplayName: string,
	Rarity: Rarity,
	Weight: "Light" | "Medium" | "Heavy",
	Loudness: number, -- noise radius (studs) while carried; 0 = silent
	BankValue: number, -- coins added to the squad pool when banked
	SpawnWeight: number, -- relative chance per spawn point on its maps (0 = never from a normal spawn point)
	Order: number, -- position in the Collection Book
	Scale: number, -- size in the world, times the art's size (1 = as made in Blender). Cages grow to fit. About 2-3 studs tall
	Maps: { string }?, -- the maps it lives on (MapPlaces ids); nil = every map
	Variant: string?, -- "Moonlit" or "Rainbow" on a variant, nil on a normal pet
	BaseId: string?, -- a variant's normal pet
}

export type VariantRule = { Name: string, Chance: number, ValueMultiplier: number, LoudnessAdd: number }

export type CreatureConfig = {
	RarityColors: { [Rarity]: Color3 },
	RarityOrder: { Rarity },
	WorldScale: number,
	Variants: { VariantRule },
	VariantColors: { [string]: Color3 },
	List: { Creature },
	ById: { [string]: Creature },
	VariantsOf: { [string]: { Creature } },
}

local LIGHTHOUSE = { "Lighthouse" }
local CARNIVAL = { "Carnival" }
local LIGHTHOUSE_GARDEN = LIGHTHOUSE -- (the greenhouse has its own pets now: no longer borrowed)
local CARNIVAL_GARDEN = CARNIVAL
local GARDEN = { "Greenhouse" }

-- The normal pets. SpawnWeights are per map: on each map they add up to 100 (about 66% Common, 24% Rare, 8% Epic, 2% Legendary).
local Base: { Creature } = {
	-- every map
	{ Id = "SheetPup", DisplayName = "Sheet Pup", Rarity = "Common", Weight = "Light", Loudness = 0, BankValue = 25, SpawnWeight = 18, Order = 1, Scale = 2.0 },
	{ Id = "MothBunny", DisplayName = "Moth Bunny", Rarity = "Rare", Weight = "Light", Loudness = 15, BankValue = 60, SpawnWeight = 8, Order = 2, Scale = 1.5 },
	{ Id = "PumpkinHound", DisplayName = "Pumpkin Hound", Rarity = "Epic", Weight = "Heavy", Loudness = 35, BankValue = 150, SpawnWeight = 4, Order = 3, Scale = 1.7 },
	-- The Secret never comes from a normal spawn point: the GL1TCH event places it (Batch 8). It has no variants.
	{ Id = "GlitchKitten", DisplayName = "GL1TCH Kitten", Rarity = "Secret", Weight = "Medium", Loudness = 50, BankValue = 500, SpawnWeight = 0, Order = 4, Scale = 1.7 },

	-- the lighthouse (sea pets)
	{ Id = "JellyKitty", DisplayName = "Jelly Kitty", Rarity = "Common", Weight = "Light", Loudness = 0, BankValue = 25, SpawnWeight = 16, Order = 5, Scale = 1.8, Maps = LIGHTHOUSE },
	{ Id = "LanternDuckling", DisplayName = "Lantern Duckling", Rarity = "Common", Weight = "Light", Loudness = 0, BankValue = 25, SpawnWeight = 16, Order = 6, Scale = 1.6, Maps = LIGHTHOUSE_GARDEN },
	{ Id = "HermitHamster", DisplayName = "Hermit Hamster", Rarity = "Common", Weight = "Light", Loudness = 0, BankValue = 30, SpawnWeight = 16, Order = 7, Scale = 1.8, Maps = LIGHTHOUSE_GARDEN },
	{ Id = "FogFox", DisplayName = "Fog Fox", Rarity = "Rare", Weight = "Medium", Loudness = 15, BankValue = 65, SpawnWeight = 8, Order = 8, Scale = 1.5, Maps = LIGHTHOUSE_GARDEN },
	{ Id = "MoonSeal", DisplayName = "Moon Seal", Rarity = "Rare", Weight = "Medium", Loudness = 15, BankValue = 65, SpawnWeight = 8, Order = 9, Scale = 2.0, Maps = LIGHTHOUSE },
	{ Id = "AnchorTurtle", DisplayName = "Anchor Turtle", Rarity = "Epic", Weight = "Heavy", Loudness = 35, BankValue = 160, SpawnWeight = 4, Order = 10, Scale = 1.4, Maps = LIGHTHOUSE_GARDEN },
	{ Id = "KrakenKitten", DisplayName = "Kraken Kitten", Rarity = "Legendary", Weight = "Medium", Loudness = 40, BankValue = 300, SpawnWeight = 2, Order = 11, Scale = 1.8, Maps = LIGHTHOUSE },

	-- the Moonlight Carnival
	{ Id = "BalloonPup", DisplayName = "Balloon Pup", Rarity = "Common", Weight = "Light", Loudness = 0, BankValue = 25, SpawnWeight = 16, Order = 12, Scale = 1.5, Maps = CARNIVAL },
	{ Id = "PopcornHamster", DisplayName = "Popcorn Hamster", Rarity = "Common", Weight = "Light", Loudness = 0, BankValue = 30, SpawnWeight = 16, Order = 13, Scale = 1.8, Maps = CARNIVAL },
	{ Id = "CottonCandyLamb", DisplayName = "Cotton Candy Lamb", Rarity = "Common", Weight = "Light", Loudness = 0, BankValue = 25, SpawnWeight = 16, Order = 14, Scale = 1.9, Maps = CARNIVAL_GARDEN },
	{ Id = "ClownPoodle", DisplayName = "Clown Poodle", Rarity = "Rare", Weight = "Medium", Loudness = 15, BankValue = 65, SpawnWeight = 8, Order = 15, Scale = 1.45, Maps = CARNIVAL },
	{ Id = "TicketBat", DisplayName = "Ticket Bat", Rarity = "Rare", Weight = "Light", Loudness = 15, BankValue = 60, SpawnWeight = 8, Order = 16, Scale = 2.0, Maps = CARNIVAL_GARDEN },
	{ Id = "CarouselPony", DisplayName = "Carousel Pony", Rarity = "Epic", Weight = "Heavy", Loudness = 35, BankValue = 160, SpawnWeight = 4, Order = 17, Scale = 1.25, Maps = CARNIVAL },
	{ Id = "StarmaneCub", DisplayName = "Starmane Cub", Rarity = "Legendary", Weight = "Medium", Loudness = 40, BankValue = 300, SpawnWeight = 2, Order = 18, Scale = 1.85, Maps = CARNIVAL_GARDEN },
}

-- The Overgrown Greenhouse's pets. Charlie scrapped that map (2026-12-13), so they are out of the Book and never spawn. They stay
-- known by Id (Creatures.ById) so a save that already holds one still loads. Made in tools/blender/make_garden_pets.py.
local Retired: { Creature } = {
	{ Id = "SproutPup", DisplayName = "Sprout Pup", Rarity = "Common", Weight = "Light", Loudness = 0, BankValue = 25, SpawnWeight = 14, Order = 19, Scale = 1.7, Maps = GARDEN },
	{ Id = "LadybugKitten", DisplayName = "Ladybug Kitten", Rarity = "Common", Weight = "Light", Loudness = 0, BankValue = 25, SpawnWeight = 14, Order = 20, Scale = 1.8, Maps = GARDEN },
	{ Id = "ToadstoolMouse", DisplayName = "Toadstool Mouse", Rarity = "Common", Weight = "Light", Loudness = 0, BankValue = 30, SpawnWeight = 14, Order = 21, Scale = 2.2, Maps = GARDEN },
	{ Id = "PetalPiglet", DisplayName = "Petal Piglet", Rarity = "Common", Weight = "Light", Loudness = 0, BankValue = 30, SpawnWeight = 14, Order = 22, Scale = 1.8, Maps = GARDEN },
	{ Id = "FireflyFawn", DisplayName = "Firefly Fawn", Rarity = "Rare", Weight = "Medium", Loudness = 15, BankValue = 65, SpawnWeight = 8, Order = 23, Scale = 1.4, Maps = GARDEN },
	{ Id = "SnailPup", DisplayName = "Snail Pup", Rarity = "Rare", Weight = "Medium", Loudness = 15, BankValue = 65, SpawnWeight = 8, Order = 24, Scale = 1.7, Maps = GARDEN },
	{ Id = "BrambleBear", DisplayName = "Bramble Bear", Rarity = "Epic", Weight = "Heavy", Loudness = 35, BankValue = 160, SpawnWeight = 4, Order = 25, Scale = 1.3, Maps = GARDEN },
	{ Id = "DewdropDrake", DisplayName = "Dewdrop Drake", Rarity = "Legendary", Weight = "Medium", Loudness = 40, BankValue = 300, SpawnWeight = 2, Order = 26, Scale = 1.8, Maps = GARDEN },
}

-- Rare variants. Chance = odds a picked pet turns into this variant (checked in this order). Worth ValueMultiplier times the pet and
-- LoudnessAdd studs louder while carried (a sparkly pet is easier to spot).
local Variants: { VariantRule } = {
	{ Name = "Rainbow", Chance = 0.02, ValueMultiplier = 4, LoudnessAdd = 10 }, -- 1 in 50
	{ Name = "Moonlit", Chance = 0.08, ValueMultiplier = 2, LoudnessAdd = 5 }, -- 1 in 12 or so
}

-- Builds the full list: the normal pets, then each pet's variants (Book order after all the normal pets).
local function build(base: { Creature }, rules: { VariantRule }): { Creature }
	local list: { Creature } = table.clone(base)
	local order = #base
	for _, rule in { rules[2], rules[1] } do -- Book shows every Moonlit pet, then every Rainbow pet
		for _, c in base do
			if c.Rarity ~= "Secret" then
				order += 1
				table.insert(list, {
					Id = rule.Name .. c.Id,
					DisplayName = rule.Name .. " " .. c.DisplayName,
					Rarity = c.Rarity,
					Weight = c.Weight,
					Loudness = c.Loudness + rule.LoudnessAdd,
					BankValue = c.BankValue * rule.ValueMultiplier,
					SpawnWeight = 0,
					Order = order,
					Scale = c.Scale,
					Maps = c.Maps,
					Variant = rule.Name,
					BaseId = c.Id,
				})
			end
		end
	end
	return list
end

-- Builds the lookup table by Id so other code can do Creatures.ById.SheetPup.
local function index(list: { Creature }): { [string]: Creature }
	local byId: { [string]: Creature } = {}
	for _, creature in list do
		byId[creature.Id] = creature
	end
	return byId
end

local function variantsOf(list: { Creature }, rules: { VariantRule }): { [string]: { Creature } }
	local byBase: { [string]: { Creature } } = {}
	for _, rule in rules do
		for _, c in list do
			if c.Variant == rule.Name and c.BaseId then
				local into = byBase[c.BaseId] or {}
				byBase[c.BaseId] = into
				table.insert(into, c)
			end
		end
	end
	return byBase
end

local List = build(Base, Variants)
local Known = table.clone(List) -- every Id a save may hold: the live pets plus the retired ones
for _, c in build(Retired, Variants) do
	table.insert(Known, c)
end

local Creatures: CreatureConfig = {
	RarityColors = {
		Common = Color3.fromRGB(184, 184, 184), -- #B8B8B8
		Rare = Color3.fromRGB(47, 155, 255), -- #2F9BFF
		Epic = Color3.fromRGB(179, 71, 240), -- #B347F0
		Legendary = Color3.fromRGB(255, 159, 28), -- #FF9F1C
		Secret = Color3.fromRGB(20, 20, 31), -- #14141F (black card, white text)
	},
	RarityOrder = { "Common", "Rare", "Epic", "Legendary", "Secret" },
	-- Every pet in the world (and in your mouth) is this much bigger than its Scale says (Charlie, 2026-12-11: carried pets about 75% of
	-- how big they look worn). Cages grow to fit.
	WorldScale = 1.3,
	Variants = Variants,
	VariantColors = {
		Moonlit = Color3.fromRGB(190, 225, 255),
		Rainbow = Color3.fromRGB(255, 210, 120),
	},
	List = List,
	ById = index(Known),
	VariantsOf = variantsOf(List, Variants),
}

return Creatures
