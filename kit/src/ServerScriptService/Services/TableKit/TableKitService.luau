--!strict
-- TableKitService: the Roblox shell around Shared/TableKit/MatchCore (kit/TableKit.md). It owns no game rules: it
-- finds the AUTHORED tables (tag TableKitTable, seats tag TableKitSeat + SeatIndex, built by
-- kit/builders/tablekit/40-41), seats players (Seat.Occupant, the Sit prompt, Quick Match, the Quick Match pad),
-- feeds MatchCore the server clock (workspace:GetServerTimeNow) and submissions, and publishes what MatchCore says:
--   * public state  -> attributes on each table's authored `State` Configuration (D23); never a hidden pick
--   * the reveal    -> TableReveal to everyone (picks are public from the reveal on) + that reveal's share of the
--                      match's Cash to each seated human (D57: the first reward lands <= 30 s after sitting)
--   * results       -> the rest of the match's Cash through EconomyService (spent on cosmetics, idle items or match advantages, D21) + TableResults
-- One Heartbeat loop at Config.TickHz drives every table (Bible 55). Bots are authored stand-ins cloned into their
-- seat and labelled BOT (D18). Leaving mid-match = forfeit; a bot finishes the match. Boot ORDER: "TableKit/TableKitService".
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Net = require(game:GetService("ReplicatedStorage").Shared.Net.Net)
local Types = require(game:GetService("ReplicatedStorage").Shared.TableKit.Types)
local MatchCore = require(game:GetService("ReplicatedStorage").Shared.TableKit.MatchCore)
local Config = require(game:GetService("ReplicatedStorage").Shared.TableKit.Config)
local TableRemotes = require(game:GetService("ReplicatedStorage").Shared.TableKit.Remotes)
local ModeRegistry = require(script.Parent.ModeRegistry)
local EconomyService = require(script.Parent.Parent.EconomyService)
local AnalyticsService = require(script.Parent.Parent.AnalyticsService)
local DataService = require(script.Parent.Parent.DataService)
local AnalyticsConfig = require(game:GetService("ReplicatedStorage").Shared.Config.Analytics)

type TableCore = MatchCore.TableCore
type Event = Types.Event

type Rec = {
	id: string,
	model: Model,
	state: Configuration,
	core: TableCore,
	seats: { Seat },
	prompts: { ProximityPrompt },
	bots: { [number]: Model },
	info: { [string]: any }, -- sent with TableSeated: playlist, mode specs and rules, seat count, king
}

local TableKitService = {}

local tables: { Rec } = {}
local byCore: { [TableCore]: Rec } = {}
local seatedAt: { [Player]: Rec } = {}
local leaving: { [Player]: boolean } = {} -- we are unseating them ourselves: ignore the Occupant change
local queue: { { player: Player, since: number, warned: boolean } } = {}
local lastReact: { [Player]: number } = {}
local padDebounce: { [Player]: number } = {}
local playedThisSession: { [Player]: boolean } = {}
local botTemplate: Model? = nil
local installed = true -- false in a place with no TableKit content (a non-table game): the service stays idle

local function now(): number
	return workspace:GetServerTimeNow()
end

local function humanoidOf(player: Player): Humanoid?
	local character = player.Character
	return if character then character:FindFirstChildOfClass("Humanoid") :: Humanoid? else nil
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	return if character then character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
end

local function ejectFrom(seat: Seat)
	local weld = seat:FindFirstChild("SeatWeld")
	if weld then
		weld:Destroy()
	end
end

-- D17: a brand-new player's first match seats a bot instantly. "New" = the saved Stats.TableMatchesPlayed (mirrored
-- into the player attribute TableMatchesPlayed on load, so it survives rejoins) is 0 and no match finished this session.
local function isNewPlayer(player: Player): boolean
	if not Config.InstantBotForNewPlayers or playedThisSession[player] then
		return false
	end
	local played = player:GetAttribute("TableMatchesPlayed")
	return type(played) ~= "number" or played <= 0
end

-- Onboarding funnel steps (AnalyticsService keeps them once per account); logged once per session here. The name is
-- the kit funnel's own name for that step (Config/Analytics.Funnel), so the two configs can never disagree.
local funnelled: { [Player]: { [number]: boolean } } = {}
local function funnel(player: Player, step: number)
	local seen = funnelled[player] or {}
	funnelled[player] = seen
	if not seen[step] then
		seen[step] = true
		AnalyticsService.Funnel(player, step, AnalyticsConfig.Funnel[step] or `Step {step}`)
	end
