--!strict
-- MemoriesController: Old Wick's memories page and the story's ending (Config/Story.Memories, Config/Story.Ending; STORY.md).
--   * A Memories button on the Pet Book opens "WICK'S MEMORIES": every memory you have earned (one for each finished night), in
--     order, and the next one as a locked line, so a kid can read the story again.
--   * The ending: once a dog has earned the last memory, the next time it is in the lobby it watches the Lamplighter's light find
--     Old Wick at last. He puts the lantern down and opens every cage himself, and every pet comes home. It plays once by itself
--     (RequestEndingSeen saves Pets.EndingSeen), then any time from the memories page ("Watch the ending").
--   * The ending is shot like the intro (Pets/IntroController): letterbox bars, one short line per shot, Next and Skip all.
-- The server only stores that the ending was seen; everything here is for show.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Story = require(ReplicatedStorage.Shared.Config.Story)
local IntroConfig = require(ReplicatedStorage.Shared.Config.Intro)
local Creatures = require(ReplicatedStorage.Shared.Config.Creatures)
local UISkin = require(ReplicatedStorage.Shared.Config.UISkin)
local VoxelUI = require(ReplicatedStorage.Shared.UI.VoxelUI)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local DataController = require(script.Parent.Parent.DataController)

local MemoriesController = {}

local player = Players.LocalPlayer
local BODY = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
local GOLD = Color3.fromRGB(255, 214, 90)
local TEAL = Color3.fromRGB(60, 255, 208)
local NIGHT = Color3.fromRGB(10, 6, 22)
local PANEL = Color3.fromRGB(42, 27, 71)
local ROW = Color3.fromRGB(59, 39, 99)
local SOFT = Color3.fromRGB(200, 205, 225)
local CAGE_PETS = { "SheetPup", "JellyKitty", "BalloonPup", "FogFox", "MothBunny" } -- the pets that hop out of the cages

local page: any = nil
local list: any = nil
local countLabel: any = nil
local endingButton: any = nil
local playing = false
local autoPlayed = false

---------------------------------------------------------------- save helpers

local function pets(): any
	local p = DataController.Get("Pets")
	return if type(p) == "table" then p else {}
end

