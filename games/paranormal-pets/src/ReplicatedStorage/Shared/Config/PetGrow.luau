--!strict
-- Config/PetGrow: more pet depth and more to spend coins on between nights (Charlie, 2026-12-11). Change numbers here only.
--   * Grow: a pet you have rescued can grow 3 times (Big, Glowing, Mega) for coins + treats, once it is a high enough pet level
--     (pet level = how many you have rescued, Config/Extras.PetLevels). Each stage adds one level of that pet's perk while it
--     follows you (Config/Extras.PetBonus; pets with none add DefaultPerk), and the pet that follows you gets bigger (Scale),
--     and sparkles from Glowing.
--   * Snacks (Doghouse): a Lucky Bone (+Bonus coins on your next night, up to Max saved) and a Treat Bag (treats for coins).
--   * Coin cosmetics live in Config/Extras.Cosmetics (the ones with Coins).
--   * Cuddle (overhaul batch 6): once a day, stand in your Pawprint Hollow plot and cuddle your pets. Every kind of pet that
--     lives there gives Coins[its rarity], and StageBonus more for each time it has grown. With TreatKinds kinds or more you
--     also get Treats treats. So a bigger, more grown collection pays more every day. Names are in Config/PetNames.
export type Stage = { Name: string, Coins: number, Treats: number, NeedLevel: number, Scale: number, Sparkle: boolean }
export type Snack = { Id: string, Name: string, Blurb: string, Coins: number, Icon: string, Treats: number? }

export type PetGrowConfig = {
	Stages: { Stage },
	DefaultPerk: string,
	Snacks: { Snack },
	SnackById: { [string]: Snack },
	Lucky: { Bonus: number, Max: number },
	SparkleColor: Color3,
	Cuddle: { Coins: { [string]: number }, StageBonus: number, TreatKinds: number, Treats: number, Hold: number, Distance: number, HopSeconds: number },
	NameTagDistance: number,
}

local Snacks: { Snack } = {
	{ Id = "LuckyBone", Name = "Lucky Bone", Blurb = "+25% coins next night", Coins = 200, Icon = "bone" },
	{ Id = "TreatBag", Name = "Treat Bag", Blurb = "3 treats to grow pets", Coins = 450, Icon = "gift", Treats = 3 },
}
local SnackById: { [string]: Snack } = {}
for _, s in Snacks do
	SnackById[s.Id] = s
end

local PetGrow: PetGrowConfig = {
	Stages = {
		{ Name = "Big", Coins = 250, Treats = 1, NeedLevel = 1, Scale = 1.2, Sparkle = false },
		{ Name = "Glowing", Coins = 900, Treats = 3, NeedLevel = 2, Scale = 1.4, Sparkle = true },
		{ Name = "Mega", Coins = 2500, Treats = 6, NeedLevel = 3, Scale = 1.65, Sparkle = true },
	},
	DefaultPerk = "GoldenCollar",
	Snacks = Snacks,
	SnackById = SnackById,
	Lucky = { Bonus = 0.25, Max = 3 },
	SparkleColor = Color3.fromRGB(255, 236, 140),
	Cuddle = {
		Coins = { Common = 3, Rare = 6, Epic = 12, Legendary = 25, Secret = 40 },
		StageBonus = 0.5, -- +50% from a pet for each time it has grown (Mega = 2.5x)
		TreatKinds = 5, -- this many kinds of pet at home: the daily cuddle also gives treats
		Treats = 1,
		Hold = 0.4, -- seconds to hold the prompt
		Distance = 13, -- studs from the middle of the plot the prompt works
		HopSeconds = 1.6, -- how long the pets hop with hearts after a cuddle
	},
	NameTagDistance = 45, -- studs: how far away a pet's name can be read
}

return PetGrow
