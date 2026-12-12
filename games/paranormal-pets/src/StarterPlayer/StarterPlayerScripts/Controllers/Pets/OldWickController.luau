--!strict
-- OldWickController: Old Wick, a friendly old ghost dog who waits by the lobby spawn in Pawprint Hollow (Config/Intro.OldWick).
--   * A see-through teal copy of the dog model (ReplicatedStorage.Models.Animals.Dog), anchored, bobbing, turning to face you.
--   * When your dog comes close, a speech bubble shows one short line at a time: "how to play" lines in order for a new dog
--     (fewer than NewNights finished nights), then shuffled tips.
-- Each client makes its own Old Wick, so nothing is sent to the server.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local IntroConfig = require(ReplicatedStorage.Shared.Config.Intro)
local VoxelUI = require(ReplicatedStorage.Shared.UI.VoxelUI)
local DataController = require(script.Parent.Parent.DataController)
local Story = require(ReplicatedStorage.Shared.Config.Story)
local Onboarding = require(ReplicatedStorage.Shared.Config.Onboarding)
local OnboardingRules = require(ReplicatedStorage.Shared.Pets.OnboardingRules)

local OldWickController = {}

local Config = IntroConfig.OldWick
local player = Players.LocalPlayer
local BODY = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)

local wick: any = nil
local home: CFrame = CFrame.new()
local bubble: any = nil
local text: any = nil
local lines: { string } = {}
local lineIndex = 0
local lineAt = -100
local talking = false
local heard: number? = nil -- how many of his memories (Config/Story.Beats) you have heard; nil until the save is read
local linesForNew: boolean? = nil -- the lines were picked for a new dog (they are picked again if that changes, e.g. the save arrived late)

local function child(parent: Instance?, ...: string): any
	local at: any = parent
	for _, name in { ... } do
		if at == nil then
			return nil
		end
		at = at:FindFirstChild(name)
	end
	return at
end

local function nightsDone(): number
	local pets: any = DataController.Get("Pets")
	return if type(pets) == "table" and type(pets.Runs) == "number" then pets.Runs else 0
end