local function earned(): number
	local runs = pets().Runs
	return math.min(if type(runs) == "number" then runs else 0, #Story.Beats)
end

local function endingEarned(): boolean
	return earned() >= #Story.Beats
end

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

---------------------------------------------------------------- the memories page

local function text(parent: any, words: string, size: number, color: Color3, pos: UDim2, extent: UDim2, align: Enum.TextXAlignment?): any
	local l: any = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.FontFace = BODY
	l.Text = words
	l.TextSize = size
	l.TextColor3 = color
	l.TextWrapped = true
	l.TextXAlignment = align or Enum.TextXAlignment.Left
	l.Position = pos
	l.Size = extent
	l:SetAttribute("Vox", "none")
	l.Parent = parent
	return l
end

local function refresh()
	if list == nil then
		return
	end
	for _, c in list:GetChildren() do
		if not c:IsA("UIListLayout") then
			c:Destroy()
		end
	end
	local have = earned()
	for i = 1, math.min(have + 1, #Story.Beats) do
		local open = i <= have
		local r: any = Instance.new("Frame")
		r.Size = UDim2.new(1, -8, 0, 50)
		r.BackgroundColor3 = if open then ROW else Color3.fromRGB(34, 24, 54)
		r.LayoutOrder = i
		r:SetAttribute("Vox", "card")
		r.Parent = list
		text(r, tostring(i), 22, if open then GOLD else SOFT, UDim2.fromOffset(10, 0), UDim2.new(0, 34, 1, 0), Enum.TextXAlignment.Center)
		text(r, if open then Story.Beats[i] else Story.Memories.Locked, if open then 19 else 16, if open then Color3.new(1, 1, 1) else SOFT, UDim2.fromOffset(52, 0), UDim2.new(1, -62, 1, 0))
		if not open then
			VoxelUI.icon("lock", r, 26, UDim2.new(1, -10, 0.5, 0), Vector2.new(1, 0.5))
		end
	end
	countLabel.Text = Story.Memories.Count:gsub("{have}", tostring(have)):gsub("{total}", tostring(#Story.Beats))
	endingButton.Visible = endingEarned() and Story.Ending.Enabled
end

local function buildPage()
	local gui: any = Instance.new("ScreenGui")
	gui.Name = "Memories"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 14
	gui.Parent = player:WaitForChild("PlayerGui")
	local p: any = Instance.new("Frame")
	p.Name = "Panel"
	p.AnchorPoint = Vector2.new(0.5, 0.5)
	p.Position = UDim2.fromScale(0.5, 0.5)
	p.Size = UDim2.fromOffset(560, 470)
	p.BackgroundColor3 = PANEL
	p.Visible = false
	p.Parent = gui
	local scale: any = Instance.new("UISizeConstraint")
	scale.MaxSize = Vector2.new(560, 470)
	scale.Parent = p
	if VoxelUI.ready() then
		p:SetAttribute("Vox", "panel")
		VoxelUI.titlePlate(p, Story.Memories.Title, nil, 340)
	else
		text(p, Story.Memories.Title, 28, GOLD, UDim2.fromOffset(18, 8), UDim2.new(1, -90, 0, 36))
	end
	page = p
	local close: any = Instance.new("TextButton")
	close.Name = "Close"
	close.Text = if VoxelUI.ready() then "" else "X"
	close.FontFace = BODY
	close.TextSize = 20
	close.TextColor3 = Color3.new(1, 1, 1)
	close.BackgroundColor3 = Color3.fromRGB(120, 60, 60)
	close:SetAttribute("VoxColor", "red")
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -14, 0, -6)
	close.Size = UDim2.fromOffset(56, 50)
	close.ZIndex = 6
	close.Parent = p
	close.Activated:Connect(function()
		p.Visible = false
	end)
	countLabel = text(p, "", 18, TEAL, UDim2.fromOffset(24, 56), UDim2.new(0.5, 0, 0, 30))
	local e: any = Instance.new("TextButton")
	e.Name = "WatchEnding"
	e.Text = Story.Memories.EndingButton
	e.FontFace = BODY
	e.TextSize = 18
	e.TextColor3 = Color3.new(1, 1, 1)
	e.BackgroundColor3 = Color3.fromRGB(200, 150, 40)
	e:SetAttribute("VoxColor", "gold")
	e.AnchorPoint = Vector2.new(1, 0)
	e.Position = UDim2.new(1, -20, 0, 52)
	e.Size = UDim2.fromOffset(190, 40)
	e.Visible = false
	e.Parent = p
	endingButton = e
	local s: any = Instance.new("ScrollingFrame")
	s.Name = "List"
	s.BackgroundTransparency = 1
	s.BorderSizePixel = 0
	s.Position = UDim2.fromOffset(20, 100)
	s.Size = UDim2.new(1, -40, 1, -116)
	s.CanvasSize = UDim2.new()
	s.AutomaticCanvasSize = Enum.AutomaticSize.Y
	s.ScrollingDirection = Enum.ScrollingDirection.Y
	s.ScrollBarThickness = 8
	s:SetAttribute("Vox", "none")
	s.Parent = p
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = s
	list = s
end

-- The Memories button sits on the Pet Book, left of its Close button.
local function hookBook()
	local forms = player:WaitForChild("PlayerGui"):WaitForChild("FormsGui", 20)
	local book = if forms then forms:FindFirstChild("Book") else nil
	if book == nil then
		return
	end
	local b: any = Instance.new("TextButton")
	b.Name = "MemoriesButton"
	b.Text = Story.Memories.ButtonText
	b.FontFace = BODY
	b.TextSize = 20
	b.TextColor3 = Color3.new(1, 1, 1)
	b.BackgroundColor3 = Color3.fromRGB(60, 160, 170)
	b:SetAttribute("VoxColor", "teal")
	b.Position = UDim2.new(1, -254, 0, 10)
	b.Size = UDim2.fromOffset(116, 44)
	b.Parent = book
	b.Activated:Connect(function()
		page.Visible = not page.Visible
		if page.Visible then
			book.Visible = false
			refresh()
		end
	end)
end

---------------------------------------------------------------- the ending

local gui: any = nil
local line: any = nil
local dip: any = nil
local stage: any = nil
local nextButton: any = nil
local skipped = false
local advance = false
local current = 0
local hidden: { any } = {}
local controls: any = nil

local function fade(inst: any, props: { [string]: any }, seconds: number?)
	TweenService:Create(inst, TweenInfo.new(seconds or IntroConfig.FadeSeconds), props):Play()
end

local function bigLabel(parent: any, words: string, size: number, pos: UDim2): any
	local l: any = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.Position = pos
	l.Size = UDim2.new(0.9, 0, 0, size + 12)
	l.FontFace = VoxelUI.PixelFont
	l.TextSize = size
	l.TextWrapped = true
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextStrokeTransparency = 0.2
	l.TextStrokeColor3 = NIGHT
	l.Text = words
	l.TextTransparency = 1
	l.ZIndex = 20
	l:SetAttribute("Vox", "none")
	l.Parent = parent
	local cap: any = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = size
	cap.MinTextSize = 10
	cap.Parent = l
	return l
end

local function box(parent: any, color: Color3, pos: UDim2, size: UDim2, z: number, round: boolean?): any
	local f: any = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = pos
	f.Size = size
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	f.ZIndex = z
	f:SetAttribute("Vox", "none")
	if round then
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0.5, 0)
		c.Parent = f
	end
	f.Parent = parent
	return f
end

local function buildEnding()
	gui = Instance.new("ScreenGui")
	gui.Name = "Ending"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 990
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui:SetAttribute("Vox", "none")
	for _, top in { true, false } do
		local bar: any = box(gui, Color3.new(0, 0, 0), UDim2.fromScale(0.5, if top then 0 else 1), UDim2.fromScale(1, IntroConfig.LetterboxScale), 10)
		bar.AnchorPoint = Vector2.new(0.5, if top then 0 else 1)
	end
	stage = box(gui, NIGHT, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1), 2)
	stage.Visible = false
	dip = box(gui, Color3.new(0, 0, 0), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1), 15)
	dip.BackgroundTransparency = 0
	line = bigLabel(gui, "", 34, UDim2.new(0.5, 0, 1 - IntroConfig.LetterboxScale - 0.08, 0))
	local cfg = IntroConfig.Buttons
	local function button(name: string, words: string, right: number, width: number, style: string): any
		local b: any = Instance.new("TextButton")
		b.Name = name
		b.Text = words
		b.AnchorPoint = Vector2.new(1, 0)
		b.Position = UDim2.new(1, -right, 0, 12)
		b.Size = UDim2.fromOffset(width, cfg.Height)
		b.BackgroundColor3 = Color3.fromRGB(70, 70, 90)
		b.TextColor3 = Color3.new(1, 1, 1)
		b.FontFace = BODY
		b.TextSize = 22
		b.ZIndex = 30
		b.Parent = gui
		VoxelUI.button(b, style)
		return b
	end
	button("SkipAll", cfg.SkipAllText, 16, cfg.SkipAllWidth, "slate").Activated:Connect(function()
		skipped = true
	end)
	nextButton = button("Next", cfg.NextText, 16 + cfg.SkipAllWidth + cfg.Gap, cfg.NextWidth, "green")
	nextButton.Activated:Connect(function()
		advance = true
	end)
	gui.Parent = player:WaitForChild("PlayerGui")
