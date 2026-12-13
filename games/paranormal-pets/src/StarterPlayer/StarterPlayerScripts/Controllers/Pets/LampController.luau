--!strict
-- LampController: spins the Lighthouse lamp. Map.House.Lighthouse.LampRotor is a model (bulb, cage, two long light beams) with a Pivot part at
-- its center; every frame we turn it around the up axis from its built position. Purely visual, so it runs on each client (nothing is sent).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local LampConfig = require(ReplicatedStorage.Shared.Config.Lamp)
local MapPlaces = require(ReplicatedStorage.Shared.Pets.MapPlaces)
local MapRules = require(ReplicatedStorage.Shared.Pets.MapRules)

local LampController = {}

local rotor: any? = nil
local axis = Vector3.zero -- the point the lamp turns around (the Pivot part, in world space)
local parts: { any } = {}
local origins: { CFrame } = {}
local angle = 0
local searchTimer = 0

-- Looks for the rotor (the map may stream in after we start). Returns true once it is found. Each part's built position is remembered;
-- every frame each one is turned around the Pivot's position (no dependence on the model's own pivot).
local function findRotor(): boolean
	if rotor ~= nil then
		return true
	end
	local map = Workspace:FindFirstChild("Map")
	local house = if map then map:FindFirstChild("House") else nil
	local lighthouse = if house then house:FindFirstChild("Lighthouse") else nil
	local found: any = if lighthouse then lighthouse:FindFirstChild("LampRotor") else nil
	local pivot: any = if found then found:FindFirstChild("Pivot") else nil
	if found == nil or pivot == nil then
		return false
	end
	axis = pivot.Position
	for _, child in found:GetChildren() do
		if child:IsA("BasePart") then
			local bp: any = child
			table.insert(parts, bp)
			table.insert(origins, bp.CFrame)
		end
	end
	rotor = found
	return true
end

-- The carnival (Map2.MoonlightCarnival) is put away on your screen unless tonight's map is the Carnival, so its lights never show on
-- the horizon from the Lighthouse sea (v135 review F13). Your screen only: the server still has it, and it comes back for a carnival night.
-- The same goes for every land map (Pets/MapPlaces.Land): the greenhouse too.
local stash: any = nil
local landModels: { [string]: any } = {}
local function showCarnival()
	for mapId, land in MapPlaces.Land do
		local want = MapPlaces.runMap() == mapId
		local folder = Workspace:FindFirstChild(land.Folder)
		if landModels[mapId] == nil then
			landModels[mapId] = if folder then folder:FindFirstChild(land.Model) else nil
		end
		local landModel = landModels[mapId]
		if landModel == nil or folder == nil then
			continue
		end
		if want and landModel.Parent ~= folder then
			landModel.Parent = folder
		elseif not want and landModel.Parent == folder then
			if stash == nil then
				stash = Instance.new("Folder")
				stash.Name = "HiddenCarnival"
				stash.Parent = ReplicatedStorage
			end
			landModel.Parent = stash
		end
	end
end

-- Init: nothing to set up. Must not yield.
function LampController:Init() end

-- Start: turns the lamp every frame.
function LampController:Start()
	showCarnival()
	Workspace:GetAttributeChangedSignal("RunMap"):Connect(showCarnival)
	Workspace:GetAttributeChangedSignal("RunState"):Connect(showCarnival)
	RunService.Heartbeat:Connect(function(dt: number)
		if rotor == nil then
			searchTimer += dt
			if searchTimer < 1 then
				return
			end
			searchTimer = 0
			if not findRotor() then
				return
			end
		end
		-- the turn comes from the server's clock, so every screen and the server (TideService: the beam hears a dog cranking a lock in
		-- the open) agree where the beams point
		angle = MapRules.beamAngle(Workspace:GetServerTimeNow(), LampConfig.SecondsPerTurn, 0)
		local turn = CFrame.new(axis) * CFrame.Angles(0, angle, 0) * CFrame.new(-axis)
		for i, bp in parts do
			bp.CFrame = turn * origins[i]
		end
	end)
end

return LampController
