--!strict
-- CarryController: grab and drop on YOUR screen (Batch 2).
--   PC: E grabs the glowing item, E again drops it. Gamepad: R1. Phone: the Grab button (it says Drop while carrying).
--   The nearest item you could grab glows (a local Highlight), so you know what E will pick up.
-- The client only ASKS (RequestGrab, RequestDrop). CarryService checks everything again and may say no; the reason
-- comes back as CarryRefused and shows as a toast. Batch 3 turns "drop" into a hold-to-charge toss.
local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CarryConfig = require(ReplicatedStorage.Shared.Config.Carry)
local CarryRules = require(ReplicatedStorage.Shared.Pets.CarryRules)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Toasts = require(script.Parent.Parent.Toasts)

local CarryController = {}

local player = Players.LocalPlayer
local target: Model? = nil -- the item E would grab right now
local glow: Highlight? = nil
local grabButton: any? = nil
local lastRequest = -math.huge

-- Returns your dog's MouthAttachment, or nil while you have no dog.
local function mouth(): Attachment?
	local character = player.Character
	local jaw = if character then character:FindFirstChild("Jaw") else nil
	local m = if jaw then jaw:FindFirstChild("MouthAttachment") else nil
	return if m and m:IsA("Attachment") then m else nil
end

-- True while your mouth holds something (the server sets this attribute).
local function carrying(): boolean
	return player:GetAttribute(CarryConfig.MouthAttribute) ~= nil
end

-- Returns the point an item is grabbed by (same rule as CarryService).
local function grabPointOf(item: Model): Vector3
	local point = item:FindFirstChild("GrabPoint", true)
	if point and point:IsA("Attachment") then
		return point.WorldPosition
	end
	local cf, size = item:GetBoundingBox()
	return (cf * CFrame.new(0, size.Y / 2, 0)).Position
end

-- Finds the closest item nobody holds, inside the grab range minus a little slack for lag.
local function findTarget(): Model?
	local m = mouth()
	if m == nil or carrying() then
		return nil
	end
	local best: Model? = nil
	local bestDistance = CarryConfig.GrabRange - CarryConfig.TargetSlack
	for _, inst in CollectionService:GetTagged(CarryConfig.Tag) do
		if inst:IsA("Model") and inst:IsDescendantOf(Workspace) and inst:GetAttribute(CarryConfig.CarriedByAttribute) == nil then
			local distance = (grabPointOf(inst) - m.WorldPosition).Magnitude
			if distance <= bestDistance then
				best = inst
				bestDistance = distance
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
		Net.Client.fire("RequestGrab", target)
	end
end

-- Runs every frame: picks the target, moves the glow onto it, and updates the phone button label.
local function onFrame()
	target = findTarget()
	if glow then
		glow.Adornee = target
		glow.Enabled = target ~= nil
	end
	if grabButton then
		grabButton.Label.Text = if carrying() then "Drop" else "Grab"
		grabButton.Visible = carrying() or target ~= nil
	end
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
		button.Activated:Connect(grabOrDrop)
	else
		warn("[CarryController] no DogHUD.Grab button: run builders/40_dog_hud (phones can't grab without it)")
	end

	ContextActionService:BindActionAtPriority("DogGrab", function(_name: string, inputState: EnumItem): EnumItem?
		if inputState == Enum.UserInputState.Begin then
			grabOrDrop()
		end
		return Enum.ContextActionResult.Pass
	end, false, 2000, Enum.KeyCode.E, Enum.KeyCode.ButtonR1)

	RunService.Heartbeat:Connect(onFrame)
end

return CarryController
