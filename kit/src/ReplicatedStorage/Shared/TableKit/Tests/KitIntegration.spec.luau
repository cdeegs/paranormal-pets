--!strict
-- KitIntegration spec: TableKit is wired into the core kit, not bolted on beside it.
--   * Shared/Net/Remotes merges the TableKit fragment (every TableKit remote is in the one registry, same def)
--   * TableKit's onboarding funnel steps are steps of the kit's ONE funnel (Config/Analytics): in range, unique,
--     in play order, never client-reportable, and the first reveal IS the kit's PayoffStep (PopupGate opens after it, D8)
--   * the save template carries Stats.TableMatchesPlayed = 0 (the D17 "new player" instant bot survives rejoins)
--   * D17 timings and the 30 s first-reveal budget (BotFill + Countdown + Prompt + first ACT cap + Reveal)
-- Run in Studio: require(ReplicatedStorage.Shared.TableKit.Tests["KitIntegration.spec"])()
-- or outside Studio: python -I -X utf8 kit/tools/check.py test
local Registry = require(script.Parent.Parent.Parent.Net.Remotes)
local TableRemotes = require(script.Parent.Parent.Remotes)
local Config = require(script.Parent.Parent.Config)
local Analytics = require(script.Parent.Parent.Parent.Config.Analytics)
local Data = require(script.Parent.Parent.Parent.Config.Data)

return function(): string
	local failures: { string } = {}
	local checks = 0
	local function check(ok: boolean, label: string)
		checks += 1
		if not ok then
			table.insert(failures, label)
		end
	end

	-- 1. Remotes: the fragment is merged into the registry (kit/builders/tablekit/REMOTES.md).
	local count = 0
	for name, def in TableRemotes do
		count += 1
		check(Registry[name] == def, `registry has TableKit remote {name}`)
		check(string.sub(name, 1, 5) == "Table", `TableKit remote {name} uses the Table prefix`)
	end
	check(count == 14, `TableKit declares 14 remotes (got {count})`)

	-- 2. Funnel: TableKit logs steps of the kit's one onboarding funnel; names come from Config/Analytics.
	local order = { "Sat", "FirstReveal", "MatchDone", "PlayAgain" }
	local last = 0
	local seen: { [number]: boolean } = {}
	for _, key in order do
		local step = (Config.Funnel :: any)[key]
		check(type(step) == "number", `Funnel.{key} is a step number`)
		if type(step) == "number" then
			check(step >= 1 and step <= #Analytics.Funnel, `Funnel.{key} = {step} is a step of Config/Analytics.Funnel`)
			check(Analytics.Funnel[step] ~= nil, `Funnel.{key} has a name in Config/Analytics.Funnel`)
			check(not seen[step], `Funnel.{key} = {step} is not shared with another TableKit beat`)
			check(step > last, `Funnel.{key} comes after the previous beat (play order)`)
			check(Analytics.ClientSteps[step] ~= true, `Funnel.{key} is server-logged, never a client step`)
			check(step ~= Analytics.SessionStep, `Funnel.{key} is not the session-time step`)
			seen[step] = true
			last = step
		end
	end
	check(Config.Funnel.FirstReveal == Analytics.PayoffStep, "the first reveal is the kit's first core payoff (PayoffStep)")
	check(Config.Funnel.Sat > 2, "sitting comes after Joined (1) and UI Ready (2)")

	-- 3. Saved stat behind the D17 new-player rule.
	check(Data.Template.Stats.TableMatchesPlayed == 0, "Template.Stats.TableMatchesPlayed starts at 0")

	-- 4. D17 numbers and the first-reveal budget (sit alone -> first reveal ends <= 30 s).
	check(Config.BotFillSeconds == 10, "D17 bot fill 10 s")
	check(Config.CountdownSeconds == 3, "D17 countdown 3 s")
	check(Config.PromptSeconds == 2, "D17 prompt 2 s")
	check(Config.ActDefaultSeconds == 10, "D17 act 10 s")
	check(Config.RevealSeconds == 4, "D17 reveal 4 s")
	check(Config.ScoreSeconds == 2, "D17 score 2 s")
	check(Config.ResultsSeconds == 5, "D17 results + rematch 5 s")
	local firstActCap = Config.FirstRevealMaxSeconds
		- (Config.BotFillSeconds + Config.CountdownSeconds + Config.PromptSeconds + Config.RevealSeconds)
	check(firstActCap >= Config.ActMinSeconds, `the first ACT cap ({firstActCap} s) still allows the 8 s minimum`)

	if #failures > 0 then
		error(`KitIntegration.spec failed ({#failures}/{checks}):\n` .. table.concat(failures, "\n"))
	end
	return `KitIntegration.spec passed ({checks} checks)`
end
