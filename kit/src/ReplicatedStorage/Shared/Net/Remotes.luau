--!strict
-- Shared/Net/Remotes: THE list of remote names (+ the argument spec of everything a client may send). Data only.
-- The instances are AUTHORED at edit time under ReplicatedStorage.Remotes by kit/tools/build_remotes.luau (run it in
-- Edit mode, then save the place). Nothing creates remotes at runtime: Net.Server.boot() errors if one is missing.
-- Names: client -> server = request (`Request` + Noun, or Verb + Noun); server -> client = a fact (`DataChanged`).
-- Genre kits keep their remotes in a fragment module returning { [name]: RemoteDef } and add ONE line to FRAGMENTS.
-- Requires here are RELATIVE (script.Parent...) on purpose: build_remotes requires a fresh clone of the Shared folder,
-- so an edit made in this Studio session is picked up even though Studio caches required modules.
local Validate = require(script.Parent.Parent.Util.Validate)
local Products = require(script.Parent.Parent.Config.Products)

export type Direction = "ToServer" | "ToClient"
export type Kind = "Event" | "Unreliable" | "Function" -- RemoteEvent / UnreliableRemoteEvent / RemoteFunction
export type RemoteDef = {
	dir: Direction,
	kind: Kind,
	args: { Validate.Validator }?, -- ToServer: one validator per argument (the spec Net.Server.on uses)
	rate: number?, -- tokens per second (Config/Net.DefaultRate when nil)
	burst: number?, -- bucket size (Config/Net.DefaultBurst when nil)
	check: ((player: Player, ...any) -> (boolean, string?))?, -- ownership/state rung
	beforeLoad: boolean?, -- accepted before the player's profile loads
	note: string?, -- argument list for humans
}

local Core: { [string]: RemoteDef } = {
	-- server -> client --------------------------------------------------------------------------------------------
	DataSnapshot = { dir = "ToClient", kind = "Event", note = "(data: { [string]: any }) replicated keys, once on load" },
	DataChanged = { dir = "ToClient", kind = "Event", note = "(changes: { DataDelta.Change }) path deltas, one batch per frame (Shared/DataDelta)" },
	Notify = { dir = "ToClient", kind = "Event", note = "(text: string, kind: string) toast: Info | Good | Bad | Reward" },
	PurchaseGranted = { dir = "ToClient", kind = "Event", note = "(key: string, name: string) after the save is confirmed" },
	ServerClosing = { dir = "ToClient", kind = "Event", note = "() soft shutdown started" },

	-- client -> server --------------------------------------------------------------------------------------------
	RequestPurchase = {
		dir = "ToServer",
		kind = "Event",
		args = { Validate.keyOf(Products.Items) },
		rate = 2,
		burst = 4,
		note = "(productKey: string) server checks Id / flags / policy, then prompts",
	},
	ReportStep = {
		dir = "ToServer",
		kind = "Event",
		args = { Validate.number({ min = 1, max = 100, integer = true }) },
		rate = 1,
		burst = 4,
		note = "(step: number) client-visible onboarding step; only Config/Analytics.ClientSteps count",
	},
	AdminCommand = {
		dir = "ToServer",
		kind = "Event",
		args = {
			Validate.string({ maxLen = 24, minLen = 1 }),
			Validate.optional(Validate.string({ maxLen = 64 })),
			Validate.optional(Validate.string({ maxLen = 64 })),
		},
		rate = 2,
		burst = 5,
		beforeLoad = true,
		note = "(command: string, a: string?, b: string?) admins only, checked on the server every call",
	},
}

-- Fragments: one relative require per genre kit, plus the game's own fragment (Shared/Game/Remotes: empty in the
-- kit; tools/spec.py emit writes a game's from its game.spec.json). Duplicate names error below.
local FRAGMENTS: { { [string]: RemoteDef } } = {
	require(script.Parent.Parent.TableKit.Remotes), -- kit/builders/tablekit/REMOTES.md (14 remotes)
	require(script.Parent.Parent.SimKit.Remotes), -- kit/SimKit.md (collector/simulator formats)
	require(script.Parent.Parent.Game.Remotes), -- this game's remotes (empty in the kit)
}

local Remotes: { [string]: RemoteDef } = table.clone(Core)
for _, fragment in FRAGMENTS do
	for name, def in fragment do
		if Remotes[name] ~= nil then
			error(`[Remotes] {name} is declared twice (core + fragment, or two fragments)`)
		end
		Remotes[name] = def
	end
end

return Remotes
