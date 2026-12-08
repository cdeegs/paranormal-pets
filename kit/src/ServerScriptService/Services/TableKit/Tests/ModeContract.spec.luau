--!strict
-- ModeContract spec: every kit mode (including Modes/_Template) honours the canonical round-module interface.
-- Run in Studio (server/edit): require(ServerScriptService.Services.TableKit.Tests["ModeContract.spec"])()
-- The contract itself lives in Shared/TableKit/ModeCheck (a game's own Mode spec runs the same one):
--   * validateMode passes (players, ACT 8-20, rules <= 6 words, labels, variants)
--   * D17 first reveal <= 30 s (arithmetic and a simulated lone AFK player)
--   * over 200 seeds x every seat count: botAct is always accepted by act; resolve is PURE (same result twice, state
--     untouched); arrays dense; awards >= 0; spend within the ledger; headline <= 3 words, ALL CAPS only <= 2 words
--   * payout >= 0 per seat; no casino words anywhere a player can read (D21, Bible 41b-i); invalid input rejected
local Types = require(game:GetService("ReplicatedStorage").Shared.TableKit.Types)
local ModeCheck = require(game:GetService("ReplicatedStorage").Shared.TableKit.ModeCheck)
local SplitOrSteal = require(script.Parent.Parent.Modes.SplitOrSteal)
local SealedBidAuction = require(script.Parent.Parent.Modes.SealedBidAuction)
local HigherLower = require(script.Parent.Parent.Modes.HigherLower)
local Template = require(script.Parent.Parent.Modes._Template)

local MODES: { Types.Mode } = { SplitOrSteal, SealedBidAuction, HigherLower, Template }

return function(): string
	local failures, checks = ModeCheck.contract(MODES, 200)
	if #failures > 0 then
		error(`ModeContract.spec failed ({#failures} shown, {checks} checks):\n` .. table.concat(failures, "\n"))
	end
	return `ModeContract.spec passed ({checks} checks, {#MODES} modes x 200 seeds)`
end
