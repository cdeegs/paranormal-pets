--!strict
-- IncomePrice.spec: prices in seconds of the player's own income, never under the floor (Game Bible 38).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local IncomePrice = require(ReplicatedStorage.Shared.Util.IncomePrice)
local T = require(script.Parent.T)

return function(t: T.Context)
	t.eq(IncomePrice.of(100, 60, 10), 600, "60 s of 10/s = 600")
	t.eq(IncomePrice.of(100, 5, 10), 100, "never under the floor")
	t.eq(IncomePrice.of(100, 60, nil), 100, "no income = floor")
	t.eq(IncomePrice.of(100, 60, 0 / 0), 100, "NaN income = floor")
	t.eq(IncomePrice.of(100, 60, math.huge), 100, "inf income = floor")
	t.eq(IncomePrice.of(99.9, nil, 5), 99, "floors the result")
	t.eq(IncomePrice.secondsOf(600, 10), 60, "secondsOf")
	t.eq(IncomePrice.secondsOf(600, 0), math.huge, "no income = forever")
end
