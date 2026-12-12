--!strict
-- WaterController: drifts the pixel sea textures (Config/Water). Pure looks, client only.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.Water)

local WaterController = {}

local function findSea(): Instance?
	local node: Instance = Workspace
	for _, name in Config.SeaPath do
		local nextNode = node:WaitForChild(name, 30)
		if not nextNode then
			return nil
		end
		node = nextNode
	end
	return node
end

function WaterController:Init() end

function WaterController:Start()
	if not Config.Enabled then
		return
	end
	task.spawn(function()
		local sea = findSea()
		if not sea then
			return
		end
		local layers: { { tex: Texture, speed: Vector2 } } = {}
		for _, layer in Config.Layers do
			local t = sea:FindFirstChild(layer.Name)
			if t and t:IsA("Texture") then
				table.insert(layers, { tex = t, speed = layer.Speed })
			end
		end
		if #layers == 0 then
			return
		end
		local clock, acc = 0, 0
		RunService.Heartbeat:Connect(function(dt)
			clock += dt
			acc += dt
			if acc < Config.FrameStep then
				return
			end
			acc = 0
			for _, l in layers do
				local spanU, spanV = l.tex.StudsPerTileU, l.tex.StudsPerTileV
				l.tex.OffsetStudsU = (clock * l.speed.X) % spanU
				l.tex.OffsetStudsV = (clock * l.speed.Y) % spanV
			end
		end)
	end)
end

return WaterController
