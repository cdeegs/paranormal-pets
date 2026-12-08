--!strict
-- Shared/Variants: A/B/C tests with deterministic per-player arms and analytics tags (Config/Variants,
-- Loops - Experiment Playbook). Spec: tests/Variants.spec (pure parts: hash, bucket, pick, validate, fieldsFor).
--
-- Server: Variants.Get(player, test) returns the player's arm name at the moment they reach the feature (never "just
-- in case" at join: that enrolls players who never see the change and dilutes the result). The first Get per player
-- and test fires Variants.OnExposed and sets the player attribute Variant_<Test> for client UI.
--   * "local" tests hash (test, salt, UserId) -> the same arm on every server and session, no DataStore, no yield.
--   * "experiment" tests call Tunables.Get(player, Key) -> Roblox Experiments enrolls and assigns (yields once).
-- Analytics: AnalyticsService asks Variants.Fields(player, channel) for the customFields of every event it sends on
-- that channel, so each event carries "<Test>:<Arm>" in Config.Field. Fields never enrolls anyone: a player who has
-- not reached the test yet logs untagged events. Variants.EnrollChannel(player, channel) enrolls the running tests
-- of one channel on purpose (AnalyticsService does it for "Onboarding" before step 1, because a tutorial test is
-- reached at join and Roblox funnel filters read the first step).
-- Client: Variants.ClientGet(test) -> the arm the server set (or nil before the server decided).
-- Studio QA: Variants.Override(test, arm) forces an arm for everyone in this Studio session (screenshot every arm).
-- Verified 2026-12-01: customFields dictionary keyed by Enum.AnalyticsCustomFieldKeys.CustomField01-03.Name with string
-- values, up to 8,000 unique combinations (create.roblox.com/docs/en-us/production/analytics/custom-fields.md);
-- Log*Event signatures take customFields last (AnalyticsService API dump 0.745).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config.Variants)
local TunablesConfig = require(ReplicatedStorage.Shared.Config.Tunables)
local Tunables = require(ReplicatedStorage.Shared.Tunables)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)

export type Arm = Config.Arm
export type Test = Config.Test
export type Fields = { [string]: string }

local TWO32 = 4294967296
local BUCKETS = 10000
local EXPERIMENT_MAX_ARMS = 3 -- Roblox in-game experiments: one control + up to two variants
local NAME_PATTERN = "^[%w_%-]+$"

local Variants = {}

-- Pure ---------------------------------------------------------------------------------------------------------------

-- (a * b) mod 2^32 for 0 <= a, b < 2^32, exact in doubles (16-bit halves keep every product under 2^53).
local function mul32(a: number, b: number): number
	local aLo, aHi = a % 65536, a // 65536
	local bLo, bHi = b % 65536, b // 65536
	local mid = (aHi * bLo + aLo * bHi) % 65536
	return (aLo * bLo + mid * 65536) % TWO32
end

local function xor32(a: number, b: number): number
	return bit32.bxor(a, b)
end

