--!strict
-- Pets/Tests/TierRules.spec: loot gets better the higher the floor. Studio: require(ReplicatedStorage.Shared.Pets.Tests["TierRules.spec"])()
local TierRules = require(script.Parent.Parent.TierRules)

local function argmax(list: { number }): number
	local best = 1
	for i, w in list do
		if w > list[best] then
			best = i
		end
	end
	return best
end

return function(): string
	local failures: { string } = {}
	local checks = 0
	local function check(ok: boolean, label: string)
		checks += 1
		if not ok then
			table.insert(failures, label)
		end
	end

	local values = { 25, 60, 150 } -- Sheet Pup, Moth Bunny, Pumpkin Hound
	local spawn = { 70, 25, 5 }
	for tiers = 2, 6 do
		local bottom = TierRules.weights(values, spawn, 1, tiers)
		local top = TierRules.weights(values, spawn, tiers, tiers)
		check(argmax(bottom) == 1, tiers .. " floors: the ground floor favors the cheapest")
		check(argmax(top) == 3, tiers .. " floors: the top floor favors the priciest")
		check(top[3] > top[1] * 5, tiers .. " floors: the top floor mostly gives the priciest")
		check(bottom[1] > bottom[3] * 5, tiers .. " floors: the ground floor mostly gives the cheapest")
	end
	-- The best-value pick climbs as the floor climbs (relics, 4 items, shuffled order).
	local relics = { 90, 10, 40, 15 }
	local relicSpawn = { 10, 40, 20, 30 }
	local last = 0
	for tier = 1, 5 do
		local w = TierRules.weights(relics, relicSpawn, tier, 5)
		local best = argmax(w)
		check(relics[best] >= last, "relic value never drops going up (floor " .. tier .. ")")
		last = relics[best]
	end
	-- Never-spawn items stay at zero, and every other weight is positive.
	local w = TierRules.weights({ 25, 500 }, { 70, 0 }, 3, 3)
	check(w[2] == 0 and w[1] > 0, "weight 0 items never spawn")
	for _, x in TierRules.weights(values, spawn, 2, 5) do
		check(x > 0, "every normal item can appear on every floor")
	end
	check(#TierRules.weights({}, {}, 1, 1) == 0, "no items, no weights")

	if #failures > 0 then
		error("TierRules.spec: " .. #failures .. " of " .. checks .. " failed:\n  " .. table.concat(failures, "\n  "))
	end
	return "TierRules.spec: " .. checks .. " checks passed"
end
