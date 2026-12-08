--!strict
-- CameraController: the third-person camera behind the dog (Batch 1). Roblox's own camera does the orbiting and
-- collision; we only set how far you can zoom and where it aims. Phones start a little further back (Config/Dog).
-- Everything is a number in Config/Dog.Camera. Never first person (MinZoom keeps the dog on screen).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local DogConfig = require(ReplicatedStorage.Shared.Config.Dog)

local CameraController = {}

local player = Players.LocalPlayer

-- Sets zoom limits and the aim point for this player and their current character.
local function apply()
	local cam = DogConfig.Camera
	local start = if UserInputService.TouchEnabled then cam.PhoneDistance else cam.Distance
	local p: any = player
	p.CameraMinZoomDistance = cam.MinZoom
	p.CameraMaxZoomDistance = start + cam.MaxZoomExtra
	local character = player.Character
	local h: any = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if h then
		h.CameraOffset = Vector3.new(0, cam.OffsetY, 0)
	end
end

-- Init: re-applies the camera whenever you spawn. Must not yield.
function CameraController:Init()
	player.CharacterAdded:Connect(function()
		task.defer(apply)
	end)
end

-- Start: applies it once for the character that already exists.
function CameraController:Start()
	apply()
end

return CameraController
