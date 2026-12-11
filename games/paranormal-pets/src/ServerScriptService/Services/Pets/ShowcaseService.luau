--!strict
-- ShowcaseService: every dog gets a small plot in the lobby (Map.Lobby.Plots.Plot_N, made by the lobby art) that shows off the creatures and relics
-- they have banked (the collection book). A plot has Pedestal_1..Pedestal_N parts and an optional NameSign part with a SurfaceGui TextLabel.
-- Display models are cloned from ReplicatedStorage.Models, anchored, and stripped of the carry tag, so nobody can grab them.
-- Pawprint Hollow (Config/Hollow, v135 review add 3): the plot is the dog's pet home. Relics stand on the pedestals; every kind of
-- pet they have rescued is listed on the plot (attribute HollowPets, rarest first) and every client lets them wander (HollowController).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Creatures = require(ReplicatedStorage.Shared.Config.Creatures)
local Relics = require(ReplicatedStorage.Shared.Config.Relics)
local Hollow = require(ReplicatedStorage.Shared.Config.Hollow)
local CarryConfig = require(ReplicatedStorage.Shared.Config.Carry)
local DataService = require(script.Parent.Parent.DataService)

local ShowcaseService = {}

local plotOf: { [Player]: any } = {}
local taken: { [any]: Player } = {}

local function plots(): { any }
	local map = Workspace:FindFirstChild("Map")
	local lobby = if map then map:FindFirstChild("Lobby") else nil
	local folder = if lobby then lobby:FindFirstChild("Plots") else nil
	local out: { any } = {}
	if folder then
		for _, p in folder:GetChildren() do
			table.insert(out, p)
		end
		table.sort(out, function(a: any, b: any)
			return a.Name < b.Name
		end)
	end
	return out
end

local function pedestals(plot: any): { any }
	local out: { any } = {}
	for _, c in plot:GetChildren() do
		if string.sub(c.Name, 1, 9) == "Pedestal_" then
			table.insert(out, c)
		end
	end
	table.sort(out, function(a: any, b: any)
		return a.Name < b.Name
	end)
	return out
end

local function clearDisplay(plot: any)
	local d = plot:FindFirstChild("Display")
	if d then
		d:Destroy()
	end
end

-- Puts the player's banked creatures (then relics) on the plot's pedestals.
local function refresh(player: Player)
	local plot: any = plotOf[player]
	if plot == nil or plot.Parent == nil then
		return
	end
	clearDisplay(plot)
	local data: any = DataService.Get(player)
	local pets: any = if data then data.Pets else nil
	if pets == nil then
		return
	end
	-- The pets who live here: every kind rescued, rarest first (Config/Creatures.RarityOrder runs common -> secret).
	local home: { string } = {}
	local rank: { [string]: number } = {}
	for i, r in Creatures.RarityOrder do
		rank[r] = i
	end
	for _, c in Creatures.List do
		if (pets.Book[c.Id] or 0) > 0 then
			table.insert(home, c.Id)
		end
	end
	table.sort(home, function(a: string, b: string): boolean
		local ra, rb = rank[Creatures.ById[a].Rarity] or 0, rank[Creatures.ById[b].Rarity] or 0
		if ra ~= rb then
			return ra > rb
		end
		return a < b
	end)
	local shown: { string } = {}
	for i = 1, math.min(#home, Hollow.MaxPets) do
		shown[i] = home[i]
	end
	local list = table.concat(shown, ",")
	if plot:GetAttribute("HollowPets") ~= list then
		plot:SetAttribute("HollowPets", list)
	end
	local sign: any = plot:FindFirstChild("NameSign")
	local label: any = if sign then sign:FindFirstChildWhichIsA("TextLabel", true) else nil
	if label then
		label.Text = `{player.DisplayName}'s {Hollow.Title} ({#home} pets)`
	end
	local models = ReplicatedStorage:FindFirstChild("Models")
	if models == nil then
		return
	end
	local found: { { folder: string, id: string } } = {} -- the pedestals hold relics (the pets roam the plot)
	for _, r in Relics.List do
		if (pets.Book[r.Id] or 0) > 0 then
			table.insert(found, { folder = "Relics", id = r.Id })
		end
	end
	local display: any = Instance.new("Folder")
	display.Name = "Display"
	display.Parent = plot
	local spots = pedestals(plot)
	for i, spot in spots do
		local entry = found[i]
		if entry == nil then
			break
		end
		local folder = models:FindFirstChild(entry.folder)
		local template = if folder then folder:FindFirstChild(entry.id) else nil
		if template and template:IsA("Model") then
			local copy: any = template:Clone()
			CollectionService:RemoveTag(copy, CarryConfig.Tag)
			for _, d in copy:GetDescendants() do
				CollectionService:RemoveTag(d, CarryConfig.Tag)
				if d:IsA("BasePart") then
					d.Anchored = true
					d.CanCollide = false
					d.CanTouch = false
				end
			end
			local base: Vector3 = spot.Position
			local lift: Vector3 = Vector3.new(0, spot.Size.Y / 2 + 1.5, 0)
			copy:PivotTo(CFrame.new(base + lift) * copy:GetPivot().Rotation)
			copy.Parent = display
		end
	end
end

local function assign(player: Player)
	for _, plot in plots() do
		if taken[plot] == nil then
			taken[plot] = player
			plotOf[player] = plot
			player:SetAttribute("Plot", plot.Name)
			task.spawn(function()
				for _ = 1, 100 do
					if DataService.Get(player) then
						break
					end
					task.wait(0.2)
				end
				refresh(player)
			end)
			return
		end
	end
end

local function release(player: Player)
	local plot = plotOf[player]
	if plot then
		clearDisplay(plot)
		plot:SetAttribute("HollowPets", "")
		local sign: any = plot:FindFirstChild("NameSign")
		local label: any = if sign then sign:FindFirstChildWhichIsA("TextLabel", true) else nil
		if label then
			label.Text = "Free plot"
		end
		taken[plot] = nil
		plotOf[player] = nil
	end
end

-- Init: nothing to set up. Must not yield.
function ShowcaseService:Init() end

-- Start: hands out plots as dogs join and refreshes the display when the collection grows.
function ShowcaseService:Start()
	Players.PlayerAdded:Connect(assign)
	Players.PlayerRemoving:Connect(release)
	for _, player in Players:GetPlayers() do
		assign(player)
	end
	task.spawn(function()
		-- the collection only grows after a run, so a slow poll is enough
		while true do
			task.wait(15)
			for player in plotOf do
				refresh(player)
			end
		end
	end)
end

return ShowcaseService
