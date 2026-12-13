--!strict
-- ExpeditionController: the run info bar at the top of the screen (Batch 4): the state, the Sunrise timer, the night's stars and the
-- goal bar. Its words about the night (the Lamplighter alert, "Moth Bunny is safe!", a rare night's name) go to the one message line
-- (Shared/UI/HudLine). It only reads: the server owns the run (Workspace attributes RunState, RunEndsAt, SquadPool, and the
-- SquadPoolChanged remote). Screen built by builders/45_run_hud.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Lighting: any = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local Creatures = require(ReplicatedStorage.Shared.Config.Creatures)
local Relics = require(ReplicatedStorage.Shared.Config.Relics)
local Progression = require(ReplicatedStorage.Shared.Config.Progression)
local ProgressionRules = require(ReplicatedStorage.Shared.Pets.ProgressionRules)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Extras = require(ReplicatedStorage.Shared.Config.Extras)
local Expedition = require(ReplicatedStorage.Shared.Config.Expedition)
local DataController = require(script.Parent.Parent.DataController)
local MapPlaces = require(ReplicatedStorage.Shared.Pets.MapPlaces)
local HudLine = require(ReplicatedStorage.Shared.UI.HudLine)

local BANNER_SECONDS = 3
local EVENT_SECONDS = 6 -- a rare night says its name once, then the colour of the night carries it

local ExpeditionController = {}

local stateLabel: any? = nil
local timerLabel: any? = nil
local timerColor: Color3? = nil -- the timer's normal color (it turns red for the last minute)
local poolLabel: any? = nil
-- The goal at a glance: one bar under the run bar that fills toward the next star, with one short line on it
-- ("Rescue pets to the boat!"). Core player = kids on phones (research/core-player.md): stars, not coin maths.
local goalBar: any? = nil
local goalFill: any? = nil
local goalText: any? = nil
local chaseEdges: any? = nil
local eventTint: any? = nil
local popGui: any? = nil
local lastEvent = ""
local baseFogEnd: number? = nil
local baseFogStart: number? = nil
local parkedAtmosphere: Instance? = nil
local baseFogColor: Color3? = nil

-- Rare night: a banner, a colour tint and (Fog Night) fog while the night runs. Everything is put back when it ends.
local function applyEvent()
	local state = Workspace:GetAttribute("RunState")
	local id = if state == "Running" and Players.LocalPlayer:GetAttribute("InMap") == true then (Workspace:GetAttribute("RunEvent") or "") else ""
	local pushed = state == "Running" and Workspace:GetAttribute("RunPush") == true
	local key = `{id}|{pushed}`
	if key == lastEvent then
		return
	end
	lastEvent = key
	local ev = Extras.EventById[id]
	local text = "" -- the kind of night is said by WeekController with the night number ("Night 2 of 5: Golden Night!")
	if pushed then
		text ..= (if text ~= "" then "  " else "") .. "Hard night, big pay!"
	end
	if text ~= "" then
		HudLine.flash("Event", text, if ev then ev.Tint else nil, EVENT_SECONDS)
	else
		HudLine.clear("Event")
	end
	if eventTint then
		eventTint.TintColor = if ev then ev.Tint else Color3.new(1, 1, 1)
		eventTint.Enabled = ev ~= nil
	end
	if baseFogEnd == nil then
		baseFogEnd = Lighting.FogEnd
		baseFogStart = Lighting.FogStart
		baseFogColor = Lighting.FogColor
	end
	-- Roblox ignores FogEnd while an Atmosphere is in Lighting (so Fog Night never had fog). The fog night puts the Atmosphere away
	-- for the night and brings it back after. ev.Fog = studs at which things are fully hidden.
	if ev and ev.Fog then
		local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
		if atmosphere then
			parkedAtmosphere = atmosphere
			atmosphere.Parent = nil
		end
		Lighting.FogStart = 8
		Lighting.FogEnd = ev.Fog
		Lighting.FogColor = Color3.fromRGB(96, 108, 135)
	elseif baseFogEnd then
		if parkedAtmosphere then
			parkedAtmosphere.Parent = Lighting
			parkedAtmosphere = nil
		end
		Lighting.FogStart = baseFogStart or 0
		Lighting.FogEnd = baseFogEnd
		Lighting.FogColor = baseFogColor :: Color3
	end
end

-- Returns "m:ss" for a number of seconds.
local function clock(seconds: number): string
	local s = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", s // 60, s % 60)
end

-- Returns the display name for a creature or relic id.
local function nameOf(id: string): string
	local creature = Creatures.ById[id]
	if creature then
		return creature.DisplayName
	end
	local relic = Relics.ById[id]
	return if relic then relic.DisplayName else id
end

-- Each land map's portal sign shows this player's lock: the map's name, or your total stars / the stars it needs.
local lastSignText: { [string]: string } = {}
local SIGN_COLORS: { [string]: Color3 } = { Carnival = Color3.fromRGB(200, 150, 255), Greenhouse = Color3.fromRGB(150, 255, 140) }
local function refreshPortalSign()
	for mapId in MapPlaces.Land do
		local sign = MapPlaces.portalSign(mapId)
		local label: any = if sign then sign:FindFirstChild("Label", true) else nil
		local map = Progression.MapById[mapId]
		if label == nil or map == nil then
			continue
		end
		local petsData: any = DataController.Get("Pets")
		local have = ProgressionRules.petsFound(if petsData then petsData.Book else nil)
		local open = have >= map.PetsToUnlock or (RunService:IsStudio() and Progression.Gate.SkipLockInStudio)
		local text = if open then map.Name else `{math.min(have, map.PetsToUnlock)}/{map.PetsToUnlock} Pets`
		if text ~= lastSignText[mapId] then
			lastSignText[mapId] = text
			label.Text = text
			label.TextColor3 = if open then (SIGN_COLORS[mapId] or Color3.fromRGB(200, 150, 255)) else Color3.fromRGB(255, 110, 110)
		end
	end
end

-- Writes the state, timer and pool labels from the server's attributes.
local function refresh()
	refreshPortalSign()
	local state = Workspace:GetAttribute("RunState") or "Lobby"
	local endsAt = Workspace:GetAttribute("RunEndsAt") or 0
	local left = endsAt - Workspace:GetServerTimeNow()
	-- One clock with one name (v163 review: it was "Sunrise in", "Boat leaves in", "Gates open in" and "Train leaves in" by turns).
	-- A night ends at sunrise on every map. In the last minute the same clock turns red, and Pets/EscapeController says
	-- "Get back to the boat!" on the message line.
	local rushing = state == "Running" and left > 0 and left <= Expedition.RushSeconds and Players.LocalPlayer:GetAttribute("InMap") == true
	if stateLabel then
		stateLabel.Text = if state == "Running" then "Sunrise in"
			elseif state == "Countdown" then (if Players.LocalPlayer:GetAttribute("InMap") == true then "Night starts in" else "Join at the portal")
			elseif state == "Results" then "Night over"
			else "Pawprint Hollow"
	end
	if timerLabel then
		timerLabel.Text = if (state == "Running" or state == "Countdown" or state == "Results") then clock(left) else ""
		if timerColor == nil then
			timerColor = timerLabel.TextColor3
		end
		timerLabel.TextColor3 = if rushing then Color3.fromRGB(255, 90, 80) else timerColor
	end
	if poolLabel then
		local pool = Workspace:GetAttribute("SquadPool") or 0
		local mapId = MapPlaces.runMap()
		local petsData: any = DataController.Get("Pets") or {}
		local level = if state == "Lobby" then math.min(petsData.Streak or 0, 99) else (Workspace:GetAttribute("RunLevel") or 0)
		local squad = if state == "Lobby" then 1 else (Workspace:GetAttribute("RunSquad") or 1)
		local freeStar = state ~= "Lobby" and Workspace:GetAttribute("RunFreeStar") == true
		local stars = ProgressionRules.nightStars(mapId, pool, level, squad, freeStar)
		local nextTarget = ProgressionRules.nextTarget(mapId, pool, level, squad)
		if state == "Lobby" then
			poolLabel.Text = "Rescue pets for stars!"
		else
			poolLabel.Text = `\u{2B50} {stars}/3`
		end
		if goalBar then
			local where = "the " .. MapPlaces.ride(mapId)
			local show = state == "Running" or state == "Countdown"
			goalBar.Visible = show
			if show and goalFill and goalText then
				local prev = if stars > 0 then (ProgressionRules.starTarget(mapId, stars, level, squad) or 0) else 0
				local frac = if nextTarget and nextTarget > prev then math.clamp((pool - prev) / (nextTarget - prev), 0, 1) else 1
				goalFill.Size = UDim2.fromScale(frac, 1)
				local line = if state == "Countdown" then "Rescue pets before sunrise!"
					elseif nextTarget == nil then "3 stars! Every pet is a bonus"
					else `Rescue pets to {where}!`
				if goalText.Text ~= line then
					goalText.Text = line
				end
			end
		end
	end
	do
		local lamp = Workspace:GetAttribute("LamplighterState")
		local text = if lamp == "Investigate" then "He heard something..."
			elseif lamp == "Chase" then "RUN!"
			elseif lamp == "Search" then "He's searching..."
			else ""
		if MapPlaces.runMap() == "Greenhouse" then
			-- the Gardener follows the lantern (Config/Greenhouse): say so, and say what to do when it is in YOUR mouth
			local mine = Players.LocalPlayer:GetAttribute("CarryingItem") == "Lantern"
			text = if lamp == "Investigate" then (if mine then "She is coming for the lantern!" else "She wants her lantern...")
				elseif lamp == "Chase" then (if mine then "Drop the lantern or run!" else "RUN!")
				elseif lamp == "Search" then "She is taking the lantern back."
				else ""
		end
		local ghost = Players.LocalPlayer:GetAttribute("Ghost") == true -- caught: the "Caught!" beat says what happened, not "He's searching..."
		local show = text ~= "" and state == "Running" and not ghost and Players.LocalPlayer:GetAttribute("InMap") == true
		-- "RUN!" is red; the two quieter warnings are amber so red always means run
		HudLine.set("Alert", if show then text else nil, if lamp == "Chase" then nil else Color3.fromRGB(255, 190, 90))
		local ce: any = chaseEdges
		if ce then
			ce.Visible = lamp == "Chase" and show
		end
	end
	applyEvent()
end

-- Init: runs once when the client starts, before any Start. Must not yield.
function ExpeditionController:Init() end

-- Start: finds the run bar and keeps it up to date. May yield.
function ExpeditionController:Start()
	local gui = Players.LocalPlayer:WaitForChild("PlayerGui"):WaitForChild("RunHUD", 15)
	local bar = if gui then gui:FindFirstChild("Bar") else nil
	if bar == nil then
		warn("[ExpeditionController] RunHUD is missing: run builder 45_run_hud")
		return
	end
	stateLabel = bar:FindFirstChild("State")
	timerLabel = bar:FindFirstChild("Timer")
	poolLabel = bar:FindFirstChild("Pool")
	do
		local g: any = Instance.new("Frame")
		g.Name = "GoalBar"
		g:SetAttribute("Vox", "none") -- a plain bar: the voxel skin must not turn it into a panel
		g.AnchorPoint = Vector2.new(0.5, 0)
		g.Position = UDim2.new(0.5, 0, 1, 4)
		g.Size = UDim2.new(0.8, 0, 0, 24)
		g.BackgroundColor3 = Color3.fromRGB(20, 12, 36)
		g.BackgroundTransparency = 0.15
		g.BorderSizePixel = 0
		g.Visible = false
		local gc = Instance.new("UICorner")
		gc.CornerRadius = UDim.new(0, 8)
		gc.Parent = g
		local f: any = Instance.new("Frame")
		f.Name = "Fill"
		f:SetAttribute("Vox", "none")
		f.Size = UDim2.fromScale(0, 1)
		f.BackgroundColor3 = Color3.fromRGB(255, 214, 90)
		f.BorderSizePixel = 0
		local fc = Instance.new("UICorner")
		fc.CornerRadius = UDim.new(0, 8)
		fc.Parent = f
		f.Parent = g
		local t: any = Instance.new("TextLabel")
		t.Name = "Goal"
		t:SetAttribute("Vox", "none")
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(1, 1)
		t.ZIndex = 2
		t.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
		t.TextSize = 17
		t.TextColor3 = Color3.new(1, 1, 1)
		t.TextStrokeTransparency = 0.2
		t.Text = ""
		t.Parent = g
		g.Parent = bar
		goalBar, goalFill, goalText = g, f, t
	end
	HudLine.start()
	local evGui: any = Instance.new("ScreenGui")
	evGui.Name = "NightEvent"
	evGui.ResetOnSpawn = false
	evGui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	-- A thin pulsing red edge while the Lamplighter chases you, with the "RUN!" word (v135 review F9: the old thick wash hid where to
	-- run and was too harsh for young players).
	local vig: any = Instance.new("Frame")
	vig.Name = "ChaseEdges"
	vig.BackgroundTransparency = 1
	vig.Size = UDim2.fromScale(1, 1)
	vig.Visible = false
	vig:SetAttribute("Vox", "none") -- the voxel skin must not turn these into solid panels
	vig.Parent = evGui
	local edges: { any } = {}
	for _, e in { { 0, 0, 1, 0.07, 90 }, { 0, 0.93, 1, 0.07, 270 }, { 0, 0, 0.045, 1, 0 }, { 0.955, 0, 0.045, 1, 180 } } do
		local f: any = Instance.new("Frame")
		f:SetAttribute("Vox", "none")
		f.BackgroundColor3 = Color3.fromRGB(220, 20, 20)
		f.BorderSizePixel = 0
		f.Position = UDim2.fromScale(e[1], e[2])
		f.Size = UDim2.fromScale(e[3], e[4])
		local g: any = Instance.new("UIGradient")
		g.Rotation = e[5]
		g.Transparency = NumberSequence.new(0.35, 1)
		g.Parent = f
		f.BackgroundTransparency = 0.1
		f.Parent = vig
		table.insert(edges, f)
		-- a slow heartbeat pulse
		TweenService:Create(f, TweenInfo.new(0.45, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { BackgroundTransparency = 0.55 }):Play()
	end
	chaseEdges = vig
	popGui = evGui
	local cc: any = Instance.new("ColorCorrectionEffect")
	cc.Name = "NightEventTint"
	cc.Enabled = false
	cc.Parent = Lighting
	eventTint = cc
	Net.Client.on("SquadPoolChanged", function(_total: number, delta: number, itemId: string)
		if delta > 0 then
			-- the pet first, the number second (the first rescue of all has its own big moment: the line waits for it)
			HudLine.flash("Rescue", if Creatures.ById[itemId] then `{nameOf(itemId)} is safe!  +{delta}` else `+{delta}  {nameOf(itemId)}`, nil, BANNER_SECONDS)
		end
		if delta > 0 and popGui then
			-- Juice: a big gold "+N" rises from the middle of the screen and the pool label bumps.
			local pop: any = Instance.new("TextLabel")
			pop.BackgroundTransparency = 1
			pop.AnchorPoint = Vector2.new(0.5, 0.5)
			pop.Position = UDim2.fromScale(0.5, 0.55)
			pop.Size = UDim2.fromOffset(300, 60)
			pop.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
			pop.Text = `+{delta}`
			pop.TextSize = 54
			pop.TextColor3 = Color3.fromRGB(255, 220, 90)
			pop.TextStrokeTransparency = 0
			pop.Parent = popGui
			local info = TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			TweenService:Create(pop, info, { Position = UDim2.fromScale(0.5, 0.4), TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
			task.delay(1, function()
				pop:Destroy()
			end)
			local pl: any = poolLabel
			if pl then
				local scale: any = pl:FindFirstChild("BumpScale")
				if scale == nil then
					scale = Instance.new("UIScale")
					scale.Name = "BumpScale"
					scale.Parent = pl
				end
				scale.Scale = 1.35
				TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
			end
		end
	end)
	RunService.RenderStepped:Connect(refresh)
end

return ExpeditionController
