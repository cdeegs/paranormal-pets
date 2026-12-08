--!strict
-- CarryController: grab and drop input on YOUR screen (Batch 2).
--   PC: E. Gamepad: Y. Phone: the Grab button, which turns into Drop while your mouth is full.
--   Toss (Batch 3): HOLD Q (gamepad R2, phone Toss button) to charge, LET GO to throw. A quick tap just drops it.
-- The client only picks the nearest item and ASKS (RequestGrab, RequestDrop, RequestToss with a 0..1 charge). The server checks everything:
-- range, empty mouth, speed, spam. Your item swings from your Jaw on its own physics (the server hands you control of it).
local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local CarryConfig = require(ReplicatedStorage.Shared.Config.Carry)
local Net = require(ReplicatedStorage.Shared.Net.Net)

local CarryController = {}

local player = Players.LocalPlayer
local button: any? = nil
local chargeBar: any? = nil
local chargeStart: number? = nil -- os.clock() when you began holding toss, nil when not charging

-- Returns your MouthAttachment, or nil while you have no character.
local function mouth(): any?
	local character = player.Character
	local jaw = if character then character:FindFirstChild("Jaw") else nil
	return if jaw then (jaw :: any):FindFirstChild("MouthAttachment") else nil
end

-- Returns the nearest free item inside grab range of your mouth, or nil.
local function nearestItem(): Instance?
	local m = mouth()
	if m == nil then
		return nil
	end
	local best: Instance? = nil
	local bestDistance = CarryConfig.GrabRange
	for _, item in CollectionService:GetTagged(CarryConfig.TagName) do
		local body = (item :: any).PrimaryPart
		if body and item:GetAttribute("CarrierUserId") == nil then
			local distance = (body.Position - m.WorldPosition).Magnitude
			if distance <= bestDistance then
				best = item
				bestDistance = distance
			end
		end
	end
	return best
end

-- Grab the nearest item, or drop what you hold.
local function grabOrDrop()
	if player:GetAttribute(CarryConfig.MouthAttribute) ~= nil then
		Net.Client.fire("RequestDrop")
		return
	end
	local item = nearestItem()
	if item then
		Net.Client.fire("RequestGrab", item)
	end
end

-- Starts charging a toss, but only while something is in your mouth.
local function beginCharge()
	if player:GetAttribute(CarryConfig.MouthAttribute) ~= nil then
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
	if started == nil then
		return
	end
	Net.Client.fire("RequestToss", math.clamp((os.clock() - started) / CarryConfig.Toss.ChargeTime, 0, 1))
end

-- Fills the charge bar while you hold toss.
local function drawCharge()
	local started = chargeStart
	if started == nil or chargeBar == nil then
		return
	end
	if player:GetAttribute(CarryConfig.MouthAttribute) == nil then
		chargeStart = nil -- the mouth emptied (caught by the server, died): cancel
		chargeBar.Visible = false
		return
	end
	local charge = math.clamp((os.clock() - started) / CarryConfig.Toss.ChargeTime, 0, 1)
	chargeBar.Visible = true
	chargeBar.Fill.Size = UDim2.new(charge, 0, 1, 0)
end

-- Shows "Drop" while your mouth is full and "Grab" when it is empty.
local function drawButton()
	if button then
		button.Label.Text = if player:GetAttribute(CarryConfig.MouthAttribute) ~= nil then "Drop" else "Grab"
	end
end

-- Init: nothing to connect before Start. Must not yield.
function CarryController:Init() end

-- Start: finds the phone button, binds the keys. May yield.
function CarryController:Start()
	local gui: any = player:WaitForChild("PlayerGui"):WaitForChild("DogHUD", 10)
	if gui and gui:FindFirstChild("Grab") then
		button = gui.Grab
		gui.Grab.Activated:Connect(grabOrDrop)
		gui.Enabled = UserInputService.TouchEnabled
	else
		warn("[CarryController] no DogHUD.Grab button: run builders/40_dog_hud")
	end
	if gui and gui:FindFirstChild("Toss") then
		chargeBar = gui.Charge
		gui.Toss.InputBegan:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
				beginCharge()
			end
		end)
		gui.Toss.InputEnded:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
				endCharge()
			end
		end)
	end
	player:GetAttributeChangedSignal(CarryConfig.MouthAttribute):Connect(drawButton)
	drawButton()
	RunService.RenderStepped:Connect(drawCharge)

	ContextActionService:BindActionAtPriority("DogToss", function(_name: string, inputState: EnumItem): EnumItem?
		if inputState == Enum.UserInputState.Begin then
			beginCharge()
		elseif inputState == Enum.UserInputState.End or inputState == Enum.UserInputState.Cancel then
			endCharge()
		end
		return Enum.ContextActionResult.Pass
	end, false, 2000, Enum.KeyCode.Q, Enum.KeyCode.ButtonR2)

	ContextActionService:BindActionAtPriority("DogGrab", function(_name: string, inputState: EnumItem): EnumItem?
		if inputState == Enum.UserInputState.Begin then
			grabOrDrop()
		end
		return Enum.ContextActionResult.Pass
	end, false, 2000, Enum.KeyCode.E, Enum.KeyCode.ButtonY)
end

return CarryController
