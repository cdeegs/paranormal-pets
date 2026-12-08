--!strict
-- AnalyticsService: the game's one wrapper around Roblox's AnalyticsService (Tech - Analytics Events and Funnels).
--   * every Roblox call is pcall'd and paced under this server's share of 120 + 20 x CCU requests/minute
--   * onboarding funnel (Config/Analytics.Funnel): each step once per ACCOUNT (saved in the profile), step 1 on load,
--     client-visible steps through the ReportStep remote (allow-listed, Bible 21), session-time step on a tick
--   * economy events are summed per player/flow/type/sku and flushed every EconomyFlushSeconds (and on leave)
--   * Studio prints instead of sending (Roblox records nothing from Studio)
--   * A/B tests (Shared/Variants): every event carries the player's "<Test>:<Arm>" tag in Config/Variants.Field when a
--     running test claims that channel ("Onboarding", a recurring funnel name, "Economy", a custom event name), and
--     each first exposure logs one VariantExposure custom event with the tag. Players whose onboarding funnel is not
--     finished are enrolled in the "Onboarding" tests on join, before step 1 (funnel filters read the first step).
-- Logging the payoff step sets the Player attribute PayoffSeen = true (client PopupGate: no popups before it).
-- Compact version of race-ducks AnalyticsService; the pure rules are Shared/AnalyticsRules (spec'd).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local RobloxAnalytics = game:GetService("AnalyticsService")

local AnalyticsConfig = require(ReplicatedStorage.Shared.Config.Analytics)
local AnalyticsRules = require(ReplicatedStorage.Shared.AnalyticsRules)
local Variants = require(ReplicatedStorage.Shared.Variants)
local VariantsConfig = require(ReplicatedStorage.Shared.Config.Variants)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local DataService = require(script.Parent.DataService)
local FlagService = require(script.Parent.FlagService)

type Job = { label: string, run: () -> () }
type Fields = Variants.Fields
type EconomySum = {
	fields: Fields?, -- variant tag at the first event of this sum (set before the player can leave)
	flow: "Source" | "Sink",
	currency: string,
	amount: number,
	balance: number,
	txType: string,
	sku: string?,
}

local IS_STUDIO = RunService:IsStudio()

local AnalyticsService = {}

local queue: { Job } = {}
local sentThisMinute = 0
local minuteStart = os.clock()
local economy: { [Player]: { [string]: EconomySum } } = {}
local joinedAt: { [Player]: number } = {}

local function push(label: string, run: () -> ())
	if not FlagService.On("Analytics") then
		return
	end
	if IS_STUDIO then
		if AnalyticsConfig.PrintInStudio then
			print("[Analytics]", label)
		end
		return
	end
	table.insert(queue, { label = label, run = run })
	while #queue > AnalyticsConfig.MaxQueued do
		table.remove(queue, 1)
	end
end

-- Onboarding funnel step (1-based, Config/Analytics.Funnel). Logged at most once per account, server-side only.
function AnalyticsService.Funnel(player: Player, step: number, name: string)
	local data = DataService.Get(player)
	if data == nil then
		return
	end
	local funnel = AnalyticsConfig.Funnel
	if not AnalyticsRules.shouldLogStep(data.FunnelSteps, data.FunnelVersion, AnalyticsConfig.FunnelVersion, step, #funnel) then
		return
	end
	if IS_STUDIO and name ~= funnel[step] then
		warn(`[Analytics] funnel step {step} is "{funnel[step]}" in Config/Analytics, logged as "{name}"`)
	end
	table.insert(data.FunnelSteps, step)
	data.FunnelVersion = AnalyticsConfig.FunnelVersion
	if step == AnalyticsConfig.PayoffStep then
		player:SetAttribute("PayoffSeen", true)
	end
	local fields = Variants.Fields(player, "Onboarding")
	push(`onboarding {step} {name} ({player.UserId}){if fields then " " .. fields[VariantsConfig.Field] else ""}`, function()
		RobloxAnalytics:LogOnboardingFunnelStepEvent(player, step, name, fields)
	end)
end

-- Recurring funnel (each shop visit, each round). sessionId = one GUID per attempt. fields = the game's own
-- CustomField01/02 (CustomField03 is the variant tag, added here when a running test claims this funnel's name).
function AnalyticsService.RecurringFunnel(player: Player, funnel: string, sessionId: string, step: number, name: string, fields: Fields?)
	local all = Variants.Fields(player, funnel, fields)
	push(`funnel {funnel} {step} {name}`, function()
		RobloxAnalytics:LogFunnelStepEvent(player, funnel, sessionId, step, name, all)
	end)
end

-- Economy source/sink. Called by EconomyService only (the one money path). amount is positive.
function AnalyticsService.Economy(player: Player, flow: "Source" | "Sink", currency: string, amount: number, balance: number, txType: string, sku: string?)
	if amount <= 0 or amount ~= amount then
		return
	end
	local perPlayer = economy[player] or {}
	economy[player] = perPlayer
	local key = AnalyticsRules.economyKey(flow, currency, txType, sku)
	local sum = perPlayer[key]
	if sum == nil then
		perPlayer[key] = {
			fields = Variants.Fields(player, "Economy"),
			flow = flow,
			currency = currency,
			amount = amount,
			balance = balance,
			txType = txType,
			sku = sku,
		}
	else
		sum.amount += amount
		sum.balance = balance
	end
end

-- Up to 100 event names per experience: one name with a value (and custom fields), not many names.
function AnalyticsService.Custom(player: Player, name: string, value: number?, fields: Fields?)
	local all = Variants.Fields(player, name, fields)
	push(`custom {name} {value or ""}`, function()
		RobloxAnalytics:LogCustomEvent(player, name, value, all)
	end)
end

local function flushEconomy(player: Player)
	local sums = economy[player]
	economy[player] = nil
	if sums == nil then
		return
	end
	for _, s in sums do
		local flowType = if s.flow == "Source" then Enum.AnalyticsEconomyFlowType.Source else Enum.AnalyticsEconomyFlowType.Sink
		push(`economy {s.currency} {if s.flow == "Source" then "+" else "-"}{s.amount} {s.txType} {s.sku or ""}`, function()
			RobloxAnalytics:LogEconomyEvent(player, flowType, s.currency, s.amount, s.balance, s.txType, s.sku, s.fields)
		end)
	end
end

local function drain()
	if os.clock() - minuteStart >= 60 then
		minuteStart = os.clock()
		sentThisMinute = 0
	end
	local allowed = AnalyticsRules.budget(#Players:GetPlayers(), AnalyticsConfig)
	while #queue > 0 and sentThisMinute < allowed do
		local job = table.remove(queue, 1) :: Job
		sentThisMinute += 1
		local ok, err = pcall(function(): any
			job.run()
			return nil
		end)
		if not ok then
			warn(`[Analytics] {job.label} failed: {err}`)
		end
	end
end

function AnalyticsService.Init(_self: any)
	Net.Server.on("ReportStep", Remotes.ReportStep, function(player: Player, step: number)
		local data = DataService.Get(player)
		if data and AnalyticsRules.clientMayReport(data.FunnelSteps, step, AnalyticsConfig.ClientSteps) then
			AnalyticsService.Funnel(player, step, AnalyticsConfig.Funnel[step])
		end
	end)
end

function AnalyticsService.Start(_self: any)
	DataService.OnLoaded(function(player: Player, data: DataService.Data)
		joinedAt[player] = os.clock()
		if table.find(data.FunnelSteps, AnalyticsConfig.PayoffStep) then
			player:SetAttribute("PayoffSeen", true)
		end
		-- Tutorial tests are reached at join: enroll before step 1 while onboarding is unfinished (the hash gives a
		-- returning mid-tutorial player the same arm). "experiment" tests yield here, so step 1 waits in its own thread.
		task.spawn(function()
			if #data.FunnelSteps < #AnalyticsConfig.Funnel then
				Variants.EnrollChannel(player, "Onboarding")
			end
			AnalyticsService.Funnel(player, 1, AnalyticsConfig.Funnel[1])
		end)
	end)
	Variants.OnExposed(function(player: Player, test: string, arm: string)
		local tag = Variants.tag(test, arm)
		local fields: Fields = { [VariantsConfig.Field] = tag }
		push(`exposure {tag}`, function()
			RobloxAnalytics:LogCustomEvent(player, VariantsConfig.ExposureEvent, 1, fields)
		end)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		flushEconomy(player)
		joinedAt[player] = nil
	end)
	-- One loop for every player (Bible 55): budget drain each second, session step + play time every 10 s,
	-- economy flush every EconomyFlushSeconds.
	task.spawn(function()
		local lastFlush, lastTick = os.clock(), os.clock()
		while true do
			task.wait(1)
			local now = os.clock()
			if now - lastTick >= 10 then
				local elapsed = now - lastTick
				lastTick = now
				for player, started in joinedAt do
					local data = DataService.Get(player)
					if data then
						data.Stats.PlaySeconds += elapsed
						if now - started >= AnalyticsConfig.SessionSeconds then
							local step = AnalyticsConfig.SessionStep
							AnalyticsService.Funnel(player, step, AnalyticsConfig.Funnel[step])
						end
					end
				end
			end
			if now - lastFlush >= AnalyticsConfig.EconomyFlushSeconds then
				lastFlush = now
				for _, player in Players:GetPlayers() do
					flushEconomy(player)
				end
			end
			drain()
		end
	end)
end

return AnalyticsService
