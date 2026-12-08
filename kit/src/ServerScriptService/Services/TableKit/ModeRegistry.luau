--!strict
-- TableKit/ModeRegistry: every Mode a table's Playlist attribute may name. One static require line per mode, so the
-- tooling can follow it and a typo fails at boot, not mid-match. A new concept = one Modes/<Id>.luau + one line here.
-- Modes/_Template.luau ("MatchUp") stays out of live play; uncomment it to try a rotation in Studio.
local Types = require(game:GetService("ReplicatedStorage").Shared.TableKit.Types)

local ModeRegistry: { [string]: Types.Mode } = {
	SplitOrSteal = require(script.Parent.Modes.SplitOrSteal),
	SealedBidAuction = require(script.Parent.Modes.SealedBidAuction),
	HigherLower = require(script.Parent.Modes.HigherLower),
	-- MatchUp = require(script.Parent.Modes._Template),
}

return ModeRegistry
