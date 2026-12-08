--!strict
-- Shared/SimKit/Remotes: the SimKit remote fragment (merged by Shared/Net/Remotes; authored by build_remotes.luau).
-- Requests are intents (Verb + Noun, "Sim" prefix); the server owns prices, RNG, positions and rewards (Bible 51), and
-- every handler runs the full ladder: rate -> validators -> profile loaded -> ownership/state -> distance -> work.
-- Requires are relative (build_remotes clones Shared). Idle places keep these remotes; nothing handles them there.
local Validate = require(script.Parent.Parent.Util.Validate)
local Config = require(script.Parent.Parent.Config.SimKit)

export type Def = {
	dir: "ToServer" | "ToClient",
	kind: "Event" | "Unreliable" | "Function",
	args: { Validate.Validator }?,
	rate: number?,
	burst: number?,
	check: ((player: Player, ...any) -> (boolean, string?))?,
	beforeLoad: boolean?,
	note: string?,
}

local shopIds: { [string]: boolean } = {}
for _, item in Config.Shop.Items do
	shopIds[item.Id] = true
end
local milestoneIds: { [string]: boolean } = {}
for _, m in Config.Index.Milestones do
	milestoneIds[m.Id] = true
end

local uid = Validate.string({ maxLen = 16, minLen = 2 })
local slot = Validate.number({ min = 0, max = 64, integer = true })

local Remotes: { [string]: Def } = {
	-- client -> server -------------------------------------------------------------------------------------------
	SimBuyUnit = { dir = "ToServer", kind = "Event", args = { Validate.number({ min = 0, max = 2 ^ 40, integer = true }) }, rate = 3, burst = 5, note = "(spawnIndex: number) buy that conveyor unit; server checks it is on the belt, the price, distance, room" },
	SimSellUnit = { dir = "ToServer", kind = "Event", args = { uid }, rate = 4, burst = 6, note = "(uid: string) sell an owned unit for its sell value" },
	SimPlaceUnit = { dir = "ToServer", kind = "Event", args = { uid, slot }, rate = 6, burst = 8, note = "(uid: string, slot: number) move a unit to a slot (0 = backpack); swaps" },
	SimCollectIncome = { dir = "ToServer", kind = "Event", args = {}, rate = 2, burst = 4, note = "() collect the plot's bank; server checks the CollectPad distance" },
	SimLockBase = { dir = "ToServer", kind = "Event", args = {}, rate = 1, burst = 2, note = "() arm your base lock (free, server-timed; paid extra lock time is allowed: D38)" },
	SimStealUnit = { dir = "ToServer", kind = "Event", args = { Validate.number({ min = 1, max = 64, integer = true }), slot }, rate = 1, burst = 3, note = "(plotId: number, slot: number) grab a unit from an unlocked base" },
	SimTagThief = { dir = "ToServer", kind = "Event", args = { Validate.number({ min = 1, max = 2 ^ 53, integer = true }) }, rate = 2, burst = 4, note = "(thiefUserId: number) owner tags the thief inside the recover window" },
	SimBuyStock = { dir = "ToServer", kind = "Event", args = { Validate.keyOf(shopIds) }, rate = 3, burst = 5, note = "(itemId: string) buy one from the restock shop" },
	SimRollUnit = { dir = "ToServer", kind = "Event", args = { Validate.keyOf(Config.Rolls) }, rate = 2, burst = 3, note = "(tableId: string) one in-game-currency roll (odds shown first)" },
	SimRebirth = { dir = "ToServer", kind = "Event", args = {}, rate = 0.5, burst = 2, note = "() rebirth after the preview; server re-checks cost and requirements" },
	SimClaimMilestone = { dir = "ToServer", kind = "Event", args = { Validate.keyOf(milestoneIds) }, rate = 2, burst = 4, note = "(milestoneId: string) claim a reached index milestone" },

	-- server -> client -------------------------------------------------------------------------------------------
	SimTheft = { dir = "ToClient", kind = "Event", note = "(event: string, plotId: number, unitId: string, thiefUserId: number, ownerUserId: number, endsAt: number) Started | Delivered | Recovered | Returned" },
	SimRolled = { dir = "ToClient", kind = "Event", note = "(tableId: string, unitId: string, mutation: string) reveal one roll" },
	SimOffline = { dir = "ToClient", kind = "Event", note = "(amount: number, seconds: number) offline earnings paid (docked card, D8)" },
}

return Remotes
