--!strict
-- Config/Relics: dog loot you carry back to the boat and sell for coins: treats, chew toys, chewed-up sneakers, a golden bone.

export type Relic = {
	Id: string,
	DisplayName: string,
	Weight: "Light" | "Medium" | "Heavy",
	Value: number, -- coins added to the squad pool when banked
	SpawnWeight: number,
}

export type RelicConfig = { List: { Relic }, ById: { [string]: Relic } }

local List: { Relic } = {
	{ Id = "DogTreat", DisplayName = "Bone Treat", Weight = "Light", Value = 10, SpawnWeight = 40 },
	{ Id = "ChewToy", DisplayName = "Squeaky Chew Toy", Weight = "Light", Value = 15, SpawnWeight = 30 },
	{ Id = "Sneaker", DisplayName = "Chewed-Up Sneaker", Weight = "Medium", Value = 40, SpawnWeight = 20 },
	{ Id = "GoldenBone", DisplayName = "Golden Bone", Weight = "Heavy", Value = 180, SpawnWeight = 10 },
}

-- Builds the lookup table by Id.
local function index(list: { Relic }): { [string]: Relic }
	local byId: { [string]: Relic } = {}
	for _, relic in list do
		byId[relic.Id] = relic
	end
	return byId
end

local Relics: RelicConfig = { List = List, ById = index(List) }

return Relics
