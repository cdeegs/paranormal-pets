--!strict
-- Pets/Tests/ComebackRules.spec: the daily gift ladder and the Pet of the Week. Studio: require(ReplicatedStorage.Shared.Pets.Tests["ComebackRules.spec"])()
local Rules = require(script.Parent.Parent.ComebackRules)
local Comeback = require(script.Parent.Parent.Parent.Config.Comeback)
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

	local g = { Last = 0, Streak = 0, Forgiven = false }
	local gift, day = Rules.claim(g, 100)
	check(gift ~= nil and day == 1 and g.Streak == 1, "first claim is day 1")
	check((Rules.claim(g, 100)) == nil, "one claim a day")
	local _g2, day2 = Rules.claim(g, 101)
	check(day2 == 2, "next day is day 2")
	local _, d3, saved = Rules.claim(g, 103) -- missed day 102
	check(d3 == 3 and saved and g.Forgiven, "one missed day is forgiven")
	local _, d1 = Rules.claim(g, 105) -- missed 104 too, forgiven already used
	check(d1 == 1 and g.Streak == 1, "a second missed day starts again")
	for t = 106, 111 do
		Rules.claim(g, t)
	end
	check(g.Streak == 7 and Rules.ladderDay(g.Streak) == #Comeback.Ladder and not g.Forgiven, "day 7 resets the safety net")
	check(Rules.ladderDay(8) == 1, "the ladder loops")
	local _, _, s2 = Rules.claim(g, 120)
	check(not s2 and g.Streak == 1, "a long break starts again")

	for w = 0, #Comeback.EventPets * 2 do
		local id = Rules.eventPet(w)
		check(Creatures.ById[id] ~= nil and Creatures.ById["Moonlit" .. id] ~= nil, `week {w} pet {id} and its Moonlit version exist`)
	end
	local ev = { Week = 0, Count = 0, Got = {} }
	Rules.ensureWeek(ev, 5)
	check(#Rules.addRescue(ev) == 1, "first rescue pays step 1")
	check(#Rules.addRescue(ev) == 0, "second pays nothing")
	check(#Rules.addRescue(ev) == 1, "third pays step 2")
	Rules.addRescue(ev)
	local last = Rules.addRescue(ev)
	check(#last == 1 and last[1].Variant == "Moonlit", "fifth pays the Moonlit pet")
	Rules.ensureWeek(ev, 6)
	check(ev.Count == 0, "a new week starts at 0")

	if #failures > 0 then
		error(`ComebackRules.spec failed {#failures}/{checks}: {table.concat(failures, "; ")}`)
	end
	return `ComebackRules.spec passed {checks} checks`
end
