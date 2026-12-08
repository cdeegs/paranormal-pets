--!strict
-- Shared/UI/PopupRules: when an UNPROMPTED popup (offline earnings, daily reward, offer, tip card) may show. Pure; the
-- PopupGate controller gathers the facts. Decision Register D8 + Game Bible 19/32:
--   * new players: none until after the first core payoff
--   * returning players: one docked card per join (never centered), offline earnings first, else daily reward
--   * at most Rules.MaxPerJoin per join, never while a panel is open, never right after one closed, never mid big moment
-- Spec: tests/PopupRules.spec.
export type State = {
	shown: number, -- auto popups shown this join
	payoffSeen: boolean, -- first core payoff happened (this join or an earlier one)
	returning: boolean, -- not the account's first join
	lastClosedAt: number, -- os.clock when a panel last closed (-math.huge before)
	panelOpen: boolean,
	busyUntil: number, -- os.clock until which a big moment is running (hatch, reveal, tutorial)
}

export type Rules = {
	MaxPerJoin: number,
	AfterScreenSeconds: number,
	Priority: { string }, -- sources in order of preference when several ask at once (D8: OfflineEarnings, DailyReward)
}

local PopupRules = {}

function PopupRules.new(): State
	return { shown = 0, payoffSeen = false, returning = false, lastClosedAt = -math.huge, panelOpen = false, busyUntil = -math.huge }
end

-- (allowed, reason when not)
function PopupRules.canShow(state: State, now: number, rules: Rules): (boolean, string?)
	if not state.payoffSeen and not state.returning then
		return false, "new player before first payoff"
	end
	if state.shown >= rules.MaxPerJoin then
		return false, "already showed one this join"
	end
	if state.panelOpen then
		return false, "a panel is open"
	end
	if now - state.lastClosedAt < rules.AfterScreenSeconds then
		return false, "a panel just closed"
	end
	if now < state.busyUntil then
		return false, "busy"
	end
	return true, nil
end

-- Which of the waiting sources goes first: listed priority order, then the order they asked in.
function PopupRules.pick(waiting: { string }, rules: Rules): string?
	local best: string? = nil
	local bestRank = math.huge
	for _, source in waiting do
		local rank = table.find(rules.Priority, source) or (#rules.Priority + 1)
		if rank < bestRank then
			best, bestRank = source, rank
		end
	end
	return best
end

function PopupRules.noteShown(state: State)
	state.shown += 1
end

function PopupRules.noteClosed(state: State, now: number)
	state.lastClosedAt = math.max(state.lastClosedAt, now)
end

return PopupRules
