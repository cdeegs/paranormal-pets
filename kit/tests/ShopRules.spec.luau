--!strict
-- ShopRules.spec: which products the generic Shop lists per tab, in what order, hidden or owned.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ShopRules = require(ReplicatedStorage.Shared.UI.ShopRules)
local T = require(script.Parent.T)

local ITEMS: { [string]: ShopRules.Product } = {
	Starter = { Id = 1, Kind = "Currency", Price = 99, Amount = 3000, Name = "Starter Pack", OneTime = true },
	Big = { Id = 2, Kind = "Currency", Price = 399, Amount = 10000, Name = "10,000 Cash" },
	Small = { Id = 3, Kind = "Currency", Price = 49, Amount = 1000, Name = "1,000 Cash" },
	Trail = { Id = 4, Kind = "Cosmetic", Price = 149, Name = "Rainbow Trail" },
	Mystery = { Id = 5, Kind = "Unit", Price = 79, Name = "Mystery Crate", PaidRandom = true },
}
local PASSES: { [string]: ShopRules.Pass } = {
	VIP = { Id = 10, Name = "VIP", Price = 299 },
	DoubleCash = { Id = 11, Name = "2x Cash", Price = 249 },
}

local function keys(rows: { ShopRules.Row }): string
	local out = {}
	for _, row in rows do
		table.insert(out, row.key)
	end
	return table.concat(out, ",")
end

return function(t: T.Context)
	local owned: { [string]: boolean } = {}
	local passes: { [string]: boolean } = {}
	local ctx: ShopRules.Context = {
		ownedOneTime = owned,
		ownsPass = function(key: string): boolean
			return passes[key] == true
		end,
		restricted = false,
	}
	t.eq(keys(ShopRules.rows("Currency", ITEMS, PASSES, ctx)), "Small,Big", "Currency: packs only, cheapest first")
	local currency = ShopRules.rows("Currency", ITEMS, PASSES, ctx)
	t.eq(currency[1].amount, 1000, "packs carry their amount")
	t.eq(keys(ShopRules.rows("Featured", ITEMS, PASSES, ctx)), "Mystery,Starter,Trail", "Featured: one-time + non-currency, by price")
	t.eq(keys(ShopRules.rows("Passes", ITEMS, PASSES, ctx)), "DoubleCash,VIP", "Passes by price")
	t.eq(ShopRules.rows("Passes", ITEMS, PASSES, ctx)[1].kind, "Pass", "pass rows are kind Pass")

	owned.Starter = true
	passes.DoubleCash = true
	local featured = ShopRules.rows("Featured", ITEMS, PASSES, ctx)
	t.eq(keys(featured), "Mystery,Trail,Starter", "an owned one-time product stays listed, last")
	t.ok(featured[3].owned and not featured[1].owned, "owned flag set only on the owned row")
	t.eq(keys(ShopRules.rows("Passes", ITEMS, PASSES, ctx)), "VIP,DoubleCash", "an owned pass moves last")

	ctx.restricted = true
	t.eq(keys(ShopRules.rows("Featured", ITEMS, PASSES, ctx)), "Trail,Starter", "paid random items hidden where restricted")
	t.eq(#ShopRules.rows("Stock", ITEMS, PASSES, ctx), 0, "a genre tab has no product rows")

	t.eq(ShopRules.defaultTab({}), "Featured", "no genre tab -> Featured")
	t.eq(ShopRules.defaultTab({ Stock = true }), "Stock", "a registered Stock tab opens first")
	t.eq(ShopRules.TABS[1], "Stock", "builder order starts with the genre tab")
end
