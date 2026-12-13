--!strict
-- PetTraitService: one pet trait per map, so the pets carry the map's flavour (Config/MapRules.Traits, fun review 2026-12-13).
--   * Lighthouse, SCARED OF THE WATER: carry a pet down by the sea (feet under Water.NearY, or wading in the tide) and it gets more
--     and more scared; after Water.Seconds it wriggles out of your mouth. Get it up and away from the water and it calms down.
--   * Carnival, FLOATY: drop a pet (not a throw) and it floats up like a balloon and bobs there for Float.Hover seconds, still in reach.
--     Grab it before it floats home: then it is back in its cage (CageService.relock).
--   * Greenhouse, SLEEPY: sprint with a pet for Sleepy.Seconds in a row and it wakes up and squirms out. Walk and it dozes off again.
-- Your screen gets Player attributes PetWorry (0..1) and PetTrait ("Water", "Sleepy"), which Pets/PetTraitController shows; a pet that
-- squirms free also says so (Notify). Relics and lanterns have no trait.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.MapRules)
local CarryConfig = require(ReplicatedStorage.Shared.Config.Carry)
local Creatures = require(ReplicatedStorage.Shared.Config.Creatures)
local Cages = require(ReplicatedStorage.Shared.Config.Cages)
local MapRules = require(ReplicatedStorage.Shared.Pets.MapRules)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local CarryService = require(script.Parent.CarryService)
local CageService = require(script.Parent.CageService)
local DogService = require(script.Parent.DogService)

local PetTraitService = {}

local TR = Config.Traits
local mapId = ""
local active = false
local worry: { [Player]: number } = {}
local carriedBy: { [any]: number } = {} -- pet -> who held it last frame (to see a drop)
local floating: { [any]: { tween: Tween?, home: number } } = {} -- carnival pets floating after a drop, and when they float home
local nextStep = 0

local function isPet(item: any): boolean
	local id = item:GetAttribute(CarryConfig.ItemIdAttribute)
	return type(id) == "string" and Creatures.ById[id] ~= nil
end

local function setWorry(player: Player, value: number, trait: string?)
	local shown = math.floor(value * 10 + 0.5) / 10
	if player:GetAttribute("PetWorry") ~= (if shown > 0 then shown else nil) then
		player:SetAttribute("PetWorry", if shown > 0 then shown else nil)
	end
	if player:GetAttribute("PetTrait") ~= trait then
		player:SetAttribute("PetTrait", trait)
	end
end

-- Water (lighthouse) and Sleepy (greenhouse): the carried pet's worry, and a squirm-free at 1.
local function stepCarriers(dt: number)
	for _, player in Players:GetPlayers() do
		local item = CarryService.carriedItem(player)
		local character = player.Character
		local root: any = if character then character:FindFirstChild("HumanoidRootPart") else nil
		local humanoid: any = if character then character:FindFirstChildOfClass("Humanoid") else nil
		if item == nil or root == nil or humanoid == nil or not isPet(item) then
			worry[player] = nil
			setWorry(player, 0, nil)
			continue
		end
		local trait: string? = nil
		local upset = false
		local seconds, calm = 1, 1
		if mapId == TR.Water.Map then
			trait = "Water"
			local feet = root.Position.Y - root.Size.Y / 2 - humanoid.HipHeight
			upset = (feet < TR.Water.NearY or player:GetAttribute("Wading") == true) and humanoid.SeatPart == nil
			seconds, calm = TR.Water.Seconds, TR.Water.Calm
		elseif mapId == TR.Sleepy.Map then
			trait = "Sleepy"
			upset = DogService.isSprinting(player)
			seconds, calm = TR.Sleepy.Seconds, TR.Sleepy.Calm
		end
		if trait == nil then
			setWorry(player, 0, nil)
			continue
		end
		local w = MapRules.worry(worry[player] or 0, upset, dt, seconds, calm)
		worry[player] = w
		setWorry(player, w, trait)
		if w >= 1 then
			worry[player] = 0
			setWorry(player, 0, trait)
			CarryService.dropFor(player)
			Net.Server.fire(player, "Notify", if trait == "Water" then "Your pet got scared of the water and wriggled free!"
				else "Your pet woke up and squirmed free! Walk, don't run.", "Info")
		end
	end
