--!strict
-- Shared/UI/ShopRules: what the generic Shop screen lists (pure; ShopController renders it). Tabs, in builder order:
--   Stock     a genre kit's own tab (SimKit restock stock), hidden until ShopController.registerTab("Stock", ...)
--   Featured  one-time offers (starter pack) + every product that isn't plain currency (boosts, cosmetics, skips)
--   Passes    Config/Products.Passes
--   Currency  Kind "Currency" packs, cheapest first (the tab's label is Config/Economy.Currency)
-- Rows a player can't use are hidden: paid random items where PolicyService restricts them (attribute
-- PaidRandomRestricted). Owned one-time products and passes stay listed with an Owned chip, after the rest.
-- Spec: tests/ShopRules.spec.
export type Product = { Id: number, Kind: string, Price: number, Amount: number?, Name: string, OneTime: boolean?, PaidRandom: boolean? }
export type Pass = { Id: number, Name: string, Price: number }
export type Row = {
	key: string,
	kind: "Product" | "Pass",
	name: string,
	price: number, -- Config fallback price (the button shows the live price)
	amount: number?, -- currency packs: what the pack grants
	owned: boolean,
}
export type Context = {
	ownedOneTime: { [string]: boolean }, -- DataController "OneTime"
	ownsPass: (key: string) -> boolean, -- player attribute Pass_<Key>
	restricted: boolean, -- player attribute PaidRandomRestricted
}

local ShopRules = {}

ShopRules.TABS = { "Stock", "Featured", "Passes", "Currency" }
ShopRules.PRODUCT_TABS = { Featured = true, Passes = true, Currency = true } :: { [string]: boolean }

-- The tab the Shop opens on: a registered genre tab (the game's own goods) first, else Featured.
function ShopRules.defaultTab(registered: { [string]: any }): string
	for _, tab in ShopRules.TABS do
		if registered[tab] ~= nil then
			return tab
		end
	end
	return "Featured"
end

local function sortRows(rows: { Row })
	table.sort(rows, function(a: Row, b: Row): boolean
		if a.owned ~= b.owned then
			return not a.owned -- owned rows last
		end
		if a.price ~= b.price then
			return a.price < b.price
		end
		return a.key < b.key
	end)
end

-- The rows of one product tab ({} for an unknown or genre tab).
function ShopRules.rows(tab: string, items: { [string]: Product }, passes: { [string]: Pass }, ctx: Context): { Row }
	local rows: { Row } = {}
	if tab == "Passes" then
		for key, def in passes do
			local row: Row = { key = key, kind = "Pass", name = def.Name, price = def.Price, owned = ctx.ownsPass(key) }
			table.insert(rows, row)
		end
	elseif tab == "Featured" or tab == "Currency" then
		for key, def in items do
			if def.PaidRandom and ctx.restricted then
				continue
			end
			local isPack = def.Kind == "Currency" and not def.OneTime
			if (tab == "Currency") == isPack then
				local row: Row = {
					key = key,
					kind = "Product",
					name = def.Name,
					price = def.Price,
					amount = if def.Kind == "Currency" then def.Amount else nil,
					owned = def.OneTime == true and ctx.ownedOneTime[key] == true,
				}
				table.insert(rows, row)
			end
		end
	end
	sortRows(rows)
	return rows
end

return ShopRules
