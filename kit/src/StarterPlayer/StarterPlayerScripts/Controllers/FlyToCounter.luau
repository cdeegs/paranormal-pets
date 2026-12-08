--!strict
-- FlyToCounter: coins fly from where they were earned to their counter (Game Bible 28).
--   FlyToCounter.fly(fromGui, "Money", count?)
-- Clones the AUTHORED template ReplicatedStorage/UITemplates/FlyIcon (an ImageLabel, AnchorPoint 0.5,0.5) into the
-- authored ScreenGui PlayerGui.Fx (DisplayOrder 25, IgnoreGuiInset/ScreenInsets None) and arcs each clone to the
-- GuiObject whose attribute CounterTarget == counter (e.g. the HUD money pill: CounterTarget="Money"). Up to
-- Config/UI.FlyToCounter.MaxIcons per burst, staggered; each landing plays "Coin" and bumps the target's optional
-- UIScale `Bump`. Reduced Motion: no flight, just the sound.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local UIConfig = require(ReplicatedStorage.Shared.Config.UI)
local MotionMath = require(ReplicatedStorage.Shared.UI.MotionMath)
local Motion = require(ReplicatedStorage.Shared.UI.Motion)
local SoundController = require(script.Parent.SoundController)

local CFG = UIConfig.FlyToCounter

local FlyToCounter = {}

local playerGui: Instance? = nil
local layer: ScreenGui? = nil
local template: GuiObject? = nil

local function targetFor(counter: string): GuiObject?
	for _, inst in (playerGui :: Instance):GetDescendants() do
		local value: unknown = inst:GetAttribute("CounterTarget")
		if value == counter and inst:IsA("GuiObject") then
			return inst :: GuiObject
		end
	end
	return nil
end

local function center(gui: GuiObject, origin: ScreenGui): (number, number)
	return gui.AbsolutePosition.X + gui.AbsoluteSize.X / 2 - origin.AbsolutePosition.X,
		gui.AbsolutePosition.Y + gui.AbsoluteSize.Y / 2 - origin.AbsolutePosition.Y
end

local function bump(target: GuiObject)
	local scale = target:FindFirstChild("Bump")
	if scale ~= nil and scale:IsA("UIScale") then
		local s = scale :: UIScale
		s.Scale = 1.15
		Motion.tween(s, 0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out, { Scale = 1 })
	end
end

function FlyToCounter.fly(fromGui: GuiObject, counter: string, count: number?)
	local fx, proto = layer, template
	local target = if playerGui then targetFor(counter) else nil
	if fx == nil or proto == nil or target == nil then
		if target == nil then
			warn(`[FlyToCounter] no GuiObject with CounterTarget="{counter}" in PlayerGui`)
		end
		return
	end
	local screen, goal = fx :: ScreenGui, target :: GuiObject
	local n = math.clamp(math.floor(count or 1), 1, CFG.MaxIcons)
	if Motion.reduced() then
		SoundController.play("Coin")
		bump(goal)
		return
	end
	local x0, y0 = center(fromGui, screen)
	for i = 1, n do
		task.delay((i - 1) * CFG.Stagger, function()
			local icon = proto:Clone() :: GuiObject
			icon.Visible = true
			icon.Position = UDim2.fromOffset(x0, y0)
			icon.Parent = screen
			local started = os.clock()
			local conn: RBXScriptConnection
			conn = RunService.Heartbeat:Connect(function()
				local alpha = math.clamp((os.clock() - started) / CFG.Seconds, 0, 1)
				local x1, y1 = center(goal, screen) -- the target may move (AutoScale, layout)
				local x, y = MotionMath.arc(x0, y0, x1, y1, CFG.ArcHeight, MotionMath.quadOut(alpha))
				icon.Position = UDim2.fromOffset(x, y)
				if alpha >= 1 then
					conn:Disconnect()
					icon:Destroy()
					SoundController.play("Coin")
					bump(goal)
				end
			end)
		end)
	end
end

function FlyToCounter.Init(_self: any)
	playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local problems: { string } = {}
	local templates = ReplicatedStorage:WaitForChild("UITemplates", UIConfig.AuthoredWaitSeconds)
	local proto = if templates then templates:FindFirstChild("FlyIcon") else nil
	if proto ~= nil and proto:IsA("GuiObject") then
		template = proto :: GuiObject
	else
		table.insert(problems, "ReplicatedStorage.UITemplates.FlyIcon (ImageLabel, AnchorPoint 0.5,0.5, Visible false)")
	end
	local fx = (playerGui :: Instance):WaitForChild("Fx", UIConfig.AuthoredWaitSeconds)
	if fx ~= nil and fx:IsA("ScreenGui") then
		layer = fx :: ScreenGui
	else
		table.insert(problems, "StarterGui.Fx (ScreenGui, DisplayOrder 25, ScreenInsets None, Enabled)")
	end
	if #problems > 0 then
		error(`[FlyToCounter] author in Studio: {table.concat(problems, "; ")}`)
	end
end

function FlyToCounter.Start(_self: any) end

return FlyToCounter