end

-- Saved stat -> player attribute (isNewPlayer reads the attribute; the client may too).
local function mirrorMatchesPlayed(player: Player, data: DataService.Data)
	player:SetAttribute("TableMatchesPlayed", data.Stats.TableMatchesPlayed)
end

---------------------------------------------------------------- publishing (MatchCore events -> attributes / remotes)

local function setBot(rec: Rec, index: number, on: boolean)
	local existing = rec.bots[index]
	if on and existing == nil and botTemplate then
		local bot = (botTemplate :: Model):Clone() :: Model
		bot:PivotTo(rec.seats[index].CFrame * CFrame.new(0, 2, 0))
		bot.Parent = rec.model
		rec.bots[index] = bot
	elseif not on and existing then
		existing:Destroy()
		rec.bots[index] = nil
	end
end

local function publishSeat(rec: Rec, index: number)
	local core = rec.core
	local s = core.seats[index]
	rec.state:SetAttribute(`Seat{index}`, MatchCore.seatValue(core, index))
	rec.state:SetAttribute(`SeatName{index}`, s.name)
	rec.state:SetAttribute(`Ready{index}`, s.ready and s.userId ~= nil)
	rec.prompts[index].Enabled = MatchCore.canSit(core, index)
	setBot(rec, index, s.bot)
end

local function publishPhase(rec: Rec)
	local m = rec.core.machine
	local state = rec.state
	state:SetAttribute("Phase", m.phase)
	state:SetAttribute("EndsAt", m.endsAt)
	state:SetAttribute("Round", m.round)
	state:SetAttribute("Rounds", m.rounds)
	state:SetAttribute("RoundId", m.roundId)
	state:SetAttribute("MatchId", m.matchId)
	local mode = if m.round > 0 then MatchCore.currentMode(rec.core) else rec.core.format.playlist[1]
	state:SetAttribute("RoundMode", if m.round > 0 then mode.id else "")
	state:SetAttribute("RoundModeName", mode.displayName) -- the sign's mode line (rotations change it per round)
	for i = 1, #rec.seats do
		rec.prompts[i].Enabled = MatchCore.canSit(rec.core, i)
	end
end

local function publishPoints(rec: Rec)
	for i = 1, #rec.seats do
		rec.state:SetAttribute(`Points{i}`, MatchCore.points(rec.core, i))
		rec.state:SetAttribute(`Wins{i}`, MatchCore.roundWins(rec.core, i))
	end
end

local function playerOf(userId: number?): Player?
	if userId == nil then
		return nil
	end
	local player = Players:GetPlayerByUserId(userId)
	return if player and player.Parent == Players then player else nil
end

local function payResults(rec: Rec, e: Event)
	local lines: { Types.PayoutLine } = e.lines or {}
	local standings: { Types.Standing } = e.standings or {}
	local modeId = MatchCore.currentMode(rec.core).id
	for _, line in lines do
		local player = playerOf(line.userId)
		if player and seatedAt[player] == rec then
			-- Persistent Cash buys cosmetics and idle-collection items only (D21); it is never staked.
			local added = if line.cash > 0 then EconomyService.AddMoney(player, line.cash, `TableKit:{modeId}`) else 0
			Net.Server.fire(player, "TableResults", rec.id, e.matchId or 0, {
				place = line.place,
				matchPoints = line.matchPoints,
				roundWins = line.roundWins,
				cash = added,
				items = line.items,
				standings = standings,
				winRule = rec.core.format.winRule,
			})
			if not playedThisSession[player] then
				funnel(player, Config.Funnel.MatchDone)
			end
			playedThisSession[player] = true
			local data = DataService.Get(player)
			if data then
				data.Stats.TableMatchesPlayed += 1 -- saved: "new player" (instant bot) survives rejoins
				mirrorMatchesPlayed(player, data)
				DataService.Replicate(player, "Stats")
			end
		end
	end
end

local standUp: (player: Player, reason: string) -> ()

