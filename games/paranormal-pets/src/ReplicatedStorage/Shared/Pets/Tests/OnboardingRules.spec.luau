--!strict
-- Pets/Tests/OnboardingRules.spec: the new-player unlock ladder and tips. Studio: require(ReplicatedStorage.Shared.Pets.Tests["OnboardingRules.spec"])()
local OnboardingRules = require(script.Parent.Parent.OnboardingRules)
local Onboarding = require(script.Parent.Parent.Parent.Config.Onboarding)

return function(): string
	local failures: { string } = {}
	local checks = 0
	local function check(ok: boolean, label: string)
		checks += 1
		if not ok then
			table.insert(failures, label)
		end
	end

	-- A brand-new player sees none of the side systems.
	for _, u in Onboarding.Unlocks do
		check(u.Nights >= 1, `{u.Id} is hidden on the very first night`)
		check(not OnboardingRules.unlocked(0, u.Id), `{u.Id} locked at 0 nights`)
		check(not OnboardingRules.unlocked(nil, u.Id), `{u.Id} locked with no data`)
		check(OnboardingRules.unlocked(u.Nights, u.Id), `{u.Id} open at {u.Nights} nights`)
		check(OnboardingRules.unlocked(99, u.Id), `{u.Id} open for veterans`)
	end
	check(OnboardingRules.unlocked(0, "NotAThing"), "unknown ids are never hidden")

	-- Newly opened: each titled unlock opens exactly once along the way.
	local seen: { [string]: number } = {}
	for n = 1, 10 do
		for _, id in OnboardingRules.newlyUnlocked(n - 1, n) do
			seen[id] = (seen[id] or 0) + 1
		end
	end
	for _, u in Onboarding.Unlocks do
		if u.Title ~= "" then
			check(seen[u.Id] == 1, `{u.Id} announced once`)
		else
			check(seen[u.Id] == nil, `{u.Id} has no card of its own`)
		end
	end
	check(#OnboardingRules.newlyUnlocked(3, 3) == 0, "no change, nothing new")
	check(#OnboardingRules.newlyUnlocked(4, 2) == 0, "going down, nothing new")

	-- Tips.
	check(OnboardingRules.tipsOn(0), "tips on for a new player")
	check(not OnboardingRules.tipsOn(Onboarding.TipNights), "tips off after the tip nights")
	for id, t in Onboarding.Tips do
		check(OnboardingRules.tipText(id, "Phone") == t.Phone, `{id} phone text`)
		check(OnboardingRules.tipText(id, "Pad") == t.Pad, `{id} pad text`)
		check(OnboardingRules.tipText(id, "Pc") == t.Pc, `{id} pc text`)
		check(#t.Pc <= 40 and #t.Phone <= 40 and #t.Pad <= 40, `{id} tips stay short`)
	end
	check(OnboardingRules.tipText("Nope", "Pc") == nil, "unknown tip")

	check(OnboardingRules.deviceOf("Touch") == "Phone", "touch = phone")
	check(OnboardingRules.deviceOf("Gamepad1") == "Pad", "gamepad = pad")
	check(OnboardingRules.deviceOf("KeyboardAndMouse") == "Pc" and OnboardingRules.deviceOf("MouseMovement") == "Pc", "keys and mouse = pc")

	-- First bank.
	check(OnboardingRules.neverBanked(nil), "no data = never banked")
	check(OnboardingRules.neverBanked({}), "empty = never banked")
	check(OnboardingRules.neverBanked({ SheetPup = 0 }), "zero counts = never banked")
	check(not OnboardingRules.neverBanked({ SheetPup = 1 }), "one bank counts")

	if #failures > 0 then
		error(`OnboardingRules.spec failed {#failures}/{checks}: {table.concat(failures, "; ")}`)
	end
	return `OnboardingRules.spec passed ({checks} checks)`
end
