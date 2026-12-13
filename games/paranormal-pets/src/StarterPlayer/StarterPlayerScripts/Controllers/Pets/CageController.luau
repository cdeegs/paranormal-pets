--!strict
-- CageController: how a spook's cage looks on YOUR screen while dogs crack it (Config/Cages; CageService decides everything).
--   * While anyone works the lock (cage attribute Dogs > 0): the dial spins, the teal gem blinks, the padlock shakes a little,
--     and a voxel bar over the cage shows how far along it is (no words in the world). Progress you leave behind stays visible.
--   * Each tumbler (cage attribute Tumbler) gives the lock a jolt; the click / clunk / open sounds play from Config/Audio slots.
--   * Your own unlock plate (the custom prompt) fills from the cage's Progress (SkinController reads the prompt's Progress attribute).
--   * Player attributes NearCage / Unlocking (local only) let OnboardingController show the one-time cage tips.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Cages = require(ReplicatedStorage.Shared.Config.Cages)
local AudioController = require(script.Parent.AudioController)
local VoxelUI = require(ReplicatedStorage.Shared.UI.VoxelUI)

local CageController = {}

local player = Players.LocalPlayer

type View = {
	cage: any,
	dial: any,
	dial0: CFrame?,
	lock: any,
	lock0: CFrame?,
	gem: any,
	bar: any,
	fill: any,
	prompt: any,
	angle: number,
	jolt: number,
	nextClick: number,
	holding: boolean,
	conns: { any },
}

local views: { [any]: View } = {}
local nearPrompt: any = nil -- the lock prompt of the closed cage you are standing at right now (step sets it every frame)
local asked = false -- CarryController asked the server to work that lock for you (its prompt is off screen)

-- Cage sounds go through AudioController (Config/Audio slots, Tune, and the player's Sounds switch).
local function sfx(slot: string, at: any, pitch: number?)
	AudioController.play(slot, at, 1, pitch)
end

local function part(cage: any, name: string): any
	local p = cage:FindFirstChild(name)
	return if p and p:IsA("BasePart") then p else nil
end

local function watch(cage: Instance)
	if not cage:IsA("Model") or views[cage] then
		return
	end
	local model: any = cage
	local base = model.PrimaryPart
	local _, size = model:GetBoundingBox()
	-- progress bar over the cage (voxel bar, no text)
	local bar: any = Instance.new("BillboardGui")
	bar.Name = "CageBar"
	bar.ResetOnSpawn = false -- lives in PlayerGui: survive the respawn after each night
	bar.Size = UDim2.fromOffset(120, 18)
	bar.StudsOffsetWorldSpace = Vector3.new(0, size.Y + 1, 0)
	bar.MaxDistance = 70
	bar.LightInfluence = 0
	bar.Adornee = base
	bar.Enabled = false
	bar:SetAttribute("Vox", "none")
	local track = Instance.new("Frame")
	track.Name = "Track"
	track.Size = UDim2.fromScale(1, 1)
	track.BackgroundColor3 = Color3.fromRGB(10, 6, 20)
	track.BorderSizePixel = 0
	track.Parent = bar
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = Color3.fromRGB(60, 255, 208)
	fill.BorderSizePixel = 0
	fill.Parent = track
	VoxelUI.bar(track)
	bar.Parent = player:WaitForChild("PlayerGui")

	local spot = model:FindFirstChild("LockSpot")
	local prompt: any = if spot then spot:FindFirstChildOfClass("ProximityPrompt") else nil
	local dial, lock = part(model, "Dial"), part(model, "Lock")
	local v: View = {
		cage = model,
		dial = dial,
		-- kept relative to the cage, so a cage riding a carnival ride (RidesController) carries its dial and padlock along
		dial0 = if dial then model:GetPivot():ToObjectSpace(dial.CFrame) else nil,
		lock = lock,
		lock0 = if lock then model:GetPivot():ToObjectSpace(lock.CFrame) else nil,
		gem = part(model, "Gem"),
		bar = bar,
		fill = fill,
		prompt = prompt,
		angle = 0,
		jolt = 0,
		nextClick = 0,
		holding = false,
		conns = {},
	}
	views[model] = v
	if prompt then
		v.conns[#v.conns + 1] = (prompt.PromptButtonHoldBegan:Connect(function()
			v.holding = true
		end))
		v.conns[#v.conns + 1] = (prompt.PromptButtonHoldEnded:Connect(function()
			v.holding = false
		end))
	end
	v.conns[#v.conns + 1] = (model:GetAttributeChangedSignal("Tumbler"):Connect(function()
		if (model:GetAttribute("Tumbler") or 0) > 0 then
			v.jolt = 0.25
			sfx("CageClunk", v.lock)
		end
	end))
	v.conns[#v.conns + 1] = (model:GetAttributeChangedSignal("Open"):Connect(function()
		if model:GetAttribute("Open") == true then
			sfx("CageOpen", base)
		end
	end))
	v.conns[#v.conns + 1] = (model.AncestryChanged:Connect(function()
		if model.Parent == nil then
			for _, c in v.conns do
				c:Disconnect()
			end
			bar:Destroy()
			views[model] = nil
		end
	end))
