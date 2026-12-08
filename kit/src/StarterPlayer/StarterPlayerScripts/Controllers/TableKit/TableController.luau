--!strict
-- TableController (client): everything a player sees at a TableKit table. It only binds AUTHORED UI and world
-- (builders 40-42 + ui/20) and Clone()s authored templates; it never creates UI (Studio Build Rules).
--   * Seated: movement + jump + touch controls off, camera on the seat's authored Cam<i> part, TableHUD on, HUD off,
--     decision buttons cloned from UITemplates.TableKit.Decision_<variant> per the round's mode, BidPad for number
--     modes, LEAVE needs a 1 s hold (mouse, touch, or gamepad B), icon reactions.
--   * The 4 s reveal (unskippable, D17): lock thunk + drumroll -> camera to CamReveal -> cards flip one by one ->
--     stinger + headline -> +N popups -> back to the seat camera. Everyone with the table streamed in sees the cards
--     flip and the sign's headline; seated players and watchers also get the camera move and the banner.
--   * Standing: the TableLobby Quick Match button (pulses until your first seat), queue card, Watch prompt spectating.
--   * Every streamed-in table's sign, seat plates and cards are written from its State attributes (no polling remotes).
-- Boot ORDER (client): "TableKit/TableController". Respects player attribute ReducedMotion (no FOV punch / grade).
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Net = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net"):WaitForChild("Net"))
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("TableKit"):WaitForChild("Config"))
local FlyToCounter = require(script.Parent.Parent.FlyToCounter)

local player = Players.LocalPlayer

type Seated = { id: string, seat: number, model: Model, state: Instance, info: any }

local TableController = {}

local seated: Seated? = nil
local watching: Model? = nil
local gui: { [string]: any } = {} -- authored screens and pieces, cached in Start
local templates: any = nil -- ReplicatedStorage.UITemplates.TableKit
local pickedRound = 0
local builtMode = ""
local bidValue = 0
local holdTween: Tween? = nil
local revealToken = 0
local lastHeadline: { [Model]: string } = {}
local seenModeCard: { [string]: boolean } = {}
local privateBoard: Instance? = nil
local everSeated = false
local lastReactSent = 0
local pulseTween: Tween? = nil

local IN_MATCH = { PROMPT = true, ACT = true, REVEAL = true, SCORE = true }
local ORDINAL = { "1st", "2nd", "3rd", "4th", "5th", "6th", "7th", "8th" }

---------------------------------------------------------------- helpers

local function tableById(id: string): Model?
	for _, inst in CollectionService:GetTagged("TableKitTable") do
		if inst:IsA("Model") and inst:GetAttribute("TableId") == id then
			return inst :: Model
		end
	end
	return nil
end

local function attr(state: Instance, name: string, default: any): any
	local v = state:GetAttribute(name)
	if v == nil then
		return default
	end
	return v
end

-- Seconds left on a server EndsAt timestamp; 0 when there is no timer or the clock is not synced yet.
local function secondsLeft(state: Instance): number
	local endsAt = state:GetAttribute("EndsAt")
	local serverNow = workspace:GetServerTimeNow()
	if type(endsAt) ~= "number" or endsAt <= 0 or serverNow <= 0 then
		return 0
	end
	return math.max(0, endsAt - serverNow)
end

local function play(name: string)
	local folder = ReplicatedStorage:FindFirstChild("TableKit")
	local sounds = folder and folder:FindFirstChild("Sounds")
	local sound = sounds and sounds:FindFirstChild(name)
	if sound and sound:IsA("Sound") and (sound :: Sound).SoundId ~= "" then
		SoundService:PlayLocalSound(sound :: Sound)
	end
end

local function reducedMotion(): boolean
	return player:GetAttribute("ReducedMotion") == true
end

local function tween(inst: Instance, seconds: number, props: { [string]: any }, style: any?, dir: any?): Tween
	local t = TweenService:Create(inst, TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	t:Play()
	return t
end

local function currentModel(): Model?
	local s = seated
	if s then
		return s.model
	end
	return watching
end

---------------------------------------------------------------- camera and controls

local function setCamera(part: Instance?, fov: number, seconds: number)
	local camera = workspace.CurrentCamera
	if camera == nil or part == nil or not part:IsA("BasePart") then
		return
	end
	camera.CameraType = Enum.CameraType.Scriptable
	tween(camera, seconds, { CFrame = (part :: BasePart).CFrame, FieldOfView = fov })
end

local function restoreCamera()
	local camera = workspace.CurrentCamera
	if camera == nil then
		return
	end
	camera.CameraType = Enum.CameraType.Custom
	camera.FieldOfView = 70
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		camera.CameraSubject = humanoid
	end
end

local function setControls(enabled: boolean)
	local scripts = player:FindFirstChild("PlayerScripts")
	local module = scripts and scripts:FindFirstChild("PlayerModule")
	if module then
		local ok, controls = pcall(function(): any
			return ((require :: any)(module)):GetControls()
		end)
		if ok and controls then
			if enabled then
				controls:Enable()
			else
				controls:Disable()
			end
		end
	end
	GuiService.TouchControlsEnabled = enabled -- frees the thumbstick and jump zones for the decision buttons
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") :: Humanoid? else nil
	if humanoid then
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, enabled) -- jump would leave the seat
	end