end

-- Floaty (carnival): a pet that was just dropped floats up, bobs, then floats home to its cage.
local function startFloat(item: any)
	local body = item.PrimaryPart
	if body == nil or floating[item] then
		return
	end
	body.Anchored = true
	body.AssemblyLinearVelocity = Vector3.zero
	local goal = item:GetPivot() + Vector3.new(0, TR.Float.Rise, 0)
	local value = Instance.new("CFrameValue")
	value.Value = item:GetPivot()
	local conn = value.Changed:Connect(function(cf: CFrame)
		if item.Parent and item:GetAttribute(CarryConfig.CarriedByAttribute) == nil then
			item:PivotTo(cf)
		end
	end)
	local tween = TweenService:Create(value, TweenInfo.new(TR.Float.RiseSeconds, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { Value = goal })
	tween.Completed:Connect(function()
		conn:Disconnect()
		value:Destroy()
	end)
	tween:Play()
	item:SetAttribute("Floating", true) -- every screen: a balloon string and a bob (Pets/PetTraitController)
	floating[item] = { tween = tween, home = os.clock() + TR.Float.RiseSeconds + TR.Float.Hover }
end

local function stepFloaters()
	local now = os.clock()
	for item, f in floating do
		if item.Parent == nil or item:GetAttribute(CarryConfig.CarriedByAttribute) ~= nil then
			floating[item] = nil -- banked, cleared or grabbed (the grab un-anchors it)
			if item.Parent then
				item:SetAttribute("Floating", nil)
			end
		elseif now >= f.home then
			floating[item] = nil
			item:SetAttribute("Floating", nil)
			if not CageService.relock(item) and item.PrimaryPart then
				item.PrimaryPart.Anchored = false -- no cage to go back to: it just drifts down
			end
		end
	end
end

local function stepDrops()
	local live = Workspace:FindFirstChild("Live")
	local items = if live then live:FindFirstChild("Items") else nil
	if items == nil then
		return
	end
	for _, item in items:GetChildren() do
		local by = item:GetAttribute(CarryConfig.CarriedByAttribute)
		local was = carriedBy[item]
		carriedBy[item] = if type(by) == "number" then (by :: number) else nil
		if was ~= nil and by == nil and mapId == TR.Float.Map and isPet(item) and item:GetAttribute("Thrown") ~= true
			and item:GetAttribute(Cages.CagedAttribute) ~= true then
			startFloat(item)
		end
	end
	for item in carriedBy do
		if item.Parent == nil then
			carriedBy[item] = nil
		end
	end
end

local function step(dt: number)
	if not active or Workspace:GetAttribute("RunState") ~= "Running" then
		return
	end
	stepCarriers(dt)
	local now = os.clock()
	if now >= nextStep then
		nextStep = now + 0.1
		stepDrops()
		stepFloaters()
	end
end

-- A night starts: this map's trait is on.
function PetTraitService.startNight(onMap: string)
	PetTraitService.endNight()
	active = TR.Enabled
	mapId = onMap
end

function PetTraitService.endNight()
	active = false
	mapId = ""
	table.clear(worry)
	table.clear(carriedBy)
	table.clear(floating)
	for _, player in Players:GetPlayers() do
		player:SetAttribute("PetWorry", nil)
		player:SetAttribute("PetTrait", nil)
	end
end

-- Init: nothing to set up. Must not yield.
function PetTraitService:Init() end

function PetTraitService:Start()
	RunService.Heartbeat:Connect(step)
	Players.PlayerRemoving:Connect(function(player: Player)
		worry[player] = nil
	end)
end

return PetTraitService
