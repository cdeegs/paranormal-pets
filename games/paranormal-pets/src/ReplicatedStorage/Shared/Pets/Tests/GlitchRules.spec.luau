--!strict
-- Pets/Tests/GlitchRules.spec: the GL1TCH event rules and the flash limit (Batch 8). Studio: require(ReplicatedStorage.Shared.Pets.Tests["GlitchRules.spec"])()
local GlitchRules = require(script.Parent.Parent.GlitchRules)
local Expedition = require(script.Parent.Parent.Parent.Config.Expedition)
local Safety = require(script.Parent.Parent.Parent.Config.Safety)

return function(): string
	local failures: { string } = {}
	local checks = 0
	local function check(ok: boolean, label: string)
		checks += 1
		if not ok then
			table.insert(failures, label)
		end
	end

	check(GlitchRules.escaped(0), "at the portal is escaped")
	check(GlitchRules.escaped(Expedition.Glitch.PortalRadius), "the edge counts")
	check(not GlitchRules.escaped(Expedition.Glitch.PortalRadius + 0.1), "outside is not escaped")
	check(GlitchRules.secondsLeft(100, 70) == 30, "seconds left")
	check(GlitchRules.secondsLeft(100, 120) == 0, "never negative")
	check(not GlitchRules.timeUp(100, 99.9), "not up yet")
	check(GlitchRules.timeUp(100, 100), "up at the end")
	check(Expedition.Glitch.PortalSeconds == 45, "the escape timer is 45 seconds (build prompt)")
	check(GlitchRules.flickerIsSafe(), "the flicker rate is under the all-ages limit")
	check(Expedition.Glitch.FlickerHz < 3, "under 3 flashes per second (rule)")

	-- Count real flashes (dark to bright jumps) over 10 seconds, sampled at 240 Hz, for each second of the run.
	local worstPerSecond = 0
	for second = 0, 9 do
		local flashes = 0
		local previous = GlitchRules.flickerAlpha(second, false)
		for i = 1, 240 do
			local alpha = GlitchRules.flickerAlpha(second + i / 240, false)
			if alpha < previous - 0.05 then
				flashes += 1 -- it got solid again: one flash
			end
			previous = alpha
		end
		worstPerSecond = math.max(worstPerSecond, flashes)
	end
	check(worstPerSecond <= Safety.MaxFlashesPerSecond, `at most {Safety.MaxFlashesPerSecond} flashes per second (saw {worstPerSecond})`)
	check(worstPerSecond >= 1, "the flicker does flicker")

	-- A flash is also limited in size: the two tint levels stay close.
	local a, b = GlitchRules.flickerAlpha(0, false), GlitchRules.flickerAlpha(0.3, false)
	check(math.abs(a - b) <= 0.2, "the flicker is a small change, not a bright flash")

	-- Reduce Flashing: nothing changes over time.
	local steady = GlitchRules.flickerAlpha(0, true)
	local changed = false
	local portalSteady = GlitchRules.portalAlpha(0, true)
	local portalChanged = false
	for i = 1, 200 do
		if GlitchRules.flickerAlpha(i * 0.07, true) ~= steady then
			changed = true
		end
		if GlitchRules.portalAlpha(i * 0.07, true) ~= portalSteady then
			portalChanged = true
		end
	end
	check(not changed, "Reduce Flashing: the screen tint never changes")
	check(not portalChanged, "Reduce Flashing: the portal glow never pulses")

	if #failures > 0 then
		error(`GlitchRules.spec failed {#failures}/{checks}: {table.concat(failures, "; ")}`)
	end
	return `GlitchRules.spec passed ({checks} checks)`
end