end

local function say(words: string)
	line.Text = words
	fade(line, { TextTransparency = if words == "" then 1 else 0 })
end

local function waitOrSkip(seconds: number)
	local t0 = os.clock()
	while os.clock() - t0 < seconds and not skipped and not advance do
		task.wait(0.05)
	end
end

local function clearStage()
	for _, c in stage:GetChildren() do
		c:Destroy()
	end
	stage.Visible = true
	if UISkin.Ids.tile_night ~= 0 then
		VoxelUI.tile(stage)
	end
end

local function moveCamera(from: CFrame, to: CFrame, seconds: number)
	local cam: any = Workspace.CurrentCamera
	cam.CameraType = Enum.CameraType.Scriptable
	cam.CFrame = from
	cam.Focus = CFrame.new(to.Position + to.LookVector * 30) -- the world draws its detail around the focus, not the camera
	TweenService:Create(cam, TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { CFrame = to }):Play()
end

local function screenH(): number
	return math.max(200, gui.AbsoluteSize.Y)
end

-- 1. The Lamplighter alone with his lantern, its light sweeping the dark, slowing, then still.
local function shotLamp(seconds: number)
	clearStage()
	local h = screenH()
	local keeper = VoxelUI.portrait("lamplighter", stage, math.floor(h * 0.62), UDim2.fromScale(0.62, 0.5), Vector2.new(0.5, 0.5))
	if keeper then
		keeper.ZIndex = 4
	end
	local pivot = box(stage, GOLD, UDim2.fromScale(0.585, 0.7), UDim2.fromOffset(2, 2), 3)
	pivot.BackgroundTransparency = 1
	local beam = box(pivot, GOLD, UDim2.fromScale(0.5, 0.5), UDim2.new(0, math.floor(gui.AbsoluteSize.X * 0.55), 0, math.floor(h * 0.14)), 3)
	beam.AnchorPoint = Vector2.new(1, 0.5)
	beam.BackgroundTransparency = 0.45
	local fadeOut: any = Instance.new("UIGradient")
	fadeOut.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 0) })
	fadeOut.Parent = beam
	task.spawn(function()
		local t0 = os.clock()
		while os.clock() - t0 < seconds and not skipped and not advance and pivot.Parent do
			local t = os.clock() - t0
			local slow = math.clamp(1 - t / (seconds * 0.8), 0, 1) -- the sweep slows down and stops
			pivot.Rotation = 20 + math.sin(t * 2.4) * 30 * slow
			task.wait()
		end
	end)
