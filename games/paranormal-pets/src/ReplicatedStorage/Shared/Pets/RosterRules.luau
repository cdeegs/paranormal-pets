--!strict
-- Pets/RosterRules: which pets live on which map, the rare-variant roll, and which cage a pet gets (Config/Creatures, Config/Cages).
-- Pure functions, so they can be tested.
local Creatures = require(script.Parent.Parent.Config.Creatures)
local Cages = require(script.Parent.Parent.Config.Cages)

local RosterRules = {}

-- True if the pet lives on `mapId` (no Maps list = every map).
function RosterRules.livesOn(creature: Creatures.Creature, mapId: string): boolean
	if creature.Maps == nil then
		return true
	end
	return table.find(creature.Maps :: { string }, mapId) ~= nil
end

-- The pets a spawn point on `mapId` can pick (normal pets with SpawnWeight > 0), as parallel lists: ids, weights, bank values.
function RosterRules.pool(mapId: string): ({ string }, { number }, { number })
	local ids: { string }, weights: { number }, values: { number } = {}, {}, {}
	for _, c in Creatures.List do
		if c.Variant == nil and c.SpawnWeight > 0 and RosterRules.livesOn(c, mapId) then
			table.insert(ids, c.Id)
			table.insert(weights, c.SpawnWeight)
			table.insert(values, c.BankValue)
		end
	end
	return ids, weights, values
end

-- A picked pet may turn into one of its variants. `roll` is a random number in [0, 1). Variants are checked in Config order
-- (Rainbow first), each taking its Chance of the range. Returns the id to spawn (the pet's own id most of the time).
function RosterRules.rollVariant(baseId: string, roll: number): string
	local variants = Creatures.VariantsOf[baseId]
	if variants == nil then
		return baseId
	end
	local edge = 0
	for _, rule in Creatures.Variants do
		edge += rule.Chance
		if roll < edge then
			for _, v in variants do
				if v.Variant == rule.Name then
					return v.Id
				end
			end
		end
	end
	return baseId
end

-- The cage template name for a pet on `mapId`: the map's own look for its rarity if it has one, else the rarity's cage; a variant
-- gets at least its variant cage (by Rank). Unknown rarity = Cages.TemplateName.
function RosterRules.cageStyle(id: string, mapId: string?): string
	local creature = Creatures.ById[id]
	if creature == nil then
		return Cages.TemplateName
	end
	local styles = Cages.Styles
	local byMap = if mapId then styles.ByMap[mapId] else nil
	local style = (if byMap then byMap[creature.Rarity] else nil) or styles.ByRarity[creature.Rarity] or Cages.TemplateName
	local fancy = if creature.Variant then styles.ByVariant[creature.Variant] else nil
	if fancy and (styles.Rank[fancy] or 0) > (styles.Rank[style] or 0) then
		style = fancy
	end
	return style
end

-- How many Book pages count toward Book milestones: normal pets and relics (variants are bonus pages, so milestones stay reachable).
function RosterRules.isBonusPage(id: string): boolean
	local creature = Creatures.ById[id]
	return creature ~= nil and creature.Variant ~= nil
end

return RosterRules
