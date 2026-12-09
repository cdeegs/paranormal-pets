--!strict
-- Pets/TierRules: which loot appears on which floor of the Lighthouse, as plain math. A spawn marker's Tier is its floor
-- (1 = ground, higher = further up). Each floor favors the item whose value rank matches the floor, so the best loot is at the top.
local TierRules = {}

-- Returns one weight per item for a spawn point on floor `tier` of `tiers`. `values` are the items' bank values (any order).
-- Items nearest the floor's target rank get the big weights; far ones get almost none. Weight 0 items (never spawn) stay 0.
function TierRules.weights(values: { number }, spawnWeights: { number }, tier: number, tiers: number): { number }
	local count = #values
	local result: { number } = {}
	-- rank of each item by value (0 = cheapest, 1 = priciest)
	local sorted: { number } = table.clone(values)
	table.sort(sorted)
	local target = if tiers <= 1 then 0.5 else (math.clamp(tier, 1, tiers) - 1) / (tiers - 1)
	for i, value in values do
		local index = 1
		for k, v in sorted do
			if v == value then
				index = k
				break
			end
		end
		local rank = if count <= 1 then 0.5 else (index - 1) / (count - 1)
		local closeness = math.max(0, 1 - math.abs(rank - target) * 2.2)
		result[i] = if (spawnWeights[i] or 0) > 0 then 0.02 + closeness * closeness * closeness else 0
	end
	return result
end

return TierRules