end

local function step(dt: number)
	local now = os.clock()
	local character: any = player.Character
	local root: any = if character then character.PrimaryPart else nil
	local near, mine = false, false
	local best: any, bestD = nil, Cages.Range - 1.5 -- a little inside the server's range, so a hold never starts out of reach
	local underwaterNear = false
	for model, v in views do
		local progress = model:GetAttribute("Progress") or 0
		local dogs = model:GetAttribute("Dogs") or 0
		local open = model:GetAttribute("Open") == true
		v.fill.Size = UDim2.fromScale(math.clamp(progress, 0, 1), 1)
		v.bar.Enabled = not open and progress > 0
		if v.prompt then
			v.prompt:SetAttribute("Progress", progress) -- the unlock plate's bar (SkinController)
			v.prompt.Enabled = player:GetAttribute("Ghost") ~= true -- knocked down: no lock to work (your screen only)
		end
		if not open and dogs > 0 then
			v.angle += dt * 5
			if now >= v.nextClick then
				v.nextClick = now + Cages.ClickEvery
				sfx("CageClick", v.lock, 0.9 + 0.5 * math.clamp(progress, 0, 1)) -- the dial climbs in pitch toward the pop
			end
		end
		v.jolt = math.max(0, v.jolt - dt)
		-- the lock parts are anchored on the server until it opens, so moving them here only changes your screen
		if not open then
			local pivot = model:GetPivot()
			if v.dial and v.dial0 then
				v.dial.CFrame = pivot * v.dial0 * CFrame.Angles(0, 0, v.angle)
			end
			if v.lock and v.lock0 then
				local shake = if dogs > 0 then math.sin(now * 40) * 0.03 + v.jolt * 0.4 else 0
				v.lock.CFrame = pivot * v.lock0 * CFrame.new(shake, -v.jolt * 0.3, 0)
			end
			if v.gem then
				v.gem.Transparency = if dogs > 0 and math.floor(now * 6) % 2 == 0 then 0.6 else 0
			end
		end
		local spot: any = if v.prompt and v.prompt.Parent then v.prompt.Parent else nil
		if root and not open and spot and spot:IsA("BasePart") and v.prompt.Enabled then
			-- any side of the cage counts, not only the padlock side (playtest 2026-12-12; CageService measures the same way)
			local d = math.min((root.Position - spot.Position).Magnitude, (root.Position - model:GetPivot().Position).Magnitude)
			if d < bestD then
				best, bestD = v.prompt, d
			end
			if d < Cages.Range and model:GetAttribute("Underwater") == true then
				underwaterNear = true
			end
		end
		if root and not open and v.lock0 and (root.Position - (model:GetPivot() * v.lock0).Position).Magnitude < 14 then
			near = true
			if v.holding then
				mine = true
			end
		end
	end
	if asked and best then
		mine = true
	end
	nearPrompt = best
	if (player:GetAttribute("UnderwaterNear") == true) ~= underwaterNear then
		player:SetAttribute("UnderwaterNear", underwaterNear) -- TideController says "Under water! Wait for low tide"
	end
	if player:GetAttribute("NearCage") ~= near then
		player:SetAttribute("NearCage", near)
	end
	if player:GetAttribute("Unlocking") ~= mine then
		player:SetAttribute("Unlocking", mine)
	end
end

-- The lock you are standing at (a closed cage within reach), or nil. CarryController's Action button and the E key work it from here,
-- wherever the camera points: Roblox only shows a ProximityPrompt while it is on screen, so a cage behind the camera could not be
-- opened at all (v163 review).
function CageController.nearPrompt(): any
	return nearPrompt
end

-- CarryController says it asked the server to work the lock you stand at (RequestCageHold), or let go of it.
function CageController.setAsked(on: boolean)
	asked = on
end

-- Init: nothing to set up. Must not yield.
function CageController:Init() end

-- Start: watch Workspace.Live.Cages. May yield.
function CageController:Start()
	local live = Workspace:WaitForChild("Live")
	task.spawn(function()
		local folder: any = live:FindFirstChild(Cages.FolderName)
		while folder == nil do
			live.ChildAdded:Wait() -- the server makes the folder with the first cage of a night (no infinite-yield warning)
			folder = live:FindFirstChild(Cages.FolderName)
		end
		for _, c in folder:GetChildren() do
			watch(c)
		end
		folder.ChildAdded:Connect(watch)
	end)
	RunService.RenderStepped:Connect(step)
end

return CageController
