--!strict
-- PetTraitController: the map's pet trait on YOUR screen (Config/MapRules.Traits; Pets/PetTraitService decides).
--   * The pet in your mouth getting scared of the water (lighthouse) or waking up (greenhouse): a warning line once it is WarnAt of the
--     way to squirming free, and the pet shakes harder the closer it gets.
--   * A dropped carnival pet floating like a balloon (pet attribute Floating): a voxel balloon on a string over it, and a soft bob.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.MapRules)
local CarryConfig = require(ReplicatedStorage.Shared.Config.Carry)
local HudLine = require(ReplicatedStorage.Shared.UI.HudLine)

local PetTraitController = {}

local player = Players.LocalPlayer
local ORANGE = Color3.fromRGB(255, 170, 120)
local BALLOON_COLORS = { Color3.fromRGB(255, 110, 150), Color3.fromRGB(120, 210, 255), Color3.fromRGB(255, 214, 90), Color3.fromRGB(150, 255, 150) }

type Balloon = { ball: BasePart, string: BasePart }
local balloons: { [any]: Balloon } = {}

local function makeBalloon(item: any): Balloon
	local color = BALLOON_COLORS[math.random(1, #BALLOON_COLORS)]
	local ball = Instance.new("Part")
	ball.Name = "Balloon"
	ball.Size = Vector3.new(1.6, 1.9, 1.6) -- a chunky voxel balloon, like the rest of the art
	ball.Color = color
	ball.Material = Enum.Material.SmoothPlastic
	ball.Anchored = true
	ball.CanCollide = false
	ball.CanQuery = false
	ball.CanTouch = false
	ball.CastShadow = false
	ball.Parent = Workspace
	local str = Instance.new("Part")
	str.Name = "BalloonString"
	str.Size = Vector3.new(0.1, 2.5, 0.1)
	str.Color = Color3.fromRGB(240, 240, 240)
	str.Anchored = true
	str.CanCollide = false
	str.CanQuery = false
	str.CanTouch = false
	str.CastShadow = false
	str.Parent = Workspace
	return { ball = ball, string = str }
end

-- Init: nothing to set up. Must not yield.
function PetTraitController:Init() end

function PetTraitController:Start()
	local said = false
	RunService.RenderStepped:Connect(function()
		-- the pet in your mouth
		local w = player:GetAttribute("PetWorry")
		local trait = player:GetAttribute("PetTrait")
		if type(w) == "number" and w >= Config.Traits.WarnAt then
			HudLine.set("Pet", if trait == "Water" then "Your pet is scared of the water! Get away from the sea!"
				else "Your pet is waking up! Stop running!", ORANGE)
			said = true
		elseif said then
			HudLine.clear("Pet")
			said = false
		end

		-- floating carnival pets
		local live = Workspace:FindFirstChild("Live")
		local items = if live then live:FindFirstChild("Items") else nil
		local seen: { [any]: boolean } = {}
		if items then
			local t = os.clock()
			for _, item in items:GetChildren() do
				if item:GetAttribute("Floating") == true and item:IsA("Model") and item:GetAttribute(CarryConfig.CarriedByAttribute) == nil then
					seen[item] = true
					local b = balloons[item]
					if b == nil then
						b = makeBalloon(item)
						balloons[item] = b
					end
					local cf, size = item:GetBoundingBox()
					local top = cf.Position + Vector3.new(0, size.Y / 2, 0)
					local bob = math.sin(t * 2 + top.X) * 0.25
					b.string.CFrame = CFrame.new(top + Vector3.new(0, 1.25 + bob, 0))
					b.ball.CFrame = CFrame.new(top + Vector3.new(0, 3.3 + bob, 0))
				end
			end
		end
		for item, b in balloons do
			if not seen[item] then
				b.ball:Destroy()
				b.string:Destroy()
				balloons[item] = nil
			end
		end
	end)
end

return PetTraitController
