--!strict
-- UIController: input mode + the house AutoScale. Every UIScale named `AutoScale` in PlayerGui gets
-- Shared/UI/ScaleMath.compute (tokens layout.autoScale: clamp(min(w/1280, h/720), 0.62, 1.25) x input x cluster).
-- Per-cluster attributes on the UIScale's parent (authored): ScaleMult (number), TouchSize (design px of its
-- smallest button: taps never drop under 44 px), Hud (true = short-screen shrink; default true inside the HUD gui).
-- Re-applies when the viewport or the preferred input changes, and for clusters cloned in later.
-- Also reports onboarding step "UI Ready" once the HUD is up and data has arrived (validated on the server).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local ScaleMath = require(ReplicatedStorage.Shared.UI.ScaleMath)
local AnalyticsConfig = require(ReplicatedStorage.Shared.Config.Analytics)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local DataController = require(script.Parent.DataController)

local UIController = {}

local playerGui: Instance? = nil
local inputSignal = Signal.new() -- (input: ScaleMath.Input)

function UIController.inputMode(): ScaleMath.Input
	local preferred = UserInputService.PreferredInput
	if preferred == Enum.PreferredInput.Gamepad then
		return "Gamepad"
	elseif preferred == Enum.PreferredInput.Touch then
		return "Touch"
	end
	return "KeyboardAndMouse"
end

-- fn(input) when the preferred input changes (gamepad plugged in, touch on a laptop).
function UIController.OnInputChanged(fn: (input: ScaleMath.Input) -> ()): Signal.Connection
	return inputSignal:Connect(fn)
end

local function numberAttr(inst: Instance, name: string): number?
	local value: unknown = inst:GetAttribute(name)
	return if type(value) == "number" then value else nil
end

local function apply(scale: UIScale)
	local gui = scale:FindFirstAncestorWhichIsA("ScreenGui")
	local holder = scale.Parent
	if gui == nil or holder == nil then
		return
	end
	local screen = gui :: ScreenGui
	local size = screen.AbsoluteSize -- the safe-area size after ScreenInsets
	if size.X <= 0 or size.Y <= 0 then
		return
	end
	local hudAttr: unknown = holder:GetAttribute("Hud")
	scale.Scale = ScaleMath.compute(size.X, size.Y, UIController.inputMode(), {
		mult = numberAttr(holder, "ScaleMult"),
		touchSize = numberAttr(holder, "TouchSize"),
		hud = if type(hudAttr) == "boolean" then hudAttr else screen.Name == "HUD",
	})
end

function UIController.refresh()
	if playerGui == nil then
		return
	end
	for _, inst in (playerGui :: Instance):GetDescendants() do
		if inst.Name == "AutoScale" and inst:IsA("UIScale") then
			apply(inst :: UIScale)
		end
	end
end

function UIController.Init(_self: any)
	playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
end

function UIController.Start(_self: any)
	local gui = playerGui :: Instance
	UIController.refresh()
	local camera = workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			task.defer(UIController.refresh) -- after ScreenGuis re-measured
		end)
	end
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
		UIController.refresh()
		inputSignal:Fire(UIController.inputMode())
	end)
	gui.DescendantAdded:Connect(function(inst: Instance)
		if inst.Name == "AutoScale" and inst:IsA("UIScale") then
			task.defer(apply, inst :: UIScale)
		end
	end)
	-- After the snapshot: the server only accepts steps once the profile is loaded and step 1 is logged.
	local step = table.find(AnalyticsConfig.Funnel, "UI Ready")
	if step and AnalyticsConfig.ClientSteps[step] then
		DataController.OnLoaded(function()
			Net.Client.fire("ReportStep", step)
		end)
	end
end

return UIController
