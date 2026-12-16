--!strict
-- TideController: the lighthouse tide, storm and lamp beam on YOUR screen (Config/MapRules; Pets/TideService decides everything).
--   * The tide water: one see-through water slab over each flood zone (Workspace.Map.Tide.Zones), its top at TideLevel, with the
--     sea's own pixel ripples copied on. It glides up and down as the tide turns.
--   * The tide chip under the top bar: "Low tide: sandbar open 0:31" / "Tide coming in! 0:08" / "High tide 0:20", always there on a
--     lighthouse night, so you can plan trips round the water.
--   * The storm: a warning line, rain round your dog, and at each lightning flash the sky lights up and every closed cage glows through
--     the walls for a moment (Reduce Flashing: no sky flash, the cages still glow).
--   * Wading ("Wading... slow!") and the lamp beam on you while you crank a lock ("The lamp sees you!").
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.MapRules)
local Cages = require(ReplicatedStorage.Shared.Config.Cages)
local WaterConfig = require(ReplicatedStorage.Shared.Config.Water)
local HudLine = require(ReplicatedStorage.Shared.UI.HudLine)
local VoxelUI = require(ReplicatedStorage.Shared.UI.VoxelUI)
local Safety = require(ReplicatedStorage.Shared.Config.Safety)
local DataController = require(script.Parent.Parent.DataController)

local TideController = {}

local player = Players.LocalPlayer
local CYAN = Color3.fromRGB(150, 230, 255)
local RED = Color3.fromRGB(255, 96, 86)

type Slab = { part: BasePart, zone: BasePart }
local slabs: { Slab } = {}
local shownLevel: number? = nil

local function seaPart(): BasePart?
	local node: Instance? = Workspace
	for _, name in WaterConfig.SeaPath do
		node = if node then node:FindFirstChild(name) else nil
	end
	return if node and node:IsA("BasePart") then (node :: any) else nil
end

local function zoneFolder(): Instance?
	local node: Instance? = Workspace
	for _, name in Config.Tide.ZoneFolder do
		node = if node then node:FindFirstChild(name) else nil
	end
	return node
end

