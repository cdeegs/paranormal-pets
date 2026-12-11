--!strict
-- Pets/Tests/CageRules.spec: cage unlock speed, tumblers, noise and fit. Studio: require(ReplicatedStorage.Shared.Pets.Tests["CageRules.spec"])()
local CageRules = require(script.Parent.Parent.CageRules)
local Cages = require(script.Parent.Parent.Parent.Config.Cages)

return function(): string
	local failures: { string } = {}
	local checks = 0
	local function check(ok: boolean, label: string)
		checks += 1
		if not ok then
			table.insert(failures, label)
		end
	end

	check(CageRules.rate("Common", 0) == 0, "nobody on the lock: no progress")
	check(math.abs(CageRules.rate("Common", 1) * Cages.UnlockSeconds.Common - 1) < 1e-6, "one dog opens a Common in UnlockSeconds")
	check(CageRules.rate("Common", 2) > CageRules.rate("Common", 1), "two dogs are faster")
	check(CageRules.rate("Epic", 1) < CageRules.rate("Common", 1), "rarer locks take longer")
	check(CageRules.seconds("Nope") == Cages.UnlockSeconds.Common, "unknown rarity = Common")
	check(CageRules.tumbler(0) == 0 and CageRules.tumbler(1) == Cages.Tumblers, "tumblers run 0..Tumblers")
	check(CageRules.tumbler(0.26) == 1 and CageRules.tumbler(0.24) == 0, "a tumbler drops at each quarter")
	check(CageRules.noise("Epic") > CageRules.noise("Common"), "rarer locks click louder")
	check(CageRules.noise("Common", Cages.TumblerNoiseMultiplier) > CageRules.noise("Common"), "a clunk is louder than a click")
	local big = CageRules.scaleFor(Vector3.new(8, 8, 8), 5, 5)
	local small = CageRules.scaleFor(Vector3.new(1, 1, 1), 5, 5)
	check(big > small, "a bigger spook gets a bigger cage")
	check(small >= Cages.MinScale and big <= Cages.MaxScale, "cage scale stays in its limits")
	check(CageRules.scaleFor(Vector3.new(3, 3, 3), 5, 5) * 5 >= 3 + Cages.Margin * 2 - 1e-6, "the spook fits with room to spare")

	if #failures > 0 then
		error(`CageRules.spec failed {#failures}/{checks}: {table.concat(failures, "; ")}`)
	end
	return `CageRules.spec passed ({checks} checks)`
end
