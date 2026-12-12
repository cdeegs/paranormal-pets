--!strict
-- RingmasterController: the Ringmaster's spotlight on your screen (Config/Lamplighter.Ringmaster.Spotlight, playtest 2026-12-12:
-- the music game is gone). The server moves the light (Workspace attributes RingSpot, RingSpotOn) and says when your dog is in it
-- (Player attribute InSpotlight); this draws it:
--   * A big circle of warm light on the ground, gliding after the nearest dog. While he sleeps
--     (his calm start) it is faint and stays at his feet.
--   * Your dog in the light: the circle turns red, a red edge shows round the screen and the line says "In the spotlight! Get out!".
--     Stay in it and he knows where you are (the bell rings and he chases, Pets/LamplighterService).
-- Nothing flashes: the edge is a still tint.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Lamplighter = require(ReplicatedStorage.Shared.Config.Lamplighter)
local HudLine = require(ReplicatedStorage.Shared.UI.HudLine)

local RingmasterController = {}

local player = Players.LocalPlayer
local RED = Color3.fromRGB(255, 80, 70)
local SP = Lamplighter.Ringmaster.Spotlight

local function part(name: string, shape: Enum.PartType, size: Vector3, parent: Instance): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Size = size
	p.Parent = parent
	return p
end

-- Start: builds the light and the screen edge, then follows the server every frame. May yield.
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
		f.BackgroundTransparency = 0.4
		f.Position = spec[1]
		f.Size = spec[2]
		f:SetAttribute("Vox", "none")
		f.Parent = gui
		table.insert(edge, f)
	end

	-- the light: a flat glowing disc on the ground with a real light in it (made once, hidden when not in use). No beam from the sky:
	-- the camera sits inside it when your dog is in the light, and the whole screen went white.
	local holder = Instance.new("Folder")
	holder.Name = "RingSpotlight"
	local disc = part("Disc", Enum.PartType.Cylinder, Vector3.new(0.3, SP.Radius * 2, SP.Radius * 2), holder)
	local light = Instance.new("SpotLight")
	light.Face = Enum.NormalId.Left -- the disc is turned on its side (its axis points up), so its Left face points down
	light.Angle = 60
	light.Range = 30
	light.Brightness = 3
	light.Parent = disc

	local shown: Vector3? = nil
	local wasIn = false
	RunService.RenderStepped:Connect(function(dt: number)
		local target = Workspace:GetAttribute("RingSpot")
		local on = typeof(target) == "Vector3" and SP.Enabled and player:GetAttribute("InMap") == true
			and Workspace:GetAttribute("RunState") == "Running"
		if not on then
			holder.Parent = nil
			gui.Enabled = false
			shown = nil
			if wasIn then
				HudLine.clear("Freeze")
				wasIn = false
			end
			return
		end
		local goal = target :: Vector3
		local at: Vector3 = if shown then (shown :: Vector3):Lerp(goal, math.min(1, dt * 10)) else goal
		shown = at
		local awake = Workspace:GetAttribute("RingSpotOn") == true
		local inIt = player:GetAttribute("InSpotlight") == true and player:GetAttribute("Ghost") ~= true
		local color = if inIt then SP.HuntColor else SP.Color
		disc.Color = color
		light.Color = color
		disc.Transparency = if awake then 0.6 else 0.88
		disc.CFrame = CFrame.new(at + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, 0, math.rad(90))
		holder.Parent = Workspace
		gui.Enabled = inIt
		for _, f in edge do
			f.Visible = inIt
		end
		if inIt then
			HudLine.set("Freeze", "In the spotlight! Get out!", RED)
		elseif wasIn then
			HudLine.clear("Freeze")
		end
		wasIn = inIt
	end)
end

return RingmasterController
