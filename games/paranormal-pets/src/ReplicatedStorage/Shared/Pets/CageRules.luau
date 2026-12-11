--!strict
-- Pets/CageRules: the numbers behind cracking a spook's cage (Config/Cages). Pure functions, so they can be tested.
local Cages = require(script.Parent.Parent.Config.Cages)

local CageRules = {}

-- Seconds one dog needs for a spook of this rarity (unknown rarity = Common).
function CageRules.seconds(rarity: string?): number
	local s = (Cages.UnlockSeconds :: any)[rarity or "Common"]
	return if type(s) == "number" and s > 0 then s else Cages.UnlockSeconds.Common
end

-- Progress gained per second with `dogs` dogs on the lock (0 dogs = none). Extra dogs add HelperBoost each.
function CageRules.rate(rarity: string?, dogs: number): number
	if dogs <= 0 then
		return 0
	end
	return (1 + Cages.HelperBoost * (dogs - 1)) / CageRules.seconds(rarity)
end

-- Which tumbler (0..Tumblers) a progress value has reached. A clunk sounds when this goes up.
function CageRules.tumbler(progress: number): number
	return math.clamp(math.floor(progress * Cages.Tumblers + 1e-9), 0, Cages.Tumblers)
end

-- Noise radius of one click for this rarity, times `multiplier` (a tumbler or the opening).
function CageRules.noise(rarity: string?, multiplier: number?): number
	local r = (Cages.ClickNoise :: any)[rarity or "Common"]
	local base = if type(r) == "number" then r else Cages.ClickNoise.Common
	return base * (multiplier or 1)
end

-- How much to scale the cage art (inner room innerWidth x innerHeight studs) so a spook of size `extents` fits with Margin.
function CageRules.scaleFor(extents: Vector3, innerWidth: number, innerHeight: number): number
	local needW = math.max(extents.X, extents.Z) + Cages.Margin * 2
	local needH = extents.Y + Cages.Margin
	local s = math.max(needW / math.max(innerWidth, 0.1), needH / math.max(innerHeight, 0.1))
	return math.clamp(s, Cages.MinScale, Cages.MaxScale)
end

return CageRules
