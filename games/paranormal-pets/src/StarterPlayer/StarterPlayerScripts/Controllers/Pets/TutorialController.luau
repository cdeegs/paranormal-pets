--!strict
-- TutorialController: the first-night checklist card (Config/Tutorial, playtest 2026-12-12). Lines tick off as you do each first
-- thing: move, run, free a pet from a cage, pick it up, bring it home. The button names follow your device. Your screen only.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Tutorial = require(ReplicatedStorage.Shared.Config.Tutorial)
local CarryConfig = require(ReplicatedStorage.Shared.Config.Carry)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local OnboardingRules = require(ReplicatedStorage.Shared.Pets.OnboardingRules)
local DataController = require(script.Parent.Parent.DataController)

local TutorialController = {}

local player = Players.LocalPlayer
local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
local DONE = Color3.fromRGB(110, 230, 130)
local NEXT = Color3.fromRGB(255, 214, 90)
local LATER = Color3.fromRGB(170, 160, 200)

local done: { [string]: boolean } = {}
local allDoneAt: number? = nil

local function runs(): number
	local pets: any = DataController.Get("Pets")
	return if pets and type(pets.Runs) == "number" then pets.Runs else 0
end

local function carrying(): boolean
	local live = Workspace:FindFirstChild("Live")
	local items = live and live:FindFirstChild("Items")
	if items == nil then
		return false
	end
	for _, item in items:GetChildren() do
		if item:GetAttribute(CarryConfig.CarriedByAttribute) == player.UserId then
			return true
		end
	end
	return false
end

function TutorialController:Init() end

function TutorialController:Start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "Tutorial"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")
	local card = Instance.new("Frame")
	card.Name = "Card"
	card.AnchorPoint = Vector2.new(1, 0.5)
	card.Position = UDim2.new(1, -12, 0.42, 0)
	card.Size = UDim2.fromOffset(300, 46 + 34 * #Tutorial.Steps)
	card.BackgroundColor3 = Color3.fromRGB(20, 12, 36)
	card.BackgroundTransparency = 0.2
	card:SetAttribute("Vox", "none")
	card.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = card
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(60, 255, 208)
	stroke.Thickness = 2
	stroke.Parent = card
	local scale = Instance.new("UIScale")
	scale.Parent = card
	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Position = UDim2.fromOffset(12, 6)
	title.Size = UDim2.new(1, -24, 0, 32)
	title.FontFace = FONT
	title.TextSize = 22
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextColor3 = NEXT
	title.Text = Tutorial.Title
	title:SetAttribute("Vox", "none")
	title.Parent = card
	local lines: { [string]: TextLabel } = {}
	for i, step in Tutorial.Steps do
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Position = UDim2.fromOffset(12, 40 + 34 * (i - 1))
		t.Size = UDim2.new(1, -24, 0, 30)
		t.FontFace = FONT
		t.TextScaled = true
		t.TextXAlignment = Enum.TextXAlignment.Left
		t:SetAttribute("Vox", "none")
		t.Parent = card
		lines[step.Id] = t
	end

	local lastPos: Vector3? = nil
	local walked = 0
	Net.Client.on("SquadPoolChanged", function(_total: number, delta: number)
		if delta > 0 and player:GetAttribute("InMap") == true then
			done.Bank = true
		end
	end)
	RunService.Heartbeat:Connect(function()
		local on = player:GetAttribute("InMap") == true and Workspace:GetAttribute("RunState") == "Running"
			and player:GetAttribute("Ghost") ~= true and runs() < Tutorial.Nights
		if allDoneAt and os.clock() - allDoneAt > Tutorial.DoneSeconds then
			on = false
		end
		gui.Enabled = on
		if not on then
			lastPos = nil
			return
		end
		scale.Scale = if UserInputService.TouchEnabled then 0.8 else 1
		local character = player.Character
		local root: any = character and character:FindFirstChild("HumanoidRootPart")
		if root then
			local pos = root.Position
			if lastPos then
				walked += (Vector3.new(pos.X, 0, pos.Z) - Vector3.new((lastPos :: Vector3).X, 0, (lastPos :: Vector3).Z)).Magnitude
			end
			lastPos = pos
			if walked >= Tutorial.MoveStuds then
				done.Move = true
			end
			local v = root.AssemblyLinearVelocity
			if Vector3.new(v.X, 0, v.Z).Magnitude >= Tutorial.SprintSpeed then
				done.Sprint = true
			end
		end
		if player:GetAttribute("Unlocking") then
			done.Open = true
		end
		if carrying() then
			done.Grab = true
		end
		local dev = OnboardingRules.deviceOf((UserInputService :: any).PreferredInput.Name)
		local nextFound = false
		local all = true
		for _, step in Tutorial.Steps do
			local t = lines[step.Id]
			local words = (step.Words :: any)[dev] or step.Words.Pc
			if done[step.Id] then
				t.Text = "✓ " .. words
				t.TextColor3 = DONE
			else
				all = false
				t.Text = (if nextFound then "   " else "> ") .. words
				t.TextColor3 = if nextFound then LATER else NEXT
				nextFound = true
			end
		end
		if all and allDoneAt == nil then
			allDoneAt = os.clock()
			title.Text = "Great job! You've got it!"
		end
	end)
end

return TutorialController