local function publish(rec: Rec, events: { Event })
	for _, e in events do
		local kind = e.kind
		if kind == "phase" then
			publishPhase(rec)
		elseif kind == "seat" then
			publishSeat(rec, e.seat :: number)
		elseif kind == "prompt" then
			local prompt = e.prompt :: Types.RoundPrompt
			rec.state:SetAttribute("Prompt", prompt.text)
			rec.state:SetAttribute("PromptDetail", prompt.detail)
			rec.state:SetAttribute("Pot", prompt.pot)
			for i = 1, #rec.seats do
				rec.state:SetAttribute(`Acted{i}`, false)
			end
		elseif kind == "acted" then
			rec.state:SetAttribute(`Acted{e.seat :: number}`, true) -- that seat locked in; the pick stays server-only
		elseif kind == "ready" then
			rec.state:SetAttribute(`Ready{e.seat :: number}`, true)
		elseif kind == "points" then
			publishPoints(rec)
		elseif kind == "reveal" then
			local result = e.result :: Types.RoundResult
			local auto: { boolean } = {}
			for i, s in rec.core.seats do
				auto[i] = s.auto
			end
			-- D57: this reveal's share of the match's Cash (MatchCore capped it at the match floor). Same reason as
			-- RESULTS, so analytics and the spec's economy.reasons see one Gameplay source per mode.
			local cash: { number } = e.cash or {}
			local modeId = MatchCore.currentMode(rec.core).id
			for i, s in rec.core.seats do
				local player = playerOf(s.userId)
				local amount = cash[i] or 0
				if player and seatedAt[player] == rec and amount > 0 then
					EconomyService.AddMoney(player, amount, `TableKit:{modeId}`)
				end
			end
			Net.Server.fireAll("TableReveal", rec.id, e.roundId or 0, {
				round = result.round,
				mode = result.mode,
				labels = result.labels,
				awards = result.awards,
				winners = result.winners,
				headline = result.headline,
				detail = result.detail,
				clip = result.clip,
				auto = auto,
				cash = cash, -- per seat; the client flies coins from the seat's chip to the Cash counter
			})
			for _, s in rec.core.seats do
				local player = playerOf(s.userId)
				if player then
					funnel(player, Config.Funnel.FirstReveal)
				end
			end
		elseif kind == "results" then
			payResults(rec, e)
		elseif kind == "unseat" then
			local player = playerOf(e.userId)
			if player and seatedAt[player] == rec then
				seatedAt[player] = nil
				leaving[player] = true
				ejectFrom(rec.seats[e.seat :: number])
				leaving[player] = nil
				Net.Server.fire(player, "TableUnseated", rec.id, e.reason or "afk")
			end
		elseif kind == "private" then
			local player = playerOf(e.userId)
			local info = e.info
			if player and info then
				Net.Server.fire(player, "TablePrivate", rec.id, e.roundId or 0, info.text, info.value)
			end
		elseif kind == "king" then
			rec.state:SetAttribute("King", rec.core.king or 0)
			rec.state:SetAttribute("KingStreak", rec.core.kingStreak)
		elseif kind == "matchStart" then
			for _, s in rec.core.seats do
				local player = playerOf(s.userId)
				if player and playedThisSession[player] then
					funnel(player, Config.Funnel.PlayAgain)
				end
			end
		end
	end
end

local function step(rec: Rec)
	local ok, err = pcall(function()
		publish(rec, MatchCore.tick(rec.core, now()))
	end)
	if not ok then
		warn(`[TableKit] table {rec.id} tick failed: {err}`) -- one broken table never stops the others
	end
end

---------------------------------------------------------------- seating

local function removeFromQueue(player: Player)
	for i = #queue, 1, -1 do
		if queue[i].player == player then
			table.remove(queue, i)
		end
	end
end

-- Seat a player (Quick Match, prompt, or physically sitting). MatchCore decides; then the character is seated.
local function trySit(player: Player, rec: Rec, index: number): boolean
	if seatedAt[player] ~= nil then
		return false
	end
	local ok, _, events = MatchCore.sit(rec.core, index, player.UserId, player.DisplayName, isNewPlayer(player))
	if not ok then
		return false
	end
	seatedAt[player] = rec
	removeFromQueue(player)
	publish(rec, events)
	local seat = rec.seats[index]
	local humanoid = humanoidOf(player)
	local character = player.Character
	if humanoid and character and seat.Occupant ~= humanoid then
		character:PivotTo(seat.CFrame * CFrame.new(0, 3, 0))
		seat:Sit(humanoid)
	end
	Net.Server.fire(player, "TableSeated", rec.id, index, rec.info)
	Net.Server.fire(player, "TableQueue", "seated", 0)
	funnel(player, Config.Funnel.Sat)
	step(rec) -- instant bot for new players, or start the countdown now
	return true
