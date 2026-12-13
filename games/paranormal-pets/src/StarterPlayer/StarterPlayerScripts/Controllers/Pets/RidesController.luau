--!strict
-- RidesController: turns the carnival's rides on YOUR screen every frame, smoothly (Pets/RidesService moves them on the server a
-- few times a second; Pets/Rides is the shared maths, and Workspace attribute RideT0 the shared clock). Riding cages and the pets
-- still locked in them (attribute RideSlot) ride along. Looks only: the server decides where every lock is. Also says the
-- midnight parade lines (Pets/ParadeService).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Cages = require(ReplicatedStorage.Shared.Config.Cages)
local MapPlaces = require(ReplicatedStorage.Shared.Pets.MapPlaces)
local Rides = require(ReplicatedStorage.Shared.Pets.Rides)
local HudLine = require(ReplicatedStorage.Shared.UI.HudLine)
local Players = game:GetService("Players")

local RidesController = {}

local set: Rides.Set? = nil
local setFor: number? = nil -- the RideT0 the set was read for

-- Init: nothing to set up. Must not yield.
function RidesController:Init() end

function RidesController:Start()
	-- the midnight parade's lines (Pets/ParadeService)
	local player = Players.LocalPlayer
	local said = false
	RunService.Heartbeat:Connect(function()
		local parade = Workspace:GetAttribute("Parade")
		local words: string? = nil
		if player:GetAttribute("InMap") == true then
			if parade == "Warn" then
				words = "The midnight parade is coming!"
			elseif parade == "On" and player:GetAttribute("OnFloat") == true then
				words = "Riding the parade! Jump off near the train!"
			elseif parade == "On" then
				words = "The parade! Dodge the floats, or jump on for a fast ride!"
			end
		end
		if words then
			HudLine.set("Map", words, Color3.fromRGB(255, 214, 90))
			said = true
		elseif said then
			HudLine.clear("Map")
			said = false
		end
	end)
	RunService.RenderStepped:Connect(function()
		local t0 = Workspace:GetAttribute("RideT0")
		if type(t0) ~= "number" then
			set, setFor = nil, nil
			return
		end
		if set == nil or setFor ~= t0 then
			local model = MapPlaces.landModel("Carnival")
			if model == nil or model.Parent == nil then
				return
			end
			local found = Rides.find(model, false)
			if found.wheel == nil and found.carousel == nil then
				return -- not streamed in yet, or the server hasn't marked the pieces
			end
			set, setFor = found, t0
		end
		local s = set :: Rides.Set
		local t = Workspace:GetServerTimeNow() - t0
		Rides.pose(s, t)
		local live = Workspace:FindFirstChild("Live")
		local cages = if live then live:FindFirstChild(Cages.FolderName) else nil
		if cages then
			for _, cage in cages:GetChildren() do
				local slot = cage:GetAttribute("RideSlot")
				if type(slot) == "string" and cage:IsA("Model") then
					local cf = Rides.slot(s, slot, t)
					if cf then
						cage:PivotTo(cf)
					end
				end
			end
		end
		local items = if live then live:FindFirstChild("Items") else nil
		if items then
			for _, item in items:GetChildren() do
				local slot = item:GetAttribute("RideSlot")
				local rel = item:GetAttribute("RideRel")
				if type(slot) == "string" and typeof(rel) == "CFrame" and item:IsA("Model") and item:GetAttribute(Cages.CagedAttribute) == true then
					local cf = Rides.slot(s, slot, t)
					if cf then
						item:PivotTo(cf * rel)
					end
				end
			end
		end
	end)
end

return RidesController
