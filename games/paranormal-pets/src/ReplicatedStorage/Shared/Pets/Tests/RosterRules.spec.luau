--!strict
-- Pets/Tests/RosterRules.spec: map pools, the rare-variant roll and cage styles. Studio: require(ReplicatedStorage.Shared.Pets.Tests["RosterRules.spec"])()
local RosterRules = require(script.Parent.Parent.RosterRules)
local Creatures = require(script.Parent.Parent.Parent.Config.Creatures)

return function(): string
	local failures: { string } = {}
	local checks = 0
	local function check(ok: boolean, label: string)
		checks += 1
		if not ok then
			table.insert(failures, label)
		end
	end

	-- pools: shared pets on both maps, map pets only on theirs, never a variant or the Secret
	for _, mapId in { "Lighthouse", "Carnival" } do
		local ids, weights, values = RosterRules.pool(mapId)
		check(#ids == #weights and #ids == #values and #ids >= 8, `{mapId} pool has pets`)
		check(table.find(ids, "SheetPup") ~= nil, `{mapId} has Sheet Pups`)
		check(table.find(ids, "GlitchKitten") == nil, `{mapId} never spawns the Secret`)
		local total = 0
		for i, id in ids do
			local c = Creatures.ById[id]
			check(c ~= nil and c.Variant == nil, `{mapId} pool {id} is a normal pet`)
			total += weights[i]
		end
		check(total == 100, `{mapId} weights add up to 100 (got {total})`)
	end
	local light = RosterRules.pool("Lighthouse")
	local carn = RosterRules.pool("Carnival")
	check(table.find(light, "JellyKitty") ~= nil and table.find(carn, "JellyKitty") == nil, "Jelly Kitty lives at the lighthouse")
	check(table.find(carn, "BalloonPup") ~= nil and table.find(light, "BalloonPup") == nil, "Balloon Pup lives at the carnival")

	-- variants: every pet but the Secret has a Moonlit and a Rainbow one, worth more
	for _, c in Creatures.List do
		if c.Variant == nil and c.Rarity ~= "Secret" then
			local m, r = Creatures.ById["Moonlit" .. c.Id], Creatures.ById["Rainbow" .. c.Id]
			check(m ~= nil and r ~= nil, `{c.Id} has both variants`)
			if m and r then
				check(m.BankValue > c.BankValue and r.BankValue > m.BankValue, `{c.Id} variants are worth more`)
				check(m.SpawnWeight == 0 and r.SpawnWeight == 0 and m.BaseId == c.Id, `{c.Id} variants only come from the roll`)
			end
		end
	end
	check(Creatures.ById.MoonlitGlitchKitten == nil, "the Secret has no variants")
	check(RosterRules.rollVariant("SheetPup", 0.0) == "RainbowSheetPup", "lowest roll = Rainbow")
	check(RosterRules.rollVariant("SheetPup", 0.05) == "MoonlitSheetPup", "next slice = Moonlit")
	check(RosterRules.rollVariant("SheetPup", 0.5) == "SheetPup", "most rolls = the normal pet")
	check(RosterRules.rollVariant("GlitchKitten", 0.0) == "GlitchKitten", "no variants: unchanged")
	check(RosterRules.rollVariant("Nope", 0.0) == "Nope", "unknown id: unchanged")

	-- ids are unique and Book order has no gaps
	local seen, orders = {}, {}
	for _, c in Creatures.List do
		check(seen[c.Id] == nil, `{c.Id} is unique`)
		seen[c.Id] = true
		orders[c.Order] = true
	end
	for i = 1, #Creatures.List do
		check(orders[i] == true, `Book page {i} exists`)
	end

	-- cages
	check(RosterRules.cageStyle("SheetPup", "Lighthouse") == "Cage_Crate", "Common at the lighthouse = crate")
	check(RosterRules.cageStyle("SheetPup", "Carnival") == "Cage_Circus", "Common at the carnival = circus wagon")
	check(RosterRules.cageStyle("FogFox", "Lighthouse") == "Cage", "Rare = the iron cage")
	check(RosterRules.cageStyle("KrakenKitten", "Lighthouse") == "Cage_Golden", "Legendary = golden")
	check(RosterRules.cageStyle("MoonlitSheetPup", "Carnival") == "Cage_Crystal", "a Moonlit Common gets a crystal cage")
	check(RosterRules.cageStyle("RainbowFogFox", "Lighthouse") == "Cage_Golden", "a Rainbow pet gets a golden cage")
	check(RosterRules.cageStyle("MoonlitKrakenKitten", "Lighthouse") == "Cage_Golden", "a variant never gets a plainer cage")
	check(RosterRules.isBonusPage("MoonlitSheetPup") and not RosterRules.isBonusPage("SheetPup"), "variants are bonus Book pages")

	if #failures > 0 then
		error(`RosterRules.spec: {#failures} of {checks} failed:\n  ` .. table.concat(failures, "\n  "))
	end
	return `RosterRules.spec: {checks} checks passed`
end
