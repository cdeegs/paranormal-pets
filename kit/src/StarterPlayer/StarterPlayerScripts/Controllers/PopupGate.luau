--!strict
-- PopupGate: the manners for every UNPROMPTED popup (offline earnings card, daily reward, offers, tips).
--   PopupGate.request(source, show) -> boolean   true = shown now, or queued for the join pick
-- Rules (Shared/UI/PopupRules, Decision Register D8, Game Bible 19 + 32):
--   * new players: nothing until the first core payoff (Player attribute PayoffSeen, set by the server when the
--     Config/Analytics.PayoffStep is logged, or PopupGate.markPayoff() for client-side payoffs)
--   * returning players (attribute Returning): one docked card per join; requests in the first CollectSeconds are
--     collected and the best one shows (OfflineEarnings first, else DailyReward)
--   * at most Config/UI.Popups.MaxPerJoin per join; never while a panel is open or right after one closed
-- `show` must present a DOCKED card (never centered, never full-screen). Panels the player opens are not popups.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UIConfig = require(ReplicatedStorage.Shared.Config.UI)
local PopupRules = require(ReplicatedStorage.Shared.UI.PopupRules)
local Screens = require(script.Parent.Screens)

local RULES: PopupRules.Rules = UIConfig.Popups

local PopupGate = {}

local state = PopupRules.new()
local collecting = true
local waiting: { { source: string, show: () -> () } } = {}

local function tryShow(source: string, show: () -> ()): boolean
	state.panelOpen = Screens.current() ~= nil
	local ok, why = PopupRules.canShow(state, os.clock(), RULES)
	if not ok then
		print(`[PopupGate] {source} held: {why}`)
		return false
	end
	PopupRules.noteShown(state)
	task.spawn(show)
	return true
end

function PopupGate.request(source: string, show: () -> ()): boolean
	if collecting then
		table.insert(waiting, { source = source, show = show })
		return true
	end
	return tryShow(source, show)
end

-- The first core payoff happened on the client side (the server path sets PayoffSeen itself).
function PopupGate.markPayoff()
	state.payoffSeen = true
end

-- A big moment (reveal, hatch, cutscene) is running for `seconds`: no popups until it ends.
function PopupGate.setBusy(seconds: number)
	state.busyUntil = math.max(state.busyUntil, os.clock() + seconds)
end

function PopupGate.Init(_self: any)
	local player = Players.LocalPlayer
	local function readAttributes()
		local payoff: unknown = player:GetAttribute("PayoffSeen")
		local returning: unknown = player:GetAttribute("Returning")
		state.payoffSeen = state.payoffSeen or payoff == true
		state.returning = returning == true
	end
	readAttributes()
	player:GetAttributeChangedSignal("PayoffSeen"):Connect(readAttributes)
	player:GetAttributeChangedSignal("Returning"):Connect(readAttributes)
	Screens.OnClosed(function()
		PopupRules.noteClosed(state, os.clock())
	end)
end

function PopupGate.Start(_self: any)
	task.delay(UIConfig.Popups.CollectSeconds, function()
		collecting = false
		local sources: { string } = {}
		for _, entry in waiting do
			table.insert(sources, entry.source)
		end
		local best = PopupRules.pick(sources, RULES)
		for _, entry in waiting do
			if entry.source == best then
				tryShow(entry.source, entry.show)
				break
			end
		end
		table.clear(waiting)
	end)
end

return PopupGate