-- Makes the water slabs (once a lighthouse night starts and the zones have streamed in).
local function buildSlabs(holder: Instance)
	if #slabs > 0 then
		return
	end
	local folder = zoneFolder()
	if folder == nil then
		return
	end
	local sea = seaPart()
	for _, d in folder:GetDescendants() do
		if d:IsA("BasePart") then
			local zone = d :: BasePart
			local p = Instance.new("Part")
			p.Name = "TideWater"
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.CastShadow = false
			p.Material = Enum.Material.SmoothPlastic
			p.Color = Config.Tide.WaterColor
			p.Transparency = Config.Tide.WaterTransparency
			p.Size = Vector3.new(zone.Size.X, 0.4, zone.Size.Z)
			if sea then
				for _, t in sea:GetChildren() do
					if t:IsA("Texture") then
						t:Clone().Parent = p -- the same pixel ripples as the sea (WaterController drifts the sea's; these sit still)
					end
				end
			end
			p.Parent = holder
			table.insert(slabs, { part = p, zone = zone })
		end
	end
end

-- True if this player turned Reduce Flashing on (as GlitchController reads it).
local function reduceFlashing(): boolean
	local settings: any = DataController.Get("Settings")
	if settings and settings.ReduceFlashing ~= nil then
		return settings.ReduceFlashing == true
	end
	return Safety.ReduceFlashingDefault
end

local function clock(seconds: number): string
	local s = math.max(0, math.floor(seconds + 0.5))
	return string.format("%d:%02d", s // 60, s % 60)
end

-- The words on the tide chip for this part of the cycle.
local function tideWords(phase: string, left: number): (string, Color3)
	if phase == "Low" then
		if left <= Config.Tide.Warn then
			return `Tide coming in! {clock(left)}`, RED
		end
		return `Low tide: sandbar open {clock(left)}`, CYAN
	elseif phase == "Rise" then
		return "The tide is coming in!", RED
	elseif phase == "High" then
		return `High tide: sandbar flooded {clock(left)}`, CYAN
	end
	return "The tide is going out...", CYAN
end

-- Start: builds the chip, then follows the server's tide every frame. May yield.
function TideController:Start()
	local holder = Instance.new("Folder")
	holder.Name = "TideWater"

	local gui: any = Instance.new("ScreenGui")
	gui.Name = "TideChip"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 6
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")
	local chip: any = Instance.new("TextLabel")
	chip.Name = "Chip"
	chip.AnchorPoint = Config.Tide.ChipAnchor
	chip.Position = Config.Tide.ChipPosition
	chip.Size = UDim2.fromOffset(280, 30)
	chip.BackgroundColor3 = Color3.fromRGB(14, 22, 34)
	chip.BackgroundTransparency = 0.15
	chip.BorderSizePixel = 0
	chip.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
	chip.TextSize = 18
	chip.TextColor3 = CYAN
	chip.Text = ""
	chip.Parent = gui
	pcall(VoxelUI.chip, chip)

	-- rain round your dog during the storm (one emitter, your screen only)
	local rainBox = Instance.new("Part")
	rainBox.Name = "Rain"
	rainBox.Anchored = true
	rainBox.CanCollide = false
	rainBox.CanQuery = false
	rainBox.CanTouch = false
	rainBox.Transparency = 1
	rainBox.Size = Vector3.new(60, 1, 60)
	local rain = Instance.new("ParticleEmitter")
	rain.Rate = 0
	rain.Lifetime = NumberRange.new(0.8)
	rain.Speed = NumberRange.new(70)
	rain.EmissionDirection = Enum.NormalId.Bottom
	rain.Size = NumberSequence.new(0.12)
	rain.Color = ColorSequence.new(Color3.fromRGB(170, 200, 230))
	rain.Transparency = NumberSequence.new(0.35)
	rain.LightEmission = 0.2
	rain.Parent = rainBox

	local glows: { [any]: Highlight } = {}
	local lastFlash = 0
	local baseBrightness: number? = nil
	local stormWasOn = false
	local saidSomething = false

	RunService.RenderStepped:Connect(function(dt: number)
		local level = Workspace:GetAttribute("TideLevel")
		local on = type(level) == "number" and player:GetAttribute("InMap") == true and Workspace:GetAttribute("RunState") == "Running"
		if not on then
			holder.Parent = nil
			rainBox.Parent = nil
			gui.Enabled = false
			shownLevel = nil
			if saidSomething then
				saidSomething = false
				HudLine.clear("Map")
				HudLine.clear("Lock")
			end
			for cage, h in glows do
				h:Destroy()
				glows[cage] = nil
			end
			if baseBrightness then
				Lighting.Brightness = baseBrightness
				baseBrightness = nil
			end
			return
		end
		saidSomething = true
		buildSlabs(holder)
		holder.Parent = Workspace
		local goal = level :: number
		local shown = if shownLevel then (shownLevel :: number) + (goal - (shownLevel :: number)) * math.min(1, dt * 3) else goal
		shownLevel = shown
		for _, s in slabs do
			-- a box of sea water from the zone's bottom (at the sea) up to the tide: the flats sink under it as it rises
			local z = s.zone
			local bottom = z.Position.Y - z.Size.Y / 2
			local h = math.max(0.1, shown - bottom)
			s.part.Size = Vector3.new(z.Size.X, h, z.Size.Z)
			s.part.CFrame = CFrame.new(z.Position.X, bottom + h / 2, z.Position.Z) * z.CFrame.Rotation
		end

		-- the chip
		local phase = Workspace:GetAttribute("TidePhase")
		local ends = Workspace:GetAttribute("TidePhaseEnds")
		if type(phase) == "string" and type(ends) == "number" then
			local words, color = tideWords(phase, ends - Workspace:GetServerTimeNow())
			chip.Text = words
			chip.TextColor3 = color
			gui.Enabled = true
		end

		-- the storm
		local storm = Workspace:GetAttribute("StormState")
		if storm == "Warn" then
			HudLine.set("Map", "A storm is coming!", CYAN)
		elseif storm == "On" then
			HudLine.set("Map", "Storm! Lightning shows every cage!", CYAN)
		else
			HudLine.clear("Map")
		end
		local raining = storm == "On"
		if raining ~= stormWasOn then
			stormWasOn = raining
			rain.Rate = if raining then Config.Storm.Rain else 0
		end
		local character = player.Character
		local root: any = if character then character:FindFirstChild("HumanoidRootPart") else nil
		if root then
			rainBox.CFrame = CFrame.new(root.Position + Vector3.new(0, 30, 0))
			rainBox.Parent = Workspace
		end
		local flashAt = Workspace:GetAttribute("LightningAt")
		local now = Workspace:GetServerTimeNow()
		if type(flashAt) == "number" and flashAt ~= lastFlash then
			lastFlash = flashAt
			-- every closed cage glows through the walls for a moment
			local live = Workspace:FindFirstChild("Live")
			local folder = if live then live:FindFirstChild(Cages.FolderName) else nil
			if folder then
				for _, cage in folder:GetChildren() do
					if cage:GetAttribute("Open") ~= true and glows[cage] == nil then
						local h = Instance.new("Highlight")
						h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
						h.FillColor = Color3.fromRGB(255, 240, 150)
						h.FillTransparency = 0.5
						h.OutlineColor = Color3.fromRGB(255, 255, 255)
						h.Adornee = cage
						h.Parent = cage
						glows[cage] = h
					end
				end
			end
			if not reduceFlashing() then
				baseBrightness = baseBrightness or Lighting.Brightness
				Lighting.Brightness = (baseBrightness :: number) + 3
			end
		end
		local since = if type(flashAt) == "number" then now - flashAt else math.huge
		if baseBrightness and since > 0.15 then
			Lighting.Brightness = baseBrightness
			baseBrightness = nil
		end
		if since > Config.Storm.ShowSeconds then
			for cage, h in glows do
				h:Destroy()
				glows[cage] = nil
			end
		end

		-- wading, and the beam
		if player:GetAttribute("InBeam") == true then
			HudLine.set("Lock", "The lamp sees you! It can hear the lock!", RED)
		elseif player:GetAttribute("UnderwaterNear") == true then
			HudLine.set("Lock", "Under water! Wait for low tide", CYAN)
		elseif player:GetAttribute("Wading") == true then
			HudLine.set("Lock", "Wading... slow!", CYAN)
		else
			HudLine.clear("Lock")
		end
	end)
end

return TideController
