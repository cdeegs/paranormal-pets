--!strict
-- Config/Relics: things you carry back to the van and sell for coins (Batch 4).

export type Relic = {
	Id: string,
	DisplayName: string,
	Weight: "Light" | "Medium" | "Heavy",
	Value: number, -- coins added to the squad pool when banked
	SpawnWeight: number,
}

export type RelicConfig = { List: { Relic }, ById: { [string]: Relic } }

local List: { Relic } = {
	{ Id = "Candlestick", DisplayName = "Candlestick", Weight = "Light", Value = 10, SpawnWeight = 40 },
	{ Id = "TeaCup", DisplayName = "Haunted Teacup", Weight = "Light", Value = 15, SpawnWeight = 30 },
	{ Id = "MusicBox", DisplayName = "Music Box", Weight = "Medium", Value = 40, SpawnWeight = 20 },
	{ Id = "Grandfather", DisplayName = "Tiny Grandfather Clock", Weight = "Heavy", Value = 90, SpawnWeight = 10 },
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
