--!strict
-- LobbySignsController: makes the lobby's "where do I go?" obvious (report card: make the lobby clearer).
--   * A big bobbing PLAY! sign with a gold arrow floats over the portal you should take next: the newest map you have
--     unlocked (a new dog sees it over the Lighthouse; after 3 pets it moves to the Carnival).
--   * Every locked portal gets a lock and how many pets it needs ("3 pets"), readable from across the lobby.
--   * Sets the client attribute NextPortal (a map id) so the guide arrow points at the same portal.
-- Signs hide while you are in a map. Numbers in Config/UISkin.LobbySigns. Client only: nothing is sent to the server.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Progression = require(ReplicatedStorage.Shared.Config.Progression)
local UISkin = require(ReplicatedStorage.Shared.Config.UISkin)
local VoxelUI = require(ReplicatedStorage.Shared.UI.VoxelUI)
local MapPlaces = require(ReplicatedStorage.Shared.Pets.MapPlaces)
local ProgressionRules = require(ReplicatedStorage.Shared.Pets.ProgressionRules)
local DataController = require(script.Parent.Parent.DataController)

local LobbySignsController = {}

local player = Players.LocalPlayer
local Config = UISkin.LobbySigns

type Sign = { gui: any, play: any, lock: any, need: any, arrow: any }
local signs: { [string]: Sign } = {}

-- The real lock, even in Studio (where the portals let you through anyway), so the signs can be looked at there.
local function isOpen(map: any, have: number): boolean
	return have >= map.PetsToUnlock
end

-- The top of a portal's arch: the highest part standing over the portal (its frame, dome or sign), so the sign floats
-- clear of it (it is not AlwaysOnTop, so it never shows through the world). Only parts no wider than the arch count (the lobby floor and walls are left out).
local function portalTop(portal: BasePart): number
	local top = portal.Position.Y + portal.Size.Y / 2
	local span = math.max(portal.Size.X, portal.Size.Z)
	local box = CFrame.new(portal.Position + Vector3.new(0, 30, 0))
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local character = player.Character
	params.FilterDescendantsInstances = if character then { character } else {}
	for _, part in Workspace:GetPartBoundsInBox(box, Vector3.new(span + 4, 60 + portal.Size.Y, span + 4), params) do
		local size = part.Size
		if math.max(size.X, size.Z) <= span * 2.5 and part.Transparency < 1 then
			top = math.max(top, part.Position.Y + size.Y / 2)
		end
	end
	-- a land map's portal is its own model (the carnival's sign board stands behind its arch)
	local model = portal.Parent
	if model and model:IsA("Model") and model.Name == "LobbyPortal" then
		local cf, size = model:GetBoundingBox()
		top = math.max(top, cf.Position.Y + size.Y / 2)
	end
	return top
end

