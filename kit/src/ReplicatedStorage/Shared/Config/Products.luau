--!strict
-- Shared/Config/Products: every developer product and game pass, keyed by a code id. Data only.
-- Id = 0 means "not created on the dashboard yet": Studio grants it free for testing (PurchaseService), live servers
-- never prompt it and the shop button says "Soon". Price is a fallback label only; the UI shows the live
-- GetProductInfoAsync price (regional / optimized pricing, Bible 48d). Only Julian sets prices (Bible 1).
-- Ladder below is a kit default from Loops - Monetization Playbook (49/99/199/399 + a 99-240 starter pack).
export type Product = {
	Id: number,
	Kind: string, -- which grant handles it (PurchaseService.RegisterGrant(kind, grant))
	Price: number, -- Robux, fallback label only
	Amount: number?, -- e.g. coins for Kind "Currency"
	Name: string, -- shown in the "unlocked!" toast
	OneTime: boolean?, -- true = can only be granted once per account (starter pack)
	PaidRandom: boolean?, -- true = paid random item: blocked where PolicyService restricts it (Bible 48b)
}

export type Pass = {
	Id: number,
	Name: string,
	Price: number, -- fallback label only
}

local Products = {
	Items = {
		Coins500 = { Id = 0, Kind = "Currency", Price = 49, Amount = 500, Name = "500 Coins" },
		Coins1200 = { Id = 0, Kind = "Currency", Price = 99, Amount = 1200, Name = "1,200 Coins" },
		Coins2600 = { Id = 0, Kind = "Currency", Price = 199, Amount = 2600, Name = "2,600 Coins" },
		Coins5600 = { Id = 0, Kind = "Currency", Price = 399, Amount = 5600, Name = "5,600 Coins" },
		StarterPack = { Id = 0, Kind = "Currency", Price = 99, Amount = 2500, Name = "Starter Pack", OneTime = true },
	} :: { [string]: Product },

	Passes = {
		VIP = { Id = 0, Name = "VIP", Price = 299 }, -- D33 house default (simulators column)
		DoubleCoins = { Id = 0, Name = "2x Coins", Price = 249 }, -- D32 house default (simulators column)
	} :: { [string]: Pass },

	-- Seconds a ProcessReceipt waits for a confirmed save before answering NotProcessedYet (Roblox retries later).
	SaveTimeoutSeconds = 15,
	-- PurchaseIds kept per profile (ProfileStore docs use 100).
	ReceiptMemory = 100,
}

return Products
