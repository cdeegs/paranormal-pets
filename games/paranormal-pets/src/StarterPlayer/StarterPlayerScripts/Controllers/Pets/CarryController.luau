--!strict
-- CarryController: grab and drop input on YOUR screen (Batch 2).
--   PC: E. Gamepad: Y. Phone: the Grab button, which turns into Drop while your mouth is full.
-- The client only picks the nearest item and ASKS (RequestGrab, RequestDrop). The server checks everything:
-- range, empty mouth, speed, spam. Your item swings from your Jaw on its own physics (the server hands you control of it).
local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local CarryConfig = require(ReplicatedStorage.Shared.Config.Carry)
local Net = require(ReplicatedStorage.Shared.Net.Net)

local CarryController = {}

local player = Players.LocalPlayer
local button: any? = nil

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
	player:GetAttributeChangedSignal(CarryConfig.MouthAttribute):Connect(drawButton)
	drawButton()

	ContextActionService:BindActionAtPriority("DogGrab", function(_name: string, inputState: EnumItem): EnumItem?
		if inputState == Enum.UserInputState.Begin then
			grabOrDrop()
		end
		return Enum.ContextActionResult.Pass
	end, false, 2000, Enum.KeyCode.E, Enum.KeyCode.ButtonY)
end

return CarryController
