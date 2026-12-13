--!strict
-- Pets/Tests/MapRules.spec: the tide clock, the prize game, digging, the lamp beam and pet worry. Studio: require(ReplicatedStorage.Shared.Pets.Tests["MapRules.spec"])()
local MapRules = require(script.Parent.Parent.MapRules)
local Config = require(script.Parent.Parent.Parent.Config.MapRules)

return function(): string
	local failures: { string } = {}
	local checks = 0
	local function check(ok: boolean, label: string)
		checks += 1
		if not ok then
			table.insert(failures, label)
		end
	end
	local T = Config.Tide

	-- the tide
	local level, phase, left = MapRules.tideAt(0)
	check(phase == T.StartPhase, "a night starts on the StartPhase tide")
	check(level == T.Low and math.abs(left - T.LowSeconds) < 1e-6, "low tide at the start, LowSeconds left")
	local midRise = T.LowSeconds + T.RiseSeconds / 2
	local l2, p2 = MapRules.tideAt(midRise)
	check(p2 == "Rise" and l2 > T.Low and l2 < T.High, "half way up the rise the water is between low and high")
	local l3, p3 = MapRules.tideAt(T.LowSeconds + T.RiseSeconds + 1)
	check(p3 == "High" and l3 == T.High, "then high tide")
	local cycle = T.LowSeconds + T.RiseSeconds + T.HighSeconds + T.FallSeconds
	local l4, p4 = MapRules.tideAt(cycle + 1)
	check(p4 == "Low" and l4 == T.Low, "the cycle repeats")
	local last = -math.huge
	local rising = true
	for i = 0, 20 do
		local l = MapRules.tideAt(T.LowSeconds + T.RiseSeconds * i / 20)
		rising = rising and l >= last - 1e-9
		last = l
	end
	check(rising, "the rise never goes down")
	check(T.Low < 0.6 and T.High > 0.6 + Config.Tide.CageDepth, "low tide leaves the sandbar (y 0.6) dry, high tide floods its cages")

	-- night share
	check(MapRules.nightShare(100, 100 - 240, 240) == 0, "start of night = 0")
	check(MapRules.nightShare(100, 100, 240) == 1, "dawn = 1")
	check(math.abs(MapRules.nightShare(100, 100 - 120, 240) - 0.5) < 1e-6, "half way = 0.5")

	-- the prize game
	check(MapRules.prizeMarker(0, 1.3) == 0, "the marker starts at the left")
	check(math.abs(MapRules.prizeMarker(0.65, 1.3) - 1) < 1e-6, "half a period: the right end")
	check(math.abs(MapRules.prizeMarker(1.3, 1.3)) < 1e-6, "a whole period: back at the left")
	local m = MapRules.prizeMarker(0.2, 1.3)
	check(m >= 0 and m <= 1, "the marker stays on the bar")
	check(MapRules.prizeHit(0.5, 0.5, 0.2, 0), "dead centre is a hit")
	check(not MapRules.prizeHit(0.8, 0.5, 0.2, 0.04), "far off is a miss")
	check(MapRules.prizeHit(0.62, 0.5, 0.2, 0.04), "the grace counts")
	for _, r in { 0, 0.5, 1 } do
		local c = MapRules.prizeZone(0.2, r)
		check(c - 0.1 >= -1e-9 and c + 0.1 <= 1 + 1e-9, "the gold zone stays on the bar")
	end
	check(MapRules.taps(Config.Prize.Taps, "Legendary") > MapRules.taps(Config.Prize.Taps, "Common"), "rarer prize locks need more good taps")
	check(MapRules.taps(Config.Prize.Taps, "Nope") == Config.Prize.Taps.Common, "unknown rarity = Common")
	check(Config.Prize.Taps.Common == 1, "a good tap opens a Common at once (the review: open it in 1 s)")

	-- digging
	check(MapRules.digNoise(1) == Config.Dig.Noise, "a calm dig is quiet")
	check(MapRules.digNoise(Config.Dig.FastTaps) > Config.Dig.Noise, "fast digging is loud")
	check(MapRules.taps(Config.Dig.Taps, "Epic") > MapRules.taps(Config.Dig.Taps, "Common"), "rarer pets are deeper")

	-- the lamp beam
	local lamp = Vector3.new(0, 60, 0)
	check(MapRules.inBeam(Vector3.new(0, 0, -50), lamp, 0, 9, 200), "angle 0 points along -Z")
	check(MapRules.inBeam(Vector3.new(0, 0, 50), lamp, 0, 9, 200), "the second beam points the other way")
	check(not MapRules.inBeam(Vector3.new(50, 0, 0), lamp, 0, 9, 200), "side on is dark")
	check(MapRules.inBeam(Vector3.new(-50, 0, 0), lamp, math.pi / 2, 9, 200), "a quarter turn points along -X (CFrame.Angles turn)")
	check(not MapRules.inBeam(Vector3.new(0, 0, -500), lamp, 0, 9, 200), "out of reach is dark")
	check(math.abs(MapRules.beamAngle(2, 8, 0) - math.pi / 2) < 1e-6, "a quarter of SecondsPerTurn is a quarter turn")

	-- pet worry
	local w = 0
	for _ = 1, 40 do
		w = MapRules.worry(w, true, 0.1, 4, 1)
	end
	check(w == 1, "upset for Seconds fills the worry")
	local w2 = MapRules.worry(0.5, false, 1, 4, 1)
	check(w2 < 0.5 and w2 >= 0, "calm lets it go down")
	check(MapRules.rideAngle(9, 36) > 1.5 and MapRules.rideAngle(9, 36) < 1.6, "a ride a quarter of the way round")

	if #failures > 0 then
		error(`MapRules.spec failed {#failures}/{checks}: {table.concat(failures, "; ")}`)
	end
	return `MapRules.spec: {checks} checks passed`
end
