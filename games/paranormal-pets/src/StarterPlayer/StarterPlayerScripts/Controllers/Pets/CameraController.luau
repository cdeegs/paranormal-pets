--!strict
-- CameraController: the third-person camera behind the dog (Batch 1). Roblox's own camera does the orbiting and
-- collision; we only set how far you can zoom and where it aims. Phones start a little further back (Config/Dog).
-- Everything is a number in Config/Dog.Camera. Never first person (MinZoom keeps the dog on screen).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local RunService: any = game:GetService("RunService")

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

-- Walls are art meshes with collision off, so Roblox's camera flies through them (and its own camera ignores see-through parts, so the
-- invisible collision boxes beside the art don't stop it either). Every frame we look from the dog's head to the camera; if a solid
-- (CanCollide) part of the lobby, the lighthouse, the sea props, a cage or the carnival is in between, the camera moves in front of it.
-- Art meshes have CanQuery off, so rays only meet their collision boxes. Triggers and zones (CanCollide off) are skipped.
local function wallRoots(): { any }
	local roots: { any } = {}
	for _, name in { "Map", "Map2" } do
		local m = workspace:FindFirstChild(name)
		if m then
			table.insert(roots, m)
		end
	end
	local live = workspace:FindFirstChild("Live")
	local cages = if live then live:FindFirstChild("Cages") else nil
	if cages then
		-- the camera stops in front of a cage, never inside its bars (v135 review F7). Tried without in the v163 overhaul: the camera then
		-- sits inside the cage and all you see is bars. A cage right behind the dog pulls the camera in close, so the dog fades (below).
		table.insert(roots, cages)
	end
	return roots
end

-- The dog turns see-through while the camera is very close to it (Config/Dog.Camera.FadeDistance), and solid again when it backs off.
local faded = false
local function fadeDog(character: any, distance: number)
	local cam = DogConfig.Camera
	local close = distance < cam.FadeDistance
	if not close and not faded then
		return
	end
	local amount = if close then math.clamp(1 - (distance - 1) / (cam.FadeDistance - 1), 0, 1) * cam.FadeMost else 0
	for _, d in character:GetDescendants() do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = amount
		end
	end
	faded = close
end

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
local cache: { any } = {}
local cacheAt = -10
local indoor = false
local indoorAt = 0

-- Indoors: a solid ceiling above the dog's head. The camera comes in close (Config/Dog.Camera.IndoorDistance); outside it goes back.
local function checkIndoor(from: Vector3)
	if os.clock() - indoorAt < 0.25 then
		return
	end
	indoorAt = os.clock()
	local cam = DogConfig.Camera
	local hit = (workspace :: any):Raycast(from, Vector3.new(0, cam.CeilingCheck, 0), params)
	local now = hit ~= nil and hit.Instance.CanCollide
	if now == indoor then
		return
	end
	indoor = now
	local p: any = player
	local start = if UserInputService.TouchEnabled then cam.PhoneDistance else cam.Distance
	if indoor then
		p.CameraMaxZoomDistance = cam.IndoorDistance
	else
		p.CameraMaxZoomDistance = start + cam.MaxZoomExtra
		p.CameraMinZoomDistance = start -- pushes the zoom back out to the normal distance...
		task.delay(0.1, function()
			if not indoor then
				p.CameraMinZoomDistance = cam.MinZoom -- ...then lets you zoom in again
			end
		end)
	end
end

local function clipCamera()
	local cam: any = workspace.CurrentCamera
	local character = player.Character
	local head: any = if character then character:FindFirstChild("Head") else nil
	if cam == nil or head == nil or cam.CameraType ~= Enum.CameraType.Custom then
		if faded and character then
			fadeDog(character, math.huge) -- a cutscene shows the dog solid
		end
		return -- a cutscene (Scriptable camera) must not be pulled to the dog
	end
	if os.clock() - cacheAt > 5 then
		cacheAt = os.clock()
		cache = wallRoots()
		params.FilterDescendantsInstances = cache
	end
	if #cache == 0 then
		return
	end
	local from: Vector3 = head.Position
	checkIndoor(from)
	local camPos: Vector3 = cam.CFrame.Position
	local offset = camPos - from
	if offset.Magnitude < 0.5 then
		fadeDog(character, offset.Magnitude)
		return
	end
	local dir = offset.Unit
	local start = from
	local left = offset.Magnitude
	local distance = left -- how far the camera ends up from the dog's head
	for _ = 1, 6 do
		local hit = (workspace :: any):Raycast(start, dir * left, params)
		if hit == nil then
			break
		end
		if hit.Instance.CanCollide then
			local pos = hit.Position - dir * 0.6
			if (pos - from):Dot(dir) < 0.5 then
				pos = from + dir * 0.5 -- never in front of the dog's head
			end
			cam.CFrame = CFrame.new(pos.X, pos.Y, pos.Z) * cam.CFrame.Rotation
			distance = (pos - from).Magnitude
			break
		end
		-- a trigger or zone: look past it
		local stepped = (hit.Position - start).Magnitude + 0.05
		start = hit.Position + dir * 0.05
		left -= stepped
		if left <= 0 then
			break
		end
	end
	fadeDog(character, distance)
end

-- Start: applies it once for the character that already exists.
function CameraController:Start()
	apply()
	player.CharacterAdded:Connect(function()
		indoor = false -- apply() puts the normal zoom back
	end)
	RunService:BindToRenderStep("PetsCameraClip", (Enum :: any).RenderPriority.Camera.Value + 1, clipCamera)
	-- Going through the portal (or coming home) teleports the dog: swing the camera behind it so you see where you are going.
	player:GetAttributeChangedSignal("InMap"):Connect(function()
		task.delay(0.3, function()
			local cam = workspace.CurrentCamera
			local character = player.Character
			local root: any = if character then character:FindFirstChild("HumanoidRootPart") else nil
			if cam and root then
				local look: Vector3 = root.CFrame.LookVector
				local from: Vector3 = root.Position - look * 16 + Vector3.new(0, 7, 0)
				cam.CFrame = CFrame.lookAt(from, root.Position)
			end
		end)
	end)
end

return CameraController
