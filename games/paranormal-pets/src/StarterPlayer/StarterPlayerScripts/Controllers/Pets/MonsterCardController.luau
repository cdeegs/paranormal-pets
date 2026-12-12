--!strict
-- MonsterCardController: when a night starts, a card in the middle of the screen says who the monster is and his one rule
-- (Config/Hunted.Card, playtest 2026-12-12: "you just load in and have no clue what the Ringmaster does differently"). It goes
-- away by itself after Card.Seconds, or with "Got it!". Your screen only.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Hunted = require(ReplicatedStorage.Shared.Config.Hunted)

local MonsterCardController = {}

local player = Players.LocalPlayer
local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)

local function text(parent: Instance, name: string, size: number, color: Color3, pos: UDim2, height: number): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.FontFace = FONT
	t.TextSize = size
	t.TextColor3 = color
	t.TextWrapped = true
	t.TextStrokeTransparency = 0.4
	t.AnchorPoint = Vector2.new(0.5, 0)
	t.Position = pos
	t.Size = UDim2.new(1, -40, 0, height)
	t:SetAttribute("Vox", "none")
	t.Parent = parent
	return t
end

function MonsterCardController:Init() end

function MonsterCardController:Start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "MonsterCard"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 20
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")
	local card = Instance.new("Frame")
	card.Name = "Card"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.45)
	card.Size = UDim2.new(0.9, 0, 0, 250)
	card.BackgroundColor3 = Color3.fromRGB(26, 16, 44)
	card.BackgroundTransparency = 0.08
	card:SetAttribute("Vox", "none")
	card.Parent = gui
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(560, 250)
	limit.Parent = card
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = card
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(255, 90, 80)
	stroke.Thickness = 3
	stroke.Parent = card
	local name = text(card, "Name", 34, Color3.fromRGB(255, 214, 90), UDim2.new(0.5, 0, 0, 12), 42)
	local rule = text(card, "Rule", 24, Color3.new(1, 1, 1), UDim2.new(0.5, 0, 0, 58), 70)
	local tip = text(card, "Tip", 18, Color3.fromRGB(200, 190, 230), UDim2.new(0.5, 0, 0, 130), 44)
	local ok = Instance.new("TextButton")
	ok.Name = "GotIt"
	ok.AnchorPoint = Vector2.new(0.5, 1)
	ok.Position = UDim2.new(0.5, 0, 1, -12)
	ok.Size = UDim2.fromOffset(180, 50)
	ok.BackgroundColor3 = Color3.fromRGB(91, 203, 91)
	ok.FontFace = FONT
	ok.TextSize = 24
	ok.TextColor3 = Color3.new(1, 1, 1)
	ok.Text = "Got it!"
	ok:SetAttribute("Vox", "none")
	local okc = Instance.new("UICorner")
	okc.CornerRadius = UDim.new(0, 6)
	okc.Parent = ok
	ok.Parent = card

	local shownFor: number? = nil
	ok.Activated:Connect(function()
		gui.Enabled = false
	end)
	local function check()
		local endsAt = Workspace:GetAttribute("RunEndsAt")
		if Workspace:GetAttribute("RunState") ~= "Running" or player:GetAttribute("InMap") ~= true then
			gui.Enabled = false
			return
		end
		if shownFor == endsAt then
			return
		end
		local info = Hunted.Card.Maps[tostring(Workspace:GetAttribute("RunMap"))]
		if info == nil then
			return
		end
		shownFor = endsAt :: number?
		name.Text = info.Name
		rule.Text = info.Rule
		tip.Text = info.Tip
		gui.Enabled = true
		local mine = shownFor
		task.delay(Hunted.Card.Seconds, function()
			if shownFor == mine then
				gui.Enabled = false
			end
		end)
	end
	-- once per night: a new RunEndsAt while Running is the same night going on, so remember the night by its start instead
	local lastState: any = nil
	Workspace:GetAttributeChangedSignal("RunState"):Connect(function()
		local s = Workspace:GetAttribute("RunState")
		if s == "Running" and lastState ~= "Running" then
			shownFor = nil
			task.wait(0.5)
			check()
		end
		if s ~= "Running" then
			gui.Enabled = false
		end
		lastState = s
	end)
	player:GetAttributeChangedSignal("InMap"):Connect(function()
		if player:GetAttribute("InMap") ~= true then
			gui.Enabled = false
		end
	end)
	lastState = Workspace:GetAttribute("RunState")
end

return MonsterCardController