end

-- 2. The Lamplighter's beam sweeps, stops on the ghost of Old Wick, and Wick lights up: he can see him.
local function shotFound(seconds: number)
	clearStage()
	local h = screenH()
	local keeper = VoxelUI.portrait("lamplighter", stage, math.floor(h * 0.6), UDim2.fromScale(0.76, 0.5), Vector2.new(0.5, 0.5))
	local wick = VoxelUI.portrait("dog", stage, math.floor(h * 0.3), UDim2.fromScale(0.26, 0.6), Vector2.new(0.5, 0.5))
	-- the beam hangs off a pivot at his lantern, so turning the pivot swings the light from the lantern
	local pivot = box(stage, GOLD, UDim2.fromScale(0.725, 0.7), UDim2.fromOffset(2, 2), 3)
	pivot.BackgroundTransparency = 1
	local beam = box(pivot, GOLD, UDim2.fromScale(0.5, 0.5), UDim2.new(0, math.floor(gui.AbsoluteSize.X * 0.5), 0, math.floor(h * 0.16)), 3)
	beam.AnchorPoint = Vector2.new(1, 0.5)
	beam.BackgroundTransparency = 0.45
	local fadeOut: any = Instance.new("UIGradient") -- brightest at the lantern, fading away from it
	fadeOut.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 0) })
	fadeOut.Parent = beam
	pivot.Rotation = 30
	if keeper then
		keeper.ZIndex = 4
	end
	if wick then
		wick.ZIndex = 5
		wick.ImageColor3 = TEAL
		wick.ImageTransparency = 0.55 -- a ghost: grown-ups can't see him
	end
	task.spawn(function()
		local t0 = os.clock()
		while os.clock() - t0 < seconds * 0.45 and not skipped and not advance and pivot.Parent do
			pivot.Rotation = 18 + math.sin((os.clock() - t0) * 2.2) * 22 -- the light searching
			task.wait()
		end
		if skipped or advance or pivot.Parent == nil then
			return
		end
		fade(pivot, { Rotation = 5 }, 0.6) -- it stops on Wick
		fade(beam, { BackgroundTransparency = 0.2 }, 0.6)
		task.wait(0.6)
		if wick and wick.Parent then
			fade(wick, { ImageColor3 = Color3.new(1, 1, 1), ImageTransparency = 0 }, 0.8) -- found: he can see him
			fade(wick, { Position = UDim2.fromScale(0.26, 0.56) }, 0.3)
		end
	end)