end

standUp = function(player: Player, reason: string)
	local rec = seatedAt[player]
	if rec == nil then
		return
	end
	local index = MatchCore.seatOf(rec.core, player.UserId)
	seatedAt[player] = nil
	local forfeit, events = MatchCore.stand(rec.core, player.UserId, now())
	publish(rec, events)
	if index then
		local humanoid = humanoidOf(player)
		if humanoid and rec.seats[index].Occupant == humanoid then
			leaving[player] = true
			ejectFrom(rec.seats[index])
			leaving[player] = nil
		end
	end
	if player.Parent == Players then
		Net.Server.fire(player, "TableUnseated", rec.id, if forfeit then "forfeit" else reason)
	end
	step(rec)
end

local function quickMatch(player: Player)
	if seatedAt[player] ~= nil then
		return
	end
	local cores: { TableCore } = {}
	for _, rec in tables do
		table.insert(cores, rec.core)
	end
	local core, index = MatchCore.chooseSeat(cores)
	if core and index and trySit(player, byCore[core], index) then
		return
	end
	for _, entry in queue do
		if entry.player == player then
			return
		end
	end
	table.insert(queue, { player = player, since = now(), warned = false })
	Net.Server.fire(player, "TableQueue", "queued", 0)
end

local function processQueue(t: number)
	for i = #queue, 1, -1 do
		local entry = queue[i]
		local player = entry.player
		if player.Parent ~= Players or seatedAt[player] ~= nil then
			table.remove(queue, i)
		end
	end
	for _, entry in table.clone(queue) do
		local cores: { TableCore } = {}
		for _, rec in tables do
			table.insert(cores, rec.core)
		end
		local core, index = MatchCore.chooseSeat(cores)
		if core == nil or index == nil or not trySit(entry.player, byCore[core], index) then
			if not entry.warned and t - entry.since > Config.QuickMatchMaxSeconds then
				-- Every seat is mid-match: the lobby has fewer seats than D22 asks for. Keep trying every tick.
				entry.warned = true
				Net.Server.fire(entry.player, "TableQueue", "busy", t - entry.since)
				warn(`[TableKit] Quick Match could not seat {entry.player.Name} in {Config.QuickMatchMaxSeconds} s: add tables (D22)`)
			end
			break -- no seat for the first in line means none for the rest
		end
	end
end

local function onOccupant(rec: Rec, index: number)
	local seat = rec.seats[index]
	local s = rec.core.seats[index]
	local occupant = seat.Occupant
	if occupant == nil then
		local player = playerOf(s.userId)
		if player and not leaving[player] and seatedAt[player] == rec then
			standUp(player, "stood") -- jumped out, reset, or teleported: mid-match this is a forfeit
		end
		return
	end
	local player = Players:GetPlayerFromCharacter(occupant.Parent)
	if player and s.userId == player.UserId then
		return -- our own Sit() after a reservation
	end
	if player == nil or not trySit(player, rec, index) then
		ejectFrom(seat) -- a bot's seat, a running match, or seated elsewhere
	end
end

---------------------------------------------------------------- discovery

local function modeInfo(rec: Rec): { [string]: any }
	local modes: { [string]: any } = {}
	local playlist: { string } = {}
	for _, mode in rec.core.format.playlist do
		table.insert(playlist, mode.id)
		modes[mode.id] = { displayName = mode.displayName, input = mode.input, rules = mode.rules }
	end
	return {
		playlist = playlist,
		modes = modes,
		seatCount = #rec.seats,
		king = rec.core.format.king,
		rounds = rec.core.format.rounds,
		winRule = rec.core.format.winRule,
	}
end

