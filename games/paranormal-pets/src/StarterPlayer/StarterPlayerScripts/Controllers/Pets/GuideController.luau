--!strict
-- GuideController: three small helpers that make the first minutes and the night easier to read.
--   * Guide paw: for your first few nights a small voxel paw and a short line show the next thing to do (portal -> boat -> nearest loot -> bring it back).
--   * Combo chip: "Combo x1.3" while banking quickly without being chased (the server owns the number).
--   * Scout role: the Lamplighter glows through walls for a Scout.
-- Client only reads.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local UserInputService = game:GetService("UserInputService")

local CarryConfig = require(ReplicatedStorage.Shared.Config.Carry)
local MapPlaces = require(ReplicatedStorage.Shared.Pets.MapPlaces)
local VoxelUI = require(ReplicatedStorage.Shared.UI.VoxelUI)
local OnboardingRules = require(ReplicatedStorage.Shared.Pets.OnboardingRules)
local DataController = require(script.Parent.Parent.DataController)

local GuideController = {}

local player = Players.LocalPlayer
local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
local GUIDE_NIGHTS = 3 -- the arrow shows until you have finished this many nights

local marker: any = nil
local markerLabel: any = nil
local comboChip: any = nil
local highlight: any = nil
local guideLine: any = nil
local promptsShown: { [Instance]: boolean } = {} -- button prompts on screen now (ProximityPromptService)
local rowedThisNight = false -- sat at the helm since the night started (then the guide stops saying "Get in the boat!")

-- Paw trail (v135 review add 4): for your first nights, glowing paw prints on the ground lead from your dog toward the next thing to
-- do (the boat, the nearest cage, the bank), with a wave running along them so the way is clear on a small phone.
local PAWS = 8
local PAW_STEP = 4 -- studs between prints
local PAW_COLOR = Color3.fromRGB(255, 214, 110)
local trail: any = nil
local paws: { any } = {}
local trailParams = RaycastParams.new()
trailParams.FilterType = Enum.RaycastFilterType.Include

local function buildTrail()
	trail = Instance.new("Folder")
	trail.Name = "GuideTrail"
	for i = 1, PAWS do
		local paw: any = Instance.new("Model")
		paw.Name = `Paw{i}`
		local function bit(name: string, size: Vector3, offset: Vector3)
			local p: any = Instance.new("Part")
			p.Name = name
			p.Size = size
			p.Color = PAW_COLOR
			p.Material = Enum.Material.Neon
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.CastShadow = false
			p:SetAttribute("Offset", offset)
			p.Parent = paw
			if name == "Pad" then
				paw.PrimaryPart = p
			end
		end
		bit("Pad", Vector3.new(0.9, 0.1, 0.8), Vector3.zero)
		for t, x in { -0.45, 0, 0.45 } do
			bit(`Toe{t}`, Vector3.new(0.3, 0.1, 0.3), Vector3.new(x, 0, -0.7 - (if x == 0 then 0.1 else 0)))
		end
		paw.Parent = trail
		paws[i] = paw
	end
end

-- Lays the prints from `from` toward `to` (or hides them when `to` is nil).
local function updateTrail(from: Vector3?, to: Vector3?)
	if trail == nil then
		return
	end
	if from == nil or to == nil then
		trail.Parent = nil
		return
	end
	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	local dist = flat.Magnitude
	if dist < 10 then
		trail.Parent = nil
		return
	end
	local roots = {}
	for _, name in { "Map", "Map2" } do
		local m = Workspace:FindFirstChild(name)
		if m then
			table.insert(roots, m)
		end
	end
	trailParams.FilterDescendantsInstances = roots
	local dir = flat.Unit
	local side = dir:Cross(Vector3.yAxis)
	local count = math.min(PAWS, math.floor((dist - 4) / PAW_STEP))
	local wave = (os.clock() * 6) % (PAWS + 3)
	for i, paw in paws do
		local at = from + dir * (2 + i * PAW_STEP) + side * (if i % 2 == 0 then 0.5 else -0.5)
		local hit = Workspace:Raycast(at + Vector3.new(0, 4, 0), Vector3.new(0, -12, 0), trailParams)
		local show = i <= count and hit ~= nil
		local fade = 1 - math.clamp(1 - math.abs(wave - i) / 2, 0, 1) -- the bright wave travels toward the target
		local cf = if hit then CFrame.lookAt(hit.Position + Vector3.new(0, 0.06, 0), hit.Position + Vector3.new(0, 0.06, 0) + dir) else CFrame.new()
		for _, p in paw:GetChildren() do
			p.Transparency = if show then 0.15 + 0.55 * fade else 1
			if hit then
				p.CFrame = cf * CFrame.new(p:GetAttribute("Offset"))
			end
		end
	end
	trail.Parent = Workspace
