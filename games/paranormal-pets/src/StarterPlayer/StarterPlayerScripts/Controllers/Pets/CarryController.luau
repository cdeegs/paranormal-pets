--!strict
-- CarryController: grab and drop on YOUR screen (Batch 2).
--   PC: E grabs the glowing item, E again drops it. Gamepad: R1. Phone: the Grab button (it says Drop while carrying).
--   The nearest item you could grab glows (a local Highlight), so you know what E will pick up.
--   Toss (Batch 3): HOLD Q (gamepad R2, phone Toss button) to charge, LET GO to throw. A quick tap just drops it.
-- The client only ASKS (RequestGrab, RequestDrop, RequestToss with a 0..1 charge). CarryService checks everything again and may say no; the reason
-- comes back as CarryRefused and shows as a toast.
local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local UserInputService = game:GetService("UserInputService")
local ProximityPromptService: any = (game :: any):GetService("ProximityPromptService")

local CarryConfig = require(ReplicatedStorage.Shared.Config.Carry)
local CarryRules = require(ReplicatedStorage.Shared.Pets.CarryRules)
local Expedition = require(ReplicatedStorage.Shared.Config.Expedition)
local BankRules = require(ReplicatedStorage.Shared.Pets.BankRules)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Toasts = require(script.Parent.Parent.Toasts)
local AudioController = require(script.Parent.AudioController)
local MapPlaces = require(ReplicatedStorage.Shared.Pets.MapPlaces)
local OnboardingRules = require(ReplicatedStorage.Shared.Pets.OnboardingRules)
local CageController = require(script.Parent.CageController)
local Creatures = require(ReplicatedStorage.Shared.Config.Creatures)
local PromptConfig = require(ReplicatedStorage.Shared.Config.ActionPrompt)

local CarryController = {}

local player = Players.LocalPlayer
local target: Model? = nil -- the item E would grab right now
local glow: Highlight? = nil
local grabButton: any? = nil
local tossButton: any? = nil -- the phone Toss button: only shown while something is in your mouth
local lastRequest = -math.huge
local lastGrabAt = -math.huge -- when you last asked to grab: for a moment after it, the server hasn't told you the mouth is full yet
local chargeBar: any? = nil
local dots: { BasePart } = {} -- the aim arc shown while you charge
local sendHint: any = nil -- the action prompt in the middle of the screen: what to press right now (built in Start)
-- Phones have 3 buttons: Action, Toss, Sprint (core player = kids on phones, research/core-player.md). The Action button
-- (DogHUD.Grab) does whatever fits: Send near the boat, Open a cage lock you're standing at, Drop, or Grab.
local canSendNow = false -- carrying, within send range of the boat, outside the auto-bank zone
local holdPrompt: any = nil -- a hold prompt (cage lock) shown to you on touch right now
local heldPrompt: any = nil -- the prompt the Action button is holding down
local askedHold = false -- we asked the server to work the lock we stand at (RequestCageHold): its prompt is off screen
local keyHold = false -- ...and it was the E key (or R1) that asked
local shownPrompts: { [any]: boolean } = {} -- prompts Roblox is showing right now (a hold only counts on those)

