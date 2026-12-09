--!strict
-- LoadingController: a loading screen so nothing visibly "pops in" (lights, meshes, glow).
--   * At the start it covers the screen until the game has loaded, the dog exists and the lobby art and lights are preloaded (with a timeout).
--   * Every trip through the portal (lobby <-> lighthouse) it covers the screen for a moment, preloads the place you are going to, then fades out.
-- Only reads. Never blocks the other controllers (the work runs in its own thread).
local ContentProvider: any = (game :: any):GetService("ContentProvider")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local LoadingController = {}

local player = Players.LocalPlayer
local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
local PANEL = Color3.fromRGB(42, 27, 71)
local GLOW = Color3.fromRGB(60, 255, 208)
local GOLD = Color3.fromRGB(255, 214, 90)
local MIN_SHOW = 1.2 -- seconds the cover stays up at least (so a fast load does not flash)
local MAX_WAIT = 20 -- never hold the screen longer than this at the start

local TIPS = {
	"Hold G at the wheel to row the boat.",
	"Bring creatures back to the boat to bank their coins.",
	"The Lamplighter hears barks. Sneak!",
	"Press H in the lobby for upgrades, contracts and the wardrobe.",
	"Press R near the boat to send your mouthful over.",
	"Heavy creatures slow you down. Strong Jaw helps.",
}

local cover: any = nil
local bar: any = nil
local tipLabel: any = nil
local busy = false
local tipIndex = 1

local function build()
	local gui: any = Instance.new("ScreenGui")
	gui.Name = "Loading"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 1000
	gui.Parent = player:WaitForChild("PlayerGui")
	local bg: any = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(20, 10, 38)
	bg.BorderSizePixel = 0
	bg.Active = true -- swallow clicks while it is up
	bg.Parent = gui
	cover = bg
	local title: any = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.AnchorPoint = Vector2.new(0.5, 0.5)
	title.Position = UDim2.fromScale(0.5, 0.38)
	title.Size = UDim2.fromOffset(700, 80)
	title.FontFace = FONT
	title.Text = "PARANORMAL PETS"
	title.TextSize = 64
	title.TextColor3 = GOLD
	title.Parent = bg
	local stroke: any = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(12, 12, 12)
	stroke.Thickness = 4
	stroke.Parent = title
	local frame: any = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.55)
	frame.Size = UDim2.fromOffset(420, 26)
	frame.BackgroundColor3 = PANEL
	frame.Parent = bg
	local fs: any = Instance.new("UIStroke")
	fs.Color = GLOW
	fs.Thickness = 3
	fs.Parent = frame
	local fill: any = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0.05, 1)
	fill.BackgroundColor3 = GLOW
	fill.BorderSizePixel = 0
	fill.Parent = frame
	bar = fill
	local tip: any = Instance.new("TextLabel")
	tip.BackgroundTransparency = 1
	tip.AnchorPoint = Vector2.new(0.5, 0)
	tip.Position = UDim2.fromScale(0.5, 0.62)
	tip.Size = UDim2.fromOffset(640, 40)
	tip.FontFace = FONT
	tip.TextSize = 22
	tip.TextColor3 = Color3.fromRGB(220, 210, 245)
	tip.Text = TIPS[1]
	tip.Parent = bg
	tipLabel = tip
end

local function setProgress(fraction: number)
	if bar then
		TweenService:Create(bar, TweenInfo.new(0.15), { Size = UDim2.fromScale(math.clamp(fraction, 0.05, 1), 1) }):Play()
	end
end

-- Shows the cover at once (no fade in: nothing should be seen popping).
local function show()
	if cover == nil then
		return
	end
	tipIndex = tipIndex % #TIPS + 1
	tipLabel.Text = TIPS[tipIndex]
	setProgress(0.05)
	cover.BackgroundTransparency = 0
	cover.Visible = true
	for _, d in cover:GetDescendants() do
		if d:IsA("TextLabel") then
			d.TextTransparency = 0
		end
	end
end

