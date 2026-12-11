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

	local function share(list: { number }, i: number): number
		local total = 0
		for _, w in list do
			total += w
		end
		return if total > 0 then list[i] / total else 0
	end

	local values = { 25, 60, 150 } -- Sheet Pup, Moth Bunny, Pumpkin Hound
	local spawn = { 70, 25, 5 }
	for tiers = 2, 6 do
		local bottom = TierRules.weights(values, spawn, 1, tiers)
		local top = TierRules.weights(values, spawn, tiers, tiers)
		check(argmax(bottom) == 1, tiers .. " floors: the ground floor favors the cheapest")
		check(share(top, 3) > share(bottom, 3) * 3, tiers .. " floors: the priciest is far likelier at the top")
		check(share(top, 3) < 0.45, tiers .. " floors: a 5% spook stays the minority even at the top")
		check(share(bottom, 3) <= 0.05, tiers .. " floors: the ground floor almost never gives the priciest")
	end
	-- SpawnWeight still matters: averaged over 3 floors the rare item stays rare.
	local avg = 0
	for tier = 1, 3 do
		avg += share(TierRules.weights(values, spawn, tier, 3), 3) / 3
	end
	check(avg < 0.2, "averaged over floors the 5% spook stays under 20%")
	-- Expected value climbs as the floor climbs (relics, 4 items, shuffled order).
	local relics = { 90, 10, 40, 15 }
	local relicSpawn = { 10, 40, 20, 30 }
	local last = 0
	for tier = 1, 5 do
		local w = TierRules.weights(relics, relicSpawn, tier, 5)
		local ev = 0
		for i, x in w do
			ev += share(w, i) * relics[i]
		end
		check(ev >= last, "relic value never drops going up (floor " .. tier .. ")")
		last = ev
	end
	-- Never-spawn items stay at zero, don't take a rank, and every other weight is positive.
	local w = TierRules.weights({ 25, 500 }, { 70, 0 }, 3, 3)
	check(w[2] == 0 and w[1] > 0, "weight 0 items never spawn")
	local withKitten = TierRules.weights({ 25, 60, 150, 500 }, { 70, 25, 5, 0 }, 3, 3)
	local noKitten = TierRules.weights(values, spawn, 3, 3)
	check(math.abs(withKitten[3] - noKitten[3]) < 1e-9, "a never-spawn item doesn't shift the top floor's target")
	for _, x in TierRules.weights(values, spawn, 2, 5) do
		check(x > 0, "every normal item can appear on every floor")
	end
	check(#TierRules.weights({}, {}, 1, 1) == 0, "no items, no weights")

	if #failures > 0 then
		error("TierRules.spec: " .. #failures .. " of " .. checks .. " failed:\n  " .. table.concat(failures, "\n  "))
	end
	return "TierRules.spec: " .. checks .. " checks passed"
end