end

-- True while OnboardingController's tip is showing (one line in the middle at a time).
local function tipShowing(): boolean
	local pg = player:FindFirstChild("PlayerGui")
	local g = if pg then pg:FindFirstChild("Onboarding") else nil
	local tip: any = if g then g:FindFirstChild("Tip") else nil
	return tip ~= nil and tip.Visible == true
end

-- The words for the device you are playing on right now.
local function device(): string
	return OnboardingRules.deviceOf((UserInputService :: any).PreferredInput.Name)
end

local function rootPos(): Vector3?
	local character = player.Character
	local root: any = if character then character:FindFirstChild("HumanoidRootPart") else nil
	return if root then root.Position else nil
end

local function pivotOf(inst: Instance): Vector3?
	local any: any = inst
	if inst:IsA("Model") then
		local cf: CFrame = any:GetPivot()
		return cf.Position
	elseif inst:IsA("BasePart") then
		local pos: Vector3 = any.Position
		return pos
	end
	return nil
end

-- Finds the nearest loose creature or relic to `from` (nobody holds it). Also says if it is still locked in a cage.
local function nearestLoot(from: Vector3): (Vector3?, number, boolean)
	local best: Vector3? = nil
	local bestD = math.huge
	local bestCaged = false
	for _, item in CollectionService:GetTagged(CarryConfig.Tag) do
		if item:IsDescendantOf(Workspace) and item:GetAttribute(CarryConfig.CarriedByAttribute) == nil then
			local p = pivotOf(item)
			if p then
				local d = (p - from).Magnitude
				if d < bestD then
					best, bestD, bestCaged = p, d, item:GetAttribute("Caged") == true
				end
			end
		end
	end
	return best, bestD, bestCaged
end

