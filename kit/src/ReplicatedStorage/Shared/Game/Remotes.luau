--!strict
-- Shared/Game/Remotes: THIS game's remote fragment, merged by Shared/Net/Remotes (FRAGMENTS). The kit ships it empty.
-- A game replaces this one file: `python -I -X utf8 tools/spec.py emit games/<slug>/game.spec.json` writes it from
-- the spec's `remotes` section (validators, rate, burst), so the registry stays the single list of remote names.
-- Then run kit/tools/build_remotes.luau in Edit mode to author the instances. Requires stay RELATIVE (build_remotes
-- requires a fresh clone of Shared).
local Validate = require(script.Parent.Parent.Util.Validate)

-- Same shape as Shared/Net/Remotes.RemoteDef (declared here: requiring the registry would be a cycle).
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

local Remotes: { [string]: Def } = {}

return Remotes
