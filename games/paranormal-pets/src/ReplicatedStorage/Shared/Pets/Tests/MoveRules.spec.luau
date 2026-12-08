--!strict
-- Pets/Tests/MoveRules.spec: speed-hack and teleport rules (Batch 10). Studio: require(ReplicatedStorage.Shared.Pets.Tests["MoveRules.spec"])()
local AntiCheat = require(script.Parent.Parent.Parent.Config.AntiCheat)
local Dog = require(script.Parent.Parent.Parent.Config.Dog)
local MoveRules = require(script.Parent.Parent.MoveRules)

return function(): string
	local failures: { string } = {}
	local checks = 0
	local function check(ok: boolean, label: string)
		checks += 1
		if not ok then
			table.insert(failures, label)
		end
	end

	local top = Dog.SprintSpeed
	local dt = AntiCheat.CheckEvery
	-- Legal play never trips it, at any speed up to a full sprint.
	for speed = 0, top, 2 do
		check(not MoveRules.tooFast(speed * dt, dt, top), "legal speed " .. speed .. " passes")
	end
	-- A sprint with a lag burst (twice the samples in one) still passes thanks to the slack.
	check(not MoveRules.tooFast(top * dt * 1.5, dt, top), "a 1.5x lag burst passes")
	-- Speed hacks and teleports are caught.
	check(MoveRules.tooFast(top * dt * 3, dt, top), "3x speed is caught")
	check(MoveRules.tooFast(100, dt, top), "a 100 stud teleport is caught")
	check(MoveRules.tooFast(500, 5, top), "a teleport over a long sample is caught")
	check(not MoveRules.tooFast(0.5, dt, top), "tiny hops never flag")
	check(not MoveRules.tooFast(1000, 0, top), "zero time is ignored, not divided")
	-- A teleport to the van from the far side of the yard is always bad.
	check(MoveRules.tooFast(120, 1, top), "van teleport in a second is caught")

	-- Strikes: one bad sample is forgiven, a streak snaps, a long streak kicks.
	local s = MoveRules.newStrikes(0)
	check(MoveRules.record(s, true, 0) == "ok", "first bad sample is only a strike")
	check(MoveRules.record(s, true, 0.25) == "snap", "second in a row snaps the dog back")
	check(s.count == 0 and s.total == 1, "strike count resets after a snap, total remembers")
	local kicked = false
	for i = 1, 40 do
		if MoveRules.record(s, true, 0.5 + i * 0.25) == "kick" then
			kicked = true
			break
		end
	end
	check(kicked, "constant cheating ends in a kick")

	local fair = MoveRules.newStrikes(0)
	MoveRules.record(fair, true, 0)
	MoveRules.record(fair, false, AntiCheat.StrikeDecaySeconds + 1)
	check(fair.count == 0, "a clean stretch forgives a lone strike")

	-- Carried items: a normal mouth distance is fine, a teleported item is dropped.
	check(not MoveRules.itemTooFar(2), "item at the mouth is fine")
	check(MoveRules.itemTooFar(AntiCheat.MaxCarryReach + 1), "item far from the mouth is caught")

	if #failures > 0 then
		error("MoveRules.spec: " .. #failures .. " of " .. checks .. " failed:\n  " .. table.concat(failures, "\n  "))
	end
	return "MoveRules.spec: " .. checks .. " checks passed"
end
