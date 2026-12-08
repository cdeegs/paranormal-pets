--!strict
-- GhostController: what a ghost does on its own screen (Batch 6): ping, and everyone's poof and ping markers.
--   Ghosts: click (PC), tap (phone) or press R2 (gamepad: pings straight ahead of the camera) to ping that spot. Everyone in the
--   squad sees a glowing marker for Config/Expedition.Ghost.PingLifetime seconds. Only the server decides who may ping (ghosts only).
--   Poof: a soft white puff where a dog was caught (slow, a few particles: no flashing, no gore).
-- Markers clone ReplicatedStorage.Models.Effects.PingMarker (builder 70_effects).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Expedition = require(ReplicatedStorage.Shared.Config.Expedition)
local Net = require(ReplicatedStorage.Shared.Net.Net)

local GhostController = {}

local player = Players.LocalPlayer

-- True while your own dog is a ghost (the server sets the attribute).
local function amGhost(): boolean
	return player:GetAttribute("Ghost") == true
end

-- Asks the server to ping the point under a screen position (or straight ahead of the camera if none).
local function pingAt(screen: Vector2?)
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	local ray: any
	if screen then
		ray = (camera :: any):ViewportPointToRay(screen.X, screen.Y)
	else
		ray = { Origin = camera.CFrame.Position, Direction = camera.CFrame.LookVector }
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local character = player.Character
	params.FilterDescendantsInstances = if character then { character :: any } else {}
	local hit = Workspace:Raycast(ray.Origin, ray.Direction * 300, params)
	if hit then
		Net.Client.fire("RequestPing", hit.Position + Vector3.new(0, 1, 0))
	end
end

-- Shows a ping marker where a ghost pinged.
local function showPing(position: Vector3)
	local effects = ReplicatedStorage:FindFirstChild("Models")
	local template: any = if effects then (effects :: any):FindFirstChild("Effects") else nil
	local marker: any = if template then template:FindFirstChild("PingMarker") else nil
	if marker == nil then
		return
	end
	local copy: any = marker:Clone()
	copy.Position = position
	copy.Parent = Workspace
	task.delay(Expedition.Ghost.PingLifetime, function()
		copy:Destroy()
	end)
end

-- Plays a soft puff where a dog became a ghost.
local function poof(userId: number)
	local other = Players:GetPlayerByUserId(userId)
	local character = if other then other.Character else nil
	local root: any = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if root == nil then
		return
	end
	local anchor: any = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(1, 1, 1)
	anchor.Position = root.Position
	anchor.Parent = Workspace
	local puff: any = Instance.new("ParticleEmitter")
	puff.Rate = 0
	puff.Lifetime = NumberRange.new(0.8, 1.2)
	puff.Speed = NumberRange.new(2, 5)
	puff.SpreadAngle = Vector2.new(180, 180)
	puff.Size = NumberSequence.new(2, 4)
	puff.Transparency = NumberSequence.new(0.3, 1)
	puff.Color = ColorSequence.new(Color3.fromRGB(235, 235, 255))
	puff.Parent = anchor
	puff:Emit(12)
	task.delay(2, function()
		anchor:Destroy()
	end)
end

-- Init: runs once when the client starts, before any Start. Must not yield.
function GhostController:Init() end

-- Start: input for ghosts and the squad-wide effects. May yield.
function GhostController:Start()
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed or not amGhost() then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			pingAt(Vector2.new(input.Position.X, input.Position.Y))
		elseif input.KeyCode == Enum.KeyCode.ButtonR2 then
			pingAt(nil)
		end
	end)
	Net.Client.on("PingPlaced", function(position: Vector3, _fromUserId: number)
		showPing(position)
	end)
	Net.Client.on("BecameGhost", function(userId: number)
		poof(userId)
	end)
end

return GhostController
