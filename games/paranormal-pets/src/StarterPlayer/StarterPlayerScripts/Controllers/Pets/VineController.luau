--!strict
-- VineController: the greenhouse's vine walls shrink away from a lantern's light and grow back (map 3). The server decides which wall is
-- open (GardenerService sets the Model attribute Open and the collision); this only plays the look on your screen: each vine block sinks
-- to a low stub on the floor (the blocks above it fade out), then stands back up. Vine walls carry the CollectionService tag "VineWall".
local CollectionService = game:GetService("CollectionService")
local TweenService = game:GetService("TweenService")

local Greenhouse = require(game:GetService("ReplicatedStorage").Shared.Config.Greenhouse)
local MapRulesConfig = require(game:GetService("ReplicatedStorage").Shared.Config.MapRules)
local HudLine = require(game:GetService("ReplicatedStorage").Shared.UI.HudLine)
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local MapPlaces = require(game:GetService("ReplicatedStorage").Shared.Pets.MapPlaces)

local VineController = {}

local TAG = "VineWall"
local STUB = 0.12 -- a shrunk vine is this much of its height

type Rest = { size: Vector3, cframe: CFrame, transparency: number }
local rest: { [BasePart]: Rest } = {}

local function show(model: Instance, instant: boolean)
	local open = model:GetAttribute("Open") == true
	-- a growing wall (Config/MapRules.Grow) grows shut slowly, so you see the garden closing in
	local growing = not open and model.Parent ~= nil and model.Parent.Name == MapRulesConfig.Grow.Folder
	local seconds = if instant then 0 elseif growing then MapRulesConfig.Grow.GrowSeconds else Greenhouse.Vines.ShrinkSeconds
	local info = TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local list: { BasePart } = {}
	local floor = math.huge
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			local part = d :: BasePart
			local was = rest[part]
			if was == nil then
				was = { size = part.Size, cframe = part.CFrame, transparency = part.Transparency }
				rest[part] = was
			end
			table.insert(list, part)
			floor = math.min(floor, was.cframe.Position.Y - was.size.Y / 2)
		end
	end
	for _, part in list do
		do
			local was = rest[part]
			local goal: { [string]: any }
			if open then
				local low = was.size.Y * STUB
				local bottom = was.cframe.Position.Y - was.size.Y / 2
				goal = {
					Size = Vector3.new(was.size.X, low, was.size.Z),
					CFrame = was.cframe + Vector3.new(0, floor + low / 2 - was.cframe.Position.Y, 0),
					-- a block hidden under the Blender art (transparency 1 at rest) stays hidden
					Transparency = if was.transparency >= 1 then 1 elseif bottom - floor < 0.5 then 0.35 else 1,
				}
			else
				goal = { Size = was.size, CFrame = was.cframe, Transparency = was.transparency }
			end
			TweenService:Create(part, info, goal):Play()
		end
	end
end

local function watch(model: Instance)
	model:GetAttributeChangedSignal("Open"):Connect(function()
		show(model, false)
	end)
	if model:GetAttribute("Open") == true then
		show(model, true)
	end
end

-- Init: nothing to set up. Must not yield.
function VineController:Init() end

function VineController:Start()
	for _, model in CollectionService:GetTagged(TAG) do
		watch(model)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(watch)
	-- the growing garden's warnings (GardenerService): "The vines are growing!", "Sprinklers!"
	local player = Players.LocalPlayer
	local GREEN = Color3.fromRGB(150, 255, 150)
	local said = false
	local spraying = false
	RunService.Heartbeat:Connect(function()
		-- the sprinkler heads (the map's Sprinklers folder) spray while they run
		local on = Workspace:GetAttribute("Sprinklers") == "On"
		if on ~= spraying then
			spraying = on
			local map = MapPlaces.landModel(MapRulesConfig.Grow.Map)
			local heads = if map then map:FindFirstChild("Sprinklers") else nil
			if heads then
				for _, d in heads:GetDescendants() do
					if d:IsA("ParticleEmitter") then
						d.Enabled = on
					end
				end
			end
		end
		local onMap = player:GetAttribute("InMap") == true and Workspace:GetAttribute("RunState") == "Running"
			and Workspace:GetAttribute("RunMap") == MapRulesConfig.Grow.Map
		local words: string? = nil
		if onMap then
			local sprinklers = Workspace:GetAttribute("Sprinklers")
			local growAt = Workspace:GetAttribute("VinesGrowAt")
			if sprinklers == "Warn" then
				words = "The sprinklers are coming on! Get out from behind the vines!"
			elseif sprinklers == "On" then
				words = "Sprinklers! The vines grow back fast!"
			elseif type(growAt) == "number" and growAt - Workspace:GetServerTimeNow() <= MapRulesConfig.Grow.Warn then
				words = "The vines are growing over a path!"
			end
		end
		if words then
			HudLine.set("Map", words, GREEN)
			said = true
		elseif said then
			HudLine.clear("Map")
			said = false
		end
	end)
end

return VineController
