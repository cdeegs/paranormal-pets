--!strict
-- RingmasterController: the carnival's "music stops, freeze!" game on your screen (Config/Lamplighter.Ringmaster.Music).
-- The server runs the phases (Workspace RingPhase / RingPhaseEnds); this only shows them, on the one message line
-- (Shared/UI/HudLine, channel "Freeze"; v163 review: its own headline, count and chip were drawn on top of the timer bar):
--   * Music: nothing on screen (the music itself says go), except a short green "GO!" when it comes back.
--   * Warn: "Music stopping... 3", counting down (a click each second). AudioController slows the music down.
--   * Freeze: a red "FREEZE! Don't move!" ("Stop moving!" if your dog is still moving, "Let go of the lock!" if it works a
--     lock) and a red edge round the screen. Nobody is told how long the silence lasts.
--   * His trick: sometimes the warning ends and the music just picks up again: "Just kidding! Keep going!".
-- While he chases you the line says "RUN!" instead (channel "Alert" is louder). Nothing flashes: the edge is a still tint.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Lamplighter = require(ReplicatedStorage.Shared.Config.Lamplighter)
local AudioController = require(script.Parent.AudioController)
local HudLine = require(ReplicatedStorage.Shared.UI.HudLine)

local RingmasterController = {}

local player = Players.LocalPlayer
local GREEN = Color3.fromRGB(90, 230, 120)
local YELLOW = Color3.fromRGB(255, 214, 90)
local RED = Color3.fromRGB(255, 80, 70)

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
	local lastPhase: string? = nil
	local lastTick = -1
	RunService.RenderStepped:Connect(function()
		local phase = Workspace:GetAttribute("RingPhase")
		local on = type(phase) == "string" and player:GetAttribute("InMap") == true and Workspace:GetAttribute("RunState") == "Running"
			and player:GetAttribute("Ghost") ~= true
		gui.Enabled = on
		if not on then
			if lastPhase ~= nil then
				HudLine.clear("Freeze")
			end
			lastPhase = nil
			return
		end
		local left = ((Workspace:GetAttribute("RingPhaseEnds") :: number?) or 0) - Workspace:GetServerTimeNow()
		if phase ~= lastPhase then
			if phase == "Music" then
				if lastPhase == "Freeze" then
					HudLine.flash("Freeze", "GO!", GREEN, 1.2) -- for a moment when the music comes back
				elseif lastPhase == "Warn" then
					HudLine.flash("Freeze", "Just kidding! Keep going!", GREEN, 1.8) -- his trick: the music never stopped
				else
					HudLine.clear("Freeze")
				end
			end
			lastPhase = phase
			lastTick = -1
		end
		for _, f in edge do
			f.Visible = phase == "Freeze"
		end
		if phase == "Warn" then
			local n = math.max(1, math.ceil(left))
			HudLine.set("Freeze", `Music stopping... {n}`, YELLOW)
			if n ~= lastTick then
				lastTick = n
				AudioController.play("CageClick", nil, 0.8, 1.2)
			end
		elseif phase == "Freeze" then
			local character = player.Character
			local root: any = if character then character:FindFirstChild("HumanoidRootPart") else nil
			local moving = false
			if root then
				local v = root.AssemblyLinearVelocity
				moving = Vector3.new(v.X, 0, v.Z).Magnitude > Lamplighter.Ringmaster.Music.MoveSpeed
			end
			local onLock = Lamplighter.Ringmaster.Music.LockCounts and player:GetAttribute("Unlocking") == true
			HudLine.set("Freeze", if onLock then "FREEZE! Let go of the lock!" elseif moving then "FREEZE! Stop moving!" else "FREEZE! Don't move!", RED)
		end
	end)
end

return RingmasterController
