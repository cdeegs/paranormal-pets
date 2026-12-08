--!strict
-- Shared/EconomyRules: the math behind EconomyService (the only money path, Game Bible 52). Pure, no yields, so a
-- check and its deduction can never be split by another thread. Spec: tests/EconomyRules.spec.
local EconomyRules = {}

export type ReasonDef = { Type: string, Sku: string? }

local function finite(n: number): boolean
	return n == n and n ~= math.huge and n ~= -math.huge
end

-- Gain: amount must be finite and > 0; it is floored and the balance capped. Returns (newBalance, added).
-- added == 0 means refused (or already at the cap).
function EconomyRules.add(balance: number, amount: number, cap: number): (number, number)
	if type(amount) ~= "number" or not finite(amount) or amount <= 0 then
		return balance, 0
	end
	local gained = math.floor(amount)
	local newBalance = math.min(cap, balance + gained)
	return newBalance, math.max(0, newBalance - balance)
end

-- Spend: amount must be finite and >= 0; it is rounded UP (never undercharge). Returns (ok, newBalance, cost).
function EconomyRules.spend(balance: number, amount: number): (boolean, number, number)
	if type(amount) ~= "number" or not finite(amount) or amount < 0 then
		return false, balance, 0
	end
	local cost = math.ceil(amount)
	if balance < cost then
		return false, balance, cost
	end
	return true, balance - cost, cost
end

-- Analytics transaction type + SKU for a money reason. "Shop:<Item>" -> ("Shop", "<Item>"); listed reasons use
-- Config/Economy.Reasons; anything else is "Gameplay" with the reason as SKU.
function EconomyRules.classify(reason: string, reasons: { [string]: ReasonDef }): (string, string?)
	local head, rest = string.match(reason, "^([^:]+):(.+)$")
	if head == "Shop" and rest then
		return "Shop", rest
	end
	local def = reasons[head or reason]
	if def then
		return def.Type, def.Sku or rest
	end
	return "Gameplay", reason
end

return EconomyRules
