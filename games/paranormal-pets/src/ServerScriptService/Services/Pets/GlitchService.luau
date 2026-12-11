--!strict
-- GlitchService: the GL1TCH Kitten event (Batch 8).
--   * Each run the Secret creature can appear (Config/Expedition.Glitch.SpawnChance) at a marker in Workspace.Spawns.Glitch.
--   * The moment someone GRABS it: the exits lock (Map.House.ExitBlocker turns solid), a glitch portal opens (Map.House.Portal), a
--     45 second timer starts, the Lamplighter gets faster (x1.25) and hears the grab from far away.
--   * Carry (or toss) the Kitten into the portal before the timer ends and it escapes: banked for 500 coins, its Form unlocks, the exits open.
--   * Out of time and it glitches away: the Kitten is gone and whoever holds it becomes a ghost.
--   * The event state is Workspace attributes (GlitchActive, GlitchEndsAt, GlitchResult) so every screen and late joiner sees it.
--   ExpeditionService calls onRunStart() and onRunEnd(). All the numbers are in Config/Expedition.Glitch.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CarryConfig = require(ReplicatedStorage.Shared.Config.Carry)
local Creatures = require(ReplicatedStorage.Shared.Config.Creatures)
local Expedition = require(ReplicatedStorage.Shared.Config.Expedition)
local BankRules = require(ReplicatedStorage.Shared.Pets.BankRules)
local GlitchRules = require(ReplicatedStorage.Shared.Pets.GlitchRules)
local CarryService = require(script.Parent.CarryService)
local FormService = require(script.Parent.FormService)
local GhostService = require(script.Parent.GhostService)
local LamplighterService = require(script.Parent.LamplighterService)
local NoiseService = require(script.Parent.NoiseService)
local SquadPoolService = require(script.Parent.SquadPoolService)

local KITTEN_ID = "GlitchKitten"

local GlitchService = {}

local kitten: Model? = nil
local active = false
local endsAt = 0
local used = false -- the event happens once per run

-- Returns Workspace.Map.House.<name>, or nil if the house isn't built.
local function houseThing(name: string): BasePart?
	local map = Workspace:FindFirstChild("Map")
	local house = if map then map:FindFirstChild("House") else nil
	local thing = if house then house:FindFirstChild(name) else nil
	return if thing and thing:IsA("BasePart") then (thing :: BasePart) else nil
end

-- Locks or unlocks the front door (a see-through barrier that turns solid) and opens or closes the portal.
local function setDoors(locked: boolean)
	local blocker = houseThing("ExitBlocker")
	if blocker then
		blocker.CanCollide = locked
		blocker.Transparency = if locked then 0.5 else 1
	end
	local portal = houseThing("Portal")
	if portal then
		portal:SetAttribute("Open", locked) -- the client draws the glow; the server only says if it is open
	end
end

-- Clears the event: doors, speed, attributes. `result` is "Escaped", "Lost" or nil (a plain reset).
local function finish(result: string?)
	active = false
	setDoors(false)
	LamplighterService.setGlitch(false)
	Workspace:SetAttribute("GlitchActive", false)
	Workspace:SetAttribute("GlitchEndsAt", 0)
	Workspace:SetAttribute("GlitchResult", result or "")
	if result then
		task.delay(5, function()
			if Workspace:GetAttribute("GlitchResult") == result then
				Workspace:SetAttribute("GlitchResult", "")
			end
		end)
	end
end

-- Starts the event: someone grabbed the Kitten.
local function start(item: Model)
	active = true
	used = true
	endsAt = Workspace:GetServerTimeNow() + Expedition.Glitch.PortalSeconds
	setDoors(true)
	LamplighterService.setGlitch(true)
	Workspace:SetAttribute("GlitchActive", true)
	Workspace:SetAttribute("GlitchEndsAt", endsAt)
	Workspace:SetAttribute("GlitchResult", "")
	local root = item.PrimaryPart
	if root then
		NoiseService.Emit(root.Position, Expedition.Glitch.AlertRadius, "Glitch") -- the Lamplighter hears it
	end
end

