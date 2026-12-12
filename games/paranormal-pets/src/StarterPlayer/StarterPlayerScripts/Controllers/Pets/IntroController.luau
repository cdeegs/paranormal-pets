--!strict
-- IntroController: the first-join intro cutscene (story: dogs can see ghosts, the Lamplighter steals them, tonight we steal them back).
--   * Plays once per visit for a dog that has not finished a night yet (Config/Intro.MaxRuns), right as the loading screen lifts.
--   * Four shots from Config/Intro.Shots: a push in on the lighthouse lamp, a voxel panel where the Lamplighter's lantern takes a
--     Sheet Pup, a close-up of your own dog in the lobby, and a shot over the boat with the logo. One short line per shot.
--   * Two buttons are there from the first frame: Next (jump to the next shot) and Skip all (end the intro). While it plays, the dog
--     can't move and the other screens are hidden.
-- Purely visual: nothing is sent to the server.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.Intro)
local UISkin = require(ReplicatedStorage.Shared.Config.UISkin)
local VoxelUI = require(ReplicatedStorage.Shared.UI.VoxelUI)
local DataController = require(script.Parent.Parent.DataController)
local LoadingController = require(script.Parent.LoadingController)

local IntroController = {}

local player = Players.LocalPlayer
local BODY = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
local GOLD = Color3.fromRGB(255, 214, 90)
local NIGHT = Color3.fromRGB(10, 6, 22)