-- Works (or lets go of) the cage lock you are standing at. Roblox only takes a hold on a prompt it is showing, so when the padlock is
-- off screen the server is asked instead: it picks the nearest closed lock in reach (CageService).
local function askHold(on: boolean)
	local kind = CageController.nearKind()
	if kind == "Prize" then
		-- a tap lock (the carnival's prize game): every press is one tap, nothing is held
		if on then
			Net.Client.fire("RequestCageHold", true)
		end
		return
	end
	if on ~= askedHold then
		askedHold = on
		Net.Client.fire("RequestCageHold", on)
		CageController.setAsked(on)
	end
end
local chargeStart: number? = nil -- os.clock() when you began holding toss; nil when not charging

-- Returns your dog's MouthAttachment, or nil while you have no dog.
local function mouth(): Attachment?
	local character = player.Character
	local jaw = if character then character:FindFirstChild("Jaw") else nil
	local m = if jaw then jaw:FindFirstChild("MouthAttachment") else nil
	return if m and m:IsA("Attachment") then (m :: Attachment) else nil
end

-- True while your mouth holds something (the server sets this attribute).
local function carrying(): boolean
	return player:GetAttribute(CarryConfig.MouthAttribute) ~= nil
end

-- Returns the point an item is grabbed by (same rule as CarryService).
local function grabPointOf(item: Model): Vector3
	local cf, size = item:GetBoundingBox()
	local point = item:FindFirstChild("GrabPoint", true)
	local at = if point and point:IsA("Attachment") then (point :: Attachment).WorldPosition else (cf * CFrame.new(0, size.Y / 2, 0)).Position
	-- a big spook is bitten low enough that it hangs clear of the floor (Config/Carry.Dangle.MaxHangHeight)
	local bottom = cf.Position.Y - size.Y / 2
	return Vector3.new(at.X, math.min(at.Y, bottom + CarryConfig.Dangle.MaxHangHeight), at.Z)
end

-- Finds the closest item nobody holds, inside the grab range minus a little slack for lag.
local function findTarget(): Model?
	local m = mouth()
	if m == nil or carrying() or player:GetAttribute("Ghost") == true then
		return nil -- knocked down: nothing to grab
	end
	local best: Model? = nil
	local bestDistance = CarryConfig.GrabRange - CarryConfig.TargetSlack
	for _, inst in CollectionService:GetTagged(CarryConfig.Tag) do
		if inst:IsA("Model") and inst:IsDescendantOf(Workspace) and inst:GetAttribute(CarryConfig.CarriedByAttribute) == nil and inst:GetAttribute("Caged") ~= true then
			local model = inst :: Model
			local distance = (grabPointOf(model) - m.WorldPosition).Magnitude
			local id = model:GetAttribute(CarryConfig.ItemIdAttribute)
			local score = if type(id) == "string" and Creatures.ById[id] then distance - CarryConfig.PetFirst else distance -- pets first
			if distance <= CarryConfig.GrabRange - CarryConfig.TargetSlack and score <= bestDistance then
				best = model
				bestDistance = score
			end
		end
	end
	return best
end

-- Grabs the glowing item, or drops what you hold. One button does both.
local function grabOrDrop()
	local now = os.clock()
	if now - lastRequest < CarryConfig.GrabCooldown then
		return -- the server would ignore it anyway
	end
	if carrying() then
		lastRequest = now
		Net.Client.fire("RequestDrop")
	elseif target then
		lastRequest = now
		lastGrabAt = now
		Net.Client.fire("RequestGrab", target)
	end
end

-- Hides the aim arc.
local function hideArc()
	for _, d in dots do
		d.Transparency = 1
	end
end

-- Draws the arc your throw will take at the current charge, like a grenade. Uses the same rules as the server; stops where it hits something.
local function drawArc(charge: number)
	local character = player.Character
	local root = if character then character.PrimaryPart else nil
	local mouthAtt = mouth()
	if root == nil or mouthAtt == nil then
		hideArc()
		return
	end
	local flatSpeed, upSpeed = CarryRules.tossComponents(charge, player:GetAttribute(CarryConfig.WeightAttribute) :: string?)
	local look = root.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	local dir = if flat.Magnitude > 0.01 then flat.Unit else look
	local origin = mouthAtt.WorldPosition
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { (character :: any) :: Instance }
	local last = origin
	local hit = false
	for i = 1, CarryConfig.Toss.PreviewDots do
		local dot = dots[i]
		if dot == nil then
			local d = Instance.new("Part")
			d.Name = "ArcDot"
			d.Shape = Enum.PartType.Ball
			d.Size = Vector3.new(0.6, 0.6, 0.6)
			d.Material = Enum.Material.Neon
			d.Color = Color3.fromRGB(255, 220, 90)
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
			d.Parent = Workspace
			dots[i] = d :: BasePart
			dot = d
		end
		local dotPart = dot :: BasePart
		local t = i * CarryConfig.Toss.PreviewStep
		local fx, fy = CarryRules.arcPoint(flatSpeed, upSpeed, Workspace.Gravity, t)
		local point = origin + dir * fx + Vector3.new(0, fy, 0)
		if not hit then
			local result = Workspace:Raycast(last, point - last, params)
			if result then
				point = result.Position
				hit = true
			end
			last = point
			dotPart.Position = point
			dotPart.Transparency = 0.1
		else
			dotPart.Transparency = 1
		end
	end
end

-- True if something is in your mouth, or you just asked to grab it and the server's answer is still on its way.
local function holdingOrGrabbing(): boolean
	return carrying() or os.clock() - lastGrabAt < 0.8
end

-- Starts charging a toss, but only while something is in your mouth (or a grab is about to land).
local function beginCharge()
	if holdingOrGrabbing() then
		chargeStart = os.clock()
	end
end

-- Lets go: sends the charge (0..1) to the server, which turns it into a throw or a drop.
local function endCharge()
	local started = chargeStart
	chargeStart = nil
	if chargeBar then
		chargeBar.Visible = false
	end
	hideArc()
	if started == nil then
		return
	end
	lastRequest = os.clock()
	local charge = math.clamp((os.clock() - started) / CarryConfig.Toss.ChargeTime, 0, 1)
	Net.Client.fire("RequestToss", charge)
	if CarryRules.isThrow(charge) then
		AudioController.play("Toss", nil, 0.5 + 0.5 * charge, 0.9 + 0.2 * charge) -- louder and higher with more charge
	end
end

-- Fills the charge bar while you hold toss (and cancels if your mouth empties).
local function drawCharge()
	local started = chargeStart
	if started == nil or chargeBar == nil then
		return
	end
	if not holdingOrGrabbing() then
		chargeStart = nil
		chargeBar.Visible = false
		hideArc()
		return
	end
	local charge = math.clamp((os.clock() - started) / CarryConfig.Toss.ChargeTime, 0, 1)
	chargeBar.Visible = true
	chargeBar.Fill.Size = UDim2.new(charge, 0, 1, 0)
	if CarryRules.isThrow(charge) then
		drawArc(charge)
	else
		hideArc()
	end
end

-- Runs every frame: picks the target, moves the glow onto it, and updates the phone button label.
-- Flat distance from your dog to the bank disc, or nil if there is no dog or boat yet.
local function distanceToBank(): number?
	local character = player.Character
	local root = if character then character.PrimaryPart else nil
	local zone = MapPlaces.bankZone() -- the boat at the lighthouse, the train at the carnival
	if root == nil or zone == nil then
		return nil
	end
	local d = root.Position - (zone :: BasePart).Position
	return Vector3.new(d.X, 0, d.Z).Magnitude
end

-- R / gamepad Y: ask the server to send your mouthful to the boat (it checks the range again).
local function sendToBoat()
	if carrying() then
		Net.Client.fire("RequestBank")
	end
end

local function updateSendHint()
	local distance = if carrying() then distanceToBank() else nil
	canSendNow = distance ~= nil and BankRules.canSendFromRange(Workspace:GetAttribute("RunState") == "Running", true, distance)
		and distance > Expedition.BankZoneRadius
end

-- The pet's name for the prompt ("Moon Seal"), or "it".
local function nameOf(item: Model?): string
	local id = if item then item:GetAttribute(CarryConfig.ItemIdAttribute) else nil
	local creature = if type(id) == "string" then Creatures.ById[id] else nil
	return if creature then creature.DisplayName else "it"
end

-- The action prompt in the middle of the screen (playtest 2026-12-12: "the UI for picking up should be in the middle of the
-- screen, clear and obvious"): one line that names the exact button for your device. Words in Config/ActionPrompt.
local function updatePrompt()
	local plate = sendHint
	if plate == nil then
		return
	end
	local key: string? = nil
	local name = "it"
	if player:GetAttribute("Ghost") ~= true and player:GetAttribute("BigMoment") ~= true then
		if carrying() then
			key = if canSendNow then "Send" else "Carry"
		elseif CageController.nearPrompt() then
			local kind = CageController.nearKind()
			key = if kind == "Prize" then kind else "Open"
		elseif target ~= nil then
			key = "Grab"
			name = nameOf(target)
		end
	end
	if key == nil or Workspace:GetAttribute("RunState") == "Results" then
		plate.Visible = false
		return
	end
	local dev = OnboardingRules.deviceOf((UserInputService :: any).PreferredInput.Name)
	local words = (PromptConfig.Words :: any)[key]
	local line = words and (words[dev] or words.Pc) or ""
	line = string.gsub(line, "{name}", name)
	local map = Workspace:GetAttribute("RunMap")
	line = string.gsub(line, "{home}", (type(map) == "string" and PromptConfig.Home[map]) or "boat")
	local badgeText, rest = string.match(line, "^%[(.-)%]%s*(.*)$")
	plate.Badge.Visible = badgeText ~= nil
	plate.Badge.Key.Text = badgeText or ""
	plate.Words.Text = rest or line
	plate.Visible = true
end

-- What the Action button does right now (nil = hidden).
local function actionMode(): string?
	if player:GetAttribute("Ghost") == true then
		return nil
	end
	if carrying() then
		return if canSendNow then "Send" else "Drop"
	end
	if (holdPrompt and holdPrompt.Enabled) or CageController.nearPrompt() then
		return "Open"
	end
	return if target ~= nil then "Grab" else nil
end

local function actionBegan()
	local mode = actionMode()
	local tapLock = CageController.nearKind() == "Prize"
	if mode == "Open" and tapLock then
		askHold(true) -- one tap (the server picks the lock you stand at)
	elseif mode == "Open" then
		if holdPrompt and holdPrompt.Enabled and shownPrompts[holdPrompt] then
			heldPrompt = holdPrompt
			holdPrompt:InputHoldBegin()
		else
			askHold(true)
		end
	elseif mode == "Send" then
		sendToBoat()
	elseif mode ~= nil then
		grabOrDrop()
	end
end

local function actionEnded()
	if heldPrompt then
		heldPrompt:InputHoldEnd()
		heldPrompt = nil
	end
	if not keyHold then
		askHold(false)
	end
end

local function onFrame()
	updateSendHint()
	updatePrompt()
	target = findTarget()
	if (player:GetAttribute("GrabReady") == true) ~= (target ~= nil) then
		player:SetAttribute("GrabReady", target ~= nil) -- GuideController only says "Tap Grab" while the Grab button is there
	end
	if glow then
		glow.Adornee = target
		glow.Enabled = target ~= nil
	end
	if grabButton then
		local mode = actionMode()
		local word = mode
		if mode == "Open" and holdPrompt and holdPrompt.Enabled and holdPrompt.ActionText ~= "" then
			word = holdPrompt.ActionText -- the boat's prompt is "Row": the button said "Open" on the dock
		end
		if word and grabButton.Label.Text ~= word then
			grabButton.Label.Text = word
		end
		grabButton.Visible = mode ~= nil or heldPrompt ~= nil or askedHold
	end
	if tossButton then
		tossButton.Visible = carrying() and player:GetAttribute("Ghost") ~= true -- nothing to throw: no Toss button in the way
	end
	drawCharge()
end

-- Init: shows the server's refusals. Must not yield.
function CarryController:Init()
	Net.Client.on("CarryRefused", function(reason: string)
		if CarryRules.shouldShow(reason) then
			Toasts.show(reason, "Bad")
		end
	end)
end

-- Start: makes the glow, finds the phone button, binds E / R1, starts the frame loop. May yield.
function CarryController:Start()
	local h = Instance.new("Highlight") -- client-only effect: only you see what you'd grab
	h.Name = "GrabTarget"
	h.FillTransparency = 0.75
	h.FillColor = Color3.fromRGB(255, 216, 74)
	h.OutlineColor = Color3.fromRGB(255, 216, 74)
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.Enabled = false
	h.Parent = Workspace.CurrentCamera
	glow = h

	local gui: any = player:WaitForChild("PlayerGui"):WaitForChild("DogHUD", 10)
	local button = if gui then gui:FindFirstChild("Grab") else nil
	if button then
		grabButton = button
		button.InputBegan:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
				actionBegan()
			end
		end)
		button.InputEnded:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
				actionEnded()
			end
		end)
	else
		warn("[CarryController] no DogHUD.Grab button: run builders/40_dog_hud (phones can't grab without it)")
	end

	local toss = if gui then gui:FindFirstChild("Toss") else nil
	tossButton = toss
	chargeBar = if gui then gui:FindFirstChild("Charge") else nil
	if toss then
		toss.InputBegan:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
				beginCharge()
			end
		end)
		toss.InputEnded:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
				endCharge()
			end
		end)
	end

	-- Phones: cage locks (hold prompts) are worked with the Action button too, so no extra button appears.
	ProximityPromptService.PromptShown:Connect(function(prompt: any, inputType: any)
		if inputType ~= (Enum :: any).ProximityPromptInputType.Touch or prompt.HoldDuration <= 0 then
			return
		end
		holdPrompt = prompt
		local hidden: any = nil
		hidden = prompt.PromptHidden:Connect(function()
			hidden:Disconnect()
			if holdPrompt == prompt then
				holdPrompt = nil
			end
			if heldPrompt == prompt then
				prompt:InputHoldEnd()
				heldPrompt = nil
			end
		end)
	end)

	ContextActionService:BindActionAtPriority("DogToss", function(_name: string, inputState: EnumItem): EnumItem?
		if inputState == Enum.UserInputState.Begin then
			beginCharge()
		elseif inputState == Enum.UserInputState.End or inputState == Enum.UserInputState.Cancel then
			endCharge()
		end
		return Enum.ContextActionResult.Pass
	end, false, 2000, Enum.KeyCode.Q, Enum.KeyCode.ButtonR2)

	-- Every prompt Roblox shows (any input): E on those is Roblox's own; E on a lock that is off screen is ours (below).
	ProximityPromptService.PromptShown:Connect(function(prompt: any)
		shownPrompts[prompt] = true
	end)
	ProximityPromptService.PromptHidden:Connect(function(prompt: any)
		shownPrompts[prompt] = nil
	end)

	ContextActionService:BindActionAtPriority("DogGrab", function(_name: string, inputState: EnumItem): EnumItem?
		if inputState == Enum.UserInputState.Begin then
			local lock: any = if carrying() or target ~= nil then nil else CageController.nearPrompt()
			if lock and not shownPrompts[lock] then
				keyHold = true -- the lock is off screen: ask the server to work it
				askHold(true)
			else
				grabOrDrop()
			end
		elseif keyHold and (inputState == Enum.UserInputState.End or inputState == Enum.UserInputState.Cancel) then
			keyHold = false
			askHold(false)
		end
		return Enum.ContextActionResult.Pass
	end, false, 2000, Enum.KeyCode.E, Enum.KeyCode.ButtonR1)

	ContextActionService:BindActionAtPriority("DogSendToBoat", function(_name: string, inputState: EnumItem): EnumItem?
		if inputState == Enum.UserInputState.Begin then
			sendToBoat()
		end
		return Enum.ContextActionResult.Pass
	end, false, 2000, Enum.KeyCode.R, Enum.KeyCode.ButtonY)

	-- The action prompt (made here so no builder has to run for it): a key badge and the words, above the middle of the bottom edge.
	local playerGui = player:WaitForChild("PlayerGui")
	local hudGui = Instance.new("ScreenGui")
	hudGui.Name = "BankHint"
	hudGui.ResetOnSpawn = false
	hudGui.IgnoreGuiInset = true
	hudGui.DisplayOrder = 8
	local plate: any = Instance.new("Frame")
	plate.Name = "Prompt"
	plate:SetAttribute("Vox", "none")
	plate.AnchorPoint = Vector2.new(0.5, 0.5)
	plate.Position = UDim2.fromScale(0.5, PromptConfig.Height)
	plate.Size = UDim2.fromOffset(0, PromptConfig.PlateHeight)
	plate.AutomaticSize = Enum.AutomaticSize.X
	plate.BackgroundColor3 = Color3.fromRGB(20, 12, 36)
	plate.BackgroundTransparency = 0.15
	plate.BorderSizePixel = 0
	plate.Visible = false
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = plate
	local stroke = Instance.new("UIStroke")
	stroke.Color = PromptConfig.Rim
	stroke.Thickness = 3
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = plate
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 16)
	pad.Parent = plate
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Padding = UDim.new(0, 10)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = plate
	local badge: any = Instance.new("Frame")
	badge.Name = "Badge"
	badge:SetAttribute("Vox", "none")
	badge.LayoutOrder = 1
	badge.Size = UDim2.fromOffset(0, PromptConfig.PlateHeight - 14)
	badge.AutomaticSize = Enum.AutomaticSize.X
	badge.BackgroundColor3 = PromptConfig.KeyColor
	badge.BorderSizePixel = 0
	local bc = Instance.new("UICorner")
	bc.CornerRadius = UDim.new(0, 4)
	bc.Parent = badge
	local bpad = Instance.new("UIPadding")
	bpad.PaddingLeft = UDim.new(0, 10)
	bpad.PaddingRight = UDim.new(0, 10)
	bpad.Parent = badge
	local key: any = Instance.new("TextLabel")
	key.Name = "Key"
	key:SetAttribute("Vox", "none")
	key.BackgroundTransparency = 1
	key.Size = UDim2.new(0, 0, 1, 0)
	key.AutomaticSize = Enum.AutomaticSize.X
	key.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
	key.TextSize = PromptConfig.TextSize
	key.TextColor3 = Color3.fromRGB(20, 12, 36)
	key.Parent = badge
	badge.Parent = plate
	local words: any = Instance.new("TextLabel")
	words.Name = "Words"
	words:SetAttribute("Vox", "none")
	words.LayoutOrder = 2
	words.BackgroundTransparency = 1
	words.Size = UDim2.new(0, 0, 1, 0)
	words.AutomaticSize = Enum.AutomaticSize.X
	words.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
	words.TextSize = PromptConfig.TextSize
	words.TextColor3 = Color3.new(1, 1, 1)
	words.TextStrokeTransparency = 0.4
	words.Parent = plate
	plate.Parent = hudGui
	hudGui.Parent = playerGui
	sendHint = plate

	RunService.Heartbeat:Connect(onFrame)
end

return CarryController