local function makeSign(mapId: string, portal: BasePart): Sign
	local gui: any = Instance.new("BillboardGui")
	gui.Name = "LobbySign_" .. mapId
	gui.Adornee = portal
	gui.Size = UDim2.fromScale(Config.Width, Config.Height) -- studs: stays the same size in the world
	gui.StudsOffsetWorldSpace = Vector3.new(0, portalTop(portal) - portal.Position.Y + Config.Above + Config.Height / 2, 0)
	gui.LightInfluence = 0
	gui.MaxDistance = Config.MaxDistance
	gui.ResetOnSpawn = false
	gui.Parent = player:WaitForChild("PlayerGui")

	-- PLAY!: big stroked words and the gold arrow under them
	local play: any = Instance.new("Frame")
	play.Name = "Play"
	play.BackgroundTransparency = 1
	play.Size = UDim2.fromScale(1, 1)
	play.Parent = gui
	local words: any = Instance.new("TextLabel")
	words.BackgroundTransparency = 1
	words.Size = UDim2.fromScale(1, 0.42)
	words.FontFace = VoxelUI.BodyFont
	words.Text = Config.PlayText
	words.TextScaled = true
	words.TextColor3 = UISkin.Gold
	words.Parent = play
	local stroke: any = Instance.new("UIStroke")
	stroke.Color = UISkin.Ink
	stroke.Thickness = 4
	stroke.Parent = words
	local arrow: any = Instance.new("ImageLabel")
	arrow.Name = "Arrow"
	arrow.BackgroundTransparency = 1
	arrow.AnchorPoint = Vector2.new(0.5, 0)
	arrow.Position = UDim2.fromScale(0.5, 0.44)
	arrow.Size = UDim2.fromScale(0.5, 0.56)
	arrow.ScaleType = Enum.ScaleType.Fit
	local id = (UISkin.Ids :: any).play_arrow
	arrow.Image = if type(id) == "number" and id ~= 0 then `rbxassetid://{id}` else ""
	arrow.Parent = play

	-- locked: the lock picture and "3 pets"
	local lock: any = Instance.new("Frame")
	lock.Name = "Locked"
	lock.BackgroundTransparency = 1
	lock.Size = UDim2.fromScale(1, 1)
	lock.Parent = gui
	local icon = VoxelUI.icon("lock", lock, 10, UDim2.fromScale(0.5, 0.3), Vector2.new(0.5, 0.5))
	if icon then
		icon.Size = UDim2.fromScale(0.42, 0.52)
		local keep: any = Instance.new("UIAspectRatioConstraint")
		keep.Parent = icon
	end
	local need: any = Instance.new("TextLabel")
	need.BackgroundTransparency = 1
	need.AnchorPoint = Vector2.new(0.5, 0)
	need.Position = UDim2.fromScale(0.5, 0.6)
	need.Size = UDim2.fromScale(1, 0.34)
	need.FontFace = VoxelUI.BodyFont
	need.TextScaled = true
	need.TextColor3 = Color3.new(1, 1, 1)
	need.Parent = lock
	local s2: any = Instance.new("UIStroke")
	s2.Color = UISkin.Ink
	s2.Thickness = 3
	s2.Parent = need
	return { gui = gui, play = play, lock = lock, need = need, arrow = arrow }
end

local function refresh()
	local petsData: any = DataController.Get("Pets")
	local have = ProgressionRules.petsFound(if petsData then petsData.Book else nil)
	local pg = player:FindFirstChild("PlayerGui")
	local intro = pg ~= nil and pg:FindFirstChild("Intro") ~= nil -- the opening cutscene is playing
	local inMap = player:GetAttribute("InMap") == true or player:GetAttribute("Cutscene") == true or intro
	-- the next portal: the newest open map that has a portal
	local nextMap: string? = nil
	for _, map in Progression.Maps do
		if map.Available and table.find(MapPlaces.Portals, map.Id) and MapPlaces.portal(map.Id) and isOpen(map, have) then
			nextMap = map.Id
		end
	end
	if player:GetAttribute("NextPortal") ~= nextMap then
		player:SetAttribute("NextPortal", nextMap)
	end
	for _, mapId in MapPlaces.Portals do
		local map = Progression.MapById[mapId]
		local portal = MapPlaces.portal(mapId)
		local sign = signs[mapId]
		if portal == nil or map == nil or not map.Available then
			if sign then
				sign.gui.Enabled = false
			end
			continue
		end
		if sign == nil or sign.gui.Adornee ~= portal then
			if sign then
				sign.gui:Destroy()
			end
			sign = makeSign(mapId, portal)
			signs[mapId] = sign
		end
		local open = isOpen(map, have)
		sign.gui.Enabled = not inMap and (mapId == nextMap or not open)
		sign.play.Visible = mapId == nextMap
		sign.lock.Visible = not open
		if not open then
			local left = map.PetsToUnlock - have
			sign.need.Text = Config.NeedText:gsub("{n}", tostring(left)):gsub("{s}", if left == 1 then "" else "s")
		end
	end
end

-- Init: nothing to set up. Must not yield.
function LobbySignsController:Init() end

-- Start: draws the signs, keeps them right as pets are found, and bobs the arrow.
function LobbySignsController:Start()
	DataController.OnChanged("Pets", refresh)
	player:GetAttributeChangedSignal("InMap"):Connect(refresh)
	player:GetAttributeChangedSignal("Cutscene"):Connect(refresh)
	task.spawn(function()
		while true do
			refresh() -- also catches portals that stream in late
			task.wait(Config.Refresh)
		end
	end)
	RunService.RenderStepped:Connect(function()
		local t = os.clock()
		local bob = math.sin(t * Config.BobSpeed) * Config.Bob
		for _, s in signs do
			if s.gui.Enabled and s.play.Visible then
				s.arrow.Position = UDim2.new(0.5, 0, 0.44 + bob, 0)
			end
		end
	end)
end

return LobbySignsController
