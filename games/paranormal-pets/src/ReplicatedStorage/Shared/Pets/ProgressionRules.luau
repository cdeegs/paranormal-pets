--!strict
-- Pets/ProgressionRules: stars, perks and map unlocks as plain math (no Instances), so the spec can test every rule.
local Extras = require(script.Parent.Parent.Config.Extras)
local Progression = require(script.Parent.Parent.Config.Progression)
local PetGrow = require(script.Parent.Parent.Config.PetGrow)
local PetNames = require(script.Parent.Parent.Config.PetNames)
local Creatures = require(script.Parent.Parent.Config.Creatures)

local ProgressionRules = {}

-- The quota grows with the streak: `level` = nights the squad has cleared in a row (0 = a fresh night).
-- It also grows with the squad: `squad` dogs need Progression.SquadScale[squad] times the solo quota (1 dog = 1x).
function ProgressionRules.quotaScale(level: number?, squad: number?): number
	local nights = math.clamp(math.floor(level or 0), 0, Progression.Streak.MaxQuotaNights)
	local dogs = math.clamp(math.floor(squad or 1), 1, #Progression.SquadScale)
	return (1 + Progression.Streak.QuotaPerNight * nights) * Progression.SquadScale[dogs]
end

-- Coins needed for star `n` (1..3) on a map at streak `level` for a squad of `squad` dogs, or nil for an unknown map or star.
function ProgressionRules.starTarget(mapId: string, n: number, level: number?, squad: number?): number?
	local map = Progression.MapById[mapId]
	local mult = Progression.StarMultipliers[n]
	if map == nil or mult == nil then
		return nil
	end
	return math.ceil(math.floor(map.Quota * mult * ProgressionRules.quotaScale(level, squad) * 1000 + 0.5) / 1000)
end

-- How many stars (0..3) a squad pool earns on a map.
function ProgressionRules.starsFor(mapId: string, pool: number, level: number?, squad: number?): number
	local stars = 0
	for n = 1, #Progression.StarMultipliers do
		local target = ProgressionRules.starTarget(mapId, n, level, squad)
		if target and pool >= target then
			stars = n
		end
	end
	return stars
end

-- The stars a night earns: starsFor, except a rookie's first nights (`freeStar`) always earn star 1 once anything is rescued.
function ProgressionRules.nightStars(mapId: string, pool: number, level: number?, squad: number?, freeStar: boolean?): number
	local stars = ProgressionRules.starsFor(mapId, pool, level, squad)
	if freeStar and pool > 0 then
		stars = math.max(stars, 1)
	end
	return stars
end

-- The next target to aim for given the pool so far (nil once all 3 stars are earned).
function ProgressionRules.nextTarget(mapId: string, pool: number, level: number?, squad: number?): number?
	for n = 1, #Progression.StarMultipliers do
		local target = ProgressionRules.starTarget(mapId, n, level, squad)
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

-- How many different kinds of pet a dog has rescued (the Pet Book: Pets.Book, id -> times rescued).
function ProgressionRules.petsFound(book: { [string]: number }?): number
	local n = 0
	if book then
		for _, c in Creatures.List do
			if (book[c.Id] or 0) > 0 then
				n += 1
			end
		end
	end
	return n
end

-- True if a map is playable now: it exists, is built, and you have found enough kinds of pet.
function ProgressionRules.mapOpen(mapId: string, book: { [string]: number }?): boolean
	local map = Progression.MapById[mapId]
	return map ~= nil and map.Available and ProgressionRules.petsFound(book) >= map.PetsToUnlock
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
	return math.clamp(math.floor(n), 0, perk.MaxLevel + 4) -- +4: pets and roles can add levels past the shop cap
end

-- The level of a creature pet from how often you banked it (Book count): 0 if never.
function ProgressionRules.petLevel(book: { [string]: number }, petId: string): number
	local n = book[petId] or 0
	local level = 0
	for i, need in Extras.PetLevels do
		if n >= need then
			level = i
		end
	end
	return level
end

-- How many times a pet has grown (0 = not yet, up to #Config/PetGrow.Stages).
function ProgressionRules.growStage(grow: { [string]: number }?, petId: string): number
	local n = if grow then grow[petId] or 0 else 0
	return math.clamp(math.floor(n), 0, #PetGrow.Stages)
end

-- The name a player gave a pet (Pets.Names holds a position in Config/PetNames), or nil if it has none.
function ProgressionRules.petName(names: { [string]: number }?, petId: string): string?
	local i = if names then names[petId] else nil
	return if type(i) == "number" then PetNames[i] else nil
end

-- A new name for a pet: a position in Config/PetNames that is not `current`. `roll` is a random number in [0, 1).
function ProgressionRules.rollName(current: number?, roll: number): number
	local n = #PetNames
	local i = math.clamp(math.floor(roll * n) + 1, 1, n)
	if i == current then
		i = i % n + 1
	end
	return i
end

-- The daily cuddle (Config/PetGrow.Cuddle): the coins the pets at home give, and how many kinds live there.
function ProgressionRules.cuddleCoins(book: { [string]: number }, grow: { [string]: number }?): (number, number)
	local coins, kinds = 0, 0
	for _, c in Creatures.List do
		if (book[c.Id] or 0) > 0 then
			kinds += 1
			coins += (PetGrow.Cuddle.Coins[c.Rarity] or 0) * (1 + PetGrow.Cuddle.StageBonus * ProgressionRules.growStage(grow, c.Id))
		end
	end
	return math.floor(coins + 0.5), kinds
end

-- A pet's next grow stage and whether it is a high enough pet level for it now: (nil, false) once it is fully grown.
function ProgressionRules.nextGrow(book: { [string]: number }, grow: { [string]: number }?, petId: string): (PetGrow.Stage?, boolean)
	local stage = PetGrow.Stages[ProgressionRules.growStage(grow, petId) + 1]
	if stage == nil then
		return nil, false
	end
	return stage, ProgressionRules.petLevel(book, petId) >= stage.NeedLevel
end

-- The extra perk levels your equipped pet and your squad role give (perk id -> levels). Each grow stage of the pet adds one
-- more level of its perk (Config/PetGrow; pets with no perk add DefaultPerk).
function ProgressionRules.bonusLevels(book: { [string]: number }, petId: string, role: string, grow: { [string]: number }?): { [string]: number }
	local out: { [string]: number } = {}
	local bonus = Extras.PetBonus[petId]
	if bonus then
		out[bonus.Perk] = (out[bonus.Perk] or 0) + ProgressionRules.petLevel(book, petId)
	end
	local stage = ProgressionRules.growStage(grow, petId)
	if stage > 0 and (book[petId] or 0) > 0 then
		local perk = if bonus then bonus.Perk else PetGrow.DefaultPerk
		out[perk] = (out[perk] or 0) + stage
	end
	local r = Extras.RoleById[role]
	if r then
		out[r.Perk] = (out[r.Perk] or 0) + r.Levels
	end
	return out
end

-- Shop levels plus pet and role levels, as one perks table the other rules read.
function ProgressionRules.merge(perks: { [string]: number }, extra: { [string]: number }): { [string]: number }
	local out: { [string]: number } = {}
	for id, n in perks do
		out[id] = n
	end
	for id, n in extra do
		out[id] = (out[id] or 0) + n
	end
	return out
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

-- Quick Revive: seconds off the lone-dog revive time.
function ProgressionRules.quickRevive(perks: { [string]: number }): number
	return perLevel("QuickRevive") * lvl(perks, "QuickRevive")
end

-- Golden Collar: multiplier on the coins you earn from a run.
function ProgressionRules.coins(perks: { [string]: number }): number
	return 1 + perLevel("GoldenCollar") * lvl(perks, "GoldenCollar")
end

-- The squad's streak level: the lowest streak among the dogs in the run, so a newcomer never faces a veteran's quota.
function ProgressionRules.squadLevel(streaks: { number }): number
	local lowest = math.huge
	for _, n in streaks do
		lowest = math.min(lowest, math.max(0, math.floor(n)))
	end
	return if lowest == math.huge then 0 else lowest
end

-- Extra payout from the streak (0.1 per cleared night, capped).
function ProgressionRules.streakBonus(level: number): number
	return Progression.Streak.PayoutPerNight * math.clamp(math.floor(level), 0, Progression.Streak.MaxPayoutNights)
end

-- After a night: a star moves the streak on (+1). No star keeps it where it is (Streak.KeepOnFail), or resets it. Returns the new streak.
function ProgressionRules.nextStreak(streak: number, starsEarned: number): number
	if starsEarned >= 1 then
		return streak + 1
	end
	return if Progression.Streak.KeepOnFail then streak else 0
end

-- Every coin multiplier together: perks (Golden Collar) + streak bonus + VIP are added up, then the 2x boost multiplies.
function ProgressionRules.payoutMultiplier(perks: { [string]: number }, level: number, vip: boolean, boosted: boolean): number
	local sum = ProgressionRules.coins(perks) + ProgressionRules.streakBonus(level) + (if vip then Progression.Bonus.VipCoins else 0)
	return sum * (if boosted then Progression.Bonus.BoostMultiplier else 1)
end

-- Today's contracts for a day number (days since 1970, UTC): the same three for everyone, different each day.
function ProgressionRules.todaysContracts(day: number): { Progression.Contract }
	local list = Progression.Daily.Contracts
	local out: { Progression.Contract } = {}
	local n = #list
	for k = 0, math.min(Progression.Daily.PerDay, n) - 1 do
		table.insert(out, list[(day * 3 + k * 2) % n + 1])
	end
	return out
end

export type Daily = { Day: number, LoginStreak: number, Progress: { [string]: number }, Done: { [string]: boolean } }

-- First login of a day: starts fresh contracts and a login streak, returns the login bonus coins (0 if you already logged in today).
function ProgressionRules.loginUpdate(daily: Daily, today: number): number
	if daily.Day == today then
		return 0
	end
	daily.LoginStreak = if daily.Day == today - 1 then daily.LoginStreak + 1 else 1
	daily.Day = today
	daily.Progress = {}
	daily.Done = {}
	return Progression.Daily.LoginBonus * math.min(daily.LoginStreak, Progression.Daily.LoginBonusMaxDays)
end

-- Adds progress for an event ("creature", "relic", "coins", "clear", "golden", "survive"). Returns the contracts this completed.
function ProgressionRules.addProgress(daily: Daily, event: string, amount: number): { Progression.Contract }
	local completed: { Progression.Contract } = {}
	for _, c in ProgressionRules.todaysContracts(daily.Day) do
		if c.Event == event and not daily.Done[c.Id] then
			local now = (daily.Progress[c.Id] or 0) + amount
			daily.Progress[c.Id] = math.min(now, c.Target)
			if now >= c.Target then
				daily.Done[c.Id] = true
				table.insert(completed, c)
			end
		end
	end
	return completed
end

return ProgressionRules
