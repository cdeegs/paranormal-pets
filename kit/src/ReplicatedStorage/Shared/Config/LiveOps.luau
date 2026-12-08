--!strict
-- Shared/Config/LiveOps: soft shutdown and admin timings. Data only. Values from race-ducks Config/LiveOps.
local LiveOps = {
	Shutdown = {
		NoticeSeconds = 3, -- "Updating..." shows this long before the teleport
		HoldSeconds = 8, -- the holding server keeps players this long so old servers are gone
		MaxTries = 3, -- teleport attempts before a friendly kick
		RetrySeconds = 4,
		KickMessage = "The game updated! Please rejoin.",
		Notice = "Updating the game, you'll be back in a moment!",
	},
	Admin = {
		MaxGive = 1e12, -- the largest single admin money give
		Rate = 2, -- AdminCommand tokens per second
		Burst = 5,
	},
}

return LiveOps
