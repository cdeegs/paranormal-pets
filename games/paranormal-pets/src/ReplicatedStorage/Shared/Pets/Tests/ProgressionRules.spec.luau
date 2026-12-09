--!strict
-- Pets/Tests/ProgressionRules.spec: stars, map unlocks and perks. Studio: require(ReplicatedStorage.Shared.Pets.Tests["ProgressionRules.spec"])()
local Rules = require(script.Parent.Parent.ProgressionRules)
local Progression = require(script.Parent.Parent.Parent.Config.Progression)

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
	check(Rules.mapOpen("Lighthouse", stars), "the first map is always open")
	check(not Rules.mapOpen("Graveyard", stars), "an unbuilt map stays closed")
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
	check(Rules.coins({ GoldenCollar = 99 }) == Rules.coins({ GoldenCollar = 5 }), "levels are capped")

	if #failures > 0 then
		error(`ProgressionRules.spec failed {#failures}/{checks}: {table.concat(failures, "; ")}`)
	end
	return `ProgressionRules.spec passed ({checks} checks)`
end