-- The Kitten reached the portal: bank it (500 coins, unlocks its Form) and open the exits.
local function escape(item: Model)
	local carrierId = item:GetAttribute(CarryConfig.CarriedByAttribute)
	local carrier = if type(carrierId) == "number" then Players:GetPlayerByUserId(carrierId) else nil
	if carrier then
		CarryService.consume(carrier)
	else
		item:Destroy()
	end
	kitten = nil
	local value = BankRules.valueOf(KITTEN_ID)
	if value then
		SquadPoolService.add(value, KITTEN_ID)
		FormService.onBanked(KITTEN_ID)
	end
	finish("Escaped")
end

-- Time ran out: the Kitten glitches away, and whoever holds it becomes a ghost.
local function lose(item: Model)
	local carrierId = item:GetAttribute(CarryConfig.CarriedByAttribute)
	local carrier = if type(carrierId) == "number" then Players:GetPlayerByUserId(carrierId) else nil
	if carrier then
		CarryService.consume(carrier)
		GhostService.makeGhost(carrier)
	else
		item:Destroy()
	end
	kitten = nil
	finish("Lost")
end

-- Runs every frame: starts the event on the first grab, then watches the portal and the clock.
local function onFrame()
	local item = kitten
	if item == nil or item.Parent == nil then
		if active then
			finish("Lost") -- the Kitten vanished some other way (the run ended)
		end
		kitten = nil
		return
	end
	if not active then
		if not used and item:GetAttribute(CarryConfig.CarriedByAttribute) ~= nil then
			start(item)
		end
		return
	end
	local root = item.PrimaryPart
	local portal = houseThing("Portal")
	if root and portal then
		local flat = Vector3.new(root.Position.X - portal.Position.X, 0, root.Position.Z - portal.Position.Z).Magnitude
		if GlitchRules.escaped(flat) then
			escape(item)
			return
		end
	end
	if GlitchRules.timeUp(endsAt, Workspace:GetServerTimeNow()) then
		lose(item)
	end
end

-- A new run: puts the Kitten at a random glitch marker (if the dice say so) and resets the event.
function GlitchService.onRunStart()
	GlitchService.onRunEnd()
	used = false
	if math.random() > Expedition.Glitch.SpawnChance then
		return
	end
	local spawns = Workspace:FindFirstChild("Spawns")
	local folder = if spawns then spawns:FindFirstChild("Glitch") else nil
	local models = ReplicatedStorage:FindFirstChild("Models")
	local creatures = if models then models:FindFirstChild("Creatures") else nil
	local template = if creatures then creatures:FindFirstChild(KITTEN_ID) else nil
	local live = Workspace:FindFirstChild("Live")
	local items = if live then live:FindFirstChild("Items") else nil
	if folder == nil or template == nil or items == nil then
		warn("[GlitchService] the Kitten can't spawn: run builders 10_pets_layout, 60_test_items and 80_house")
		return
	end
	local markers = folder:GetChildren()
	if #markers == 0 then
		return
	end
	local marker = markers[math.random(#markers)]
	local copy: any = template:Clone()
	local kittenScale = (Creatures.ById.GlitchKitten and Creatures.ById.GlitchKitten.Scale or 1) * Creatures.WorldScale
	if kittenScale ~= 1 then
		copy:ScaleTo(copy:GetScale() * kittenScale) -- real size (Config/Creatures.Scale)
	end
	copy:PivotTo(CFrame.new((marker :: BasePart).Position + Vector3.new(0, 1.5, 0)))
	copy.Parent = items
	kitten = copy :: Model
end

-- The run is over (or restarting): remove the Kitten and reset the doors and speed.
function GlitchService.onRunEnd()
	if kitten then
		kitten:Destroy()
		kitten = nil
	end
	finish(nil)
end

-- Init: the starting attributes. Must not yield.
function GlitchService:Init()
	Workspace:SetAttribute("GlitchActive", false)
	Workspace:SetAttribute("GlitchEndsAt", 0)
	Workspace:SetAttribute("GlitchResult", "")
end

-- Start: the per-frame watch.
function GlitchService:Start()
	RunService.Heartbeat:Connect(onFrame)
end

return GlitchService