-- Works out what the arrow should point at and say right now (nil = hide it).
local function objective(): (Vector3?, string?)
	local from = rootPos()
	if from == nil or player:GetAttribute("BigMoment") == true or player:GetAttribute("Ghost") == true then
		return nil, nil -- nothing while a big moment plays or while you are knocked down
	end
	local state = Workspace:GetAttribute("RunState")
	if state ~= "Countdown" and state ~= "Running" then
		rowedThisNight = false -- a new night: the boat comes first again
	end
	local map = Workspace:FindFirstChild("Map")
	if player:GetAttribute("InMap") ~= true then
		local lobby = if map then map:FindFirstChild("Lobby") else nil
		local portal = if lobby then lobby:FindFirstChild("PortalTrigger") else nil
		if portal and (state == "Lobby" or state == "Countdown") then
			return pivotOf(portal), "Go through the portal"
		end
		return nil, nil
	end
	if state ~= "Countdown" and state ~= "Running" then
		return nil, nil
	end
	local yard = if map then map:FindFirstChild("Yard") else nil
	local van = if yard then yard:FindFirstChild("Van") else nil
	local hull: any = if van then van:FindFirstChild("Hull") else nil
	local hullPos: Vector3? = if hull then hull.Position else nil
	local wheel: any = if van then van:FindFirstChild("Wheel") else nil
	local rowSpot: any = if hull then hull:FindFirstChild("RowSpot") else nil
	local helmPos: Vector3? = if rowSpot then rowSpot.WorldPosition elseif wheel then wheel.Position else hullPos -- where the Row prompt is
	local carnival = MapPlaces.runMap() == "Carnival"
	if player:GetAttribute(CarryConfig.WeightAttribute) ~= nil then
		local zone = MapPlaces.bankZone()
		return (if zone then zone.Position else hullPos), (if carnival then "Bring it to the train" else "Bring it to the boat")
	end
	-- in the boat: rowing words, never "find loot"
	local character = player.Character
	local humanoid: any = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local loot, d, caged = nearestLoot(from)
	if humanoid and humanoid.SeatPart ~= nil then
		rowedThisNight = true
	end
	if humanoid and humanoid.SeatPart ~= nil then
		local far = loot ~= nil and hullPos ~= nil and (hullPos - loot).Magnitude > 40 -- the free pup on the lighthouse dock is ~130 from the start dock
		if far then
			return loot, (if device() == "Phone" then "Row to the lighthouse" else "WASD to row")
		end
		return nil, (if device() == "Phone" then "Tap Jump to hop out" elseif device() == "Pad" then "Press A to hop out" else "Space to hop out")
	end
	-- On the start dock: the first thing is the boat (v135 review F4). Until you are rowing, point at the helm.
	local boatFirst = not rowedThisNight and loot ~= nil and hullPos ~= nil and (hullPos - from).Magnitude < 30 and (loot - from).Magnitude > 60
	if not carnival and humanoid and humanoid.SeatPart == nil and boatFirst and helmPos then
		if (helmPos - from).Magnitude < 14 then
			return helmPos, (if device() == "Phone" then "Tap and hold Row" else "Hold G to row")
		end
		return helmPos, "Get in the boat!"
	end
	if loot and d < 70 then
		local dev = device()
		if caged then
			local hold = if dev == "Phone" then "Hold the lock button" elseif dev == "Pad" then "Hold RB on the lock" else "Hold E on the lock"
			return loot, (if d < 9 then hold else "Free the pet")
		end
		local press = if dev == "Phone" then "Tap Grab" elseif dev == "Pad" then "Press RB to grab" else "Press E to grab"
		-- only say "press" when the press would work (CarryController's reach), else just point at it
		return loot, (if d < CarryConfig.GrabRange then press else "Grab it")
	end
	if carnival then
		return loot, (if loot then "Find more pets" else nil)
	end
	local boatFarFromLoot = loot ~= nil and hullPos ~= nil and (hullPos - loot).Magnitude > 150
	if humanoid and humanoid.SeatPart == nil and hullPos and (hullPos - from).Magnitude < 40 and boatFarFromLoot then
		return helmPos, (if device() == "Phone" then "Tap and hold Row" else "Hold G to row")
	end
	if loot and boatFarFromLoot then
		return loot, "Row to the lighthouse"
	end
	if loot then
		return loot, "Find more pets"
	end
	return nil, nil
end

local function build()
	local gui: any = Instance.new("ScreenGui")
	gui.Name = "Guide"
	gui.ResetOnSpawn = false
	gui.Parent = player:WaitForChild("PlayerGui")
	local chip: any = Instance.new("TextLabel")
	chip.Name = "Combo" -- HudLayoutController finds it by name
	chip.AnchorPoint = Vector2.new(1, 0)
	chip.Position = UDim2.new(1, -12, 0, 100)
	chip.Size = UDim2.fromOffset(150, 34)
	chip.BackgroundColor3 = Color3.fromRGB(42, 27, 71)
	chip.FontFace = FONT
	chip.TextSize = 20
	chip.TextColor3 = Color3.fromRGB(255, 138, 43)
	chip.Visible = false
	local c: any = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 4)
	c.Parent = chip
	local s: any = Instance.new("UIStroke")
	s.Color = Color3.fromRGB(60, 255, 208)
	s.Thickness = 2
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = chip
	chip.Parent = gui
	comboChip = chip

	local part: any = Instance.new("Part")
	part.Name = "GuideMarker"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.one
	part.Parent = nil
	marker = part
	-- a small voxel paw with the distance under it (no glowing ball, no "studs")
	local bb: any = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(60, 62)
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb:SetAttribute("Vox", "none")
	bb.Parent = part
	if VoxelUI.icon("paw", bb, 40, UDim2.fromOffset(10, 0)) == nil then
		local dot: any = Instance.new("Frame")
		dot.BackgroundColor3 = Color3.fromRGB(255, 214, 90)
		dot.Size = UDim2.fromOffset(20, 20)
		dot.Position = UDim2.fromOffset(20, 10)
		local dc: any = Instance.new("UICorner")
		dc.CornerRadius = UDim.new(1, 0)
		dc.Parent = dot
		dot.Parent = bb
	end
	local l: any = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Position = UDim2.fromOffset(0, 40)
	l.Size = UDim2.new(1, 0, 0, 20)
	l.FontFace = FONT
	l.TextSize = 16
	l.TextColor3 = Color3.fromRGB(255, 240, 150)
	l.TextStrokeTransparency = 0.2
	l.Parent = bb
	markerLabel = l
	-- The words live on a HUD line (never hidden behind the top bar); the marker only shows the distance.
	local line: any = Instance.new("TextLabel")
	line.Name = "Line" -- HudLayoutController finds it by name
	line.BackgroundTransparency = 1
	line.AnchorPoint = Vector2.new(0.5, 0)
	line.Position = UDim2.new(0.5, 0, 0, 216)
	line.Size = UDim2.new(0.8, 0, 0, 30)
	line.FontFace = FONT
	line.TextSize = 24
	line.TextColor3 = Color3.fromRGB(255, 240, 150)
	line.TextStrokeTransparency = 0.2
	line.Visible = false
	line.Parent = gui
	guideLine = line
