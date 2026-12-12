--!strict
-- ResultsController: the results screen with the even coin split (Batch 6).
-- The server sends ResultsShown({ total, share, banked, reason }) when the run ends. We show it for the Results state and hide it
-- when the next run starts. Saving the coins to your profile is Batch 7; for now the share is shown, not stored.
-- Screen built by builders/45_run_hud (RunHUD.Results). Client code only shows things; the server decided every number.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Creatures = require(ReplicatedStorage.Shared.Config.Creatures)
local Relics = require(ReplicatedStorage.Shared.Config.Relics)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Extras = require(ReplicatedStorage.Shared.Config.Extras)
local Progression = require(ReplicatedStorage.Shared.Config.Progression)
local Expedition = require(ReplicatedStorage.Shared.Config.Expedition)
local ProgressionRules = require(ReplicatedStorage.Shared.Pets.ProgressionRules)
local OnboardingRules = require(ReplicatedStorage.Shared.Pets.OnboardingRules)
local DataController = require(script.Parent.Parent.DataController)
local VoxelUI = require(ReplicatedStorage.Shared.UI.VoxelUI)
local MapPlaces = require(ReplicatedStorage.Shared.Pets.MapPlaces)

local ResultsController = {}

type Results = { total: number, share: number, banked: { string }, reason: string, stars: number?, quota: number?, night: number?, event: string?, pushed: boolean?, friends: number?, paid: { [string]: number }?, goals: { [string]: number }?, home: { number }?, left: { number }?, recaged: { string }?, homeBonus: number?, weekNight: number?, weekNights: number?, finale: boolean?, chainBonus: number? }

local frame: any? = nil
local CARD_HEIGHT = 440 -- px, the voxel card
local STARS_ABOVE = 64 -- px the star row stands over the card's top edge
local homePosition = UDim2.fromScale(0.5, 0.45)

-- Returns the display name for a creature or relic id.
local function nameOf(id: string): string
	local creature = Creatures.ById[id]
	if creature then
		return creature.DisplayName
	end
	local relic = Relics.ById[id]
	return if relic then relic.DisplayName else id
end

-- Turns a list of ids into "Sheet Pup x2, Bone Treat x1".
local function summary(banked: { string }): string
	if #banked == 0 then
		return "No pets made it home this time."
	end
	local counts: { [string]: number } = {}
	local order: { string } = {}
	for _, id in banked do
		if counts[id] == nil then
			counts[id] = 0
			table.insert(order, id)
		end
		counts[id] += 1
	end
	local parts: { string } = {}
	for _, id in order do
		table.insert(parts, `{nameOf(id)} x{counts[id]}`)
	end
	return table.concat(parts, ", ")
end

