--!strict
-- StoryController: the monsters talk (overhaul batch 8, Config/Story.Barks). A small speech bubble over the Lamplighter or the
-- Ringmaster says a line now and then on his round, when he sees a dog, when he loses it and when he catches one. That is how
-- the story is told during a night: he is looking for Old Wick, he is not hunting you.
-- Purely for show, so each client makes its own bubble (nothing is sent).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Story = require(ReplicatedStorage.Shared.Config.Story)
local VoxelUI = require(ReplicatedStorage.Shared.UI.VoxelUI)

local StoryController = {}

local player = Players.LocalPlayer
local BODY = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)

local bubble: any = nil
local nameLabel: any = nil
local sayLabel: any = nil
local monster: any = nil -- the model the bubble is on
local hideAt = 0
local nextMutter = 0
local lastState = ""
local wasGhost = false
local lastLine = ""

local function build()
	local bb: any = Instance.new("BillboardGui")
	bb.Name = "StoryBubble"
	bb.Size = UDim2.fromOffset(280, 84)
	bb.AlwaysOnTop = true
	bb.MaxDistance = Story.BarkDistance
	bb.LightInfluence = 0
	bb.Enabled = false
	bb.ResetOnSpawn = false
	local panel: any = Instance.new("Frame")
	panel.Size = UDim2.fromScale(1, 1)
	panel.BackgroundColor3 = Color3.fromRGB(42, 27, 71)
	panel.BorderSizePixel = 0
	panel:SetAttribute("Vox", "card")
	panel.Parent = bb
	local name: any = Instance.new("TextLabel")
	name.BackgroundTransparency = 1
	name.Position = UDim2.fromOffset(14, 8)
	name.Size = UDim2.new(1, -28, 0, 18)
	name.FontFace = VoxelUI.PixelFont
	name.TextSize = 13
	name.TextXAlignment = Enum.TextXAlignment.Left
	name.Text = ""
	name.ZIndex = 3
	name:SetAttribute("Vox", "none")
	name.Parent = panel
	local say: any = Instance.new("TextLabel")
	say.BackgroundTransparency = 1
	say.Position = UDim2.fromOffset(14, 28)
	say.Size = UDim2.new(1, -28, 1, -36)
	say.FontFace = BODY
	say.TextSize = 20
	say.TextWrapped = true
	say.TextColor3 = Color3.new(1, 1, 1)
	say.TextXAlignment = Enum.TextXAlignment.Left
	say.TextYAlignment = Enum.TextYAlignment.Top
	say.Text = ""
	say.ZIndex = 3
	say:SetAttribute("Vox", "none")
	say.Parent = panel
	bb.Parent = player:WaitForChild("PlayerGui")
	bubble, nameLabel, sayLabel = bb, name, say
end

-- Tonight's monster model, or nil (the lobby, or he is not out yet).
local function findMonster(): any
	local live = Workspace:FindFirstChild("Live")
	local model = if live then live:FindFirstChild("Lamplighter") else nil
	return if model and model:IsA("Model") then model else nil
end

-- Says one line of a kind ("Patrol", "Chase", "Search", "Catch") over his head. Never the same line twice in a row.
local function bark(kind: string)
	local model = monster
	local barks = if model then Story.Barks[tostring(model:GetAttribute("Monster"))] else nil
	local list: { string }? = if barks then (barks :: any)[kind] else nil
	local root: any = if model then (model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)) else nil
	if barks == nil or list == nil or #list == 0 or root == nil then
		return
	end
	local line = list[math.random(#list)]
	if line == lastLine and #list > 1 then
		line = list[(table.find(list, line) :: number) % #list + 1]
	end
	lastLine = line
	nameLabel.Text = barks.Name
	nameLabel.TextColor3 = barks.Color
	sayLabel.Text = line
	bubble.Adornee = root
	bubble.StudsOffsetWorldSpace = Vector3.new(0, model:GetExtentsSize().Y / 2 + 3, 0)
	bubble.Enabled = true
	hideAt = os.clock() + Story.BarkSeconds
end

local function step()
	local now = os.clock()
	local model = findMonster()
	if model ~= monster then
		monster = model
		bubble.Enabled = false
		lastState = ""
		nextMutter = now + Story.MutterEvery[1]
	end
	if model == nil or player:GetAttribute("InMap") ~= true or Workspace:GetAttribute("RunState") ~= "Running" then
		bubble.Enabled = false
		return
	end
	local ghost = player:GetAttribute("Ghost") == true
	local state = tostring(Workspace:GetAttribute("LamplighterState"))
	if ghost and not wasGhost then
		bark("Catch")
	elseif state ~= lastState then
		if state == "Chase" then
			bark("Chase")
		elseif state == "Search" and lastState == "Chase" and not ghost then
			bark("Search")
		end
		nextMutter = now + Story.MutterEvery[1]
	elseif state == "Patrol" and now >= nextMutter then
		nextMutter = now + Story.MutterEvery[1] + math.random() * (Story.MutterEvery[2] - Story.MutterEvery[1])
		bark("Patrol")
	end
	wasGhost = ghost
	lastState = state
	if bubble.Enabled and now >= hideAt then
		bubble.Enabled = false
	end
end

-- Init: runs once when the client starts. Must not yield.
function StoryController:Init() end

-- Start: makes the bubble and watches the monster.
function StoryController:Start()
	build()
	RunService.Heartbeat:Connect(step)
end

return StoryController