end

---------------------------------------------------------------- in-world table UI (signs, plates, cards)

local function card(model: Model, i: number): any
	local part = model:FindFirstChild(`Card{i}`)
	local sg = part and part:FindFirstChild("CardGui")
	return sg and sg:FindFirstChild("Card")
end

local function resetCards(model: Model, seats: number)
	for i = 1, seats do
		local c = card(model, i)
		if c then
			c.Size = UDim2.new(1, -8, 1, -8)
			c.BackgroundColor3 = Color3.fromHex("2A2C4A")
			c.Label.Text = "?"
		end
	end
end

local function flip(model: Model, i: number, text: string)
	local c = card(model, i)
	if c == nil then
		return
	end
	local closing = tween(c, 0.15, { Size = UDim2.new(0, 0, 1, -8) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	closing.Completed:Once(function()
		c.Label.Text = text
		local hexColor = c:GetAttribute("SeatColor")
		if type(hexColor) == "string" then
			c.BackgroundColor3 = Color3.fromHex(hexColor)
		end
		tween(c, 0.22, { Size = UDim2.new(1, -8, 1, -8) }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	end)
end

local function updateWorld(model: Model)
	local state = model:FindFirstChild("State")
	if state == nil then
		return
	end
	local phase = attr(state, "Phase", "WAITING")
	local seats = attr(state, "SeatCount", 2)
	local humans, filled = 0, 0
	for i = 1, seats do
		local v = attr(state, `Seat{i}`, 0)
		if v > 0 then
			humans += 1
		end
		if v ~= 0 then
			filled += 1
		end
		local plate = model:FindFirstChild(`Plate{i}`) :: any
		if plate then
			plate.Enabled = v ~= 0
			plate.PlayerName.Text = attr(state, `SeatName{i}`, "")
			plate.BotTag.Visible = v < 0
			plate.Points.Text = if IN_MATCH[phase] or phase == "RESULTS" then tostring(attr(state, `Points{i}`, 0)) else ""
			local status = ""
			if phase == "ACT" then
				status = if attr(state, `Acted{i}`, false) then "Locked in" else "Thinking"
			elseif phase == "RESULTS" and attr(state, `Ready{i}`, false) then
				status = "Rematch"
			elseif attr(state, "King", 0) ~= 0 and attr(state, "King", 0) == v then
				status = `King x{attr(state, "KingStreak", 1)}`
			end
			plate.Status.Text = status
		end
	end
	local sign = model:FindFirstChild("Sign") :: any
	if sign then
		local modeName = attr(state, "RoundModeName", "")
		if modeName ~= "" then
			sign.Mode.Text = modeName
		end
		local left = math.ceil(secondsLeft(state))
		local status, timer = "", ""
		if phase == "WAITING" then
			status = if humans == 0 then "Sit to play" else `{filled}/{seats}  Bot in`
			timer = if humans > 0 and left > 0 then `{left}s` else ""
		elseif phase == "COUNTDOWN" then
			status, timer = "Starting", `{left}`
		elseif phase == "REVEAL" then
			status = lastHeadline[model] or "Reveal"
		elseif phase == "RESULTS" then
			status, timer = "Match over", `{left}`
		else
			status = `Round {attr(state, "Round", 1)} of {attr(state, "Rounds", 1)}`
			timer = if phase == "ACT" then `{left}` else ""
		end
		sign.Status.Text = status
		sign.Timer.Text = timer
		local pot = attr(state, "Pot", 0)
		sign.Pot.Text = if IN_MATCH[phase] and pot > 0 then `Prize {pot}` else ""
	end
	if phase == "PROMPT" then
		resetCards(model, seats)
	end
end

---------------------------------------------------------------- the seated / watching HUD

local function setHudMode(mode: string) -- "seated" | "watch" | "off"
	local hud = gui.TableHUD
	hud.Enabled = mode ~= "off"
	hud.Decision.Visible = mode == "seated"
	hud.Leave.Visible = mode == "seated"
	local kitHud = gui.PlayerGui:FindFirstChild("HUD")
	if kitHud then
		kitHud.Enabled = mode == "off" -- one focus at a time while at a table
	end
	gui.TableLobby.Enabled = mode ~= "seated"
end

local function clearChildren(parent: Instance, keepClasses: { [string]: boolean })
	for _, child in parent:GetChildren() do
		if not keepClasses[child.ClassName] then
			child:Destroy()
		end
	end
end

local KEEP_LAYOUT = { UIListLayout = true, UIGridLayout = true, UIPadding = true }

local function buildStandings(model: Model)
	local standings = gui.TableHUD.Standings
	clearChildren(standings, { UIListLayout = true, UIScale = true })
	local state = model:FindFirstChild("State")
	local seats = if state then attr(state, "SeatCount", 2) else 2
	for i = 1, seats do
		local chip = templates.SeatChip:Clone()
		chip.Name = `Seat{i}`
		chip.LayoutOrder = i
		chip.Dot.BackgroundColor3 = Color3.fromHex(Config.SeatColors[i] or "FFFFFF")
		chip.Parent = standings
	end
end

local function modeSpec(modeId: string): any
	local s = seated
	local info = if s then s.info else nil
	return info and info.modes and info.modes[modeId]
end

local submitChoice: (optionId: string, button: any) -> ()

local function buildDecisions(modeId: string)
	if builtMode == modeId then
		return
	end
	builtMode = modeId
	local decision = gui.TableHUD.Decision
	clearChildren(decision.Choices, KEEP_LAYOUT)
	local spec = modeSpec(modeId)
	if spec == nil then
		return
	end
	local input = spec.input
	decision.Choices.Visible = input.kind == "choice"
	decision.BidPad.Visible = input.kind == "number"
	if input.kind == "choice" then
		for i, option in input.options do
			local template = templates:FindFirstChild(`Decision_{option.variant}`) or templates.Decision_Sky
			local b = template:Clone()
			b.Name = option.id
			b.LayoutOrder = i
			b.Label.Text = option.label
			b:SetAttribute("Option", option.id)
			b.Activated:Connect(function()
				submitChoice(option.id, b)
			end)
			b.Parent = decision.Choices
		end
	else
		bidValue = input.min or 0
	end
end

local function showModeCard(modeId: string)
	local spec = modeSpec(modeId)
	if spec == nil or seenModeCard[modeId] then
		return
	end
	seenModeCard[modeId] = true
	local cardFrame = gui.TableHUD.ModeCard.Card
	cardFrame.Title.Text = spec.displayName
	for i = 1, 3 do
		local line = spec.rules[i]
		cardFrame[`Rule{i}`].Visible = line ~= nil
		cardFrame[`Rule{i}`].Text = line or ""
	end
	cardFrame.Visible = true
	task.delay(4, function()
		cardFrame.Visible = false
	end)
end

local function bidBounds(): (number, number)
	local s = seated
	if s == nil then
		return 0, 0
	end
	local spec = modeSpec(attr(s.state, "RoundMode", ""))
	local input = spec and spec.input or {}
	local cap = math.min(input.max or 0, attr(s.state, `Points{s.seat}`, 0))
	return input.min or 0, cap
end

-- The BidPad caption: the mode's InputSpec.label ("Your bid", "Bid, or 0 to steal") + your match points.
local function bidCaption(hi: number): string
	local s = seated
	local spec = s and modeSpec(attr(s.state, "RoundMode", ""))
	local label = spec and spec.input and spec.input.label
	return `{if type(label) == "string" and label ~= "" then label else "Your bid"} (you have {hi})`
end

local function refreshHud()
	local model = currentModel()
	local state = model and model:FindFirstChild("State")
	if model == nil or state == nil then
		return
	end
	local hud = gui.TableHUD
	local phase = attr(state, "Phase", "WAITING")
	local round, rounds = attr(state, "Round", 0), attr(state, "Rounds", 1)
	hud.Top.Round.Label.Text = if IN_MATCH[phase] then `Round {round} of {rounds}`
		elseif phase == "COUNTDOWN" then "Starting"
		elseif phase == "RESULTS" then "Match over"
		else "Waiting for players"
	hud.Top.Timer.Label.Text = tostring(math.ceil(secondsLeft(state)))
	local king = attr(state, "King", 0)
	hud.Top.KingChip.Visible = king ~= 0
	hud.Top.KingChip.Label.Text = `King streak {attr(state, "KingStreak", 1)}`
	local card = hud.Prompt.Card
	hud.Prompt.Visible = IN_MATCH[phase] == true
	card.Text.Text = attr(state, "Prompt", "")
	card.Detail.Text = attr(state, "PromptDetail", "")
	local pot = attr(state, "Pot", 0)
	card.Pot.Visible = pot > 0
	card.Pot.Label.Text = `Prize {pot}`

	local seats = attr(state, "SeatCount", 2)
	for i = 1, seats do
		local chip = hud.Standings:FindFirstChild(`Seat{i}`)
		if chip then
			local v = attr(state, `Seat{i}`, 0)
			chip.Visible = v ~= 0
			chip.PlayerName.Text = attr(state, `SeatName{i}`, "")
			chip.BotTag.Visible = v < 0
			chip.Points.Text = tostring(attr(state, `Points{i}`, 0))
			chip.Crown.Visible = king ~= 0 and king == v
			chip.Status.Text = if phase == "ACT" then (if attr(state, `Acted{i}`, false) then "Locked in" else "Thinking")
				elseif phase == "RESULTS" and attr(state, `Ready{i}`, false) then "Rematch"
				else ""
		end
	end

	local s = seated
	if s then
		local roundId = attr(state, "RoundId", 0)
		local acted = attr(state, `Acted{s.seat}`, false) or pickedRound == roundId
		local decision = hud.Decision
		decision.Visible = phase == "ACT"
		decision.Locked.Visible = phase == "ACT" and acted
		decision.Choices.Visible = decision.BidPad.Visible == false
		if decision.BidPad.Visible then
			local lo, hi = bidBounds()
			bidValue = math.clamp(bidValue, lo, math.max(lo, hi))
			decision.BidPad.Keys.Value.Label.Text = tostring(bidValue)
			decision.BidPad.Caption.Text = bidCaption(hi)
		end
		-- Results: shown by TableResults, hidden as soon as the next match counts down.
		if phase ~= "RESULTS" then
			gui.Results.Enabled = false
		else
			local holder = gui.Results.Holder
			local countdown = holder.Panel.Body.Content.PlayAgain.Countdown
			countdown.Label.Text = tostring(math.ceil(secondsLeft(state)))
			local humans, ready = 0, 0
			for i = 1, seats do
				if attr(state, `Seat{i}`, 0) > 0 then
					humans += 1
					if attr(state, `Ready{i}`, false) then
						ready += 1
					end
				end
			end
			local votes = holder.Panel.Body.Content.Votes
			votes.Visible = humans > 1
			votes.Text = `{ready} / {humans} want a rematch`
		end
	end
end

local function onPhase(state: Instance)
	local s = seated
	if s == nil or state ~= s.state then
		return
	end
	local phase = attr(state, "Phase", "WAITING")
	if phase == "PROMPT" then
		local modeId = attr(state, "RoundMode", "")
		buildDecisions(modeId)
		showModeCard(modeId)
		for _, b in gui.TableHUD.Decision.Choices:GetChildren() do
			local picked = b:FindFirstChild("Picked")
			if picked then
				picked.Visible = false
			end
		end
		if privateBoard then
			privateBoard:Destroy()
			privateBoard = nil
		end
	end
end

submitChoice = function(optionId: string, button: any)
	local s = seated
	if s == nil or attr(s.state, "Phase", "") ~= "ACT" then
		return
	end
	local roundId = attr(s.state, "RoundId", 0)
	if pickedRound == roundId then
		return
	end
	pickedRound = roundId
	Net.Client.fire("TableSubmitChoice", roundId, optionId)
	button.Picked.Visible = true -- instant local feedback; the server's Acted flag follows
	refreshHud()
end

local function submitBid()
	local s = seated
	if s == nil or attr(s.state, "Phase", "") ~= "ACT" then
		return
	end
	local roundId = attr(s.state, "RoundId", 0)
	if pickedRound == roundId then
		return
	end
	pickedRound = roundId
	Net.Client.fire("TableSubmitNumber", roundId, bidValue)
	refreshHud()
end

---------------------------------------------------------------- seat / unseat / watch

local function stopWatching()
	if watching == nil then
		return
	end
	watching = nil
	gui.TableLobby.SpectateBar.Card.Visible = false
	setHudMode("off")
	restoreCamera()
end

local function startWatching(model: Model)
	if seated ~= nil then
		return
	end
	watching = model
	buildStandings(model)
	setHudMode("watch")
	setCamera(model:FindFirstChild("CamWide"), 70, 0.6)
	local bar = gui.TableLobby.SpectateBar.Card
	bar.Label.Text = `Watching table {string.sub(tostring(model:GetAttribute("TableId")), 2)}`
	bar.Visible = true
	refreshHud()
end

local function enterSeat(tableId: string, seat: number, info: any)
	local model = tableById(tableId)
	local state = model and model:FindFirstChild("State")
	if model == nil or state == nil then
		return
	end
	stopWatching()
	seated = { id = tableId, seat = seat, model = model, state = state, info = info }
	everSeated = true
	if pulseTween then
		pulseTween:Cancel()
		pulseTween = nil
		gui.TableLobby.QuickMatch.PulseHolder.Pulse.Scale = 1
	end
	gui.TableLobby.QueueCard.Card.Visible = false
	builtMode = ""
	pickedRound = 0
	setControls(false)
	setCamera(model:FindFirstChild(`Cam{seat}`), 70, 0.45)
	buildStandings(model)
	setHudMode("seated")
	local modeId = attr(state, "RoundMode", "")
	buildDecisions(if modeId ~= "" then modeId else info.playlist[1])
	showModeCard(if modeId ~= "" then modeId else info.playlist[1])
	refreshHud()
end

local REASONS: { [string]: string } = {
	forfeit = "You left the match: a bot took your seat",
	afk = "You were away, so a bot took your seat",
	king = "The King keeps the table. Try again!",
	["king-retire"] = "Five wins! The King retires",
	["no-rematch"] = "Table freed for the next players",
}

local function exitSeat(reason: string)
	if seated == nil then
		return
	end
	seated = nil
	builtMode = ""
	setControls(true)
	restoreCamera()
	gui.Results.Enabled = false
	setHudMode("off")
	if privateBoard then
		privateBoard:Destroy()
		privateBoard = nil
	end
	local note = REASONS[reason]
	if note then
		local qcard = gui.TableLobby.QueueCard.Card
		qcard.Label.Text = note
		qcard.Cancel.Visible = false
		qcard.Visible = true
		task.delay(3, function()
			if qcard.Label.Text == note then
				qcard.Visible = false
				qcard.Cancel.Visible = true
			end
		end)
	end
end

---------------------------------------------------------------- reveal

local function showBanner(headline: string, detail: string)
	local reveal = gui.TableHUD.Reveal
	reveal.Banner.Text = headline
	reveal.Detail.Text = detail
	reveal.Banner.Visible = true
	reveal.Detail.Visible = true
	local pop = reveal.Banner.Pop
	pop.Scale = 0.6
	tween(pop, 0.25, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
end

local function hideBanner()
	gui.TableHUD.Reveal.Banner.Visible = false
	gui.TableHUD.Reveal.Detail.Visible = false
end

local function popAward(seat: number, amount: number)
	local chip = gui.TableHUD.Standings:FindFirstChild(`Seat{seat}`)
	local uiTemplates = ReplicatedStorage:FindFirstChild("UITemplates")
	local template = uiTemplates and uiTemplates:FindFirstChild("PlusNPopup")
	if chip == nil or template == nil or amount <= 0 then
		return
	end
	local popup = template:Clone() :: any
	local layer = gui.TableHUD.Popups
	local at = chip.AbsolutePosition + Vector2.new(chip.AbsoluteSize.X - 40, 0) - layer.AbsolutePosition
	popup.Text = `+{amount}`
	popup.Position = UDim2.fromOffset(at.X, at.Y)
	popup.Parent = layer
	popup.Pop.Scale = 0.6
	tween(popup.Pop, 0.2, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	tween(popup, 0.6, { Position = UDim2.fromOffset(at.X, at.Y - 30), TextTransparency = 1 })
	task.delay(0.65, function()
		popup:Destroy()
	end)
	play("PointsPop")
end

local function playReveal(tableId: string, _roundId: number, payload: any)
	local model = tableById(tableId)
	if model == nil then
		return
	end
	revealToken += 1
	local token = revealToken
	local s = seated
	local involved = (s ~= nil and s.id == tableId) or watching == model
	local seats = #payload.labels
	lastHeadline[model] = payload.headline
	resetCards(model, seats)
	updateWorld(model)
	local grade = Lighting:FindFirstChild("TableKitRevealGrade") :: any
	-- t = 0: lock. Cards are face-down; drumroll; camera to the authored two-shot.
	play("Thunk")
	play("Drumroll")
	if involved then
		gui.TableHUD.Decision.Visible = false
		setCamera(model:FindFirstChild("CamReveal"), if reducedMotion() then 70 else 58, 1.2)
		if grade and not reducedMotion() then
			grade.Enabled = true
		end
	end
	-- t = 1.4 s: staggered flips (0.4 s apart).
	for i = 1, seats do
		task.delay(1.4 + (i - 1) * 0.4, function()
			if token == revealToken then
				flip(model, i, payload.labels[i])
				play("Flip")
			end
		end)
	end
	-- Stinger right after the last flip (2.2 s at 2 seats, 3.0 s at 4).
	local stingerAt = 1.4 + (seats - 1) * 0.4 + 0.4
	task.delay(stingerAt, function()
		if token ~= revealToken then
			return
		end
		play(if #payload.winners > 0 then "StingerGood" else "StingerBad")
		if involved then
			showBanner(payload.headline, payload.detail)
		end
	end)
	-- Payout moment: +N on each winner's standings chip.
	task.delay(math.min(stingerAt + 0.4, 3.5), function()
		if token ~= revealToken or not involved then
			return
		end
		for i, amount in payload.awards do
			popAward(i, amount)
		end
		-- D57: this reveal paid the local player Cash: coins fly from their standings chip to the Cash counter.
		local mine = seated
		local cash = payload.cash
		if mine and mine.id == tableId and type(cash) == "table" and (cash[mine.seat] or 0) > 0 then
			local chip = gui.TableHUD.Standings:FindFirstChild(`Seat{mine.seat}`)
			if chip then
				FlyToCounter.fly(chip, "Money", math.ceil(cash[mine.seat] / 5))
			end
		end
	end)
	-- t = 4 s: back to the seat (or the wide shot for watchers).
	task.delay(Config.RevealSeconds, function()
		if token ~= revealToken then
			return
		end
		if grade then
			grade.Enabled = false
		end
		hideBanner()
		local now = seated
		if now and now.id == tableId then
			setCamera(model:FindFirstChild(`Cam{now.seat}`), 70, 0.5)
		elseif watching == model then
			setCamera(model:FindFirstChild("CamWide"), 70, 0.5)
		end
	end)
end

---------------------------------------------------------------- results

local function showResults(data: any)
	local holder = gui.Results.Holder
	local panel = holder.Panel
	local content = panel.Body.Content
	local rowTemplates = holder.Templates
	local tied = 0
	for _, st in data.standings do
		if st.place == 1 then
			tied += 1
		end
	end
	panel.Header.Title.Text = if data.place == 1 and tied > 1 then "Shared 1st"
		elseif data.place == 1 then "You won!"
		else `{ORDINAL[data.place] or "Last"} place`
	clearChildren(content.Standings, KEEP_LAYOUT)
	for i, st in data.standings do
		local row = rowTemplates.StandingRow:Clone()
		row.Name = `Seat{st.seat}`
		row.LayoutOrder = i
		row.Place.Label.Text = tostring(st.place)
		row.PlayerName.Text = st.name
		row.BotTag.Visible = st.isBot
		row.Points.Text = if data.winRule == "bestOf" then `{st.roundWins}W` else tostring(st.matchPoints)
		row.Parent = content.Standings
	end
	clearChildren(content.Bonuses, KEEP_LAYOUT)
	for i, item in data.items do
		local row = rowTemplates.BonusRow:Clone()
		row.Name = `Item{i}`
		row.LayoutOrder = i
		row.Label.Text = item.label
		row.Value.Text = item.value
		if item.label == "Total" then
			row.Value.TextColor3 = Color3.fromHex("AAFF28")
		end
		row.Parent = content.Bonuses
	end
	gui.Results.Enabled = true
	panel.Pop.Scale = 0.6
	tween(panel.Pop, 0.25, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
end

---------------------------------------------------------------- reactions

local function showFace(slot: Instance, reactionId: string)
	local faces = templates:FindFirstChild("Reactions")
	local face = faces and faces:FindFirstChild(reactionId)
	if face == nil then
		return
	end
	local old = slot:FindFirstChild("Face")
	if old then
		old:Destroy()
	end
	local copy = face:Clone() :: any
	copy.Name = "Face"
	copy.AnchorPoint = Vector2.new(0.5, 0.5)
	copy.Position = UDim2.fromScale(0.5, 0.5)
	copy.Size = UDim2.fromScale(1, 1)
	copy.Parent = slot
	task.delay(Config.Reactions.ShowSeconds, function()
		if copy.Parent then
			copy:Destroy()
		end
	end)
end

local function onReaction(tableId: string, seat: number, userId: number, reactionId: string)
	if seat > 0 then
		local model = tableById(tableId)
		local plate = model and model:FindFirstChild(`Plate{seat}`)
		local slot = plate and plate:FindFirstChild("Reaction")
		if slot then
			showFace(slot, reactionId)
		end
		return
	end
	local other = Players:GetPlayerByUserId(userId)
	local head = other and other.Character and other.Character:FindFirstChild("Head")
	local bubbleTemplate = templates:FindFirstChild("ReactionBubble")
	if head and bubbleTemplate then
		local bubble = bubbleTemplate:Clone() :: any
		bubble.Adornee = head
		bubble.Parent = gui.PlayerGui
		showFace(bubble.Slot, reactionId)
		task.delay(Config.Reactions.ShowSeconds + 0.1, function()
			bubble:Destroy()
		end)
	end
end

---------------------------------------------------------------- table binding (streaming-safe)

local bound: { [Model]: { RBXScriptConnection } } = {}

local function bind(inst: Instance)
	if not inst:IsA("Model") then
		return
	end
	local model = inst :: Model
	if bound[model] then
		return
	end
	bound[model] = {}
	task.spawn(function()
		local state = model:WaitForChild("State", 10)
		if state == nil or bound[model] == nil then
			return
		end
		local changed = state.AttributeChanged:Connect(function(name: string)
			updateWorld(model)
			if model == currentModel() then
				if name == "Phase" then
					onPhase(state)
				end
				refreshHud()
			end
		end)
		table.insert(bound[model], changed)
		local top = model:FindFirstChild("Top")
		local prompt = top and top:FindFirstChild("WatchPrompt")
		if prompt and prompt:IsA("ProximityPrompt") then
			local triggered = (prompt :: ProximityPrompt).Triggered:Connect(function()
				startWatching(model)
			end)
			table.insert(bound[model], triggered)
		end
		updateWorld(model)
	end)
end

local function unbind(inst: Instance)
	local connections = bound[inst :: Model]
	if connections then
		for _, c in connections do
			c:Disconnect()
		end
		bound[inst :: Model] = nil
	end
	if watching == inst then
		stopWatching()
	end
end

---------------------------------------------------------------- boot

function TableController:Init() end

function TableController:Start()
	-- Not a table place (builder 40 never ran, so there is no ReplicatedStorage.TableKit): stay idle instead of
	-- waiting forever for TableHUD. Checked after the initial replication so a table place never misses it.
	if not game:IsLoaded() then
		game.Loaded:Wait()
	end
	if ReplicatedStorage:FindFirstChild("TableKit") == nil then
		return
	end
	local playerGui = player:WaitForChild("PlayerGui")
	gui.PlayerGui = playerGui
	gui.TableHUD = playerGui:WaitForChild("TableHUD")
	gui.TableLobby = playerGui:WaitForChild("TableLobby")
	gui.Results = playerGui:WaitForChild("Results")
	templates = ReplicatedStorage:WaitForChild("UITemplates"):WaitForChild("TableKit")
	local hud = gui.TableHUD
	local lobby = gui.TableLobby
	-- Authored Preview rows are samples for edit-time screenshots: clear them before binding.
	clearChildren(hud.Standings, { UIListLayout = true, UIScale = true })
	clearChildren(hud.Decision.Choices, KEEP_LAYOUT)
	setHudMode("off")

	-- Quick Match (pulses until your first seat, Archetype player flow).
	local qm = lobby.QuickMatch.PulseHolder
	pulseTween = TweenService:Create(qm.Pulse, TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Scale = 1.06 })
	if pulseTween then
		pulseTween:Play()
	end
	qm.QuickMatch.Activated:Connect(function()
		if seated == nil then
			Net.Client.fire("TableQuickMatch")
			local qcard = lobby.QueueCard.Card
			qcard.Label.Text = "Finding a seat..."
			qcard.Cancel.Visible = true
			qcard.Visible = true
		end
	end)
	lobby.QueueCard.Card.Cancel.Activated:Connect(function()
		Net.Client.fire("TableCancelQueue")
		lobby.QueueCard.Card.Visible = false
	end)
	lobby.SpectateBar.Card.Stop.Activated:Connect(stopWatching)

	-- Bid pad.
	local keys = hud.Decision.BidPad.Keys
	for _, key in keys:GetChildren() do
		local stepValue = key:GetAttribute("Step")
		if key:IsA("GuiButton") and type(stepValue) == "number" then
			key.Activated:Connect(function()
				local lo, hi = bidBounds()
				bidValue = math.clamp(bidValue + stepValue, lo, math.max(lo, hi))
				refreshHud()
			end)
		end
	end
	keys.Max.Activated:Connect(function()
		local _, hi = bidBounds()
		bidValue = hi
		refreshHud()
	end)
	keys.LockIn.Activated:Connect(submitBid)

	-- LEAVE: hold 1 s (mouse, touch, gamepad B). Releasing early cancels.
	local leaveButton = hud.Leave.Leave
	local fill = leaveButton.HoldFill
	local function cancelHold()
		local t = holdTween
		holdTween = nil
		if t then
			t:Cancel()
		end
		fill.Size = UDim2.fromScale(0, 1)
	end
	local function startHold()
		if seated == nil or holdTween ~= nil then
			return
		end
		fill.Size = UDim2.fromScale(0, 1)
		local t = TweenService:Create(fill, TweenInfo.new(Config.LeaveHoldSeconds, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(1, 1) })
		holdTween = t
		t.Completed:Once(function(playbackState: any)
			if playbackState == Enum.PlaybackState.Completed and holdTween == t then
				holdTween = nil
				Net.Client.fire("TableLeave")
			end
		end)
		t:Play()
	end
	local function isPress(input: InputObject): boolean
		return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
	end
	leaveButton.InputBegan:Connect(function(input: InputObject)
		if isPress(input) then
			startHold()
		end
	end)
	leaveButton.InputEnded:Connect(function(input: InputObject)
		if isPress(input) then
			cancelHold()
		end
	end)
	UserInputService.InputBegan:Connect(function(input: InputObject)
		if input.KeyCode == Enum.KeyCode.ButtonB and seated ~= nil then
			startHold()
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.KeyCode == Enum.KeyCode.ButtonB then
			cancelHold()
		end
	end)

	-- Icon reactions (rate-limited here and on the server).
	for _, button in hud.Reactions:GetChildren() do
		local id = button:GetAttribute("Reaction")
		if button:IsA("GuiButton") and type(id) == "string" then
			button.Activated:Connect(function()
				local t = os.clock()
				if t - lastReactSent >= Config.Reactions.CooldownSeconds then
					lastReactSent = t
					Net.Client.fire("TableReact", id)
				end
			end)
		end
	end

	-- Results card actions.
	local content = gui.Results.Holder.Panel.Body.Content
	content.PlayAgain.Activated:Connect(function()
		Net.Client.fire("TablePlayAgain")
	end)
	content.Leave.Activated:Connect(function()
		Net.Client.fire("TableLeave")
	end)

	-- Server events.
	Net.Client.on("TableSeated", function(tableId: string, seat: number, info: any)
		-- Quick Match teleports you to the seat: with StreamingEnabled the table may still be streaming in.
		task.spawn(function()
			for _ = 1, 50 do
				local model = tableById(tableId)
				if model and model:FindFirstChild("State") and model:FindFirstChild(`Cam{seat}`) then
					enterSeat(tableId, seat, info)
					return
				end
				task.wait(0.1)
			end
			warn(`[TableKit] table {tableId} did not stream in within 5 s`)
		end)
	end)
	Net.Client.on("TableUnseated", function(_tableId: string, reason: string)
		exitSeat(reason)
	end)
	Net.Client.on("TableQueue", function(state: string, _waited: number)
		local qcard = lobby.QueueCard.Card
		if state == "queued" then
			qcard.Label.Text = "Finding a seat..."
			qcard.Visible = true
		elseif state == "busy" then
			qcard.Label.Text = "All tables busy. Next seat soon"
			qcard.Visible = true
		else
			qcard.Visible = false
		end
	end)
	Net.Client.on("TableReveal", playReveal)
	Net.Client.on("TableResults", function(tableId: string, _matchId: number, data: any)
		local s = seated
		if s and s.id == tableId then
			showResults(data)
		end
	end)
	Net.Client.on("TablePrivate", function(tableId: string, _roundId: number, text: string, value: number?)
		local s = seated
		local kitFolder = ReplicatedStorage:FindFirstChild("TableKit")
		local kitTemplates = kitFolder and kitFolder:FindFirstChild("Templates")
		local boardTemplate = kitTemplates and kitTemplates:FindFirstChild("PrivateBoard")
		if s == nil or s.id ~= tableId or boardTemplate == nil then
			return
		end
		if privateBoard then
			privateBoard:Destroy()
		end
		local board = boardTemplate:Clone() :: any
		board.Adornee = s.model:FindFirstChild("Mat")
		board.Board.Text.Text = text
		board.Board.Value.Text = if value ~= nil then tostring(value) else ""
		board.Parent = playerGui -- in your own PlayerGui: only you see it
		privateBoard = board
	end)
	Net.Client.on("TableReaction", onReaction)

	-- Tables stream in and out (StreamingEnabled): bind each one's world UI and Watch prompt.
	CollectionService:GetInstanceAddedSignal("TableKitTable"):Connect(bind)
	CollectionService:GetInstanceRemovedSignal("TableKitTable"):Connect(unbind)
	for _, inst in CollectionService:GetTagged("TableKitTable") do
		bind(inst)
	end

	-- One 4 Hz loop for timers (counts down from EndsAt locally; the server never sends ticks).
	task.spawn(function()
		while true do
			for model in bound do
				updateWorld(model)
			end
			if currentModel() ~= nil then
				refreshHud()
			end
			if not everSeated and seated == nil and pulseTween == nil then
				local t = TweenService:Create(gui.TableLobby.QuickMatch.PulseHolder.Pulse, TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Scale = 1.06 })
				pulseTween = t
				t:Play()
			end
			task.wait(0.25)
		end
	end)
end

return TableController
