--!strict
-- Pets/TierRules: which loot appears on which floor of the Lighthouse, as plain math. A spawn marker's Tier is its floor
-- (1 = ground, higher = further up). Each floor leans toward the item whose value rank matches the floor, so the best loot is at the
-- top, but every weight is still scaled by the item's SpawnWeight: a "5%" spook stays rare on every floor.
local TierRules = {}

-- How much an item that is far from the floor's rank still counts (0 = only the matching item, higher = closer to plain SpawnWeight).
TierRules.BASE = 0.15

-- Returns one weight per item for a spawn point on floor `tier` of `tiers`. `values` are the items' bank values (any order).
-- weight = SpawnWeight * (base + closeness^3). Only items that can spawn (SpawnWeight > 0) are ranked, so a never-spawn item
-- (GL1TCH Kitten) can't steal the top floor's target. Weight 0 items stay 0.
function TierRules.weights(values: { number }, spawnWeights: { number }, tier: number, tiers: number, base: number?): { number }
	local floorBase = base or TierRules.BASE
	local result: { number } = {}
	local sorted: { number } = {}
	for i, value in values do
		if (spawnWeights[i] or 0) > 0 then
			table.insert(sorted, value)
		end
	end
	table.sort(sorted)
	local count = #sorted
	local target = if tiers <= 1 then 0.5 else (math.clamp(tier, 1, tiers) - 1) / (tiers - 1)
	for i, value in values do
		local sw = spawnWeights[i] or 0
		if sw <= 0 then
			result[i] = 0
		else
			local index = 1
			for k, v in sorted do
				if v == value then
					index = k
					break
				end
			end
			local rank = if count <= 1 then 0.5 else (index - 1) / (count - 1)
			local closeness = math.max(0, 1 - math.abs(rank - target) * 2.2)
			result[i] = sw * (floorBase + closeness * closeness * closeness)
		end
	end
	return result
end

return TierRules
