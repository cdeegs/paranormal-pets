--!strict
-- sim/SimHarness: a fake SimKit place for server sims (tests/sim/SimKit.sim and a game's match spec, e.g.
-- games/steal-a-comet). It authors what the world builder would (tagged plots with Slot_NN / Base / Claim / Spawn /
-- CollectPad / LockButton / Laser parts, a SimKitConveyor path, ReplicatedStorage.SimKit.Units templates with a
-- CarryWeld and Steal/Sell prompts, ServerStorage.SimKit.Pool), boots the services like Main.server, and gives players
-- a character whose HumanoidRootPart a spec can move. Standalone only (needs tests/stubs/Engine); never in Studio.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Engine = require("../stubs/Engine")
local Boot = require(ReplicatedStorage.Shared.Boot)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Config = require(ReplicatedStorage.Shared.Config.SimKit)
local Plots = require(ReplicatedStorage.Shared.SimKit.Plots)

type Any = any

local Harness = {}

local function part(parent: Any, name: string, x: number, y: number, z: number): Any
	local p = Instance.new("Part")
	p.Name = name
	p.Position = Vector3.new(x, y, z)
	p.Size = Vector3.new(4, 1, 4)
	p.Anchored = true
	p.CanCollide = true
	p.Transparency = 0
	p.Parent = parent
	return p
end

local function folder(parent: Any, name: string): Any
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

local function prompt(parent: Any, action: string): Any
	local pr = Instance.new("ProximityPrompt")
	pr.Name = action .. "Prompt"
	pr:SetAttribute("SimAction", action)
	pr:AddTag("SimKitPrompt")
	pr.Parent = parent
	return pr
end

-- Plot i sits at x = 100 * i; slots along z = 10; the conveyor runs along z = 300 from x = 0 to x = 900.
function Harness.world(plotCount: number)
	local plots = folder(workspace, "Plots")
	for i = 1, plotCount do
		local plot = Instance.new("Model")
		plot.Name = "Plot_" .. i
		plot:SetAttribute("PlotId", i)
		plot:AddTag(Config.Plots.Tag)
		local x = i * 100
		part(plot, "Base", x, 0, 0)
		part(plot, "Claim", x, 0, 0)
		part(plot, "Spawn", x, 0, -20)
		part(plot, "CollectPad", x, 0, -10)
		part(plot, "LockButton", x + 6, 0, -10)
		part(plot, "Laser1", x, 5, -15).Transparency = 1
		for s = 1, Config.Slots.Max do
			part(plot, Plots.slotName(Config.Plots.SlotPrefix, s), x - 30 + s * 4, 0, 10):SetAttribute("Slot", s)
		end
		folder(plot, "Units")
		folder(plot, "Build")
		plot.Parent = plots
	end
	local path = Instance.new("Model")
	path.Name = "Conveyor"
	path:AddTag("SimKitConveyor")
	part(path, "WP_01", 0, 0, 300)
	part(path, "WP_02", 900, 0, 300)
	folder(path, "Belt")
	path.Parent = workspace
	local root = folder(ReplicatedStorage, "SimKit")
	local units = folder(root, "Units")
	for id, def in Config.Units do
		local m = Instance.new("Model")
		m.Name = def.Model or id
		local body = part(m, "Body", 0, 0, 0)
		body.Anchored = true
		local weld = Instance.new("WeldConstraint")
		weld.Name = "CarryWeld"
		weld.Parent = m
		prompt(m, "BuyUnit")
		prompt(m, "StealUnit")
		prompt(m, "SellUnit")
		m.Parent = units
	end
	folder(folder(ServerStorage, "SimKit"), "Pool")
end

-- Boots the services in Main.server ORDER. core = false when tests/sim/Server.sim already booted the kit services
-- (it runs first in tests/run.luau); a game's spec under check.py --game boots everything (core = true).
function Harness.boot(core: boolean): { [string]: Any }
	if core then
		local _summary: string = require("../../tools/build_remotes")
		Net.Server.boot()
	end
	local entries: { Boot.Entry } = {}
	local function add(name: string, module: Any)
		table.insert(entries, { name = name, module = module })
	end
	if core then
		add("FlagService", require(ServerScriptService.Services.FlagService))
		add("SoftShutdown", require(ServerScriptService.Services.SoftShutdown))
		add("DataService", require(ServerScriptService.Services.DataService))
		add("AnalyticsService", require(ServerScriptService.Services.AnalyticsService))
		add("EconomyService", require(ServerScriptService.Services.EconomyService))
		add("PurchaseService", require(ServerScriptService.Services.PurchaseService))
		add("PassService", require(ServerScriptService.Services.PassService))
	end
	add("SimKit/PlotService", require(ServerScriptService.Services.SimKit.PlotService))
	add("SimKit/UnitService", require(ServerScriptService.Services.SimKit.UnitService))
	add("SimKit/ShopService", require(ServerScriptService.Services.SimKit.ShopService))
	add("SimKit/ConveyorService", require(ServerScriptService.Services.SimKit.ConveyorService))
	add("SimKit/StealService", require(ServerScriptService.Services.SimKit.StealService))
	add("SimKit/ProgressService", require(ServerScriptService.Services.SimKit.ProgressService))
	local failures = Boot.phases(entries, { "Init", "Start" }, function(_line: string) end)
	assert(#failures == 0, "SimKit boot failed: " .. table.concat(failures, " | "))
	local out: { [string]: Any } = {}
	for _, e in entries do
		out[(string.gsub(e.name, "^SimKit/", ""))] = e.module
	end
	out.DataService = require(ServerScriptService.Services.DataService)
	out.EconomyService = require(ServerScriptService.Services.EconomyService)
	out.AnalyticsService = require(ServerScriptService.Services.AnalyticsService)
	return out
end

-- A player with a character standing at (x, 0, z).
function Harness.join(userId: number, name: string, x: number, z: number): Any
	local player = Engine.addPlayer(userId, name)
	local character = Instance.new("Model")
	character.Name = name
	local root = part(character, "HumanoidRootPart", x, 3, z)
	root.Anchored = false
	local humanoid = Instance.new("Humanoid")
	humanoid.Name = "Humanoid"
	humanoid.WalkSpeed = 16
	humanoid.Health = 100
	humanoid.Parent = character
	character.Parent = workspace
	player.Character = character
	player.CharacterAdded:Fire(character)
	return player
end

function Harness.move(player: Any, x: number, z: number)
	player.Character.HumanoidRootPart.Position = Vector3.new(x, 3, z)
end

function Harness.moveTo(player: Any, target: Any)
	local p = if target.Position then target.Position else target:GetPivot().Position
	Harness.move(player, p.X, p.Z)
end

function Harness.walkSpeed(player: Any): number
	return player.Character.Humanoid.WalkSpeed
end

-- Every warning line containing `fragment`.
function Harness.warned(fragment: string): boolean
	for _, line in Engine.warnings do
		if string.find(line, fragment, 1, true) then
			return true
		end
	end
	return false
end

-- Any "[Net] ... handler failed" warning (a handler error is a bug, never an expected refusal).
function Harness.handlerFailures(): { string }
	local out = {}
	for _, line in Engine.warnings do
		if string.find(line, "handler failed", 1, true) then
			table.insert(out, line)
		end
	end
	return out
end

return Harness
