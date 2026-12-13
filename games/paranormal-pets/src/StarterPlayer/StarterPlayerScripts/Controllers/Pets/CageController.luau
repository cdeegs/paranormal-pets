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
local HudLine = require(ReplicatedStorage.Shared.UI.HudLine)
local MapRules = require(ReplicatedStorage.Shared.Pets.MapRules)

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
	-- the map's own lock (Config/MapRules.LockByMap): the carnival's prize game bar, the greenhouse's dirt
	kind: string,
	game: any, -- the prize game BillboardGui (Prize only)
	zone: any,
	marker: any,
	dirt: ParticleEmitter?,
}

local views: { [any]: View } = {}
local nearKind: string? = nil -- ...and how that lock opens ("Hold", "Prize", "Dig")
local GOLD = Color3.fromRGB(255, 214, 90)
local RED = Color3.fromRGB(255, 96, 86)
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
	local kind = model:GetAttribute("LockKind")
	kind = if type(kind) == "string" then kind else "Hold"
	-- the carnival's prize game: a bar with a gold zone and a marker that slides across and back. Tap when it's on the gold.
	local game: any, zone: any, marker: any = nil, nil, nil
	if kind == "Prize" then
		game = Instance.new("BillboardGui")
		game.Name = "PrizeGame"
		game.ResetOnSpawn = false
		game.Size = UDim2.fromOffset(200, 34)
		game.StudsOffsetWorldSpace = Vector3.new(0, size.Y + 2.6, 0)
		game.MaxDistance = 40
		game.LightInfluence = 0
		game.AlwaysOnTop = true
		game.Adornee = base
		game.Enabled = false
		game:SetAttribute("Vox", "none")
		local prizeTrack = Instance.new("Frame")
		prizeTrack.Name = "Track"
		prizeTrack.Size = UDim2.fromScale(1, 1)
		prizeTrack.BackgroundColor3 = Color3.fromRGB(30, 14, 44)
		prizeTrack.BorderSizePixel = 0
		prizeTrack.Parent = game
		zone = Instance.new("Frame")
		zone.Name = "Gold"
		zone.AnchorPoint = Vector2.new(0.5, 0)
		zone.Size = UDim2.fromScale(0.2, 1)
		zone.BackgroundColor3 = GOLD
		zone.BorderSizePixel = 0
		zone.Parent = prizeTrack
		marker = Instance.new("Frame")
		marker.Name = "Marker"
		marker.AnchorPoint = Vector2.new(0.5, 0.5)
		marker.Position = UDim2.fromScale(0, 0.5)
		marker.Size = UDim2.new(0, 8, 1.5, 0)
		marker.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		marker.BorderSizePixel = 0
		marker.ZIndex = 3
		marker.Parent = prizeTrack
		game.Parent = player:WaitForChild("PlayerGui")
	end
	-- the greenhouse's dig: a spray of dirt at each tap
	local dirt: ParticleEmitter? = nil
	if kind == "Dig" and base then
		local e = Instance.new("ParticleEmitter")
		e.Rate = 0
		e.Lifetime = NumberRange.new(0.5, 0.8)
		e.Speed = NumberRange.new(8, 14)
		e.SpreadAngle = Vector2.new(50, 50)
		e.EmissionDirection = Enum.NormalId.Top
		e.Acceleration = Vector3.new(0, -40, 0)
		e.Size = NumberSequence.new(0.35, 0.15)
		e.Color = ColorSequence.new(Color3.fromRGB(96, 64, 40))
		e.Parent = base
		dirt = e
	end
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
		kind = kind,
		game = game,
		zone = zone,
		marker = marker,
		dirt = dirt,
	}
	views[model] = v
	v.conns[#v.conns + 1] = (model:GetAttributeChangedSignal("PrizeHit"):Connect(function()
		sfx("CageClunk", v.lock, 1.4)
		if v.zone then
			v.zone.BackgroundColor3 = Color3.fromRGB(120, 255, 140)
			task.delay(0.25, function()
				if v.zone then
					v.zone.BackgroundColor3 = GOLD
				end
			end)
		end
	end))
	v.conns[#v.conns + 1] = (model:GetAttributeChangedSignal("PrizeMiss"):Connect(function()
		sfx("CageClick", v.lock, 0.5)
		if v.game and v.game.Enabled then
			HudLine.flash("Lock", "Missed! Wait for the gold...", RED, 1.2)
		end
		if v.zone then
			v.zone.BackgroundColor3 = RED
			task.delay(0.6, function()
				if v.zone then
					v.zone.BackgroundColor3 = GOLD
				end
			end)
		end
	end))
	v.conns[#v.conns + 1] = (model:GetAttributeChangedSignal("DigAt"):Connect(function()
		if v.dirt then
			v.dirt:Emit(if model:GetAttribute("DigFast") == true then 14 else 6)
		end
		sfx("CageClick", v.lock, 0.7 + math.random() * 0.2)
	end))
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
			if v.game then
				v.game:Destroy()
			end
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
	local bestKind: string? = nil
	local underwaterNear = false
	local serverNow = Workspace:GetServerTimeNow()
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
				bestKind = v.kind
			end
			if d < Cages.Range and model:GetAttribute("Underwater") == true then
				underwaterNear = true
			end
		end
		if v.game then
			local close = root ~= nil and not open and (root.Position - model:GetPivot().Position).Magnitude < Cages.Range + 4
			v.game.Enabled = close and player:GetAttribute("Ghost") ~= true
			if v.game.Enabled then
				local t0 = model:GetAttribute("PrizeT0")
				local period = model:GetAttribute("PrizePeriod")
				local zoneAt = model:GetAttribute("PrizeZone")
				local width = model:GetAttribute("PrizeWidth")
				if type(t0) == "number" and type(period) == "number" then
					v.marker.Position = UDim2.fromScale(MapRules.prizeMarker(serverNow - t0, period), 0.5)
				end
				if type(zoneAt) == "number" and type(width) == "number" then
					v.zone.Position = UDim2.fromScale(zoneAt, 0)
					v.zone.Size = UDim2.fromScale(width, 1)
				end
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
	nearKind = if best then bestKind else nil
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

-- How the lock you are standing at opens: "Hold" (hold the button), "Prize" or "Dig" (tap it), or nil when there is none.
function CageController.nearKind(): string?
	return nearKind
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
