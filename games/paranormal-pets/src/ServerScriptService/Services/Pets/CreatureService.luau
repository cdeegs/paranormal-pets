--!strict
-- CreatureService: panicked creatures (Batch 3). A creature that is loose (not in a mouth, not flying through the
-- air) for RunBackDelay seconds runs back toward its home spot, its "room". Relics stay where they land.
-- Home = the position the creature first sat at (attribute `Home`); Batch 4's spawn points will set it.
-- The straight-line run is a placeholder: walls and pathfinding come with the house (Batch 4/5).
-- Spawning creatures and relics in the house is Batch 4.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CarryConfig = require(ReplicatedStorage.Shared.Config.Carry)
local Creatures = require(ReplicatedStorage.Shared.Config.Creatures)
local CarryRules = require(ReplicatedStorage.Shared.Pets.CarryRules)

local CreatureService = {}

local looseSince: { [Instance]: number } = {} -- when each creature last became loose (os.clock)

-- Runs one frame for one creature: starts the loose timer, and runs it home once the delay has passed.
local function stepCreature(item: any, now: number)
	local body = item.PrimaryPart
	local id = item:GetAttribute(CarryConfig.ItemIdAttribute)
	if body == nil or type(id) ~= "string" or Creatures.ById[id] == nil then
		return -- relics (and anything unknown) stay where they land
	end
	if item:GetAttribute("Home") == nil then
		item:SetAttribute("Home", body.Position) -- first time we see it: here is home
	end
	-- Held in a mouth or flying through the air: not loose.
	if item:GetAttribute(CarryConfig.CarriedByAttribute) ~= nil or item:GetAttribute("Thrown") == true then
		looseSince[item] = nil
		return
	end
	local since = looseSince[item]
	if since == nil then
		looseSince[item] = now
		return
	end
	local home: Vector3 = item:GetAttribute("Home")
	local toHome = Vector3.new(home.X - body.Position.X, 0, home.Z - body.Position.Z)
	if CarryRules.shouldRunBack(now - since, toHome.Magnitude) then
		local dir = toHome.Unit
		local speed = CarryConfig.Panic.RunBackSpeed
		-- Keep gravity (Y), set the sideways speed, and stop it tumbling.
		body.AssemblyLinearVelocity = Vector3.new(dir.X * speed, body.AssemblyLinearVelocity.Y, dir.Z * speed)
		body.AssemblyAngularVelocity = Vector3.zero
	end
end

-- Init: nothing to connect. Must not yield.
function CreatureService:Init() end

-- Start: the per-frame loop over every item tagged Grabbable.
function CreatureService:Start()
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		for _, item in CollectionService:GetTagged(CarryConfig.Tag) do
			stepCreature(item, now)
		end
	end)
end

return CreatureService
