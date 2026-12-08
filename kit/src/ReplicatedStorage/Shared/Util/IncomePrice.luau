--!strict
-- Shared/Util/IncomePrice: size prices and rewards in SECONDS of the player's own income (Game Bible 38), so a fixed
-- number is never impossible early or free late. price = floor(max(floor, incomePerSecond * seconds)).
-- From race-ducks Shared/IncomePrice. Pure. Spec: tests/IncomePrice.spec.
local IncomePrice = {}

local function usable(n: number?): boolean
	return type(n) == "number" and n == n and n > 0 and n ~= math.huge
end

-- `floor` alone when there are no seconds or the income isn't a usable number.
function IncomePrice.of(floor: number, seconds: number?, incomePerSecond: number?): number
	if not usable(seconds) or not usable(incomePerSecond) then
		return math.floor(floor)
	end
	return math.floor(math.max(floor, (incomePerSecond :: number) * (seconds :: number)))
end

-- How many seconds of income `price` costs (for "Worth 3 min of income" labels). math.huge with no income.
function IncomePrice.secondsOf(price: number, incomePerSecond: number?): number
	if not usable(incomePerSecond) then
		return math.huge
	end
	return price / (incomePerSecond :: number)
end

return IncomePrice
