--!strict
-- JuiceController: makes grabbing and banking feel good (Charlie's fun pass, Config/Fun.Juice). Your screen only.
--   * Bank: voxel coins burst from the bank spot and fly to the pool on the top bar, the pool number punches, the camera shakes a little.
--   * Grab: a small camera bump when your mouth closes on something.
--   JuiceController.coinBurst(count, fromWorld?) can be called by other controllers (the first-bank WOW uses a bigger burst).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Fun = require(ReplicatedStorage.Shared.Config.Fun)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local MapPlaces = require(ReplicatedStorage.Shared.Pets.MapPlaces)
local VoxelUI = require(ReplicatedStorage.Shared.UI.VoxelUI)
local DataController = require(script.Parent.Parent.DataController)

local JuiceController = {}

local player = Players.LocalPlayer
local layer: any = nil
local shakeLeft = 0
local shakeSize = 0
local lastOffset = Vector3.zero

local function reduceMotion(): boolean
	local settings: any = DataController.Get("Settings") -- the Settings panel's Reduce Flashing switch also calms the shake and the coins
	return settings ~= nil and settings.ReduceFlashing == true
end

-- Shakes the camera for a moment (size in studs). Bigger shakes win over smaller ones still running.
function JuiceController.shake(size: number)
	if reduceMotion() then
		return
	end
	shakeSize = math.max(shakeSize * (shakeLeft / 0.35), size)
	shakeLeft = 0.35
end

local function poolLabel(): any
	local gui = player:FindFirstChild("PlayerGui")
	local hud = if gui then gui:FindFirstChild("RunHUD") else nil
	local bar = if hud then hud:FindFirstChild("Bar") else nil
	return if bar then bar:FindFirstChild("Pool") else nil
end

-- A quick scale punch on a gui (made once per gui as a UIScale named JuicePunch).
local function punch(gui: any)
	if gui == nil then
		return
	end
	local scale: any = gui:FindFirstChild("JuicePunch")
	if scale == nil then
		scale = Instance.new("UIScale")
		scale.Name = "JuicePunch"
		scale.Parent = gui
	end
	scale.Scale = 1.25
	TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

-- Voxel coins fly from a world point (default: the bank spot) to the pool on the top bar.
function JuiceController.coinBurst(count: number, fromWorld: Vector3?)
	local target = poolLabel()
	local camera: any = Workspace.CurrentCamera
	if layer == nil or camera == nil then
		return
	end
	local zone = MapPlaces.bankZone()
	local world = fromWorld or (if zone then zone.Position + Vector3.new(0, 4, 0) else nil)
	local viewport = camera.ViewportSize
	local start = Vector2.new(viewport.X / 2, viewport.Y * 0.6)
	if world then
		local p, onScreen = camera:WorldToViewportPoint(world)
		if onScreen then
			start = Vector2.new(p.X, p.Y)
		end
	end
	local finish = if target then target.AbsolutePosition + target.AbsoluteSize / 2 else Vector2.new(viewport.X / 2, 30)
	if reduceMotion() then
		punch(target)
		return
	end
	for i = 1, math.clamp(count, 1, 30) do
		task.delay((i - 1) * 0.04, function()
			local coin: any = VoxelUI.icon("coin", layer, 34)
			if coin == nil then
				coin = Instance.new("Frame")
				coin.BackgroundColor3 = Color3.fromRGB(255, 214, 90)
				coin.Size = UDim2.fromOffset(18, 18)
				local c: any = Instance.new("UICorner")
				c.CornerRadius = UDim.new(1, 0)
				c.Parent = coin
				coin.Parent = layer
			end
			coin.AnchorPoint = Vector2.new(0.5, 0.5)
			-- burst out first, then fly to the counter
			local angle = math.random() * math.pi * 2
			local burst = start + Vector2.new(math.cos(angle), math.sin(angle)) * math.random(40, 90)
			coin.Position = UDim2.fromOffset(start.X, start.Y)
			local out = TweenService:Create(coin, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.fromOffset(burst.X, burst.Y) })
			out:Play()
			out.Completed:Wait()
			local fly = TweenService:Create(coin, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				Position = UDim2.fromOffset(finish.X, finish.Y),
				Size = UDim2.fromOffset(18, 18),
			})
			fly:Play()
			fly.Completed:Wait()
			coin:Destroy()
			punch(target)
		end)
	end
end

local function onFrame(dt: number)
	local character = player.Character
	local humanoid: any = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if humanoid == nil then
		return
	end
	-- take back last frame's shake, then add this frame's (other code may own the base CameraOffset)
	local base = humanoid.CameraOffset - lastOffset
	if shakeLeft > 0 then
		shakeLeft = math.max(0, shakeLeft - dt)
		local s = shakeSize * (shakeLeft / 0.35)
		lastOffset = Vector3.new((math.random() - 0.5) * 2 * s, (math.random() - 0.5) * 2 * s, 0)
	else
		lastOffset = Vector3.zero
	end
	humanoid.CameraOffset = base + lastOffset
end

-- Init: nothing to set up. Must not yield.
function JuiceController:Init() end

-- Start: the coin layer, the bank and grab hooks. May yield.
function JuiceController:Start()
	local gui: any = Instance.new("ScreenGui")
	gui.Name = "Juice"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 20
	gui:SetAttribute("Vox", "none")
	gui.Parent = player:WaitForChild("PlayerGui")
	layer = gui
	Net.Client.on("SquadPoolChanged", function(_total: number, delta: number, _itemId: string)
		if delta <= 0 or player:GetAttribute("InMap") ~= true then
			return
		end
		JuiceController.coinBurst(if delta >= Fun.Juice.BigBankValue then Fun.Juice.Coins * 2 else Fun.Juice.Coins)
		JuiceController.shake(Fun.Juice.BankShake)
	end)
	Net.Client.on("CarryChanged", function(userId: number, itemId: string?)
		if userId == player.UserId and itemId then
			JuiceController.shake(Fun.Juice.GrabShake)
		end
	end)
	RunService.RenderStepped:Connect(onFrame)
end

return JuiceController
