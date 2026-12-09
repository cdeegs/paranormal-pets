--!strict
-- Pets/ProgressionRules: stars, perks and map unlocks as plain math (no Instances), so the spec can test every rule.
local Progression = require(script.Parent.Parent.Config.Progression)

local ProgressionRules = {}

-- Coins needed for star `n` (1..3) on a map, or nil for an unknown map or star.
function ProgressionRules.starTarget(mapId: string, n: number): number?
	local map = Progression.MapById[mapId]
	local mult = Progression.StarMultipliers[n]
	if map == nil or mult == nil then
		return nil
	end
	return math.ceil(map.Quota * mult)
end

-- How many stars (0..3) a squad pool earns on a map.
function ProgressionRules.starsFor(mapId: string, pool: number): number
	local stars = 0
	for n = 1, #Progression.StarMultipliers do
		local target = ProgressionRules.starTarget(mapId, n)
		if target and pool >= target then
			stars = n
		end
	end
	return stars
end

-- The next target to aim for given the pool so far (nil once all 3 stars are earned).
function ProgressionRules.nextTarget(mapId: string, pool: number): number?
	for n = 1, #Progression.StarMultipliers do
		local target = ProgressionRules.starTarget(mapId, n)
		if target and pool < target then
			return target
		end
	end
	return nil
end

-- Your best stars summed over every map.
function ProgressionRules.totalStars(stars: { [string]: number }): number
	local total = 0
	for id, n in stars do
		if Progression.MapById[id] and type(n) == "number" then
			total += math.clamp(math.floor(n), 0, #Progression.StarMultipliers)
		end
	end
	return total
end

-- True if a map is playable now: it exists, is built, and you have the stars.
function ProgressionRules.mapOpen(mapId: string, stars: { [string]: number }): boolean
	local map = Progression.MapById[mapId]
	return map ~= nil and map.Available and ProgressionRules.totalStars(stars) >= map.StarsToUnlock
end

-- Records a run's stars: keeps the best. Returns the new best and whether it improved.
function ProgressionRules.recordStars(stars: { [string]: number }, mapId: string, earned: number): (number, boolean)
	local old = stars[mapId] or 0
	if earned > old then
		stars[mapId] = earned
		return earned, true
	end
	return old, false
end

-- Cost of the next level of a perk, or nil if it is maxed (or unknown).
function ProgressionRules.perkCost(perkId: string, level: number): number?
	local perk = Progression.PerkById[perkId]
	if perk == nil or level >= perk.MaxLevel then
		return nil
	end
	return perk.Costs[level + 1]
end

-- True if you can afford and may buy the next level.
function ProgressionRules.canBuy(perkId: string, level: number, money: number): boolean
	local cost = ProgressionRules.perkCost(perkId, level)
	return cost ~= nil and money >= cost
end

local function perLevel(perkId: string): number
	local perk = Progression.PerkById[perkId]
	return if perk then perk.PerLevel else 0
end

local function lvl(perks: { [string]: number }, perkId: string): number
	local perk = Progression.PerkById[perkId]
	local n = perks[perkId]
	if perk == nil or type(n) ~= "number" then
		return 0
	end
	return math.clamp(math.floor(n), 0, perk.MaxLevel)
end

-- Strong Jaw: moves a weight slowdown multiplier (e.g. 0.7) toward 1 by 20% of the gap per level.
function ProgressionRules.jaw(perks: { [string]: number }, baseMultiplier: number): number
	local keep = math.max(0, 1 - perLevel("StrongJaw") * lvl(perks, "StrongJaw"))
	return 1 - (1 - baseMultiplier) * keep
end

-- Sneaky Paws: multiplier on the noise radius a carried creature makes.
function ProgressionRules.noise(perks: { [string]: number }): number
	return math.max(0, 1 - perLevel("SneakyPaws") * lvl(perks, "SneakyPaws"))
end

-- Fast Paws: multiplier on walk and sprint speed.
function ProgressionRules.speed(perks: { [string]: number }): number
	return 1 + perLevel("FastPaws") * lvl(perks, "FastPaws")
end

-- Golden Collar: multiplier on the coins you earn from a run.
function ProgressionRules.coins(perks: { [string]: number }): number
	return 1 + perLevel("GoldenCollar") * lvl(perks, "GoldenCollar")
end

return ProgressionRules
