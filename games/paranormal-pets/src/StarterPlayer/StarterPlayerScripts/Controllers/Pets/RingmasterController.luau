--!strict
-- RingmasterController: the Ringmaster's spotlight on your screen (Config/Lamplighter.Ringmaster.Spotlight, playtest 2026-12-12:
-- the music game is gone). The server moves the light (Workspace attributes RingSpot, RingSpotOn) and says when your dog is in it
-- (Player attribute InSpotlight); this draws it:
--   * A big circle of warm light on the ground, gliding after the nearest dog (faster than walking by dawn). While he sleeps
--     (his calm start) it is faint and stays at his feet. Showtime: up to four more lights sweep the midway in steady patterns.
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

	-- the lights: flat glowing discs on the ground with a real light in each (made once, hidden when not in use). No beam from the sky:
	-- the camera sits inside it when your dog is in the light, and the whole screen went white. Disc 1 is his hunting light (RingSpot);
	-- the others are the showtime sweeps (RingSpot2..RingSpot5, fun review 2026-12-13), each snapped onto the floor under it.
	local holder = Instance.new("Folder")
	holder.Name = "RingSpotlight"
	type Disc = { disc: BasePart, light: SpotLight, shown: Vector3? }
	local discs: { Disc } = {}
	for k = 1, 5 do
		local disc = part(`Disc{k}`, Enum.PartType.Cylinder, Vector3.new(0.3, SP.Radius * 2, SP.Radius * 2), holder)
		local light = Instance.new("SpotLight")
		light.Face = Enum.NormalId.Left -- the disc is turned on its side (its axis points up), so its Left face points down
		light.Angle = 60
		light.Range = 30
		light.Brightness = if k == 1 then 3 else 2
		light.Parent = disc
		table.insert(discs, { disc = disc, light = light, shown = nil })
	end
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude

	local wasIn = false
	RunService.RenderStepped:Connect(function(dt: number)
		local target = Workspace:GetAttribute("RingSpot")
		local on = typeof(target) == "Vector3" and SP.Enabled and player:GetAttribute("InMap") == true
			and Workspace:GetAttribute("RunState") == "Running"
		if not on then
			holder.Parent = nil
			gui.Enabled = false
			for _, d in discs do
				d.shown = nil
			end
			if wasIn then
				HudLine.clear("Freeze")
				wasIn = false
			end
			return
		end
		local awake = Workspace:GetAttribute("RingSpotOn") == true
		local inIt = player:GetAttribute("InSpotlight") == true and player:GetAttribute("Ghost") ~= true
		local color = if inIt then SP.HuntColor else SP.Color
		local ignore: { Instance } = { holder }
		for _, p in Players:GetPlayers() do
			if p.Character then
				table.insert(ignore, p.Character)
			end
		end
		local live = Workspace:FindFirstChild("Live")
		if live then
			table.insert(ignore, live)
		end
		rayParams.FilterDescendantsInstances = ignore
		for k, d in discs do
			local goalAny = Workspace:GetAttribute(if k == 1 then "RingSpot" else `RingSpot{k}`)
			if typeof(goalAny) ~= "Vector3" then
				d.disc.Transparency = 1
				d.light.Enabled = false
				d.shown = nil
				continue
			end
			local goal = goalAny :: Vector3
			local at: Vector3 = if d.shown then (d.shown :: Vector3):Lerp(goal, math.min(1, dt * 10)) else goal
			d.shown = at
			local y = at.Y
			if k > 1 then
				local hit = Workspace:Raycast(at + Vector3.new(0, 10, 0), Vector3.new(0, -30, 0), rayParams)
				if hit then
					y = hit.Position.Y
				end
			end
			d.disc.Color = color
			d.light.Color = color
			d.light.Enabled = true
			d.disc.Transparency = if awake then 0.6 else 0.88
			d.disc.CFrame = CFrame.new(Vector3.new(at.X, y + 0.2, at.Z)) * CFrame.Angles(0, 0, math.rad(90))
		end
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