end

-- 3. He puts the lantern down and Wick runs to him.
local function shotLantern(seconds: number)
	clearStage()
	local h = screenH()
	local keeper = VoxelUI.portrait("lamplighter", stage, math.floor(h * 0.6), UDim2.fromScale(0.62, 0.5), Vector2.new(0.5, 0.5))
	local glow = box(stage, GOLD, UDim2.fromScale(0.74, 0.36), UDim2.fromScale(0.16, 0.16), 3, true)
	glow.SizeConstraint = Enum.SizeConstraint.RelativeYY
	glow.BackgroundTransparency = 0.45
	local wick = VoxelUI.portrait("dog", stage, math.floor(h * 0.28), UDim2.fromScale(0.08, 0.62), Vector2.new(0.5, 0.5))
	if keeper then
		keeper.ZIndex = 4
	end
	fade(glow, { Position = UDim2.fromScale(0.74, 0.74), Size = UDim2.fromScale(0.1, 0.1), BackgroundTransparency = 0.6 }, seconds * 0.4)
	if wick then
		wick.ZIndex = 5
		local run = TweenInfo.new(seconds * 0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(wick, run, { Position = UDim2.fromScale(0.42, 0.62) }):Play()
		task.spawn(function()
			local t0 = os.clock()
			while os.clock() - t0 < seconds and wick.Parent and not skipped and not advance do
				wick.Rotation = math.sin((os.clock() - t0) * 18) * 5 -- a happy wiggle
				task.wait()
			end
		end)
	end
end

-- 4. A row of cages; the bars lift and the pets hop out.
local function shotCages(seconds: number)
	clearStage()
	local h = screenH()
	local n = #CAGE_PETS
	for i, id in CAGE_PETS do
		local x = (i - 0.5) / n
		local key = if Creatures.ById[id] then id else "sheet_pup"
		local pet = VoxelUI.portrait(key, stage, math.floor(h * 0.17), UDim2.fromScale(x, 0.52), Vector2.new(0.5, 0.5))
		local bars = box(stage, Color3.fromRGB(40, 34, 56), UDim2.fromScale(x, 0.52), UDim2.fromOffset(math.floor(h * 0.2), math.floor(h * 0.22)), 6)
		bars.BackgroundTransparency = 1
		for b = 1, 4 do
			local bar = box(bars, Color3.fromRGB(150, 150, 170), UDim2.fromScale(b / 5, 0.5), UDim2.new(0, 5, 1, 0), 7)
			bar.BackgroundTransparency = 0
		end
		local top = box(bars, Color3.fromRGB(110, 100, 130), UDim2.fromScale(0.5, 0), UDim2.new(1, 0, 0, 8), 7)
		top.BackgroundTransparency = 0
		if pet then
			pet.ZIndex = 5
		end
		task.delay(seconds * 0.25 + i * 0.25, function()
			if skipped or advance or bars.Parent == nil then
				return
			end
			fade(bars, { Position = UDim2.fromScale(x, -0.3) }, 0.5)
			if pet then
				local hop = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, true)
				TweenService:Create(pet, hop, { Position = UDim2.fromScale(x, 0.4) }):Play()
			end
		end)
	end
end

-- 5. Home: over Pawprint Hollow, every candle lit, then the end card.
local function shotHome(seconds: number)
	stage.Visible = false
	local spawn = child(Workspace, "Map", "Lobby", "LobbySpawn")
	if spawn then
		local at: Vector3 = spawn.Position
		moveCamera(CFrame.lookAt(at + Vector3.new(0, 40, -22), at + Vector3.new(0, 5, 48)), CFrame.lookAt(at + Vector3.new(0, 26, -6), at + Vector3.new(0, 5, 52)), seconds + Story.Ending.EndSeconds)
	end
end

local SHOTS: { [string]: (number) -> () } = { Lamp = shotLamp, Found = shotFound, Lantern = shotLantern, Cages = shotCages, Home = shotHome }

