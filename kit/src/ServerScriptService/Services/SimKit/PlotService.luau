--!strict
-- SimKit/PlotService: gives each loaded player one AUTHORED plot (Studio-first: plots are built at edit time, e.g. by
-- games/<slug>/builders/60_world.luau) and frees it when they leave. A plot is any instance tagged
-- Config/SimKit.Plots.Tag with attribute PlotId (1..N) and these authored parts (found by name, any depth):
--   Slot_01..Slot_NN (BasePart, attribute Slot)  Base (center part)  CollectPad  LockButton  Claim  Spawn
--   Units (Folder: unit models go here)  Build (Folder: optional ServerStorage.SimKit.<Plots.Template> clone)
-- Public state = attributes on the plot: OwnerUserId, OwnerName (StealService adds LockedUntil, LockTotal).
-- First free id wins (Steal a X). The character spawns at the plot's Spawn part. Boot ORDER: "SimKit/PlotService".
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Plots = require(ReplicatedStorage.Shared.SimKit.Plots)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local SimCore = require(script.Parent.SimCore)
local DataService = require(script.Parent.Parent.DataService)

local Config = SimCore.Config

export type Plot = {
	Id: number,
	Model: Instance,
	Slots: { [number]: BasePart },
	Base: BasePart?,
	CollectPad: BasePart?,
	LockButton: BasePart?,
	Claim: BasePart?,
	Spawn: BasePart?,
	Units: Instance?,
	Build: Instance?,
	Owner: Player?,
}

local PlotService = {}

local plots: { [number]: Plot } = {}
local ids: { number } = {}
local owners: { [number]: number } = {} -- plotId -> UserId
local byPlayer: { [Player]: Plot } = {}
local assignedSignal = Signal.new() -- (player, plot)
local releasedSignal = Signal.new() -- (player, plot)
local active = false

local function part(root: Instance, name: string): BasePart?
	local found = root:FindFirstChild(name, true)
	if found ~= nil and found:IsA("BasePart") then
		return found :: BasePart
	end
	return nil
end

local function scan(model: Instance): Plot?
	local id: unknown = model:GetAttribute("PlotId")
	if type(id) ~= "number" then
		warn(`[SimKit] {model:GetFullName()} is tagged {Config.Plots.Tag} but has no number attribute PlotId; skipped`)
		return nil
	end
	local slots: { [number]: BasePart } = {}
	for _, d in model:GetDescendants() do
		local slot = Plots.slotOf(Config.Plots.SlotPrefix, d.Name)
		if slot ~= nil and d:IsA("BasePart") then
			slots[slot] = d :: BasePart
		end
	end
	return {
		Id = id,
		Model = model,
		Slots = slots,
		Base = part(model, "Base"),
		CollectPad = part(model, "CollectPad"),
		LockButton = part(model, "LockButton"),
		Claim = part(model, "Claim"),
		Spawn = part(model, "Spawn"),
		Units = model:FindFirstChild("Units", true),
		Build = model:FindFirstChild("Build", true),
		Owner = nil,
	}
end

function PlotService.Get(player: Player): Plot?
	return byPlayer[player]
end

function PlotService.ById(id: number): Plot?
	return plots[id]
end

function PlotService.OwnerOf(id: number): Player?
	local plot = plots[id]
	return if plot then plot.Owner else nil
end

function PlotService.All(): { Plot }
	local out: { Plot } = {}
	for _, id in ids do
		table.insert(out, plots[id])
	end
	return out
end

function PlotService.OnAssigned(fn: (player: Player, plot: Plot) -> ()): Signal.Connection
	for player, plot in byPlayer do
		task.defer(fn, player, plot)
	end
	return assignedSignal:Connect(fn)
end

function PlotService.OnReleased(fn: (player: Player, plot: Plot) -> ()): Signal.Connection
	return releasedSignal:Connect(fn)
end

local function spawnAt(plot: Plot, character: Model?)
	local spawn = plot.Spawn
	if character == nil or spawn == nil then
		return
	end
	local p = spawn.Position
	character:PivotTo(CFrame.new(p.X, p.Y + 4, p.Z))
end

local function assign(player: Player)
	if byPlayer[player] ~= nil or player.Parent ~= Players then
		return
	end
	local id = Plots.pick(ids, owners)
	if id == nil then
		warn(`[SimKit] no free plot for {player.Name}: author as many plots as Players.MaxPlayers`)
		SimCore.notify(player, "Every base is taken. Please try another server!", "Bad")
		return
	end
	local plot = plots[id]
	plot.Owner = player
	owners[id] = player.UserId
	byPlayer[player] = plot
	plot.Model:SetAttribute("OwnerUserId", player.UserId)
	plot.Model:SetAttribute("OwnerName", player.DisplayName)
	local storage = ServerStorage:FindFirstChild("SimKit")
	local template = storage and storage:FindFirstChild(Config.Plots.Template)
	if template ~= nil and plot.Build ~= nil then
		local copy = template:Clone()
		copy:SetAttribute("SimKitClone", true)
		copy.Parent = plot.Build
	end
	player.CharacterAdded:Connect(function(character: Model)
		if byPlayer[player] == plot then
			task.defer(spawnAt, plot, character)
		end
	end)
	spawnAt(plot, player.Character)
	assignedSignal:Fire(player, plot)
end

local function release(player: Player)
	local plot = byPlayer[player]
	if plot == nil then
		return
	end
	byPlayer[player] = nil
	owners[plot.Id] = nil
	plot.Owner = nil
	plot.Model:SetAttribute("OwnerUserId", nil)
	plot.Model:SetAttribute("OwnerName", nil)
	if plot.Build ~= nil then
		for _, child in plot.Build:GetChildren() do
			if child:GetAttribute("SimKitClone") == true then
				child:Destroy()
			end
		end
	end
	releasedSignal:Fire(player, plot)
end

function PlotService.Init(_self: any)
	if not SimCore.installed() then
		SimCore.idleNote("PlotService")
		return
	end
	active = true
	for _, inst in CollectionService:GetTagged(Config.Plots.Tag) do
		local plot = scan(inst)
		if plot ~= nil then
			assert(plots[plot.Id] == nil, `[SimKit] two plots have PlotId {plot.Id}`)
			plots[plot.Id] = plot
			table.insert(ids, plot.Id)
		end
	end
	table.sort(ids)
end

function PlotService.Start(_self: any)
	if not active then
		return
	end
	DataService.OnLoaded(function(player: Player)
		assign(player)
	end)
	-- Released after SimKit services wrote their last state (they listen to DataService.OnReleasing).
	Players.PlayerRemoving:Connect(release)
end

return PlotService
