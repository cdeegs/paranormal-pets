--!strict
-- Pets/Tests/ProgressionRules.spec: stars, map unlocks and perks. Studio: require(ReplicatedStorage.Shared.Pets.Tests["ProgressionRules.spec"])()
local Rules = require(script.Parent.Parent.ProgressionRules)
local Progression = require(script.Parent.Parent.Parent.Config.Progression)
local Creatures = require(script.Parent.Parent.Parent.Config.Creatures)
local PetGrow = require(script.Parent.Parent.Parent.Config.PetGrow)

return function(): string
	local failures: { string } = {}
	local checks = 0
	local function check(ok: boolean, label: string)
		checks += 1
		if not ok then
			table.insert(failures, label)
		end
	end
	local quota = Progression.MapById.Lighthouse.Quota
	check(Rules.starTarget("Lighthouse", 1) == quota, "star 1 is the quota")
	check(Rules.starTarget("Lighthouse", 3) == quota * 2, "star 3 is double the quota")
	check(Rules.starTarget("Nope", 1) == nil and Rules.starTarget("Lighthouse", 4) == nil, "unknown map or star")
	check(Rules.starsFor("Lighthouse", quota - 1) == 0, "just under the quota is no star")
	check(Rules.starsFor("Lighthouse", quota) == 1, "the quota is one star")
	check(Rules.starsFor("Lighthouse", math.ceil(quota * 1.5)) == 2, "1.5x is two stars")
	check(Rules.starsFor("Lighthouse", quota * 5) == 3, "way over is three stars")
	check(Rules.nextTarget("Lighthouse", 0) == quota, "first target is the quota")
	check(Rules.nextTarget("Lighthouse", quota * 5) == nil, "no target after three stars")

	local stars: { [string]: number } = {}
	check(Rules.mapOpen("Lighthouse", {}), "the first map is always open")
	check(not Rules.mapOpen("Mill", {}), "an unknown map stays closed")
	check(not Rules.mapOpen("Carnival", {}), "the carnival needs pets")
	check(not Rules.mapOpen("Carnival", { SheetPup = 2, MothBunny = 1, Nope = 5 }), "unknown pets add nothing")
	check(Rules.mapOpen("Carnival", { SheetPup = 1, MothBunny = 1, [Creatures.List[3].Id] = 1 }), "3 kinds of pet open the carnival")
	check(Rules.petsFound({ SheetPup = 4 }) == 1, "the same pet twice counts once")
	-- Every open map can really be unlocked: there are enough kinds of pet in the game.
	for _, map in Progression.Maps do
		check(map.PetsToUnlock <= #Creatures.List, `{map.Id} needs {map.PetsToUnlock} pets`)
	end
	local best, improved = Rules.recordStars(stars, "Lighthouse", 2)
	check(best == 2 and improved, "first record improves")
	best, improved = Rules.recordStars(stars, "Lighthouse", 1)
	check(best == 2 and not improved, "a worse run never lowers your stars")
	check(Rules.totalStars(stars) == 2, "stars add up")
	check(Rules.totalStars({ Nope = 3, Lighthouse = 9 }) == 3, "unknown maps ignored, stars capped at 3")

	for _, perk in Progression.Perks do
		check(#perk.Costs == perk.MaxLevel, `{perk.Id} has a cost per level`)
		check(Rules.perkCost(perk.Id, 0) == perk.Costs[1], `{perk.Id} first cost`)
		check(Rules.perkCost(perk.Id, perk.MaxLevel) == nil, `{perk.Id} maxes out`)
		check(not Rules.canBuy(perk.Id, 0, perk.Costs[1] - 1), `{perk.Id} needs the coins`)
		check(Rules.canBuy(perk.Id, 0, perk.Costs[1]), `{perk.Id} can be bought with enough coins`)
		for i = 2, perk.MaxLevel do
			check(perk.Costs[i] > perk.Costs[i - 1], `{perk.Id} costs rise`)
		end
	end
	check(Rules.perkCost("Nope", 0) == nil, "unknown perk")
	check(math.abs(Rules.jaw({}, 0.7) - 0.7) < 1e-9, "no jaw perk, no change")
	check(Rules.jaw({ StrongJaw = 5 }, 0.7) == 1, "max jaw removes the slowdown")
	check(Rules.jaw({ StrongJaw = 2 }, 0.5) > 0.5 and Rules.jaw({ StrongJaw = 2 }, 0.5) < 1, "mid jaw helps some")
	check(Rules.noise({}) == 1 and Rules.noise({ SneakyPaws = 5 }) < 1, "sneaky paws reduce noise")
	check(Rules.speed({}) == 1 and Rules.speed({ FastPaws = 5 }) > 1 and Rules.speed({ FastPaws = 5 }) <= 1.15, "fast paws a little faster")
	check(Rules.coins({}) == 1 and Rules.coins({ GoldenCollar = 5 }) > 1, "golden collar earns more")
	check(Rules.coins({ GoldenCollar = 99 }) == Rules.coins({ GoldenCollar = 9 }), "levels are capped (shop cap + 4 bonus levels)")
	check(Rules.petLevel({}, "SheetPup") == 0 and Rules.petLevel({ SheetPup = 1 }, "SheetPup") == 1 and Rules.petLevel({ SheetPup = 99 }, "SheetPup") == 5, "pet level from banked count")
	local bonus = Rules.bonusLevels({ SheetPup = 8 }, "SheetPup", "Decoy")
	check(bonus.FastPaws == 3 + 2, "pet level 3 + decoy role add Fast Paws levels")
	check(Rules.merge({ FastPaws = 2 }, bonus).FastPaws == 7, "merge adds bonus levels to shop levels")
	check(Rules.quickRevive({}) == 0 and Rules.quickRevive({ QuickRevive = 2 }) == 3, "quick revive takes seconds off")

	-- streak and payouts
	check(Rules.starTarget("Lighthouse", 1, 0) == quota, "level 0 is the base quota")
	check((Rules.starTarget("Lighthouse", 1, 3) :: number) > quota, "a streak raises the quota")
	check(Rules.starTarget("Lighthouse", 1, 99) == Rules.starTarget("Lighthouse", 1, Progression.Streak.MaxQuotaNights), "the quota growth is capped")
	check(Rules.starsFor("Lighthouse", quota, 4) == 0, "the base quota is not enough on night 5")
	-- squad size and the rookie's free star (v135 review F6)
	check(Rules.starTarget("Lighthouse", 1, 0, 1) == quota, "one dog needs the base quota")
	check(Rules.starTarget("Lighthouse", 1, 0, 4) == math.ceil(quota * Progression.SquadScale[4]), "four dogs need more")
	check(Rules.starTarget("Lighthouse", 1, 0, 9) == Rules.starTarget("Lighthouse", 1, 0, #Progression.SquadScale), "big squads use the last scale")
	check(Rules.nightStars("Lighthouse", 1, 0, 1, true) == 1, "a rookie's first rescue earns star 1")
	check(Rules.nightStars("Lighthouse", 0, 0, 1, true) == 0, "nothing rescued is no free star")
	check(Rules.nightStars("Lighthouse", 1, 0, 1, false) == 0, "no free star after the first nights")
	check(Rules.squadLevel({ 4, 1, 7 }) == 1 and Rules.squadLevel({}) == 0, "the squad plays at its lowest streak")
	check(Rules.nextStreak(2, 1) == 3 and Rules.nextStreak(2, 0) == (if Progression.Streak.KeepOnFail then 2 else 0), "a star extends the streak, none keeps the night")
	-- pet names and the daily cuddle (overhaul batch 6)
	check(Rules.petName(nil, "SheetPup") == nil and Rules.petName({ SheetPup = 1 }, "SheetPup") ~= nil, "a pet has a name once it is given one")
	check(Rules.rollName(1, 0) == 2 and Rules.rollName(nil, 0) == 1 and Rules.rollName(nil, 0.9999) >= 1, "a new name is never the same name")
	local cuddle, kinds = Rules.cuddleCoins({ SheetPup = 2, MothBunny = 1 }, { SheetPup = 1 })
	check(kinds == 2 and cuddle == math.floor(PetGrow.Cuddle.Coins.Common * (1 + PetGrow.Cuddle.StageBonus) + PetGrow.Cuddle.Coins.Rare + 0.5), "grown pets give more at the cuddle")
	check(Rules.streakBonus(0) == 0 and Rules.streakBonus(99) == Progression.Streak.PayoutPerNight * Progression.Streak.MaxPayoutNights, "payout bonus capped")
	check(Rules.payoutMultiplier({}, 0, false, false) == 1, "no bonuses, no change")
	check(Rules.payoutMultiplier({}, 0, true, false) == 1 + Progression.Bonus.VipCoins, "VIP adds coins")
	check(Rules.payoutMultiplier({}, 0, false, true) == 2, "the boost doubles")
	-- daily contracts
	local c1, c2 = Rules.todaysContracts(20000), Rules.todaysContracts(20001)
	check(#c1 == Progression.Daily.PerDay, "three contracts a day")
	local seen: { [string]: boolean } = {}
	local distinct = true
	for _, c in c1 do
		if seen[c.Id] then
			distinct = false
		end
		seen[c.Id] = true
	end
	check(distinct, "a day's contracts are all different")
	check(c1[1].Id ~= c2[1].Id or c1[2].Id ~= c2[2].Id, "contracts change each day")
	local daily: Rules.Daily = { Day = 0, LoginStreak = 0, Progress = {}, Done = {} }
	check(Rules.loginUpdate(daily, 20000) == Progression.Daily.LoginBonus, "first login pays the base bonus")
	check(Rules.loginUpdate(daily, 20000) == 0, "the same day pays nothing more")
	check(Rules.loginUpdate(daily, 20001) == Progression.Daily.LoginBonus * 2 and daily.LoginStreak == 2, "the next day grows the streak")
	check(Rules.loginUpdate(daily, 20005) == Progression.Daily.LoginBonus and daily.LoginStreak == 1, "missing a day restarts the streak")
	local first = Rules.todaysContracts(20005)[1]
	local done = Rules.addProgress(daily, first.Event, first.Target)
	check(#done >= 1 and daily.Done[first.Id] == true, "enough progress completes a contract")
	check(#Rules.addProgress(daily, first.Event, first.Target) == 0 or daily.Done[first.Id] == true, "a finished contract is not paid twice")

	if #failures > 0 then
		error(`ProgressionRules.spec failed {#failures}/{checks}: {table.concat(failures, "; ")}`)
	end
	return `ProgressionRules.spec passed ({checks} checks)`
end