-- How many memories this dog has earned: one for each finished night.
local function beatsEarned(): number
	return math.min(nightsDone(), #Story.Beats)
end

-- A memory you have not heard comes first (one new one for each night you finish: the story, overhaul batch 8). Then new dogs
-- hear the how-to-play lines in order, then the tips; everyone else hears the tips, shuffled.
local function pickLines()
	table.clear(lines)
	local earned = beatsEarned()
	if heard == nil then
		heard = math.max(0, earned - 1) -- on joining he tells the newest one again
	end
	for i = (heard :: number) + 1, earned do
		table.insert(lines, Story.Beats[i])
	end
	heard = earned
	linesForNew = nightsDone() < Config.NewNights
	if linesForNew then
		for _, l in Config.NewLines do
			table.insert(lines, l)
		end
	end
	local tips = table.clone(Config.Lines)
	for i = #tips, 2, -1 do
		local j = math.random(i)
		tips[i], tips[j] = tips[j], tips[i]
	end
	for _, l in tips do
		table.insert(lines, l)
	end
	lineIndex = 0
end

-- Slides `base` sideways (then back) until nothing solid or visible stands where Old Wick would be, so he is never inside a
-- lamp post or sign when the lobby changes. Gives up and keeps `base` if every try is blocked.
local function clearSpot(base: CFrame, size: Vector3, floorY: number): CFrame
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = {}
	if player.Character then
		table.insert(ignore, player.Character)
	end
	params.FilterDescendantsInstances = ignore
	local footprint = Vector3.new(math.max(size.X, size.Z), size.Y, math.max(size.X, size.Z)) + Vector3.new(1, 0, 1)
	for _, step in { 0, 3, -3, 6, -6, 9, -9 } do
		for _, back in { 0, 4, -4 } do
			local at = base.Position + base.RightVector * step + base.LookVector * back
			local check = CFrame.new(Vector3.new(at.X, floorY + 0.4 + size.Y / 2, at.Z))
			local blocked = false
			for _, part in Workspace:GetPartBoundsInBox(check, footprint, params) do
				if part.CanCollide or part.Transparency < 0.9 then
					blocked = true
					break
				end
			end
			if not blocked then
				return base.Rotation + at
			end
		end
	end
	return base
end

local function makeGhost(): boolean
	local template = child(ReplicatedStorage, "Models", "Animals", "Dog")
	local spawn = child(Workspace, "Map", "Lobby", "LobbySpawn")
	if template == nil or spawn == nil or not template:IsA("Model") then
		return false
	end
	local model: any = template:Clone()
	model.Name = "OldWick"
	for _, d in model:GetDescendants() do
		if d:IsA("Script") or d:IsA("LocalScript") or d:IsA("Humanoid") or d:IsA("Sound") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			local part: any = d
			part.Anchored = true
			part.CanCollide = false
			part.CanTouch = false
			part.CanQuery = false
			part.CastShadow = false
			if part.Transparency < 1 then
				part.Color = Config.Color
				part.Material = Enum.Material.SmoothPlastic
				part.Transparency = math.max(part.Transparency, Config.Transparency)
			end
			if part:IsA("MeshPart") then
				part.TextureID = ""
			end
		elseif d:IsA("SurfaceAppearance") or d:IsA("Decal") or d:IsA("Texture") then
			d:Destroy()
		end
	end
	local light: any = Instance.new("PointLight")
	light.Color = Config.Color
	light.Range = 12
	light.Brightness = 1.2
	local root: any = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	if root then
		light.Parent = root
	end
	local sp: any = spawn
	local base: CFrame = sp.CFrame * CFrame.new(Config.Offset)
	-- A brand-new dog spawns in front of the portal (Config/Onboarding.Rookie): Old Wick waits on that short walk instead.
	local pets: any = DataController.Get("Pets")
	local portal: any = child(Workspace, "Map", "Lobby", "PortalTrigger")
	if Onboarding.Rookie.Enabled and pets and (pets.Runs or 0) == 0 and portal then
		local front: Vector3 = portal.CFrame.LookVector
		local flat = Vector3.new(front.X, 0, front.Z)
		if flat.Magnitude > 0.01 then
			local at = portal.Position + flat.Unit * (Onboarding.Rookie.SpawnBeforePortal * Config.RookieBack) + Vector3.new(flat.Unit.Z, 0, -flat.Unit.X) * Config.RookieSide
			base = CFrame.new(Vector3.new(at.X, sp.Position.Y, at.Z))
		end
	end
	local box: CFrame, size: Vector3 = model:GetBoundingBox()
	local pivot: CFrame = model:GetPivot()
	base = clearSpot(base, size, sp.Position.Y + sp.Size.Y / 2)
	local lift = pivot.Position.Y - box.Position.Y -- the pivot's height above the model's middle
	home = CFrame.new(base.Position + Vector3.new(0, sp.Size.Y / 2 + size.Y / 2 + lift + 0.6, 0))
	model:PivotTo(home)
	-- the speech bubble: name plate and one line
	local bb: any = Instance.new("BillboardGui")
	bb.Name = "WickBubble"
	bb.Size = UDim2.fromOffset(300, 96)
	bb.StudsOffsetWorldSpace = Vector3.new(0, size.Y / 2 + 3.2, 0)
	bb.AlwaysOnTop = true -- lamp posts and graves must never draw over what he says
	bb.MaxDistance = Config.TalkRadius + 10
	bb.LightInfluence = 0
	bb.Enabled = false
	bb.Adornee = root
	local panel: any = Instance.new("Frame")
	panel.Size = UDim2.fromScale(1, 1)
	panel.BackgroundColor3 = Color3.fromRGB(42, 27, 71)
	panel.BorderSizePixel = 0
	panel:SetAttribute("Vox", "card")
	panel.Parent = bb
	local name: any = Instance.new("TextLabel")
	name.BackgroundTransparency = 1
	name.Position = UDim2.fromOffset(14, 8)
	name.Size = UDim2.new(1, -28, 0, 20)
	name.FontFace = VoxelUI.PixelFont
	name.TextSize = 14
	name.TextColor3 = Config.Color
	name.TextXAlignment = Enum.TextXAlignment.Left
	name.Text = "Old Wick"
	name.ZIndex = 3
	name:SetAttribute("Vox", "none")
	name.Parent = panel
	local say: any = Instance.new("TextLabel")
	say.BackgroundTransparency = 1
	say.Position = UDim2.fromOffset(14, 32)
	say.Size = UDim2.new(1, -28, 1, -40)
	say.FontFace = BODY
	say.TextSize = 22
	say.TextWrapped = true
	say.TextColor3 = Color3.new(1, 1, 1)
	say.TextXAlignment = Enum.TextXAlignment.Left
	say.TextYAlignment = Enum.TextYAlignment.Top
	say.Text = ""
	say.ZIndex = 3
	say:SetAttribute("Vox", "none")
	say.Parent = panel
	bb.Parent = model
	model.Parent = Workspace
	wick, bubble, text = model, bb, say
	return true
end

local function step()
	if wick == nil or wick.Parent == nil then
		return
	end
	local character = player.Character
	local root: any = if character then character:FindFirstChild("HumanoidRootPart") else nil
	local t = os.clock()
	local pos = home.Position + Vector3.new(0, math.sin(t * Config.BobSpeed) * Config.BobHeight, 0)
	local near = false
	local facing = home.Rotation
	if root then
		local flat = (root.Position - home.Position) * Vector3.new(1, 0, 1)
		near = flat.Magnitude < Config.TalkRadius and player:GetAttribute("InMap") ~= true
		if flat.Magnitude > 0.5 then
			facing = CFrame.lookAt(Vector3.zero, flat.Unit).Rotation
		end
	end
	wick:PivotTo(CFrame.new(pos) * facing)
	if near and not talking then
		talking = true
		if #lines == 0 or lineIndex >= #lines or linesForNew ~= (nightsDone() < Config.NewNights) or (heard or 0) < beatsEarned() then
			pickLines()
		end
		lineAt = -100
	elseif not near and talking then
		talking = false
	end
	bubble.Enabled = talking
	if player:GetAttribute("WickTalking") ~= talking then
		player:SetAttribute("WickTalking", talking) -- GuideController keeps its line quiet while he talks
	end
	if talking and t - lineAt >= Config.TipSeconds then
		lineAt = t
		lineIndex += 1
		if lineIndex > #lines then
			pickLines()
			lineIndex = 1
		end
		local line = lines[lineIndex] or ""
		local words = Config.Words[line]
		if words then
			line = (words :: any)[OnboardingRules.deviceOf((UserInputService :: any).PreferredInput.Name)] or words.Pc
		end
		text.Text = line
	end
end

-- Init: runs once when the client starts. Must not yield.
function OldWickController:Init() end

-- Start: makes Old Wick once the lobby is there (it may still be loading), then runs him every frame.
function OldWickController:Start()
	if not Config.Enabled then
		return
	end
	task.spawn(function()
		local t0 = os.clock()
		while DataController.Get("Pets") == nil and os.clock() - t0 < 8 do
			task.wait(0.25) -- where he waits depends on whether you are brand new
		end
		while not makeGhost() do
			if os.clock() - t0 > 60 then
				warn("[OldWick] no Map.Lobby.LobbySpawn or ReplicatedStorage.Models.Animals.Dog: Old Wick is off")
				return
			end
			task.wait(1)
		end
		RunService.RenderStepped:Connect(step)
	end)
end

return OldWickController
