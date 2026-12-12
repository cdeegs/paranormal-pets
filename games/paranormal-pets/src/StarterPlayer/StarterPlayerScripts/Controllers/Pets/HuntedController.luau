--!strict
-- HuntedController: a soft red heartbeat on your screen while a monster is after you (Config/Hunted, playtest 2026-12-12).
-- "After you" = he is chasing (Workspace LamplighterState "Chase") and he is within Range studs of your dog, or the Ringmaster's
-- spotlight is on you (Player attribute InSpotlight). The tint pulses like a heartbeat (two soft beats), never a hard flash; with
-- Reduce Flashing on it is a still, faint tint. Your screen only.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Hunted = require(ReplicatedStorage.Shared.Config.Hunted)
local DataController = require(script.Parent.Parent.DataController)

local HuntedController = {}

local player = Players.LocalPlayer

local function monsterNear(root: BasePart): boolean
	local live = Workspace:FindFirstChild("Live")
	if live == nil then
		return false
	end
	for _, m in live:GetChildren() do
		if m:IsA("Model") and m:GetAttribute("Monster") ~= nil then
			local p = m:GetPivot().Position
			if (p - root.Position).Magnitude <= Hunted.Range then
				return true
			end
		end
	end
	return false
end

-- 0..1 heartbeat shape: a strong beat, a softer second beat, then rest.
local function beat(t: number): number
	local phase = (t * Hunted.BeatsPerMinute / 60) % 1
	local function bump(at: number, width: number): number
		local d = math.abs(phase - at) / width
		return if d < 1 then (1 - d) * (1 - d) else 0
	end
	return math.max(bump(0.08, 0.1), 0.6 * bump(0.3, 0.1))
end

function HuntedController:Init() end

function HuntedController:Start()
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "Hunted"
	cc.Enabled = false
	cc.Parent = Lighting
	local level = 0
	RunService.RenderStepped:Connect(function(dt: number)
		local character = player.Character
		local root: any = if character then character:FindFirstChild("HumanoidRootPart") else nil
		local hunted = false
		if root and player:GetAttribute("InMap") == true and player:GetAttribute("Ghost") ~= true
			and Workspace:GetAttribute("RunState") == "Running" then
			hunted = player:GetAttribute("InSpotlight") == true
				or (Workspace:GetAttribute("LamplighterState") == "Chase" and monsterNear(root))
		end
		level = math.clamp(level + (if hunted then dt else -dt) / Hunted.FadeIn, 0, 1)
		if level <= 0 then
			cc.Enabled = false
			return
		end
		local settings: any = DataController.Get("Settings")
		local reduced = settings ~= nil and settings.ReduceFlashing == true
		local amount = if reduced then Hunted.ReducedStrength else Hunted.Strength * (0.35 + 0.65 * beat(os.clock()))
		amount *= level
		cc.Enabled = true
		cc.TintColor = Color3.new(1, 1, 1):Lerp(Hunted.Tint, amount)
		cc.Saturation = -0.15 * amount
	end)
end

return HuntedController
