--!strict
-- SeaEelService: the ghost eel of the lighthouse sea (Config/SeaEel). The server picks who it leaps at and splashes them; every client
-- draws the ring and the leap from a marker part in Workspace.Live.SeaEel (Pets/SeaEelController), so no remote is needed.
--   * Only while a night is Running on one of its Maps, after the Lamplighter's calm start + StartAfter, never on a rookie night.
--   * Picks a dog at sea level (feet below SeaLevel) that is not by the boat, not a ghost and not just revived.
--   * The marker sits under that dog for Warning seconds; then any dog within Radius is splashed: drops what it carries, is pushed
--     away, and the splash is a loud noise (the Lamplighter comes to look).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.SeaEel)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local NoiseService = require(script.Parent.NoiseService)
local CarryService = require(script.Parent.CarryService)
local GhostService = require(script.Parent.GhostService)

local SeaEelService = {}

local nextLeap = 0 -- os.clock() of the next leap
local busy = false

local function folder(): Instance?
	local live = Workspace:FindFirstChild("Live")
	if live == nil then
		return nil
	end
	local f = live:FindFirstChild("SeaEel")
	if f == nil then
		f = Instance.new("Folder")
		f.Name = "SeaEel"
		f.Parent = live
	end
	return f
end

local function hullPosition(): Vector3?
	local map = Workspace:FindFirstChild("Map")
	local yard = if map then map:FindFirstChild("Yard") else nil
	local van = if yard then yard:FindFirstChild("Van") else nil
	local hull = if van then van:FindFirstChild("Hull") else nil
	return if hull and hull:IsA("BasePart") then hull.Position else nil
end

local function flat(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

-- A dog's root if it is in the map, alive, not a ghost and not in its revive grace.
local function dogRoot(player: Player): BasePart?
	if player:GetAttribute("InMap") ~= true or GhostService.isGhost(player) then
		return nil
	end
	local grace = player:GetAttribute("GraceUntil")
	if type(grace) == "number" and Workspace:GetServerTimeNow() < grace then
		return nil
	end
	local character = player.Character
	local humanoid: any = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if humanoid == nil or humanoid.Health <= 0 then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- The ground right under a point (ignoring dogs), or the point itself.
local function groundUnder(position: Vector3): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	local live = Workspace:FindFirstChild("Live")
	if live then
		table.insert(ignore, live)
	end
	params.FilterDescendantsInstances = ignore
	local hit = Workspace:Raycast(position + Vector3.new(0, 2, 0), Vector3.new(0, -14, 0), params)
	return if hit then hit.Position else position - Vector3.new(0, 3, 0)
end

local function active(): boolean
	if not Config.Enabled or Workspace:GetAttribute("RunState") ~= "Running" then
		return false
	end
	if not table.find(Config.Maps, tostring(Workspace:GetAttribute("RunMap"))) then
		return false
	end
	if Config.NoRookie and (Workspace:GetAttribute("RunRookie") == true or Workspace:GetAttribute("RunRookieStart") == true) then
		return false
	end
	local safe = Workspace:GetAttribute("LamplighterSafeUntil")
	return type(safe) == "number" and Workspace:GetServerTimeNow() >= safe + Config.StartAfter
end

local function rookie(): boolean
	return Workspace:GetAttribute("RunRookie") == true or Workspace:GetAttribute("RunRookieStart") == true
end

local function every(): number
	local e = if rookie() then Config.Rookie.Every else Config.Every
	return math.random(e[1], e[2])
end

local function splash(center: Vector3)
	NoiseService.Emit(center, Config.Noise, "SeaEel")
	for _, player in Players:GetPlayers() do
		local root = dogRoot(player)
		if root and flat(root.Position, center) <= Config.Radius and math.abs(root.Position.Y - center.Y) < 9 then
			CarryService.dropFor(player)
			local away = Vector3.new(root.Position.X - center.X, 0, root.Position.Z - center.Z)
			away = if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis
			root.AssemblyLinearVelocity = away * Config.Knock + Vector3.new(0, Config.Lift, 0)
			-- kept short: the longer toast was cut off at "Stay..." (playtest 2026-12-16)
			Net.Server.fire(player, "Notify", "Splash! Stay out of the glowing rings!", "Info")
		end
	end
end

local function leap()
	local candidates: { BasePart } = {}
	local hull = hullPosition()
	for _, player in Players:GetPlayers() do
		local root = dogRoot(player)
		if root and root.Position.Y - 3 < Config.SeaLevel and (hull == nil or flat(root.Position, hull) > Config.BoatSafe) then
			table.insert(candidates, root)
		end
	end
	if #candidates == 0 then
		return
	end
	local into = folder()
	if into == nil then
		return
	end
	local root = candidates[math.random(#candidates)]
	local spot = groundUnder(root.Position)
	local marker = Instance.new("Part")
	marker.Name = "EelStrike"
	marker.Anchored = true
	marker.CanCollide = false
	marker.CanQuery = false
	marker.CanTouch = false
	marker.Transparency = 1
	marker.Size = Vector3.new(1, 1, 1)
	marker.CFrame = CFrame.new(spot) * CFrame.Angles(0, math.random() * math.pi * 2, 0)
	local warning = if rookie() then Config.Rookie.Warning else Config.Warning
	marker:SetAttribute("Start", Workspace:GetServerTimeNow())
	marker:SetAttribute("Warning", warning)
	marker.Parent = into
	busy = true
	task.delay(warning, function()
		if marker.Parent ~= nil and active() then
			splash(spot)
		end
		task.delay(Config.Leap + 0.5, function()
			marker:Destroy()
			busy = false
		end)
	end)
end

function SeaEelService:Init() end

function SeaEelService:Start()
	local wasActive = false
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		local on = active()
		if on and not wasActive then
			nextLeap = now + every() * 0.5 -- the first one comes a little sooner
		end
		wasActive = on
		if not on then
			local f = Workspace:FindFirstChild("Live") and (Workspace :: any).Live:FindFirstChild("SeaEel")
			if f and #f:GetChildren() > 0 and Workspace:GetAttribute("RunState") ~= "Running" then
				f:ClearAllChildren()
				busy = false
			end
			return
		end
		if not busy and now >= nextLeap then
			nextLeap = now + every()
			leap()
		end
	end)
end

return SeaEelService