-- Who made it to the boat at dawn, and what went back in its cage (Pets/EscapeController's escape). "" if nothing to say.
local function escapeLine(results: Results): string
	if results.reason ~= "Dawn" then
		return ""
	end
	local me = Players.LocalPlayer.UserId
	local function names(ids: { number }?): { string }
		local out: { string } = {}
		for _, id in ids or {} do
			local p = Players:GetPlayerByUserId(id)
			table.insert(out, if id == me then "You" elseif p then p.DisplayName else "a friend")
		end
		return out
	end
	local home, left = names(results.home), names(results.left)
	local parts: { string } = {}
	local ride = if MapPlaces.runMap() == "Carnival" then "train" else "boat"
	if #home > 0 then
		local bonus = results.homeBonus or 0
		table.insert(parts, `Made the {ride}: {table.concat(home, ", ")}{if bonus > 0 then ` (+{bonus} each)` else ""}`)
	end
	if #left > 0 then
		table.insert(parts, `Missed the {ride}: {table.concat(left, ", ")}`)
	end
	if results.recaged and #results.recaged > 0 then
		local back: { string } = {}
		for _, id in results.recaged do
			table.insert(back, nameOf(id))
		end
		table.insert(parts, `Back in its cage: {table.concat(back, ", ")}`)
	end
	return if #parts > 0 then "\n" .. table.concat(parts, "\n") else ""
end

-- Fills the screen and shows it.
-- Phones: the 440 px card (plus the stars over its top edge) is taller than a phone held sideways, so the buttons and the
-- "Next:" line ran off the bottom (overhaul batch 7). It shrinks to fit and sits in the middle.
local function fitToScreen()
	local f = frame
	local gui = if f then f:FindFirstAncestorOfClass("ScreenGui") else nil
	if f == nil or gui == nil or not VoxelUI.ready() then
		return
	end
	local scale: any = f:FindFirstChild("FitScale")
	if scale == nil then
		scale = Instance.new("UIScale")
		scale.Name = "FitScale"
		scale.Parent = f
	end
	local outer = f.AbsoluteSize.Y / (CARD_HEIGHT * scale.Scale) -- every scale above the card (the HUD is smaller on phones)
	local height = gui.AbsoluteSize.Y / (if outer > 0.05 then outer else 1) -- the screen's height in the card's own units
	local s = math.clamp((height - 8) / (CARD_HEIGHT + STARS_ABOVE), 0.5, 1)
	scale.Scale = s
	f.Position = if s < 1 then UDim2.new(0.5, 0, 0.5, STARS_ABOVE * s / 2) else homePosition
end

local function show(results: Results)
	local f = frame
	if f == nil then
		return
	end
	f.Title.Text = if results.reason == "AllCaught" then "Everyone got caught!" elseif (results.stars or 0) > 0 then "You got a star!" elseif results.total > 0 then "Sunrise! Almost a star." else "Sunrise came!"
	local stars = results.stars or 0
	local starRow: any = f:FindFirstChild("StarRow")
	if starRow then
		-- voxel stars over the panel: earned ones lit, the rest dark
		for i = 1, 3 do
			local st: any = starRow:FindFirstChild(`Star{i}`)
			if st then
				st.ImageColor3 = if i <= stars then Color3.new(1, 1, 1) else Color3.fromRGB(110, 96, 150)
				st.ImageTransparency = if i <= stars then 0 else 0.35
			end
		end
	end
	-- plain words for kids (v135 review change 1): no "pool", no "quota"
	local starText = if stars > 0 then `{if starRow then "" else string.rep("*", stars) .. " "}{stars} star{if stars == 1 then "" else "s"}!`
		else `{results.total} of {results.quota or 0} coins for a star`
	-- The Moon Week (Config/Expedition.Week): "Night 3 of 5" (the squad's star streak, wrapped into weeks), the Full Moon is the last.
	local weekNight, weekNights = results.weekNight or 1, results.weekNights or 5
	local nightLabel = if results.finale then "Full Moon" else `Night {weekNight} of {weekNights}`
	f.Pool.Text = `{nightLabel}: {starText}`
	local tags = ""
	-- daily goals pay on their own during the night: they are part of what you earned, so the card adds up to your coin count
	local me = tostring(Players.LocalPlayer.UserId)
	local goals = (results.goals and results.goals[me]) or 0
	if goals > 0 then
		tags ..= `  Daily goals +{goals}`
	end
	local ev = Extras.EventById[results.event or ""]
	if ev then
		tags ..= `  {ev.Name}!`
	end
	if results.pushed then
		tags ..= "  Pushed luck!"
	end
	if (results.chainBonus or 0) > 0 then
		tags ..= if results.finale then `  Full Moon +{results.chainBonus}!` else `  Chain +{results.chainBonus}`
	end
	if (results.friends or 0) > 0 then
		tags ..= `  Squad +{math.min(results.friends or 0, Extras.Friends.MaxExtraDogs) * Extras.Friends.PerExtraDog * 100}%`
	end
	local pals = Players.LocalPlayer:GetAttribute("PackPals")
	if type(pals) == "number" and pals > 0 then
		tags ..= `  Pack +{math.floor(math.min(pals, Extras.Friends.MaxPals) * Extras.Friends.PerPal * 100 + 0.5)}%`
	end
	if Players.LocalPlayer:GetAttribute("LuckyNight") == true then
		tags ..= "  Lucky Bone!"
	end
	f.Share.Text = `You earned {((results.paid and results.paid[me]) or results.share) + goals} coins{tags}`
	f.Banked.Text = summary(results.banked) .. escapeLine(results)
	if f.Banked:FindFirstChild("FitText") == nil then
		-- the escape lines can make this four lines: shrink to fit, never bigger than the builder's 22
		local fit: any = Instance.new("UITextSizeConstraint")
		fit.Name = "FitText"
		fit.MaxTextSize = 22
		fit.MinTextSize = 14
		fit.Parent = f.Banked
		f.Banked.TextScaled = true
	end
	fitToScreen()
	f.Visible = true
end

-- What you are closest to unlocking: a book reward within 2 pages, else the cheapest next perk.
local function teaserText(): string
	local pets: any = DataController.Get("Pets") or {}
	local money: number = DataController.Get("Money") or 0
	local book: { [string]: number } = pets.Book or {}
	local found, totalPages = 0, #Relics.List
	for _, c in Creatures.List do
		if c.Variant == nil then
			totalPages += 1
		end
	end
	for pageId in book do
		local c = Creatures.ById[pageId]
		if c == nil or c.Variant == nil then -- Moonlit and Rainbow pages are bonus pages
			found += 1
		end
	end
	for _, m in Extras.Milestones do
		if not (pets.BookClaimed and pets.BookClaimed[tostring(m.Percent)]) then
			local need = math.ceil(totalPages * m.Percent / 100) - found
			if need > 0 and need <= 2 then
				return `{need} more {if need == 1 then "page" else "pages"}: +{m.Coins} coins`
			end
			break
		end
	end
	local best: string? = nil
	local bestGap = math.huge
	-- a pet that is ready to grow comes first: it is the thing a kid saves up for (overhaul batch 6)
	if OnboardingRules.unlocked(pets.Runs, "Pets") then
		for _, c in Creatures.List do
			if (book[c.Id] or 0) > 0 then
				local stage, ready = ProgressionRules.nextGrow(book, pets.Grow, c.Id)
				if stage and ready and (pets.Treats or 0) >= stage.Treats and stage.Coins - money < bestGap then
					bestGap = stage.Coins - money
					local who = ProgressionRules.petName(pets.Names, c.Id) or c.DisplayName
					best = if stage.Coins <= money then `You can grow {who} {stage.Name} in the Doghouse!` else `{stage.Coins - money} more coins to grow {who} {stage.Name}!`
				end
			end
		end
	end
	if best then
		return best
	end
	for _, perk in Progression.Perks do
		local level = (pets.Perks and pets.Perks[perk.Id]) or 0
		local cost = ProgressionRules.perkCost(perk.Id, level)
		if cost and cost - money < bestGap then
			bestGap = cost - money
			best = if cost <= money then `You can get {perk.Name} in the Doghouse!` else `{cost - money} more coins for {perk.Name}`
		end
	end
	return best or "Rescue more pets!"
end

-- Init: runs once when the client starts, before any Start. Must not yield.
function ResultsController:Init() end

-- Start: finds the screen and listens. May yield.
function ResultsController:Start()
	local gui = Players.LocalPlayer:WaitForChild("PlayerGui"):WaitForChild("RunHUD", 15)
	frame = if gui then gui:FindFirstChild("Results") else nil
	if frame == nil then
		warn("[ResultsController] RunHUD.Results is missing: run builder 45_run_hud")
		return
	end
	if VoxelUI.ready() then
		frame.Size = UDim2.fromOffset(520, CARD_HEIGHT)
		-- sit a little lower so the stars over the top edge clear the run HUD's top bar
		frame.Position += UDim2.fromOffset(0, 40)
		homePosition = frame.Position
		local row: any = Instance.new("Frame")
		row.Name = "StarRow"
		row.BackgroundTransparency = 1
		row.AnchorPoint = Vector2.new(0.5, 0.5)
		row.Position = UDim2.new(0.5, 0, 0, -18)
		row.Size = UDim2.fromOffset(240, 80)
		row.ZIndex = 5
		row:SetAttribute("Vox", "none")
		row.Parent = frame
		for i = 1, 3 do
			local big = if i == 2 then 68 else 56
			local st = VoxelUI.icon("star", row, big, UDim2.new(0, (i - 1) * 72 + 48, 0.5, if i == 2 then -6 else 4), Vector2.new(0.5, 0.5))
			if st then
				st.Name = `Star{i}`
				st.ZIndex = 6
				st.ImageColor3 = Color3.fromRGB(45, 32, 70)
			end
		end
	end
	-- Two clear choices (v163 review: one button that read "Going again!" did not look like a choice at all): "Next night" goes
	-- straight back in when the results end, "Go home" walks you back to the Hollow. The one you picked is lit; the other is dark.
	local PICKED, DARK = Color3.fromRGB(91, 203, 91), Color3.fromRGB(74, 63, 107)
	local function choice(name: string, words: string, icon: string, side: number): any
		local b: any = Instance.new("TextButton")
		b.Name = name
		b.AnchorPoint = Vector2.new(0.5, 0)
		-- big enough to hit with a thumb on a phone (research/game-audit/06-D)
		b.Position = if VoxelUI.ready() then UDim2.new(0.5, side * 124, 1, -128) else UDim2.new(0.5, side * 124, 1, 12)
		b.Size = UDim2.fromOffset(236, 64)
		b.BackgroundColor3 = DARK
		b.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
		b.TextSize = 24
		b.TextColor3 = Color3.new(1, 1, 1)
		b.Text = words
		b:SetAttribute("VoxIcon", icon)
		local nc: any = Instance.new("UICorner")
		nc.CornerRadius = UDim.new(0, 4)
		nc.Parent = b
		b.Parent = frame
		return b
	end
	local nextBtn = choice("NextNight", "Next night", "moon", -1)
	local homeBtn = choice("GoHome", "Go home", "house", 1)
	local teaser: any = Instance.new("TextLabel")
	teaser.BackgroundTransparency = 1
	teaser.AnchorPoint = Vector2.new(0.5, 0)
	teaser.Position = if VoxelUI.ready() then UDim2.new(0.5, 0, 1, -62) else UDim2.new(0.5, 0, 1, 64)
	teaser.Size = UDim2.fromOffset(440, 44)
	teaser.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
	teaser.TextSize = 18
	teaser.TextWrapped = true
	teaser.TextColor3 = Color3.fromRGB(255, 240, 200)
	teaser.TextStrokeTransparency = 0.4
	teaser.Parent = frame
	local wanting = false
	local function pick(want: boolean)
		wanting = want
		Net.Client.fire("RequestNextNight", wanting)
		nextBtn.BackgroundColor3 = if wanting then PICKED else DARK
		homeBtn.BackgroundColor3 = if wanting then DARK else PICKED
	end
	nextBtn.Activated:Connect(function()
		pick(true)
	end)
	homeBtn.Activated:Connect(function()
		pick(false)
	end)
	-- A fresh results screen: "Next night" starts picked for every dog that played, starred or not (v135 review F6: a kid who missed a star
	-- isn't dumped in the lobby); tap it to stay. Only a starred night moves the Moon Week on. The teaser says what the chain is worth.
	Net.Client.on("ResultsShown", function(results: Results)
		show(results)
		local wasIn = results.paid ~= nil and results.paid[tostring(Players.LocalPlayer.UserId)] ~= nil -- dogs that stayed in the lobby are never sent in
		local chained = (results.stars or 0) > 0 and wasIn
		pick(wasIn and Expedition.Week.AutoNextNight)
		local weekNight, weekNights = results.weekNight or 1, results.weekNights or Expedition.Week.Nights
		if results.finale and chained then
			teaser.Text = `Full Moon cleared! +{results.chainBonus or 0} coins. A new week starts.`
		elseif chained then
			local nextNight = weekNight + 1
			local reward = if nextNight >= weekNights then Expedition.Week.FinaleBonus else (Expedition.Week.StepBonus[nextNight] or 0)
			local nextTheme = Extras.EventById[Expedition.Week.Themes[nextNight] or ""]
			teaser.Text = if nextNight >= weekNights
				then `Next: the FULL MOON! {Expedition.Week.FinaleJackpots} gold pets, +{reward} coins`
				elseif nextTheme then `Next: {nextTheme.Name}! {nextTheme.Blurb}`
				else `Next: Night {nextNight} of {weekNights}, +{reward} coins. Full Moon in {weekNights - weekNight}!`
		elseif wasIn then
			-- No star: the night is played again (Config/Progression.Streak.KeepOnFail). Say how close it was, sell nothing.
			local short = math.max(0, (results.quota or 0) - (results.total or 0))
			local again = if results.finale then "the Full Moon" else `Night {weekNight}`
			local close = short * 2 <= (results.quota or 0)
			teaser.Text = if short <= 0 then `Try {again} again!` elseif close then `So close! {short} more coins for a star. Try {again} again!` else `{short} more coins for a star. Try {again} again!`
		else
			teaser.Text = teaserText()
		end
	end)
	-- The screen stays up for the Results state and goes away when a new run is on its way. "Next run in" counts down.
	Workspace:GetAttributeChangedSignal("RunState"):Connect(function()
		if frame and Workspace:GetAttribute("RunState") ~= "Results" then
			frame.Visible = false
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.25)
			local f = frame
			if f and f.Visible then
				local left = math.max(0, math.ceil((Workspace:GetAttribute("RunEndsAt") or 0) - Workspace:GetServerTimeNow()))
				f.Next.Text = if wanting then `Next night in {left}` else `Going home in {left}`
			end
		end
	end)
end

return ResultsController