local played = false
local skipped = false -- Skip all was pressed: end the intro
local advance = false -- Next was pressed: end this shot only
local current = 0 -- which shot is on screen (late lines check it, so a skipped shot's line never shows over the next one)
local nextButton: any = nil
local gui: any = nil
local line: any = nil
local dip: any = nil -- full-screen black used to cut between shots
local stage: any = nil -- holder for the 2D "Steal" panel
local hidden: { any } = {}
local controls: any = nil

---------------------------------------------------------------- places in the world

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

local function lampPos(): Vector3?
	local pivot = child(Workspace, "Map", "House", "Lighthouse", "LampRotor", "Pivot")
	if pivot then
		return pivot.Position
	end
	local lighthouse = child(Workspace, "Map", "House", "Lighthouse")
	if lighthouse and lighthouse:IsA("Model") then
		local cf: CFrame = lighthouse:GetPivot()
		return cf.Position
	end
	return nil
end

local function hull(): any
	return child(Workspace, "Map", "Yard", "Van", "Hull")
end

local function dogRoot(): any
	local character = player.Character
	return if character then character:FindFirstChild("HumanoidRootPart") else nil
end

-- Flat direction from the lighthouse toward the boat (the side players arrive from).
local function seaSide(lamp: Vector3): Vector3
	local h = hull()
	local d = if h then (h.Position - lamp) * Vector3.new(1, 0, 1) else Vector3.new(0, 0, -1)
	return if d.Magnitude > 1 then d.Unit else Vector3.new(0, 0, -1)
end

---------------------------------------------------------------- screen

local function makeLabel(parent: any, text: string, size: number, pos: UDim2, pixel: boolean): any
	local l: any = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.Position = pos
	l.Size = UDim2.new(0.9, 0, 0, size + 12)
	l.FontFace = if pixel then VoxelUI.PixelFont else BODY
	l.TextSize = size
	l.TextScaled = false
	l.TextWrapped = true
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextStrokeTransparency = 0.2
	l.TextStrokeColor3 = NIGHT
	l.Text = text
	l.TextTransparency = 1
	l.ZIndex = 20
	l:SetAttribute("Vox", "none")
	l.Parent = parent
	local scale: any = Instance.new("UITextSizeConstraint")
	scale.MaxTextSize = size
	scale.MinTextSize = 10
	scale.Parent = l
	return l
end

local function fade(inst: any, props: { [string]: any }, seconds: number?)
	TweenService:Create(inst, TweenInfo.new(seconds or Config.FadeSeconds), props):Play()
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "Intro"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 990 -- under the loading cover (1000), over every other screen
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui:SetAttribute("Vox", "none")
	for _, top in { true, false } do
		local bar: any = Instance.new("Frame")
		bar.Name = if top then "BarTop" else "BarBottom"
		bar.BackgroundColor3 = Color3.new(0, 0, 0)
		bar.BorderSizePixel = 0
		bar.Size = UDim2.fromScale(1, Config.LetterboxScale)
		bar.AnchorPoint = Vector2.new(0, if top then 0 else 1)
		bar.Position = UDim2.fromScale(0, if top then 0 else 1)
		bar.ZIndex = 10
		bar:SetAttribute("Vox", "none")
		bar.Parent = gui
	end
	stage = Instance.new("Frame")
	stage.Name = "Stage"
	stage.Size = UDim2.fromScale(1, 1)
	stage.BackgroundColor3 = NIGHT
	stage.BorderSizePixel = 0
	stage.Visible = false
	stage.ZIndex = 2
	stage:SetAttribute("Vox", "none")
	stage.Parent = gui
	dip = Instance.new("Frame")
	dip.Name = "Dip"
	dip.Size = UDim2.fromScale(1, 1)
	dip.BackgroundColor3 = Color3.new(0, 0, 0)
	dip.BackgroundTransparency = 1
	dip.BorderSizePixel = 0
	dip.ZIndex = 15
	dip:SetAttribute("Vox", "none")
	dip.Parent = gui
	line = makeLabel(gui, "", 30, UDim2.new(0.5, 0, 1 - Config.LetterboxScale - 0.08, 0), true)
	-- Two buttons, top right, big enough for a thumb: Next ends this shot, Skip all ends the intro.
	local function button(name: string, text: string, right: number, width: number, style: string): any
		local b: any = Instance.new("TextButton")
		b.Name = name
		b.Text = text
		b.AnchorPoint = Vector2.new(1, 0)
		b.Position = UDim2.new(1, -right, 0, 12)
		b.Size = UDim2.fromOffset(width, Config.Buttons.Height)
		b.BackgroundColor3 = Color3.fromRGB(70, 70, 90)
		b.TextColor3 = Color3.new(1, 1, 1)
		b.FontFace = BODY
		b.TextSize = 22
		b.ZIndex = 30
		b.Parent = gui
		VoxelUI.button(b, style)
		return b
	end
	local skip = button("SkipAll", Config.Buttons.SkipAllText, 16, Config.Buttons.SkipAllWidth, "slate")
	skip.Activated:Connect(function()
		skipped = true
	end)
	nextButton = button("Next", Config.Buttons.NextText, 16 + Config.Buttons.SkipAllWidth + Config.Buttons.Gap, Config.Buttons.NextWidth, "green")
	nextButton.Activated:Connect(function()
		advance = true
	end)
	gui.Parent = player:WaitForChild("PlayerGui")
end

local function say(text: string)
	if line == nil then
		return
	end
	line.Text = text
	fade(line, { TextTransparency = if text == "" then 1 else 0 })
end

local function waitOrSkip(seconds: number)
	local t0 = os.clock()
	while os.clock() - t0 < seconds and not skipped and not advance do
		task.wait(0.05)
	end
end

-- Black dip between two shots: fade to black, run `between`, fade back.
local function cut(between: () -> ())
	fade(dip, { BackgroundTransparency = 0 }, Config.FadeSeconds)
	fade(line, { TextTransparency = 1 }, Config.FadeSeconds)
	waitOrSkip(Config.FadeSeconds)
	between()
	fade(dip, { BackgroundTransparency = 1 }, Config.FadeSeconds)
end

---------------------------------------------------------------- the shots

local function moveCamera(from: CFrame, to: CFrame, seconds: number)
	local cam: any = Workspace.CurrentCamera
	cam.CameraType = Enum.CameraType.Scriptable
	cam.CFrame = from
	TweenService:Create(cam, TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { CFrame = to }):Play()
end

local function shotLamp(seconds: number)
	local lamp = lampPos()
	if lamp == nil then
		return
	end
	local side = seaSide(lamp)
	local down = Vector3.new(0, -Config.Lamp.Below, 0)
	local from = CFrame.lookAt(lamp + side * Config.Lamp.StartDistance + down, lamp)
	local to = CFrame.lookAt(lamp + side * Config.Lamp.EndDistance + down * 0.6, lamp)
	moveCamera(from, to, seconds)
end

-- The 2D panel: the Lamplighter holds up his lantern, a shivering Sheet Pup is pulled into the glow and is gone.
local function shotSteal(seconds: number)
	for _, c in stage:GetChildren() do
		c:Destroy()
	end
	stage.Visible = true
	if UISkin.Ids.tile_night ~= 0 then
		VoxelUI.tile(stage)
	end
	local glow: any = Instance.new("Frame")
	glow.AnchorPoint = Vector2.new(0.5, 0.5)
	glow.Position = UDim2.fromScale(0.58, 0.42)
	glow.Size = UDim2.fromScale(0.1, 0.1)
	glow.SizeConstraint = (Enum :: any).SizeConstraint.RelativeYY
	glow.BackgroundColor3 = GOLD
	glow.BackgroundTransparency = 0.55
	glow.BorderSizePixel = 0
	glow.ZIndex = 3
	glow:SetAttribute("Vox", "none")
	local corner: any = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = glow
	glow.Parent = stage
	local h = math.max(200, gui.AbsoluteSize.Y)
	local lamplighter = VoxelUI.portrait("lamplighter", stage, math.floor(h * 0.62), UDim2.fromScale(0.74, 0.52), Vector2.new(0.5, 0.5))
	local pup = VoxelUI.portrait("SheetPup", stage, math.floor(h * 0.26), UDim2.fromScale(0.24, 0.55), Vector2.new(0.5, 0.5))
	if lamplighter then
		lamplighter.ZIndex = 4
		lamplighter.Position = UDim2.fromScale(0.9, 0.52)
		fade(lamplighter, { Position = UDim2.fromScale(0.74, 0.52) }, seconds * 0.3)
	end
	fade(glow, { Size = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 0.35 }, seconds * 0.35)
	if pup == nil then
		return
	end
	pup.ZIndex = 5
	task.spawn(function()
		local t0 = os.clock()
		while os.clock() - t0 < seconds * 0.4 and not skipped and not advance and pup.Parent do
			pup.Rotation = math.sin((os.clock() - t0) * 40) * 6 -- shivering
			task.wait()
		end
		if skipped or advance or pup.Parent == nil then
			return
		end
		pup.Rotation = 0
		local pull = TweenInfo.new(seconds * 0.3, Enum.EasingStyle.Back, Enum.EasingDirection.In)
		TweenService:Create(pup, pull, { Position = UDim2.fromScale(0.58, 0.42), Size = UDim2.fromOffset(4, 4), Rotation = 200 }):Play()
		task.wait(seconds * 0.3)
		fade(glow, { BackgroundTransparency = 0.1, Size = UDim2.fromScale(0.62, 0.62) }, 0.15)
	end)
end

local function shotDog(seconds: number)
	stage.Visible = false
	local root = dogRoot()
	if root == nil then
		return
	end
	local cf: CFrame = root.CFrame
	local head = cf.Position + Vector3.new(0, Config.Dog.Height, 0)
	local front = cf.LookVector
	local side = cf.RightVector * 2
	local from = CFrame.lookAt(head + front * Config.Dog.StartDistance + side, head)
	local to = CFrame.lookAt(head + front * Config.Dog.EndDistance + side * 0.5, head)
	moveCamera(from, to, seconds)
end

local function shotBoat(seconds: number)
	stage.Visible = false
	local lamp = lampPos()
	local h = hull()
	if lamp == nil or h == nil then
		return
	end
	local toLamp = ((lamp - h.Position) * Vector3.new(1, 0, 1))
	local dir = if toLamp.Magnitude > 1 then toLamp.Unit else Vector3.new(0, 0, 1)
	local start = h.Position - dir * Config.Boat.Back + Vector3.new(0, Config.Boat.Up, 0)
	moveCamera(CFrame.lookAt(start, lamp), CFrame.lookAt(start + dir * Config.Boat.Push, lamp), seconds)
	-- the logo drops in, then the last line
	local logo: any = nil
	if UISkin.Ids.logo ~= 0 then
		logo = Instance.new("ImageLabel")
		logo.Name = "IntroLogo"
		logo.BackgroundTransparency = 1
		logo.Image = `rbxassetid://{UISkin.Ids.logo}`
		logo.Parent = gui
	end
	if logo then
		logo.AnchorPoint = Vector2.new(0.5, 0.5)
		logo.SizeConstraint = (Enum :: any).SizeConstraint.RelativeYY
		logo.Size = UDim2.fromScale(0.9, 0.36)
		logo.Position = UDim2.fromScale(0.5, -0.3)
		logo.ScaleType = Enum.ScaleType.Fit
		logo.ZIndex = 12
		TweenService:Create(logo, TweenInfo.new(0.7, Enum.EasingStyle.Bounce), { Position = UDim2.fromScale(0.5, 0.38) }):Play()
	else
		local title = makeLabel(gui, "PARANORMAL PETS", 44, UDim2.fromScale(0.5, 0.38), true)
		title.TextColor3 = GOLD
		fade(title, { TextTransparency = 0 }, 0.6)
	end
	local shot = current
	task.delay(0.9, function()
		if not skipped and current == shot and gui.Parent then
			say(Config.TitleLine)
		end
	end)
end

local SHOTS: { [string]: (number) -> () } = { Lamp = shotLamp, Steal = shotSteal, Dog = shotDog, Boat = shotBoat }

---------------------------------------------------------------- play

local function lockPlayer(locked: boolean)
	if controls == nil then
		local scripts = player:FindFirstChild("PlayerScripts")
		local module = if scripts then scripts:FindFirstChild("PlayerModule") else nil
		if module then
			local ok, pm = pcall(require, module)
			if ok and pm then
				controls = (pm :: any):GetControls()
			end
		end
	end
	if controls then
		if locked then
			controls:Disable()
		else
			controls:Enable()
		end
	end
	local playerGui = player:FindFirstChild("PlayerGui")
	if locked and playerGui then
		for _, inst in playerGui:GetChildren() do
			local g: any = inst
			if g:IsA("ScreenGui") and g ~= gui and g.Name ~= "Loading" and g.Enabled then
				g.Enabled = false
				table.insert(hidden, g)
			end
		end
	elseif not locked then
		for _, g in hidden do
			g.Enabled = true
		end
		table.clear(hidden)
	end
end

local function finish()
	local cam: any = Workspace.CurrentCamera
	fade(dip, { BackgroundTransparency = 0 }, 0.3)
	task.wait(0.3)
	cam.CameraType = Enum.CameraType.Custom
	local root = dogRoot()
	if root then
		local look: Vector3 = root.CFrame.LookVector
		cam.CFrame = CFrame.lookAt(root.Position - look * 16 + Vector3.new(0, 7, 0), root.Position)
	end
	lockPlayer(false)
	fade(dip, { BackgroundTransparency = 1 }, 0.4)
	for _, c in gui:GetChildren() do
		if c ~= dip then
			c:Destroy()
		end
	end
	task.delay(0.45, function()
		gui:Destroy()
	end)
end

local function play()
	lockPlayer(true)
	for i, shot in Config.Shots do
		if skipped then
			break
		end
		local run = SHOTS[shot.Kind]
		current = i
		if i > 1 then
			cut(function()
				advance = false -- a Next press ends one shot; the new shot starts fresh
				run(shot.Seconds)
			end)
		end
		advance = false
		if nextButton and i == #Config.Shots then
			nextButton.Text = Config.Buttons.LastText
		end
		if shot.Line ~= "" then
			task.delay(Config.FadeSeconds, function()
				if not skipped and current == i then
					say(shot.Line)
				end
			end)
		end
		waitOrSkip(shot.Seconds)
	end
	finish()
end

-- Should this dog see the intro? (save loaded and fewer than MaxRuns finished nights)
local function wanted(): boolean
	if not Config.Enabled or played then
		return false
	end
	local t0 = os.clock()
	while not DataController.IsLoaded() and os.clock() - t0 < Config.DataWaitSeconds do
		task.wait(0.1)
	end
	if not DataController.IsLoaded() then
		return false
	end
	local pets: any = DataController.Get("Pets")
	local runs = if type(pets) == "table" and type(pets.Runs) == "number" then pets.Runs else 0
	return runs < Config.MaxRuns and player:GetAttribute("InMap") ~= true
end

-- Called by LoadingController while the first cover is still up. Returns true if the intro took the camera.
local function onFirstReveal(): boolean
	if not wanted() then
		return false
	end
	played = true
	build()
	local first = Config.Shots[1]
	current = 1
	if first then
		SHOTS[first.Kind](first.Seconds) -- the first frame is ready under the cover
	end
	task.spawn(play)
	return true
end

-- Init: runs once when the client starts. Must not yield.
function IntroController:Init()
	LoadingController.setFirstRevealHook(onFirstReveal)
end

function IntroController:Start() end

return IntroController
