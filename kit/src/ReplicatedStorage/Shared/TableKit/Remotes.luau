--!strict
-- TableKit/Remotes: the TableKit remote fragment. Shared/Net/Remotes.luau merges it with ONE line in FRAGMENTS:
--     require(script.Parent.Parent.TableKit.Remotes),
-- and kit/tools/build_remotes.luau authors the RemoteEvents (nothing creates remotes at runtime).
-- Client -> server entries carry the ladder spec (validators, rate, burst); every handler also re-checks state on
-- the server (seated? this RoundId? ACT phase? first pick?). Clients send intents, never prices, RNG or rewards.
-- Requires are RELATIVE on purpose (build_remotes requires a fresh clone of Shared). Human list: kit/builders/tablekit/REMOTES.md.
local Validate = require(script.Parent.Parent.Util.Validate)
local Config = require(script.Parent.Config)

-- Same shape as Shared/Net/Remotes.RemoteDef (declared here: requiring the registry would be a cycle).
type Def = {
	dir: "ToServer" | "ToClient",
	kind: "Event" | "Unreliable" | "Function",
	args: { Validate.Validator }?,
	rate: number?,
	burst: number?,
	check: ((player: Player, ...any) -> (boolean, string?))?,
	beforeLoad: boolean?,
	note: string?,
}

local ROUND_ID = Validate.number({ min = 1, max = 2 ^ 31, integer = true })

local Remotes: { [string]: Def } = {
	-- client -> server ------------------------------------------------------------------------------------------------
	TableQuickMatch = { dir = "ToServer", kind = "Event", args = {}, rate = 1, burst = 3, note = "() take the best free seat now, or join the queue" },
	TableCancelQueue = { dir = "ToServer", kind = "Event", args = {}, rate = 1, burst = 3, note = "() leave the Quick Match queue" },
	TableLeave = { dir = "ToServer", kind = "Event", args = {}, rate = 1, burst = 3, note = "() LEAVE held 1 s: stand up (mid-match = forfeit, a labelled bot takes the seat)" },
	TableSubmitChoice = {
		dir = "ToServer",
		kind = "Event",
		args = { ROUND_ID, Validate.string({ maxLen = 24, minLen = 1 }) },
		rate = 4,
		burst = 6,
		note = "(roundId: number, optionId: string) a choice pick; server checks seat, phase ACT, RoundId, first pick, option",
	},
	TableSubmitNumber = {
		dir = "ToServer",
		kind = "Event",
		args = { ROUND_ID, Validate.number({ min = 0, max = 100000, integer = true }) },
		rate = 4,
		burst = 6,
		note = "(roundId: number, value: number) a bid/guess; the mode checks the per-seat bound (budget)",
	},
	TablePlayAgain = { dir = "ToServer", kind = "Event", args = {}, rate = 1, burst = 3, note = "() rematch vote during RESULTS" },
	TableReact = {
		dir = "ToServer",
		kind = "Event",
		args = { Validate.enum(Config.Reactions.Ids :: { any }) },
		rate = 1,
		burst = 2,
		note = "(reactionId: string) authored icon reaction; seated or spectating within SpectateRadius; cooldown 1.5 s",
	},

	-- server -> client ------------------------------------------------------------------------------------------------
	TableSeated = { dir = "ToClient", kind = "Event", note = "(tableId: string, seat: number, info: TableInfo) you sat down (modes, specs, rules)" },
	TableUnseated = { dir = "ToClient", kind = "Event", note = "(tableId: string, reason: string) stood up: leave | forfeit | afk | king | king-retire | no-rematch | died | left" },
	TableQueue = { dir = "ToClient", kind = "Event", note = "(state: string, waited: number) queued | seated | cancelled | busy" },
	TableReveal = { dir = "ToClient", kind = "Event", note = "(tableId: string, roundId: number, reveal: RevealPayload) to everyone: picks are public from now" },
	TableResults = { dir = "ToClient", kind = "Event", note = "(tableId: string, matchId: number, results: ResultsPayload) to each human at the table" },
	TablePrivate = { dir = "ToClient", kind = "Event", note = "(tableId: string, roundId: number, text: string, value: number?) only to that seat" },
	TableReaction = { dir = "ToClient", kind = "Event", note = "(tableId: string, seat: number, userId: number, reactionId: string) seat 0 = spectator" },
}

return Remotes
