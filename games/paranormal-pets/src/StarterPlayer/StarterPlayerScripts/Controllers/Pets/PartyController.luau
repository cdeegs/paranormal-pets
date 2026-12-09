--!strict
-- PartyController: makes the squad visible in the lobby. A sign floats over every map portal:
--   "THE STILT LIGHTHOUSE   Squad 2/4   Night starts in 14   Rex, Dana"
-- The squad is everyone who walked through the same portal before the countdown ended (the first dog picks the map; the other portal
-- says "Squad is playing X"). Everyone in a portal's squad goes into the SAME night together. Client only reads attributes.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Expedition = require(ReplicatedStorage.Shared.Config.Expedition)
local Progression = require(ReplicatedStorage.Shared.Config.Progression)
local MapPlaces = require(ReplicatedStorage.Shared.Pets.MapPlaces)

local PartyController = {}

local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
local signs: { [string]: { gui: any, title: any, count: any, status: any, names: any } } = {}

local function label(parent: any, y: number, h: number, size: number, color: Color3): any
	local l: any = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Position = UDim2.fromOffset(0, y)
	l.Size = UDim2.new(1, 0, 0, h)
	l.FontFace = FONT
	l.TextSize = size
	l.TextColor3 = color
	l.TextStrokeTransparency = 0.3
	l.Parent = parent
	return l
end

local function build(mapId: string, portal: any)
	local bb: any = Instance.new("BillboardGui")
	bb.Name = "PartySign"
	bb.Size = UDim2.fromOffset(340, 120)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 30, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 170
	bb.Adornee = portal
	bb.Parent = portal
	-- a dark plate behind the text (the voxel skin turns it into a stone chip)
	local plate: any = Instance.new("Frame")
	plate.Name = "Plate"
	plate.Size = UDim2.new(1, 0, 1, 8)
	plate.Position = UDim2.fromOffset(0, -4)
	plate.BackgroundColor3 = Color3.fromRGB(34, 22, 57)
	plate.BackgroundTransparency = 0.25
	plate.BorderSizePixel = 0
	plate.ZIndex = 0
	plate.Parent = bb
	local map = Progression.MapById[mapId]
	signs[mapId] = {
		gui = bb,
		title = label(bb, 0, 34, 26, Color3.fromRGB(255, 214, 90)),
		count = label(bb, 34, 28, 22, Color3.new(1, 1, 1)),
		status = label(bb, 62, 28, 20, Color3.fromRGB(60, 255, 208)),
		names = label(bb, 90, 26, 16, Color3.fromRGB(210, 214, 232)),
	}
	signs[mapId].title.Text = if map then map.Name else mapId
end

local function clock(seconds: number): string
	local s = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", s // 60, s % 60)
end

local function refresh()
	local state = Workspace:GetAttribute("RunState") or "Lobby"
	local runMap = MapPlaces.runMap()
	local names: { string } = {}
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("InMap") == true then
			table.insert(names, p.DisplayName)
		end
	end
	local count = #names
	local left = (Workspace:GetAttribute("RunEndsAt") or 0) - Workspace:GetServerTimeNow()
	local stars = Players.LocalPlayer:GetAttribute("StarsTotal") or 0
	for mapId, s in signs do
		local map = Progression.MapById[mapId]
		local mine = count > 0 and runMap == mapId
		if map and not map.Available then
			s.count.Text = "Coming soon"
			s.status.Text = ""
			s.names.Text = ""
		elseif map and stars < map.StarsToUnlock and not (game:GetService("RunService"):IsStudio() and Progression.Gate.SkipLockInStudio) then
			s.count.Text = `Locked: needs {map.StarsToUnlock} stars`
			s.status.Text = `You have {stars}`
			s.names.Text = ""
		elseif state == "Running" or state == "Results" then
			s.count.Text = if mine then `Squad {count}/{Expedition.MaxSquadSize} is out there` else "A night is on"
			s.status.Text = "Next night soon..."
			s.names.Text = if mine then table.concat(names, ", ") else ""
		elseif count > 0 and not mine then
			s.count.Text = "The squad chose the other map"
			s.status.Text = ""
			s.names.Text = ""
		elseif mine then
			s.count.Text = `Squad {count}/{Expedition.MaxSquadSize}`
			s.status.Text = if state == "Countdown" then `Night starts in {clock(left)}  (walk in to join!)` else "Waiting..."
			s.names.Text = table.concat(names, ", ")
		else
			s.count.Text = `Squad 0/{Expedition.MaxSquadSize}`
			s.status.Text = "Step in to start a night; friends can join"
			s.names.Text = ""
		end
	end
end

-- Init: nothing to set up. Must not yield.
function PartyController:Init() end

-- Start: finds each portal and keeps its sign up to date. May yield.
function PartyController:Start()
	task.spawn(function()
		for _, mapId in MapPlaces.Portals do
			local portal: any = nil
			for _ = 1, 60 do
				portal = MapPlaces.portal(mapId)
				if portal then
					break
				end
				task.wait(0.5)
			end
			if portal then
				build(mapId, portal)
			end
		end
	end)
	local acc = 0
	RunService.RenderStepped:Connect(function(dt: number)
		acc += dt
		if acc >= 0.25 then
			acc = 0
			refresh()
		end
	end)
end

return PartyController