local function lockPlayer(locked: boolean)
	if controls == nil then
		local module = child(player, "PlayerScripts", "PlayerModule")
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
	fade(dip, { BackgroundTransparency = 0 }, 0.3)
	task.wait(0.3)
	local cam: any = Workspace.CurrentCamera
	cam.CameraType = Enum.CameraType.Custom
	RunService:UnbindFromRenderStep("EndingHide")
	player:SetAttribute("Cutscene", nil)
	lockPlayer(false)
	Net.Client.fire("RequestEndingSeen")
	gui:Destroy()
	gui = nil
	playing = false
end

local function play()
	if playing then
		return
	end
	playing = true
	skipped, advance, current = false, false, 0
	if page then
		page.Visible = false
	end
	buildEnding()
	player:SetAttribute("Cutscene", true) -- the coach card and other helpers stay out of the way
	lockPlayer(true)
	-- screens that turn themselves back on stay hidden until the ending is over (checked after every other update)
	RunService:BindToRenderStep("EndingHide", Enum.RenderPriority.Last.Value, function()
		lockPlayer(true)
	end)
	local shots = Story.Ending.Shots
	for i, shot in shots do
		if skipped then
			break
		end
		current = i
		fade(dip, { BackgroundTransparency = 0 }, IntroConfig.FadeSeconds)
		fade(line, { TextTransparency = 1 }, IntroConfig.FadeSeconds)
		if i > 1 then
			waitOrSkip(IntroConfig.FadeSeconds)
		end
		advance = false
		SHOTS[shot.Kind](shot.Seconds)
		if shot.Kind == "Home" then
			-- the camera jumped far: give the world a moment to draw under the black before it shows
			local t0 = os.clock()
			while os.clock() - t0 < 1.5 and not skipped do
				task.wait(0.05)
			end
		end
		fade(dip, { BackgroundTransparency = 1 }, IntroConfig.FadeSeconds)
		if i == #shots then
			nextButton.Text = IntroConfig.Buttons.LastText
		end
		task.delay(IntroConfig.FadeSeconds, function()
			if not skipped and current == i and gui then
				say(shot.Line)
			end
		end)
		waitOrSkip(shot.Seconds)
	end
	if not skipped then
		-- the end card over the Hollow
		advance = false
		say("")
		local title = bigLabel(gui, Story.Ending.EndTitle, 64, UDim2.fromScale(0.5, 0.4))
		title.TextColor3 = GOLD
		local sub = bigLabel(gui, Story.Ending.EndLine, 26, UDim2.fromScale(0.5, 0.52))
		fade(title, { TextTransparency = 0 }, 0.8)
		task.delay(0.6, function()
			if sub.Parent then
				fade(sub, { TextTransparency = 0 }, 0.8)
			end
		end)
		waitOrSkip(Story.Ending.EndSeconds)
	end
	finish()
end

-- Plays the ending by itself once: the last memory is earned, it was never seen, and the dog is standing in the lobby.
local function maybeAutoPlay()
	if autoPlayed or playing or not Story.Ending.Enabled or not DataController.IsLoaded() then
		return
	end
	if not endingEarned() or pets().EndingSeen == true or player:GetAttribute("InMap") == true then
		return
	end
	autoPlayed = true
	task.delay(6, function() -- let the results screen and the trip home finish first
		if player:GetAttribute("InMap") ~= true and pets().EndingSeen ~= true then
			play()
		else
			autoPlayed = false
		end
	end)
end

-- Studio / tests: play the ending now.
function MemoriesController.playEnding()
	task.spawn(play)
end

function MemoriesController:Init() end

function MemoriesController:Start()
	buildPage()
	endingButton.Activated:Connect(function()
		task.spawn(play)
	end)
	task.spawn(hookBook)
	DataController.OnChanged("Pets", function()
		if page and page.Visible then
			refresh()
		end
		maybeAutoPlay()
	end)
	DataController.OnLoaded(maybeAutoPlay)
	player:GetAttributeChangedSignal("InMap"):Connect(maybeAutoPlay)
	maybeAutoPlay()
end

return MemoriesController