end

local function ensureHighlight(): any
	if highlight == nil then
		local h: any = Instance.new("Highlight")
		h.FillColor = Color3.fromRGB(255, 80, 80)
		h.FillTransparency = 0.7
		h.OutlineColor = Color3.fromRGB(255, 120, 120)
		h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		highlight = h
	end
	return highlight
end

local function step()
	local pets: any = DataController.Get("Pets") or {}
	-- Guide arrow (first nights only).
	local pos, text = nil, nil
	if (pets.Runs or 0) < GUIDE_NIGHTS then
		pos, text = objective()
	end
	local seated = false
	do
		local character = player.Character
		local hum: any = if character then character:FindFirstChildOfClass("Humanoid") else nil
		seated = hum ~= nil and hum.SeatPart ~= nil
	end
	updateTrail(if pos and not seated and player:GetAttribute("Ghost") ~= true then rootPos() else nil, pos)
	if marker then
		if pos then
			marker.Position = pos + Vector3.new(0, 5 + math.sin(os.clock() * 4) * 0.4, 0)
			local from = rootPos()
			local dist = if from then math.floor((pos - from).Magnitude) else 0
			-- no paw when you are already there, or while carrying (the bank coin shows the way then)
			local carrying = player:GetAttribute(CarryConfig.MouthAttribute) ~= nil
			marker.Parent = if dist < 10 or carrying then nil else Workspace
			markerLabel.Text = if dist < 15 then "" else `{dist}m`
			guideLine.Text = text
			guideLine.Visible = true
		else
			marker.Parent = nil
			guideLine.Text = text or ""
			guideLine.Visible = text ~= nil
		end
		-- one line at a time: while the Lamplighter alert shows ("RUN!", "He heard something..."), the guide line waits
		local lamp = Workspace:GetAttribute("LamplighterState")
		if (Workspace:GetAttribute("RunState") == "Running" and (lamp == "Investigate" or lamp == "Chase" or lamp == "Search"))
			or player:GetAttribute("WickTalking") == true then
			guideLine.Visible = false
		end
		-- ...and while a tip or a button prompt is on screen, which already say what to press (v135 review F3)
		if next(promptsShown) ~= nil or tipShowing() then
			guideLine.Visible = false
		end
	end
	-- Combo chip.
	if comboChip then
		local mult = Workspace:GetAttribute("Combo") or 1
		local ends = Workspace:GetAttribute("ComboEnds") or 0
		local show = mult > 1.001 and ends > Workspace:GetServerTimeNow() and Workspace:GetAttribute("RunState") == "Running"
			and OnboardingRules.unlocked(pets.Runs, "Combo")
		comboChip.Visible = show
		if show then
			comboChip.Text = `Combo x{string.format("%.1f", mult)}`
		end
	end
	-- Scout: see the Lamplighter through walls.
	local live = Workspace:FindFirstChild("Live")
	local lamp = if live then live:FindFirstChild("Lamplighter") else nil
	local h = ensureHighlight()
	if pets.Role == "Scout" and lamp and Workspace:GetAttribute("RunState") == "Running" then
		h.Adornee = lamp
		h.Parent = Workspace
	else
		h.Adornee = nil
		h.Parent = nil
	end
end

-- Init: nothing to set up. Must not yield.
function GuideController:Init() end

-- Start: builds the little UI and updates it a few times a second.
function GuideController:Start()
	build()
	buildTrail()
	ProximityPromptService.PromptShown:Connect(function(prompt: ProximityPrompt)
		promptsShown[prompt] = true
	end)
	ProximityPromptService.PromptHidden:Connect(function(prompt: ProximityPrompt)
		promptsShown[prompt] = nil
	end)
	local acc = 0
	RunService.RenderStepped:Connect(function(dt: number)
		acc += dt
		if acc >= 0.1 then
			acc = 0
			step()
		end
	end)
end

return GuideController
