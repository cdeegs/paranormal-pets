--!strict
-- ExpeditionController: the run info bar at the top of the screen (Batch 4): the state, the Dawn timer, the squad pool and a warning while the Lamplighter hunts,
-- plus a short "+60 Moth Bunny banked" line. It only reads: the server owns the run (Workspace attributes RunState, RunEndsAt,
-- SquadPool, and the SquadPoolChanged remote). Screen built by builders/45_run_hud.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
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

local BANNER_SECONDS = 3

local ExpeditionController = {}

local stateLabel: any? = nil
local timerLabel: any? = nil
local poolLabel: any? = nil
local banner: any? = nil
local alert: any? = nil
local bannerUntil = 0
local eventLabel: any? = nil
local hintLabel: any? = nil
local eventTint: any? = nil
local lastEvent = ""
local baseFogEnd: number? = nil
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
	if eventLabel then
		local text = if ev then `{ev.Name}! {ev.Blurb}` else ""
		if pushed then
			text ..= (if text ~= "" then "  " else "") .. "Push your luck: harder night, better pay."
		end
		eventLabel.Text = text
		eventLabel.Visible = text ~= ""
		eventLabel.TextColor3 = if ev then ev.Tint else Color3.fromRGB(255, 190, 120)
	end
	if eventTint then
		eventTint.TintColor = if ev then ev.Tint else Color3.new(1, 1, 1)
		eventTint.Enabled = ev ~= nil
	end
	if baseFogEnd == nil then
		baseFogEnd = Lighting.FogEnd
		baseFogColor = Lighting.FogColor
	end
	if ev and ev.Fog then
		Lighting.FogEnd = ev.Fog
		Lighting.FogColor = Color3.fromRGB(150, 165, 180)
	elseif baseFogEnd then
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

-- The carnival portal's sign shows this player's lock: OPEN, or LOCKED with your total stars / the stars it needs.
local lastSignText = ""
local function refreshPortalSign()
	local sign = MapPlaces.portalSign("Carnival")
	local label: any = if sign then sign:FindFirstChild("Label", true) else nil
	if label == nil then
		return
	end
	local map = Progression.MapById.Carnival
	local stars = Players.LocalPlayer:GetAttribute("StarsTotal")
	local have = if type(stars) == "number" then stars else 0
	local open = have >= map.StarsToUnlock or (RunService:IsStudio() and Progression.Gate.SkipLockInStudio)
	local text = if open then (if have >= map.StarsToUnlock then "MOONLIGHT CARNIVAL - OPEN" else "MOONLIGHT CARNIVAL - OPEN (Studio)")
		else `LOCKED  {math.min(have, map.StarsToUnlock)} / {map.StarsToUnlock} STARS`
	if text ~= lastSignText then
		lastSignText = text
		label.Text = text
		label.TextColor3 = if open then Color3.fromRGB(200, 150, 255) else Color3.fromRGB(255, 110, 110)
	end
end