local function hide()
	if cover == nil then
		return
	end
	local info = TweenInfo.new(0.5)
	TweenService:Create(cover, info, { BackgroundTransparency = 1 }):Play()
	for _, d in cover:GetDescendants() do
		if d:IsA("TextLabel") then
			TweenService:Create(d, info, { TextTransparency = 1 }):Play()
		end
	end
	task.delay(0.55, function()
		if not busy then
			cover.Visible = false
		end
	end)
end

-- Preloads every light, mesh, decal and sound under `root` in batches, reporting progress; stops after `timeout` seconds.
local function preload(root: Instance?, timeout: number)
	if root == nil then
		return
	end
	local items: { Instance } = {}
	for _, d in root:GetDescendants() do
		if d:IsA("MeshPart") or d:IsA("Decal") or d:IsA("Texture") or d:IsA("Sound") or d:IsA("SpecialMesh") then
			table.insert(items, d)
		end
	end
	local started = os.clock()
	local batch = 40
	local done = 0
	while done < #items and os.clock() - started < timeout do
		local slice: { Instance } = {}
		for i = done + 1, math.min(done + batch, #items) do
			table.insert(slice, items[i])
		end
		pcall(function()
			ContentProvider:PreloadAsync(slice)
		end)
		done += batch
		setProgress(0.1 + 0.85 * math.min(1, done / math.max(1, #items)))
	end
end

-- Waits until `root` has stopped changing (no instances added or removed for `quiet` seconds), up to `cap` seconds.
local function settle(root: Instance?, quiet: number, cap: number)
	if root == nil then
		return
	end
	local started = os.clock()
	local lastCount = -1
	local stableSince = os.clock()
	while os.clock() - started < cap do
		local count = #root:GetDescendants()
		if count ~= lastCount then
			lastCount = count
			stableSince = os.clock()
		elseif os.clock() - stableSince >= quiet then
			return
		end
		task.wait(0.25)
	end
end

-- Puts the camera behind the dog, looking the way it faces.
local function faceCamera()
	local cam = Workspace.CurrentCamera
	local character = player.Character
	local root: any = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if cam and root then
		local look: Vector3 = root.CFrame.LookVector
		local from: Vector3 = root.Position - look * 16 + Vector3.new(0, 7, 0)
		cam.CFrame = CFrame.lookAt(from, root.Position)
	end
end

-- Covers the screen, preloads `root`, waits until it stops changing and a few frames have drawn, then reveals.
local function cycle(root: Instance?, timeout: number, minShow: number?)
	if busy then
		return
	end
	busy = true
	show()
	local t0 = os.clock()
	preload(root, timeout)
	settle(root, 1.2, 8)
	task.wait(math.max(0, (minShow or MIN_SHOW) - (os.clock() - t0)))
	faceCamera()
	setProgress(1)
	busy = false
	hide()
end

-- Init: runs once when the client starts. Must not yield.
function LoadingController:Init() end

-- Start: puts the cover up at once and starts the first load in its own thread.
function LoadingController:Start()
	build()
	show()
	task.spawn(function()
		local started = os.clock()
		if not game:IsLoaded() then
			game.Loaded:Wait()
		end
		local map = Workspace:WaitForChild("Map", 10)
		local lobby = if map then map:WaitForChild("Lobby", 10) else nil
		if player.Character == nil then
			player.CharacterAdded:Wait()
		end
		busy = false
		cycle(lobby, MAX_WAIT - (os.clock() - started), 5) -- lights and textures need a few seconds to draw after they load
	end)
	-- Every portal trip (in and back) is covered while the other half of the world is made ready.
	player:GetAttributeChangedSignal("InMap"):Connect(function()
		local map = Workspace:FindFirstChild("Map")
		if map == nil then
			return
		end
		local inMap = player:GetAttribute("InMap") == true
		local root = if inMap then (map:FindFirstChild("House") or map) else map:FindFirstChild("Lobby")
		task.spawn(cycle, root, 6, 3)
	end)
end

return LoadingController