function TableKitService:Init()
	local templates = ServerStorage:FindFirstChild("TableKit")
	if templates == nil and #CollectionService:GetTagged("TableKitTable") == 0 then
		-- No authored TableKit content at all: this place is not a table game. A half-built table place (templates
		-- without tables, or tables without templates) still fails loudly below (Bible 56c).
		installed = false
		print("[TableKit] no ServerStorage.TableKit and no TableKitTable models: not a table place, TableKitService idle")
		return
	end
	local template = templates and templates:FindFirstChild("Templates")
	botTemplate = template and template:FindFirstChild("BotStandIn") :: Model?
	assert(botTemplate ~= nil, "[TableKit] ServerStorage.TableKit.Templates.BotStandIn is missing (run builder 40_tables)")

	local found: { Model } = {}
	for _, inst in CollectionService:GetTagged("TableKitTable") do
		if inst:IsA("Model") and inst:IsDescendantOf(workspace) then
			table.insert(found, inst :: Model)
		end
	end
	table.sort(found, function(a: Model, b: Model): boolean
		return tostring(a:GetAttribute("TableId")) < tostring(b:GetAttribute("TableId"))
	end)
	assert(#found > 0, "[TableKit] no TableKitTable models in workspace (run builder 41_place_tables)")

	local random = Random.new()
	for _, model in found do
		local id = model:GetAttribute("TableId")
		assert(type(id) == "string", `[TableKit] {model:GetFullName()} needs a TableId attribute`)
		local state = model:FindFirstChild("State")
		assert(state and state:IsA("Configuration"), `[TableKit] {id} needs an authored State Configuration (D23)`)
		local seats: { Seat } = {}
		local prompts: { ProximityPrompt } = {}
		for _, d in model:GetDescendants() do
			local index = d:GetAttribute("SeatIndex")
			if d:IsA("Seat") and type(index) == "number" and CollectionService:HasTag(d, "TableKitSeat") then
				seats[index] = d :: Seat
				local prompt = d:FindFirstChild("SitPrompt")
				assert(prompt and prompt:IsA("ProximityPrompt"), `[TableKit] {id} Seat{index} needs a SitPrompt`)
				prompts[index] = prompt :: ProximityPrompt
			end
		end
		local count = 0
		for _ in seats do
			count += 1
		end
		assert(count >= 2 and count == #seats, `[TableKit] {id}: seats need SeatIndex 1..N (found {count})`)
		for i = 1, #seats do
			assert(model:FindFirstChild(`Cam{i}`), `[TableKit] {id} is missing its authored Cam{i} part`)
		end
		assert(model:FindFirstChild("CamReveal"), `[TableKit] {id} is missing its authored CamReveal part`)

		local playlist: { Types.Mode } = {}
		for _, name in string.split(tostring(model:GetAttribute("Playlist") or ""), ",") do
			local modeId = string.gsub(name, "%s", "")
			local mode = ModeRegistry[modeId]
			assert(mode ~= nil, `[TableKit] {id}: unknown mode "{modeId}" (add it to ModeRegistry)`)
			table.insert(playlist, mode)
		end
		local rounds = model:GetAttribute("Rounds")
		local winRule = model:GetAttribute("WinRule")
		local rematch = model:GetAttribute("Rematch")
		local format = MatchCore.format(playlist, Config, {
			rounds = if type(rounds) == "number" and rounds > 0 then rounds else nil,
			winRule = if type(winRule) == "string" and winRule ~= "" then winRule else nil,
			rematch = if type(rematch) == "string" and rematch ~= "" then rematch else nil,
			king = model:GetAttribute("King") == true,
		})
		local core = MatchCore.new(id, format, #seats, Config, random:NextInteger(1, 2147483646))
		local rec: Rec = {
			id = id,
			model = model,
			state = state :: Configuration,
			core = core,
			seats = seats,
			prompts = prompts,
			bots = {},
			info = {},
		}
		rec.info = modeInfo(rec)
		table.insert(tables, rec)
		byCore[core] = rec
	end
end

function TableKitService:Start()
	if not installed then
		return
	end
	DataService.OnLoaded(mirrorMatchesPlayed) -- also runs for players already loaded
	Net.Server.on("TableQuickMatch", TableRemotes.TableQuickMatch, function(player: Player)
		quickMatch(player)
	end)
	Net.Server.on("TableCancelQueue", TableRemotes.TableCancelQueue, function(player: Player)
		removeFromQueue(player)
		Net.Server.fire(player, "TableQueue", "cancelled", 0)
	end)
	Net.Server.on("TableLeave", TableRemotes.TableLeave, function(player: Player)
		standUp(player, "leave")
	end)
	local function submit(player: Player, roundId: number, input: Types.Input)
		local rec = seatedAt[player]
		if rec == nil then
			return
		end
		local ok, violation, reason, events = MatchCore.submit(rec.core, player.UserId, roundId, input)
		if violation then
			Net.Server.violation(player, `TableSubmit: {reason or "invalid"}`)
		end
		if ok then
			publish(rec, events)
			step(rec) -- everyone locked in: the reveal starts now, not at the next tick
		end
	end
	Net.Server.on("TableSubmitChoice", TableRemotes.TableSubmitChoice, function(player: Player, roundId: number, option: string)
		submit(player, roundId, option)
	end)
	Net.Server.on("TableSubmitNumber", TableRemotes.TableSubmitNumber, function(player: Player, roundId: number, value: number)
		submit(player, roundId, value)
	end)
	Net.Server.on("TablePlayAgain", TableRemotes.TablePlayAgain, function(player: Player)
		local rec = seatedAt[player]
		if rec then
			publish(rec, MatchCore.ready(rec.core, player.UserId))
			step(rec)
		end
	end)
	Net.Server.on("TableReact", TableRemotes.TableReact, function(player: Player, reactionId: string)
		local t = now()
		if t - (lastReact[player] or 0) < Config.Reactions.CooldownSeconds then
			return
		end
		local rec = seatedAt[player]
		local seat = 0
		if rec then
			seat = MatchCore.seatOf(rec.core, player.UserId) or 0
		else
			-- Spectators react to the nearest table within SpectateRadius (watch and react, never bet: D19).
			local root = rootOf(player)
			local best = Config.SpectateRadius
			if root then
				for _, r in tables do
					local d = (r.model:GetPivot().Position - root.Position).Magnitude
					if d <= best then
						best, rec = d, r
					end
				end
			end
		end
		if rec then
			lastReact[player] = t
			Net.Server.fireAll("TableReaction", rec.id, seat, player.UserId, reactionId)
		end
	end)

	for _, rec in tables do
		for index, seat in rec.seats do
			seat:GetPropertyChangedSignal("Occupant"):Connect(function()
				onOccupant(rec, index)
			end)
			rec.prompts[index].Triggered:Connect(function(player: Player)
				-- Prompts can be fired from anywhere by an exploiter: re-check the distance.
				local root = rootOf(player)
				if root and (root.Position - seat.Position).Magnitude <= Config.SitRange then
					trySit(player, rec, index)
				end
			end)
			publishSeat(rec, index)
		end
		publishPhase(rec)
		publishPoints(rec)
	end

	for _, pad in CollectionService:GetTagged("TableKitQuickMatch") do
		local touch = if pad:IsDescendantOf(workspace) then pad:FindFirstChild("Touch", true) else nil
		if touch and touch:IsA("BasePart") then
			(touch :: BasePart).Touched:Connect(function(hit: BasePart)
				local player = Players:GetPlayerFromCharacter(hit.Parent)
				if player and seatedAt[player] == nil and now() - (padDebounce[player] or 0) > 3 then
					padDebounce[player] = now()
					quickMatch(player)
				end
			end)
		end
	end

	local function track(player: Player)
		player.CharacterRemoving:Connect(function()
			standUp(player, "died")
		end)
	end
	Players.PlayerAdded:Connect(track)
	for _, player in Players:GetPlayers() do
		track(player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		removeFromQueue(player)
		standUp(player, "left") -- mid-match: forfeit, a labelled bot finishes for the other seat(s)
		lastReact[player] = nil
		padDebounce[player] = nil
		playedThisSession[player] = nil
		funnelled[player] = nil
	end)

	-- One loop for every table (Bible 55).
	local acc = 0
	local interval = 1 / Config.TickHz
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < interval then
			return
		end
		acc = 0
		for _, rec in tables do
			step(rec)
		end
		processQueue(now())
	end)
end

-- Read-only helpers for other services (e.g. a Spectate or Chair service).
function TableKitService.TableOf(player: Player): string?
	local rec = seatedAt[player]
	return if rec then rec.id else nil
end

return TableKitService
