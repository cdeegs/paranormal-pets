--!strict
-- Pets/Tests/LamplighterRules.spec: his senses and state machine (Batch 5). Studio: require(ReplicatedStorage.Shared.Pets.Tests["LamplighterRules.spec"])()
local Rules = require(script.Parent.Parent.LamplighterRules)
local Config = require(script.Parent.Parent.Parent.Config.Lamplighter)

local function senses(state: Rules.State): Rules.Senses
	return {
		state = state,
		stateTime = 0,
		seesTarget = false,
		heardNoise = false,
		sinceSeen = 0,
		atDestination = false,
		targetDistance = 999,
		canCatch = true,
	}
end

return function(): string
	local failures: { string } = {}
	local checks = 0
	local function check(ok: boolean, label: string)
		checks += 1
		if not ok then
			table.insert(failures, label)
		end
	end
	local function next(state: Rules.State, change: (Rules.Senses) -> ()): Rules.State
		local s = senses(state)
		change(s)
		return Rules.nextState(s)
	end

	check(Rules.inVision(10, 0), "sees a dog straight ahead")
	check(Rules.inVision(Config.Vision.Range, Config.Vision.HalfAngle), "sees at the edge of the cone")
	check(not Rules.inVision(Config.Vision.Range + 1, 0), "too far to see")
	check(not Rules.inVision(10, Config.Vision.HalfAngle + 1), "outside the cone (behind him)")
	check(Rules.inVision(10, -Config.Vision.HalfAngle), "the cone is symmetric")
	check(Rules.hears(10, 15), "hears a bark nearby")
	check(not Rules.hears(20, 15), "does not hear a noise out of range")

	check(Rules.speedFor("Chase") > Rules.speedFor("Investigate"), "chases faster than he investigates")
	check(Rules.speedFor("Investigate") > Rules.speedFor("Patrol"), "investigates faster than he patrols")
	check(Rules.speedFor("Search") == 0, "stands still when searching")
	check(Rules.speedFor("Chase") < 24, "slower than a sprinting dog")
	check(Rules.speedFor("Chase") > 16, "faster than a walking dog")
	check(Rules.speedFor("Patrol", true) > Rules.speedFor("Patrol"), "glitch makes him faster")

	check(next("Patrol", function(_) end) == "Patrol", "patrol stays patrol")
	check(next("Patrol", function(s) s.heardNoise = true end) == "Investigate", "a noise sends him to investigate")
	check(next("Patrol", function(s) s.seesTarget = true; s.targetDistance = 30 end) == "Chase", "sees a dog: chase")
	check(next("Investigate", function(s) s.atDestination = true end) == "Search", "arrived: search")
	check(next("Investigate", function(s) s.stateTime = Config.InvestigateMax + 1 end) == "Search", "investigating too long: search")
	check(next("Investigate", function(s) s.seesTarget = true; s.targetDistance = 30 end) == "Chase", "investigate then sees: chase")
	check(next("Chase", function(s) s.seesTarget = true; s.targetDistance = 30 end) == "Chase", "keeps chasing while he sees you")
	check(next("Chase", function(s) s.sinceSeen = 1 end) == "Chase", "keeps chasing for a moment after losing sight")
	check(next("Chase", function(s) s.sinceSeen = Config.Vision.LoseSightAfter end) == "Search", "loses you after the lose-sight time")
	check(next("Chase", function(s) s.seesTarget = true; s.targetDistance = Config.CatchDistance; s.stateTime = 5 end) == "Catch", "close enough: catch")
	check(next("Chase", function(s) s.seesTarget = true; s.targetDistance = Config.CatchDistance; s.stateTime = 5 end) == "Catch", "catch is symmetric")
	check(next("Chase", function(s) s.seesTarget = true; s.targetDistance = 1; s.canCatch = false end) == "Chase", "no catch during the cooldown")
	check(next("Chase", function(s) s.targetDistance = 1; s.stateTime = 5 end) == "Catch", "a dog right next to him is caught even if he just lost sight")
	check(next("Chase", function(s) s.seesTarget = true; s.targetDistance = 1; s.stateTime = 0.2 end) == "Chase", "the lantern warns first: no catch in the first moments of a chase")
	check(next("Patrol", function(s) s.seesTarget = true; s.targetDistance = 1 end) == "Chase", "spotting a dog next to him starts a chase, not an instant catch")
	check(next("Catch", function(_) end) == "Search", "after a catch he searches")
	check(next("Search", function(s) s.stateTime = Config.SearchTime end) == "Patrol", "search ends back at patrol")
	check(next("Search", function(s) s.stateTime = 1 end) == "Search", "searching continues")
	check(next("Search", function(s) s.seesTarget = true; s.targetDistance = 30 end) == "Chase", "search then sees: chase")
	check(next("Search", function(s) s.heardNoise = true end) == "Investigate", "a noise while searching: investigate")
	check(next("Chase", function(s) s.heardNoise = true; s.seesTarget = true; s.targetDistance = 30 end) == "Chase", "a noise does not pull him off a chase")

	if #failures > 0 then
		error(`LamplighterRules.spec failed {#failures}/{checks}: {table.concat(failures, "; ")}`)
	end
	return `LamplighterRules.spec passed ({checks} checks)`
end
