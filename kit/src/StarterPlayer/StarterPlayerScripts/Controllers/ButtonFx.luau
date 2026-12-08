--!strict
-- ButtonFx: press/hover feedback for EVERY authored button by name contract, no per-button scripts (Studio Build
-- Rules 5). Any GuiButton with a UIScale child named `Press` gets:
--   press: Press.Scale -> 0.92 in 0.06 s Quad Out on input DOWN (feedback < 0.1 s, never after a server round-trip),
--          back to 1 in 0.18 s Back Out on release (tokens motion.press)
--   hover / gamepad selection: fill brightened 10% toward white (tokens motion.hoverBrighten) + a quiet hover sound
--   activate: the click sound
-- Click LOGIC is not here: Screens (Opens/Close), PurchaseController (Product/Pass) and feature controllers connect
-- Activated themselves. ButtonFx.setBlocked greys a button (never color-only: also change its Label text).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local Motion = require(ReplicatedStorage.Shared.UI.Motion)
local SoundController = require(script.Parent.SoundController)

local PRESS = Theme.Motion.Press
local BRIGHTEN = Theme.Motion.HoverBrighten

local ButtonFx = {}

type State = { press: UIScale, base: Color3, lit: boolean, blocked: boolean, down: boolean }
local states: { [GuiButton]: State } = setmetatable({}, { __mode = "k" }) :: any

local function fillProp(button: GuiButton): string
	return if button:IsA("ImageButton") then "ImageColor3" else "BackgroundColor3"
end

local function getFill(button: GuiButton): Color3
	return (button :: any)[fillProp(button)] -- any: the fill property differs by class (checked by fillProp)
end

local function setFill(button: GuiButton, color: Color3)
	(button :: any)[fillProp(button)] = color
end

local function paint(button: GuiButton, state: State)
	if state.blocked then
		setFill(button, Theme.Colors.Blocked)
	elseif state.lit then
		setFill(button, state.base:Lerp(Theme.Colors.White, BRIGHTEN))
	else
		setFill(button, state.base)
	end
end

local function pressDown(state: State)
	state.down = true
	Motion.tween(state.press, PRESS.DownTime, PRESS.DownStyle, PRESS.DownDirection, { Scale = PRESS.Scale })
end

local function release(state: State)
	if not state.down then
		return
	end
	state.down = false
	Motion.tween(state.press, PRESS.UpTime, PRESS.UpStyle, PRESS.UpDirection, { Scale = 1 })
end

-- Wires one button. Safe to call twice. Returns false when the button has no `Press` UIScale.
function ButtonFx.bind(button: GuiButton): boolean
	if states[button] then
		return true
	end
	local press = button:FindFirstChild("Press")
	if press == nil or not press:IsA("UIScale") then
		return false
	end
	local state: State = { press = press :: UIScale, base = getFill(button), lit = false, blocked = false, down = false }
	states[button] = state
	button.MouseButton1Down:Connect(function()
		if button.Active then
			pressDown(state)
		end
	end)
	button.MouseButton1Up:Connect(function()
		release(state)
	end)
	button.MouseEnter:Connect(function()
		state.lit = true
		paint(button, state)
		SoundController.play("Hover")
	end)
	button.MouseLeave:Connect(function()
		state.lit = false
		paint(button, state)
		release(state)
	end)
	button.SelectionGained:Connect(function()
		state.lit = true
		paint(button, state)
	end)
	button.SelectionLost:Connect(function()
		state.lit = false
		paint(button, state)
	end)
	button.Activated:Connect(function()
		if state.blocked then
			SoundController.play("Error")
			return
		end
		SoundController.play("Click")
		if not state.down then
			-- gamepad A / keyboard: no MouseButton1Down came first, so play the whole bounce
			pressDown(state)
			task.delay(PRESS.DownTime, release, state)
		else
			release(state)
		end
	end)
	return true
end

-- Grey, inactive look (gradient off, label dimmed). Pair it with a Label text that says why ("Need 1.2K").
function ButtonFx.setBlocked(button: GuiButton, blocked: boolean)
	local state = states[button]
	if state then
		state.blocked = blocked
		paint(button, state)
	end
	local gradient = button:FindFirstChildOfClass("UIGradient")
	if gradient then
		(gradient :: UIGradient).Enabled = not blocked
	end
	local label = button:FindFirstChild("Label")
	if label and label:IsA("TextLabel") then
		(label :: TextLabel).TextTransparency = if blocked then Theme.Shape.DisabledTransparency else 0
	end
	button.Active = not blocked
end

function ButtonFx.Init(_self: any) end

function ButtonFx.Start(_self: any)
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local function consider(inst: Instance)
		if inst:IsA("GuiButton") and inst:FindFirstChild("Press") then
			ButtonFx.bind(inst :: GuiButton)
		elseif inst.Name == "Press" and inst:IsA("UIScale") and inst.Parent and inst.Parent:IsA("GuiButton") then
			ButtonFx.bind(inst.Parent :: GuiButton)
		end
	end
	for _, inst in playerGui:GetDescendants() do
		consider(inst)
	end
	playerGui.DescendantAdded:Connect(consider) -- late screens and cloned templates
end

return ButtonFx
