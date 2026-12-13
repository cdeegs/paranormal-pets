--!strict
-- PartyController: makes the squad visible in the lobby. One short chip floats over every map portal ("0:14   2/4");
-- the portal's own sign already names the map.
-- The squad is everyone who walked through the same portal before the countdown ended (the first dog picks the map; the other portal
-- says "Squad is playing X"). Everyone in a portal's squad goes into the SAME night together. Client only reads attributes.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Expedition = require(ReplicatedStorage.Shared.Config.Expedition)
local Progression = require(ReplicatedStorage.Shared.Config.Progression)
local ProgressionRules = require(ReplicatedStorage.Shared.Pets.ProgressionRules)
local DataController = require(script.Parent.Parent.DataController)
local MapPlaces = require(ReplicatedStorage.Shared.Pets.MapPlaces)

local PartyController = {}

local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
local signs: { [string]: { gui: any, count: any } } = {}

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
	bb.Size = UDim2.fromOffset(170, 34)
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
	signs[mapId] = { gui = bb, count = label(bb, 2, 30, 22, Color3.new(1, 1, 1)) }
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
	local petsData: any = DataController.Get("Pets")
	local found = ProgressionRules.petsFound(if petsData then petsData.Book else nil)
	for mapId, s in signs do
		local map = Progression.MapById[mapId]
		local mine = count > 0 and runMap == mapId
		-- one short line (the portal's own sign names the map)
		if map and not map.Available then
			s.count.Text = "Coming soon"
		elseif map and found < map.PetsToUnlock and not (game:GetService("RunService"):IsStudio() and Progression.Gate.SkipLockInStudio) then
			s.count.Text = "" -- the portal's sign shows the stars it needs
		elseif state == "Running" or state == "Results" then
			s.count.Text = if mine then `{count}/{Expedition.MaxSquadSize} playing` else "Next night soon"
		elseif count > 0 and not mine then
			s.count.Text = "Closed tonight"
		elseif mine then
			s.count.Text = if state == "Countdown" then `{clock(left)}    {count}/{Expedition.MaxSquadSize}` else `{count}/{Expedition.MaxSquadSize}`
		else
			s.count.Text = "" -- nobody yet: the portal speaks for itself
		end
		s.gui.Enabled = s.count.Text ~= ""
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