-- Writes the state, timer and pool labels from the server's attributes.
local function refresh()
	refreshPortalSign()
	local state = Workspace:GetAttribute("RunState") or "Lobby"
	local endsAt = Workspace:GetAttribute("RunEndsAt") or 0
	local left = endsAt - Workspace:GetServerTimeNow()
	if stateLabel then
		stateLabel.Text = if state == "Running"
			then "Dawn in"
			elseif state == "Countdown" then (if Players.LocalPlayer:GetAttribute("InMap") == true
				then (if MapPlaces.runMap() == "Carnival" then "Gates open in" else "Boat leaves in")
				else `Night starting! Enter the {if MapPlaces.runMap() == "Carnival" then "carnival" else "lighthouse"} portal`)
			elseif state == "Results" then "Run over"
			else "Waiting for players"
	end
	if timerLabel then
		timerLabel.Text = if (state == "Running" or state == "Countdown" or state == "Results") then clock(left) else ""
	end
	if poolLabel then
		local pool = Workspace:GetAttribute("SquadPool") or 0
		local mapId = MapPlaces.runMap()
		local petsData: any = DataController.Get("Pets") or {}
		local level = if state == "Lobby" then math.min(petsData.Streak or 0, 99) else (Workspace:GetAttribute("RunLevel") or 0)
		local stars = ProgressionRules.starsFor(mapId, pool, level)
		local nextTarget = ProgressionRules.nextTarget(mapId, pool, level)
		local starText = string.rep("*", stars) .. string.rep("-", 3 - stars)
		if state == "Lobby" then
			poolLabel.Text = `Quota {ProgressionRules.starTarget(mapId, 1, level) or 0} coins for a star`
		else
			poolLabel.Text = if nextTarget then `Pool {pool} / {nextTarget}  [{starText}]` else `Pool {pool}  [***] Max stars!`
		end
	end
	if hintLabel then
		local inMap = Players.LocalPlayer:GetAttribute("InMap") == true
		local sitting = false
		local char = Players.LocalPlayer.Character
		local hum: any = if char then char:FindFirstChildOfClass("Humanoid") else nil
		if hum then
			sitting = hum.SeatPart ~= nil
		end
		local text = ""
		if inMap and (state == "Countdown" or (state == "Running" and (Workspace:GetServerTimeNow() - (Workspace:GetAttribute("RunEndsAt") or 0) + Expedition.DawnSeconds) < 90)) then
			text = if MapPlaces.runMap() == "Carnival" then "Grab creatures and relics around the carnival and bring them back to the train!"
				elseif sitting then "W/S: row   A/D: turn   Space: hop off at the lighthouse dock"
				else "Walk onto the boat and hold G at the wheel to row. Grab a creature, bring it back to the boat!"
		end
		hintLabel.Text = text
		hintLabel.Visible = text ~= ""
	end
	if alert then
		local lamp = Workspace:GetAttribute("LamplighterState")
		local text = if lamp == "Investigate" then "He heard something..."
			elseif lamp == "Chase" then "RUN! The Lamplighter sees you!"
			elseif lamp == "Search" then "He's looking for you..."
			else ""
		alert.Text = text
		alert.Visible = text ~= "" and state == "Running"
	end
	applyEvent()
	if banner and os.clock() > bannerUntil then
		banner.Visible = false
	end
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
	banner = if gui then gui:FindFirstChild("Banner") else nil
	alert = if gui then gui:FindFirstChild("Alert") else nil
	local evGui: any = Instance.new("ScreenGui")
	evGui.Name = "NightEvent"
	evGui.ResetOnSpawn = false
	evGui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local evText: any = Instance.new("TextLabel")
	evText.BackgroundTransparency = 1
	evText.AnchorPoint = Vector2.new(0.5, 0)
	evText.Position = UDim2.new(0.5, 0, 0, 134)
	evText.Size = UDim2.new(0.8, 0, 0, 30)
	evText.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
	evText.TextSize = 22
	evText.TextStrokeTransparency = 0.4
	evText.Visible = false
	evText.Parent = evGui
	eventLabel = evText
	local hint: any = Instance.new("TextLabel")
	hint.BackgroundTransparency = 1
	hint.AnchorPoint = Vector2.new(0.5, 1)
	hint.Position = UDim2.new(0.5, 0, 1, -230)
	hint.Size = UDim2.new(0.8, 0, 0, 32)
	hint.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
	hint.TextSize = 26
	hint.TextColor3 = Color3.fromRGB(255, 240, 200)
	hint.TextStrokeTransparency = 0.3
	hint.Visible = false
	hint.Parent = evGui
	hintLabel = hint
	local cc: any = Instance.new("ColorCorrectionEffect")
	cc.Name = "NightEventTint"
	cc.Enabled = false
	cc.Parent = Lighting
	eventTint = cc
	Net.Client.on("SquadPoolChanged", function(_total: number, delta: number, itemId: string)
		if banner and delta > 0 then
			banner.Text = `+{delta} {nameOf(itemId)} banked`
			banner.Visible = true
			bannerUntil = os.clock() + BANNER_SECONDS
		end
	end)
	RunService.RenderStepped:Connect(refresh)
end

return ExpeditionController
