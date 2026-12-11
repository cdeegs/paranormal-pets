--!strict
-- GhostController: what a ghost does on its own screen (Batch 6): ping, and everyone's poof and ping markers.
--   Ghosts: click (PC), tap (phone) or press R2 (gamepad: pings straight ahead of the camera) to ping that spot. Everyone in the
--   squad sees a glowing marker for Config/Expedition.Ghost.PingLifetime seconds. Only the server decides who may ping (ghosts only).
--   Poof: a soft white puff where a dog was caught (slow, a few particles: no flashing, no gore).
-- Markers clone ReplicatedStorage.Models.Effects.PingMarker (builder 70_effects).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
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

-- The "Caught!" beat on your own screen (v135 review F8): a soft white flash and a big word that pops in, so a catch is always
-- clear, then it fades out before "Back on your paws!" or the friend-rescue note. No red, no scare: a 7-12 year old should read it
-- as "oops", not a jumpscare.
local function caughtBeat()
	local gui: any = Instance.new("ScreenGui")
	gui.Name = "CaughtBeat"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 40
	local flash: any = Instance.new("Frame")
	flash:SetAttribute("Vox", "none")
	flash.BackgroundColor3 = Color3.new(1, 1, 1)
	flash.BackgroundTransparency = 0.45
	flash.BorderSizePixel = 0
	flash.Size = UDim2.fromScale(1, 1)
	flash.Parent = gui
	local word: any = Instance.new("TextLabel")
	word:SetAttribute("Vox", "none")
	word.BackgroundTransparency = 1
	word.AnchorPoint = Vector2.new(0.5, 0.5)
	word.Position = UDim2.fromScale(0.5, 0.4)
	word.Size = UDim2.fromScale(0.6, 0.16)
	word.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
	word.Text = "Caught!"
	word.TextScaled = true
	word.TextColor3 = Color3.fromRGB(235, 240, 255)
	word.TextStrokeColor3 = Color3.fromRGB(40, 30, 70)
	word.TextStrokeTransparency = 0
	word.Parent = gui
	local solo = true
	for _, p in Players:GetPlayers() do
		if p ~= player and p:GetAttribute("InMap") == true then
			solo = false
		end
	end
	local sub: any = word:Clone()
	sub.Text = if solo then "You'll be back in a moment" else "A friend can carry you home"
	sub.Position = UDim2.fromScale(0.5, 0.52)
	sub.Size = UDim2.fromScale(0.6, 0.06)
	sub.Parent = gui
	local scale: any = Instance.new("UIScale")
	scale.Scale = 0.5
	scale.Parent = word
	gui.Parent = player:WaitForChild("PlayerGui")
	TweenService:Create(flash, TweenInfo.new(0.7), { BackgroundTransparency = 1 }):Play()
	TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.delay(1.6, function()
		local out = TweenInfo.new(0.5)
		for _, label in { word, sub } do
			TweenService:Create(label, out, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
		task.wait(0.6)
		gui:Destroy()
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
		if userId == player.UserId and Workspace:GetAttribute("RunState") == "Running" then
			caughtBeat()
		end
	end)
end

return GhostController
