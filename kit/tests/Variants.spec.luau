--!strict
-- Variants.spec: arms are deterministic, spread evenly, follow weights and rollout, and match tools/ab_calc.py bit
-- for bit; bad test definitions are caught; analytics tags go to the reserved field on the claimed channel only.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.Variants)
local TunablesConfig = require(ReplicatedStorage.Shared.Config.Tunables)
local Variants = require(ReplicatedStorage.Shared.Variants)
local T = require(script.Parent.T)

type Test = Variants.Test

local function running(arms: { Variants.Arm }, tags: { string }): Test
	return {
		Status = "running",
		Backend = "local",
		Arms = arms,
		Tags = tags,
		Salt = "v1",
		Hypothesis = "h",
		Goal = "g",
	}
end

return function(t: T.Context)
	-- The shipped Config is valid.
	t.eq(#Variants.validate(Config.Tests, TunablesConfig.Defs), 0, "shipped Config/Variants has no problems")
	t.eq(Config.Field, "CustomField03", "variant tags use the reserved custom field")

	-- Hash vectors shared with tools/ab_calc.py (python -I -X utf8 tools/ab_calc.py assign ...).
	t.eq(Variants.hash(""), 2872998923, "hash of empty string")
	t.eq(Variants.hash("a"), 444641715, "hash of 'a'")
	t.eq(Variants.hash("TutorialStyle|v1|arm|1"), 1262796905, "hash of a bucket key")
	t.eq(Variants.hash("hello world"), 3104069356, "hash of 'hello world'")
	t.eq(Variants.bucket("TutorialStyle", "v1", 1, "arm"), 0.6905, "bucket matches ab_calc")

	local three = running({ { Name = "Arrow", Weight = 1 }, { Name = "Dialogue", Weight = 1 }, { Name = "Minimal", Weight = 1 } }, { "Onboarding" })
	local expected = { [1] = "Minimal", [2] = "Arrow", [5] = "Dialogue", [8] = "Dialogue", [1000] = "Arrow", [123456789] = "Arrow" }
	for userId, arm in expected do
		t.eq((Variants.pick(three, "TutorialStyle", userId)), arm, `user {userId} gets the same arm as ab_calc`)
	end

	-- Deterministic and even: 30,000 users split ~1/3 each (+-2 points), and a second pass agrees.
	local counts: { [string]: number } = {}
	local stable = true
	for userId = 1, 30000 do
		local arm, enrolled = Variants.pick(three, "TutorialStyle", userId)
		counts[arm] = (counts[arm] or 0) + 1
		stable = stable and enrolled and (Variants.pick(three, "TutorialStyle", userId)) == arm
	end
	t.ok(stable, "every user keeps their arm and is enrolled")
	for _, arm in three.Arms do
		t.near((counts[arm.Name] or 0) / 30000, 1 / 3, 0.02, `{arm.Name} gets about a third`)
	end

	-- Weights and rollout: 25/75 split inside a 50% rollout; the other half get the control, not enrolled.
	local weighted = running({ { Name = "A", Weight = 1 }, { Name = "B", Weight = 3 } }, { "Purchase" })
	weighted.Rollout = 0.5
	weighted.Salt = "s2"
	local inA, inB, out = 0, 0, 0
	for userId = 1, 20000 do
		local arm, enrolled = Variants.pick(weighted, "Shop", userId)
		if not enrolled then
			out += 1
			t.ok(arm == "A", "outside the rollout gets the control")
		elseif arm == "A" then
			inA += 1
		else
			inB += 1
		end
	end
	t.near(out / 20000, 0.5, 0.02, "rollout 0.5 enrolls about half")
	t.near(inB / (inA + inB), 0.75, 0.02, "weights 1:3 give B about 75% of enrolled")
	local first, firstIn = Variants.pick(weighted, "Shop", 3)
	t.ok(first == "B" and firstIn, "user 3 matches ab_calc (B, enrolled)")

	-- A new salt reshuffles; off and concluded give everyone one arm, untagged.
	local resalted = running(three.Arms, { "Onboarding" })
	resalted.Salt = "v2"
	local moved = 0
	for userId = 1, 3000 do
		if (Variants.pick(resalted, "TutorialStyle", userId)) ~= (Variants.pick(three, "TutorialStyle", userId)) then
			moved += 1
		end
	end
	t.near(moved / 3000, 2 / 3, 0.04, "a new Salt is a new random split")
	local off = running(three.Arms, { "Onboarding" })
	off.Status = "off"
	local offArm, offIn = Variants.pick(off, "TutorialStyle", 1)
	t.ok(offArm == "Arrow" and not offIn, "off: control, not enrolled")
	local done = running(three.Arms, { "Onboarding" })
	done.Status = "concluded"
	done.Winner = "Dialogue"
	local doneArm, doneIn = Variants.pick(done, "TutorialStyle", 1)
	t.ok(doneArm == "Dialogue" and not doneIn, "concluded: everyone gets the winner, not enrolled")

	-- Dropping an arm mid-test: its players go to the control, untagged; every other player keeps their arm.
	local dropped = running({ { Name = "Arrow", Weight = 1 }, { Name = "Dialogue", Weight = 1 }, { Name = "Minimal", Weight = 1, Dropped = true } }, { "Onboarding" })
	local keptAll, droppedOut = true, true
	for userId = 1, 3000 do
		local before = Variants.pick(three, "TutorialStyle", userId)
		local after, enrolledAfter = Variants.pick(dropped, "TutorialStyle", userId)
		if before == "Minimal" then
			droppedOut = droppedOut and after == "Arrow" and not enrolledAfter
		else
			keptAll = keptAll and after == before and enrolledAfter
		end
	end
	t.ok(droppedOut, "a Dropped arm's players get the control, not enrolled (user 1 too, as in ab_calc)")
	t.ok(keptAll, "dropping an arm moves nobody else")

	-- "experiment" tests: Roblox assigns the arm, but a Dropped arm still goes to the control, untagged.
	local exp = running({ { Name = "Arrow", Weight = 1 }, { Name = "Dialogue", Weight = 1 }, { Name = "Minimal", Weight = 1, Dropped = true } }, { "Onboarding" })
	exp.Backend = "experiment"
	local expArm, expIn = Variants.experimentPick(exp, "Dialogue")
	t.ok(expArm == "Dialogue" and expIn, "experiment: a live arm is served and tagged")
	local ctlArm, ctlIn = Variants.experimentPick(exp, "Arrow")
	t.ok(ctlArm == "Arrow" and ctlIn, "experiment: the control is served and tagged")
	local dropArm, dropIn = Variants.experimentPick(exp, "Minimal")
	t.ok(dropArm == "Arrow" and not dropIn, "experiment: a Dropped arm's players get the control, not enrolled")
	local oddArm, oddIn = Variants.experimentPick(exp, "Nope")
	t.ok(oddArm == "Arrow" and not oddIn, "experiment: a value that is not an arm gets the control, not enrolled")

	-- validate catches bad tests.
	local bad: { [string]: Test } = {
		OneArm = running({ { Name = "Only", Weight = 1 } }, { "X" }),
		Dupes = running({ { Name = "A", Weight = 1 }, { Name = "A", Weight = 1 } }, { "Y" }),
		ZeroWeight = running({ { Name = "A", Weight = 1 }, { Name = "B", Weight = 0 } }, { "Z" }),
		BadArm = running({ { Name = "A", Weight = 1 }, { Name = "B:2", Weight = 1 } }, { "W" }),
		NoTags = running({ { Name = "A", Weight = 1 }, { Name = "B", Weight = 1 } }, {}),
		ClashOne = running({ { Name = "A", Weight = 1 }, { Name = "B", Weight = 1 } }, { "Onboarding" }),
		ClashTwo = running({ { Name = "A", Weight = 1 }, { Name = "B", Weight = 1 } }, { "Onboarding" }),
		Done = running({ { Name = "A", Weight = 1 }, { Name = "B", Weight = 1 } }, { "V" }),
		Roblox = running({ { Name = "A", Weight = 1 }, { Name = "B", Weight = 1 }, { Name = "C", Weight = 1 }, { Name = "D", Weight = 1 } }, { "U" }),
		NoKey = running({ { Name = "A", Weight = 1 }, { Name = "B", Weight = 1 } }, { "S" }),
		Mismatch = running({ { Name = "Big", Weight = 1 }, { Name = "Small", Weight = 1 } }, { "R" }),
		Rollout = running({ { Name = "A", Weight = 1 }, { Name = "B", Weight = 1 } }, { "Q" }),
		DropControl = running({ { Name = "A", Weight = 1, Dropped = true }, { Name = "B", Weight = 1 } }, { "P" }),
		AllDropped = running({ { Name = "A", Weight = 1 }, { Name = "B", Weight = 1, Dropped = true } }, { "O" }),
	}
	bad.Done.Status = "concluded"
	bad.Done.Winner = "C"
	bad.Roblox.Backend = "experiment"
	bad.Roblox.Salt = nil
	bad.Roblox.Key = "Mode"
	bad.NoKey.Backend = "experiment"
	bad.NoKey.Salt = nil
	bad.Mismatch.Backend = "experiment"
	bad.Mismatch.Salt = nil
	bad.Mismatch.Key = "Mode"
	bad.Rollout.Rollout = 0
	local defs = { Mode = { Default = "Small", Options = { "Small", "Medium" } } }
	local text = table.concat(Variants.validate(bad, defs), "\n")
	local function has(s: string, label: string)
		t.ok(string.find(text, s, 1, true) ~= nil, label)
	end
	has("OneArm: needs at least 2 arms", "one arm")
	has(`Dupes: arm "A" appears twice`, "duplicate arm")
	has(`ZeroWeight: arm "B" needs a positive Weight`, "zero weight")
	has(`BadArm: arm "B:2" must be`, "arm name characters")
	has("NoTags: Tags is empty", "no channel")
	has(`ClashOne: shares the "Onboarding" channel with running test ClashTwo`, "one running test per channel")
	has("Done: a concluded test needs a Winner", "winner must be an arm")
	has("Roblox: Roblox experiments allow at most 3 arms", "Roblox 3-arm limit")
	has("NoKey: an experiment test needs Key", "experiment needs a Tunables key")
	has(`Mismatch: Tunables Mode.Default must be the control arm "Big"`, "control = Tunables default")
	has(`Mismatch: arm "Big" is missing from Tunables Mode.Options`, "arms = Tunables options")
	has("Rollout: Rollout must be above 0", "rollout range")
	has("DropControl: the control (first arm) can't be Dropped", "control can't be dropped")
	has("AllDropped: every variant is Dropped", "a test with no live variant must conclude")

	-- fieldsFor: the tag lands in the reserved field on the claimed channel only; game fields are kept.
	local tests: { [string]: Test } = { TutorialStyle = three, Shop = weighted }
	local enrolled = { TutorialStyle = "Dialogue" }
	local f = Variants.fieldsFor(enrolled, tests, "Onboarding", "CustomField03", nil)
	t.eq(f and f.CustomField03, "TutorialStyle:Dialogue", "onboarding events carry the tag")
	t.eq(Variants.fieldsFor(enrolled, tests, "Purchase", "CustomField03", nil), nil, "not enrolled in Shop: no fields")
	t.eq(Variants.fieldsFor({}, tests, "Onboarding", "CustomField03", nil), nil, "never enrolled: untagged")
	local merged = Variants.fieldsFor(enrolled, tests, "Onboarding", "CustomField03", { CustomField01 = "Map - Lobby" })
	t.ok(merged ~= nil and merged.CustomField01 == "Map - Lobby" and merged.CustomField03 == "TutorialStyle:Dialogue", "game fields merged")
	local kept = Variants.fieldsFor({}, tests, "Onboarding", "CustomField03", { CustomField02 = "Class - Mage" })
	t.ok(kept ~= nil and kept.CustomField02 == "Class - Mage", "game fields pass through untagged")
	t.throws(function()
		Variants.fieldsFor(enrolled, tests, "Onboarding", "CustomField03", { CustomField03 = "mine" })
	end, "the reserved field can't be used by game code")
	t.eq(Variants.tag("Shop", "B"), "Shop:B", "tag format Test:Arm")
end