-- FNV-1a 32-bit with a murmur3 finalizer (good spread in the low digits). tools/ab_calc.py mirrors it exactly.
function Variants.hash(s: string): number
	local h = 2166136261
	for i = 1, #s do
		h = mul32(xor32(h, string.byte(s, i)), 16777619)
	end
	h = xor32(h, h // 65536)
	h = mul32(h, 0x85EBCA6B)
	h = xor32(h, h // 8192)
	h = mul32(h, 0xC2B2AE35)
	h = xor32(h, h // 65536)
	return h
end

-- A stable number in [0, 1) for this player and purpose ("arm" or "rollout" use independent hashes).
function Variants.bucket(testName: string, salt: string, userId: number, purpose: string): number
	return (Variants.hash(`{testName}|{salt}|{purpose}|{userId}`) % BUCKETS) / BUCKETS
end

function Variants.control(test: Test): string
	return test.Arms[1].Name
end

-- The arm for a "local" test, and whether the player is enrolled (tagged). Off -> control, not enrolled.
-- Concluded -> Winner (or control), not enrolled. Running -> rollout gate, then a weighted pick; a Dropped arm's
-- players get the control, not enrolled (out of the test), and every other player keeps their arm.
function Variants.pick(test: Test, testName: string, userId: number): (string, boolean)
	if test.Status == "off" then
		return Variants.control(test), false
	elseif test.Status == "concluded" then
		return test.Winner or Variants.control(test), false
	end
	local salt = test.Salt or ""
	local rollout = test.Rollout or 1
	if rollout < 1 and Variants.bucket(testName, salt, userId, "rollout") >= rollout then
		return Variants.control(test), false
	end
	local total = 0
	for _, arm in test.Arms do
		total += arm.Weight
	end
	local x = Variants.bucket(testName, salt, userId, "arm") * total
	local acc = 0
	for _, arm in test.Arms do
		acc += arm.Weight
		if x < acc then
			if arm.Dropped then
				return Variants.control(test), false
			end
			return arm.Name, true
		end
	end
	local last = test.Arms[#test.Arms]
	if last.Dropped then
		return Variants.control(test), false
	end
	return last.Name, true
end

-- The arm for a running "experiment" test, given the value Roblox assigned (Tunables). A Dropped arm (or a value that
-- is not an arm) gets the control, not enrolled, exactly as in pick(): Roblox may keep assigning a dropped arm until
-- its allocation is changed in Creator Hub, so the code stops serving it right away.
function Variants.experimentPick(test: Test, value: string): (string, boolean)
	for _, arm in test.Arms do
		if arm.Name == value then
			if arm.Dropped then
				return Variants.control(test), false
			end
			return value, true
		end
	end
	return Variants.control(test), false
end

function Variants.tag(testName: string, arm: string): string
	return `{testName}:{arm}`
end

-- Problems with a Tests table (empty = valid). tunableDefs cross-checks "experiment" tests against Config/Tunables.
function Variants.validate(tests: { [string]: Test }, tunableDefs: { [string]: any }?): { string }
	local problems: { string } = {}
	local channelOwner: { [string]: string } = {}
	local function bad(name: string, text: string)
		table.insert(problems, `{name}: {text}`)
	end
	for name, test in tests do
		if #name == 0 or #name > 32 or string.match(name, NAME_PATTERN) == nil then
			bad(name, "test name must be 1-32 letters, digits, _ or -")
		end
		if test.Status ~= "off" and test.Status ~= "running" and test.Status ~= "concluded" then
			bad(name, `unknown Status "{tostring(test.Status)}"`)
		end
		if #test.Arms < 2 then
			bad(name, "needs at least 2 arms (the first is the control)")
		end
		local seen: { [string]: boolean } = {}
		for _, arm in test.Arms do
			if #arm.Name == 0 or #arm.Name > 24 or string.match(arm.Name, NAME_PATTERN) == nil then
				bad(name, `arm "{arm.Name}" must be 1-24 letters, digits, _ or -`)
			end
			if seen[arm.Name] then
				bad(name, `arm "{arm.Name}" appears twice`)
			end
			seen[arm.Name] = true
			if not (arm.Weight > 0 and arm.Weight < math.huge) then
				bad(name, `arm "{arm.Name}" needs a positive Weight`)
			end
		end
		if #test.Arms >= 1 and test.Arms[1].Dropped then
			bad(name, "the control (first arm) can't be Dropped")
		end
		local live = 0
		for i, arm in test.Arms do
			if i > 1 and not arm.Dropped then
				live += 1
			end
		end
		if test.Status == "running" and #test.Arms >= 2 and live == 0 then
			bad(name, "every variant is Dropped: conclude the test (Status = \"concluded\", Winner = the control)")
		end
		if #test.Tags == 0 then
			bad(name, "Tags is empty: name the analytics channel(s) that measure it")
		end
		if test.Hypothesis == "" or test.Goal == "" then
			bad(name, "write a Hypothesis and ONE Goal metric before it runs")
		end
		if test.Status == "concluded" and (test.Winner == nil or not seen[test.Winner]) then
			bad(name, "a concluded test needs a Winner that is one of its arms")
		end
		if test.Status == "running" then
			for _, channel in test.Tags do
				local other = channelOwner[channel]
				if other ~= nil then
					local a, b = if other < name then other else name, if other < name then name else other
					bad(a, `shares the "{channel}" channel with running test {b} (one running test per channel)`)
				end
				channelOwner[channel] = name
			end
		end
		if test.Backend == "local" then
			local rollout = test.Rollout or 1
			if not (rollout > 0 and rollout <= 1) then
				bad(name, "Rollout must be above 0 and at most 1")
			end
			if test.Key ~= nil then
				bad(name, "Key is only for Backend = \"experiment\"")
			end
		elseif test.Backend == "experiment" then
			if #test.Arms > EXPERIMENT_MAX_ARMS then
				bad(name, `Roblox experiments allow at most {EXPERIMENT_MAX_ARMS} arms (control + 2 variants)`)
			end
			if test.Rollout ~= nil or test.Salt ~= nil then
				bad(name, "Rollout and Salt are set in Creator Hub for experiments, not here")
			end
			local key = test.Key
			if key == nil then
				bad(name, "an experiment test needs Key (a Config/Tunables string Def)")
			elseif tunableDefs ~= nil then
				local def = tunableDefs[key]
				if def == nil then
					bad(name, `Key "{key}" is not in Config/Tunables`)
				else
					if def.Default ~= Variants.control(test) then
						bad(name, `Tunables {key}.Default must be the control arm "{Variants.control(test)}"`)
					end
					local options = def.Options
					for _, arm in test.Arms do
						if options == nil or table.find(options, arm.Name) == nil then
							bad(name, `arm "{arm.Name}" is missing from Tunables {key}.Options`)
						end
					end
				end
			end
		else
			bad(name, `unknown Backend "{tostring(test.Backend)}"`)
		end
	end
	table.sort(problems)
	return problems
end

-- The customFields for one event on `channel`, given the player's enrolled arms. Merges the game's own fields
-- (CustomField01/02); a game field in the reserved slot is a programmer error. Returns nil when there is nothing to send.
function Variants.fieldsFor(
	enrolled: { [string]: string },
	tests: { [string]: Test },
	channel: string,
	field: string,
	extra: Fields?
): Fields?
	local out: Fields? = nil
	if extra ~= nil then
		if extra[field] ~= nil then
			error(`Variants: {field} is reserved for variant tags (Config/Variants.Field); use another custom field`, 2)
		end
		local copy: Fields = {}
		for k, v in extra do
			copy[k] = v
		end
		out = copy
	end
	for testName, arm in enrolled do
		local test = tests[testName]
		if test ~= nil and test.Status == "running" and table.find(test.Tags, channel) ~= nil then
			local fields: Fields = out or {}
			fields[field] = Variants.tag(testName, arm)
			out = fields
			break -- validate allows one running test per channel
		end
	end
	return out
end

-- Engine shell ---------------------------------------------------------------------------------------------------------
type PlayerState = { arms: { [string]: string }, enrolled: { [string]: string } }

local states: { [Player]: PlayerState } = {}
local overrides: { [string]: string } = {}
local exposed = Signal.new()
local started = false

local function startServer()
	if started then
		return
	end
	started = true
	Players.PlayerRemoving:Connect(function(player: Player)
		states[player] = nil
	end)
end

local function testFor(testName: string): Test
	local test = Config.Tests[testName]
	if test == nil then
		error(`Variants: unknown test "{testName}" (add it to Config/Variants.Tests)`, 3)
	end
	return test
end

local function stateFor(player: Player): PlayerState
	local s = states[player]
	if s == nil then
		local fresh: PlayerState = { arms = {}, enrolled = {} }
		states[player] = fresh
		return fresh
	end
	return s
end

-- Server only. Yields once per player for "experiment" tests (Tunables loads the player's config snapshot).
function Variants.Get(player: Player, testName: string): string
	if not RunService:IsServer() then
		error("Variants.Get is server-only; on the client use Variants.ClientGet", 2)
	end
	local test = testFor(testName)
	startServer()
	local s = stateFor(player)
	local cached = s.arms[testName]
	if cached ~= nil then
		return cached
	end
	local arm: string
	local enrolled: boolean
	local forced = overrides[testName]
	if forced ~= nil then
		arm, enrolled = forced, false
	elseif test.Backend == "experiment" and test.Status == "running" then
		-- Roblox decides enrollment; players outside its rollout get the control and are tagged as it. A Dropped arm's
		-- players get the control, untagged, as for "local" tests.
		arm, enrolled = Variants.experimentPick(test, Tunables.Get(player, test.Key :: string) :: string)
	else
		arm, enrolled = Variants.pick(test, testName, player.UserId)
	end
	if states[player] ~= s then
		return arm -- the player left while Tunables yielded
	end
	s.arms[testName] = arm
	player:SetAttribute(Config.AttributePrefix .. testName, arm)
	if enrolled then
		s.enrolled[testName] = arm
		exposed:Fire(player, testName, arm)
	end
	return arm
end

function Variants.Is(player: Player, testName: string, arm: string): boolean
	return Variants.Get(player, testName) == arm
end

-- Enrolls the player in every running test that tags `channel` (AnalyticsService: "Onboarding" before step 1).
function Variants.EnrollChannel(player: Player, channel: string)
	for testName, test in Config.Tests do
		if test.Status == "running" and table.find(test.Tags, channel) ~= nil then
			Variants.Get(player, testName)
		end
	end
end

-- customFields for an analytics event on `channel` (never enrolls). extra = the game's own CustomField01/02.
function Variants.Fields(player: Player, channel: string, extra: Fields?): Fields?
	local s = states[player]
	return Variants.fieldsFor(if s then s.enrolled else {}, Config.Tests, channel, Config.Field, extra)
end

-- Studio only: everyone in this play session gets `arm` (nil clears). Never counts as enrolled, never tagged.
function Variants.Override(testName: string, arm: string?)
	if not RunService:IsStudio() then
		warn("[Variants] Override is Studio-only; ignored on a live server")
		return
	end
	local test = testFor(testName)
	if arm == nil then
		overrides[testName] = nil
	else
		local found = false
		for _, a in test.Arms do
			found = found or a.Name == arm
		end
		if not found then
			error(`Variants: "{arm}" is not an arm of {testName}`, 2)
		end
		overrides[testName] = arm
	end
	for _, s in states do
		s.arms[testName] = nil
		s.enrolled[testName] = nil
	end
end

function Variants.OnExposed(fn: (player: Player, testName: string, arm: string) -> ()): Signal.Connection
	return exposed:Connect(fn)
end

-- Client: the arm the server set for this player, or nil before the server reached the test.
function Variants.ClientGet(testName: string): string?
	testFor(testName)
	local player = Players.LocalPlayer
	local raw = if player then player:GetAttribute(Config.AttributePrefix .. testName) else nil
	return if type(raw) == "string" then raw else nil
end

-- Boot check (Main.server can call it; the spec checks the shipped Config).
function Variants.Problems(): { string }
	return Variants.validate(Config.Tests, TunablesConfig.Defs)
end

return Variants
