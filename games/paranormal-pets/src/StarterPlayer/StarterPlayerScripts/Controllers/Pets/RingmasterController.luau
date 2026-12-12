--!strict
-- RingmasterController: the carnival's "music stops, freeze!" game on your screen (Config/Lamplighter.Ringmaster.Music).
-- The server runs the phases (Workspace RingPhase / RingPhaseEnds); this only shows them, big and simple:
--   * Music: a green "Music on: GO!" chip.
--   * Warn: "Music stopping..." with a big 3, 2, 1 (a click each second). AudioController slows the music down.
--   * Freeze: a big red "FREEZE!", a red edge round the screen, and "Stop moving!" if your dog is still moving.
-- Nothing flashes (Reduce Flashing safe): the edge is a still tint.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Lamplighter = require(ReplicatedStorage.Shared.Config.Lamplighter)
local AudioController = require(script.Parent.AudioController)

local RingmasterController = {}

local player = Players.LocalPlayer
local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
local GREEN = Color3.fromRGB(90, 230, 120)
local YELLOW = Color3.fromRGB(255, 214, 90)
local RED = Color3.fromRGB(255, 80, 70)

local function text(parent: any, name: string, size: number, pos: UDim2, extent: UDim2): any
	local l: any = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.FontFace = FONT
	l.TextScaled = true
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextStrokeTransparency = 0
	l.TextStrokeColor3 = Color3.fromRGB(20, 12, 36)
	l.AnchorPoint = Vector2.new(0.5, 0)
	l.Position = pos
	l.Size = extent
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = size
	c.Parent = l
	l.Parent = parent
	return l
end

-- Start: builds the banner and follows the phase every frame. May yield.
function RingmasterController:Start()
	local gui: any = Instance.new("ScreenGui")
	gui.Name = "RingPhase"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 15
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")

	local edge: { any } = {}
	for _, spec in { { UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 0, 24) }, { UDim2.new(0, 0, 1, -24), UDim2.new(1, 0, 0, 24) }, { UDim2.new(0, 0, 0, 0), UDim2.new(0, 24, 1, 0) }, { UDim2.new(1, -24, 0, 0), UDim2.new(0, 24, 1, 0) } } do
		local f: any = Instance.new("Frame")
		f.Name = "Edge"
		f.BorderSizePixel = 0
		f.BackgroundColor3 = RED
		f.BackgroundTransparency = 0.35
		f.Position = spec[1]
		f.Size = spec[2]
		f:SetAttribute("Vox", "none")
		f.Parent = gui
		table.insert(edge, f)
	end
	local headline = text(gui, "Headline", 64, UDim2.new(0.5, 0, 0.14, 0), UDim2.new(0.6, 0, 0.09, 0))
	local count = text(gui, "Count", 96, UDim2.new(0.5, 0, 0.23, 0), UDim2.new(0.2, 0, 0.12, 0))
	local sub = text(gui, "Sub", 34, UDim2.new(0.5, 0, 0.23, 0), UDim2.new(0.5, 0, 0.06, 0))
	local chip = text(gui, "Chip", 26, UDim2.new(0.5, 0, 0.06, 0), UDim2.new(0.3, 0, 0.045, 0))
	chip.TextColor3 = GREEN

	local lastPhase: string? = nil
	local lastTick = -1
	local goUntil = 0
	RunService.RenderStepped:Connect(function()
		local phase = Workspace:GetAttribute("RingPhase")
		local on = type(phase) == "string" and player:GetAttribute("InMap") == true and Workspace:GetAttribute("RunState") == "Running"
			and player:GetAttribute("Ghost") ~= true
		gui.Enabled = on
		if not on then
			lastPhase = nil
			return
		end
		local left = ((Workspace:GetAttribute("RingPhaseEnds") :: number?) or 0) - Workspace:GetServerTimeNow()
		if phase ~= lastPhase then
			if phase == "Music" and lastPhase == "Freeze" then
				goUntil = os.clock() + 1.2 -- "GO!" for a moment when the music comes back
			end
			lastPhase = phase
			lastTick = -1
		end
		for _, f in edge do
			f.Visible = phase == "Freeze"
		end
		-- One big line at a time (v163 review: "FREEZE!" and "RUN!" sat on top of each other). While he chases, the run HUD's "RUN!"
		-- is the big line and the music moves up into the small chip.
		local chased = Workspace:GetAttribute("LamplighterState") == "Chase"
		chip.Visible = phase == "Music" or chased
		chip.Text = if phase == "Music" then "Music on: GO!" elseif phase == "Warn" then `Music stopping... {math.max(1, math.ceil(left))}` else "Music off: FREEZE!"
		chip.TextColor3 = if phase == "Music" then GREEN elseif phase == "Warn" then YELLOW else RED
		count.Visible = phase == "Warn" and not chased
		sub.Visible = phase == "Freeze" and not chased
		headline.Visible = (phase ~= "Music" or os.clock() < goUntil) and not chased
		if phase == "Music" then
			headline.Text = "GO!"
			headline.TextColor3 = GREEN
		elseif phase == "Warn" then
			headline.Text = "Music stopping..."
			headline.TextColor3 = YELLOW
			local n = math.max(1, math.ceil(left))
			count.Text = tostring(n)
			count.TextColor3 = YELLOW
			if n ~= lastTick then
				lastTick = n
				AudioController.play("CageClick", nil, 0.8, 1.2)
			end
		else
			headline.Text = "FREEZE!"
			headline.TextColor3 = RED
			local character = player.Character
			local root: any = if character then character:FindFirstChild("HumanoidRootPart") else nil
			local moving = false
			if root then
				local v = root.AssemblyLinearVelocity
				moving = Vector3.new(v.X, 0, v.Z).Magnitude > Lamplighter.Ringmaster.Music.MoveSpeed
			end
			sub.Text = if moving then "Stop moving!" else "Don't move!"
			sub.TextColor3 = if moving then RED else Color3.new(1, 1, 1)
		end
	end)
end

return RingmasterController
