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

-- Walls are art meshes with collision off, so Roblox's camera flies through them. Every frame we look from the dog's head to the
-- camera; if a wall's invisible collision part is in between, the camera moves in front of it. Only the lighthouse and carnival count.
local function wallRoots(): { any }
	local roots: { any } = {}
	local map: any = workspace:FindFirstChild("Map")
	local house: any = if map then map:FindFirstChild("House") else nil
	local tower: any = if house then house:FindFirstChild("Lighthouse") else nil
	if tower then
		-- the art meshes ignore rays (CanQuery off); the invisible collision walls and floors beside them do not. Ramps, rails and
		-- props are left out so the camera never snaps in on them.
		for _, d: any in tower:GetDescendants() do
			if d:IsA("BasePart") and (string.match(d.Name, "^Wall") or string.match(d.Name, "^Slab") or string.match(d.Name, "^Roof")) then
				table.insert(roots, d)
			end
		end
	end
	local map2: any = workspace:FindFirstChild("Map2")
	if map2 then
		table.insert(roots, map2)
	end
	return roots
end

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
local cache: { any } = {}
local cacheAt = -10

local function clipCamera()
	local cam: any = workspace.CurrentCamera
	local character = player.Character
	local head: any = if character then character:FindFirstChild("Head") else nil
	if cam == nil or head == nil or cam.CameraType ~= Enum.CameraType.Custom then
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
	local camPos: Vector3 = cam.CFrame.Position
	local offset = camPos - from
	if offset.Magnitude < 0.5 then
		return
	end
	local hit = (workspace :: any):Raycast(from, offset, params)
	if hit then
		local pos = hit.Position - offset.Unit * 0.6
		cam.CFrame = CFrame.new(pos.X, pos.Y, pos.Z) * cam.CFrame.Rotation
	end
end

-- Start: applies it once for the character that already exists.
function CameraController:Start()
	apply()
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
