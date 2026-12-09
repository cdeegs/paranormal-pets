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
		-- Paranormal Pets: create these as Developer Products on the dashboard and paste their ids here (0 = free in Studio, "Soon" live).
		Revive = { Id = 0, Kind = "Revive", Price = 25, Name = "Revive" },
		Boost2x = { Id = 0, Kind = "Boost", Price = 49, Amount = 1800, Name = "2x Coins (30 min)" },
		FormMothBunny = { Id = 0, Kind = "Form", Price = 99, Name = "Moth Bunny Form" },
		FormPumpkinHound = { Id = 0, Kind = "Form", Price = 149, Name = "Pumpkin Hound Form" },
		CosRubyCollar = { Id = 0, Kind = "Cosmetic", Price = 49, Name = "Ruby Collar" },
		CosSkyCollar = { Id = 0, Kind = "Cosmetic", Price = 49, Name = "Sky Collar" },
		CosTopHat = { Id = 0, Kind = "Cosmetic", Price = 79, Name = "Top Hat" },
		CosCrown = { Id = 0, Kind = "Cosmetic", Price = 149, Name = "Crown" },
		CosStarTrail = { Id = 0, Kind = "Cosmetic", Price = 99, Name = "Star Trail" },
		CosGhostTrail = { Id = 0, Kind = "Cosmetic", Price = 99, Name = "Ghost Trail" },
		FormGlitchKitten = { Id = 0, Kind = "Form", Price = 249, Name = "GL1TCH Kitten Form" },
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
