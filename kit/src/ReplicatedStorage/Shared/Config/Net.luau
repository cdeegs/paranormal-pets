--!strict
-- Shared/Config/Net: remote ladder policy. Data only. Per-remote rate/burst live in the registry (Shared/Net/Remotes).
-- Kick policy from build-a-bridge SecurityService (25 violations a minute), kept in Tech - Networking and Remotes §2.
local Net = {
	DefaultRate = 4, -- tokens per second for a spec without `rate` (gameplay preset 4-6/s)
	DefaultBurst = 8, -- bucket size for a spec without `burst`
	WindowSeconds = 60, -- violations count inside this window
	KickAfter = 25, -- violations inside the window before a kick (rate-limit hits count at most 1/s per remote)
	KickMessage = "You were disconnected. Please rejoin.",
	HandlerCheckDelay = 5, -- seconds after boot to warn about ToServer remotes nobody handles
	ClientWaitSeconds = 10, -- client waits this long for an authored remote before erroring
}

return Net
