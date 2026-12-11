--!strict
-- Toasts: Toasts.show(text, kind?). Clones the AUTHORED template ReplicatedStorage/UITemplates/Toast (a Frame with a
-- TextLabel `Label`, a UIScale `Pop`, optional GuiObject `Accent` whose color follows the kind) into the authored
-- PlayerGui.Toasts.Stack (a Frame with a UIListLayout, top-center at (0.5, 0.19): Decision Register D3).
-- At most 3 on screen (tokens motion.toast.max), 2 s each, the rest wait; duplicates are dropped (Shared/UI/ToastQueue).
-- Listens to the Notify remote (server messages) and ServerClosing (soft shutdown notice).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local UIConfig = require(ReplicatedStorage.Shared.Config.UI)
local LiveOps = require(ReplicatedStorage.Shared.Config.LiveOps)
local ToastQueue = require(ReplicatedStorage.Shared.UI.ToastQueue)
local Motion = require(ReplicatedStorage.Shared.UI.Motion)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local SoundController = require(script.Parent.SoundController)

export type Kind = "Info" | "Good" | "Bad" | "Reward"

-- Accent colors by kind (Night is a dark FILL for toasts, Decision Register D10).
local ACCENT: { [string]: Color3 } = {
	Info = Theme.Colors.Night,
	Good = Theme.Colors.Money,
	Bad = Theme.Colors.Berry,
	Reward = Theme.Colors.Sun,
}

local Toasts = {}

local template: GuiObject? = nil
local stack: Instance? = nil
local queue = ToastQueue.new(Theme.Motion.Toast.Max, UIConfig.Toasts.MaxQueued)
local order = 0

local function present(item: ToastQueue.Item)
	local proto, parent = template, stack
	if proto == nil or parent == nil then
		return
	end
	order += 1
	local toast = proto:Clone() :: GuiObject
	toast.LayoutOrder = order
	toast.Visible = true
	local label = toast:FindFirstChild("Label", true)
	if label and label:IsA("TextLabel") then
		(label :: TextLabel).Text = item.text
	end
	local accent = toast:FindFirstChild("Accent", true)
	if accent and accent:IsA("GuiObject") then
		(accent :: GuiObject).BackgroundColor3 = ACCENT[item.kind] or ACCENT.Info
	end
	local pop = toast:FindFirstChild("Pop") :: UIScale?
	if pop then
		pop.Scale = Theme.Motion.PanelOpen.FromScale
	end
	toast.Parent = parent
	if pop then
		Motion.tween(pop, 0.2, Theme.Motion.PanelOpen.Style, Theme.Motion.PanelOpen.Direction, { Scale = 1 })
	end
	SoundController.play("Toast")
	task.delay(Theme.Motion.Toast.Duration, function()
		if pop then
			Motion.tween(pop, Theme.Motion.PanelClose.Time, Theme.Motion.PanelClose.Style, Theme.Motion.PanelClose.Direction, { Scale = 0 })
			task.wait(Theme.Motion.PanelClose.Time)
		end
		toast:Destroy()
		local nextItem = ToastQueue.finish(queue, item)
		if nextItem then
			present(nextItem)
		end
	end)
end

function Toasts.show(text: string, kind: Kind?)
	if Players.LocalPlayer:GetAttribute("BigMoment") == true then
		-- a full-screen moment (a game's "first catch") is playing: hold the toast until it ends, so lines never stack
		task.delay(0.5, Toasts.show, text, kind)
		return
	end
	local item: ToastQueue.Item = { text = text, kind = kind or "Info" }
	if ToastQueue.push(queue, item) == "show" then
		present(item)
	end
end

function Toasts.Init(_self: any)
	local problems: { string } = {}
	local templates = ReplicatedStorage:WaitForChild("UITemplates", UIConfig.AuthoredWaitSeconds)
	local proto = if templates then templates:FindFirstChild("Toast") else nil
	if proto ~= nil and proto:IsA("GuiObject") then
		template = proto :: GuiObject
		if proto:FindFirstChild("Label", true) == nil then
			table.insert(problems, "ReplicatedStorage.UITemplates.Toast needs a TextLabel named Label")
		end
	else
		table.insert(problems, "ReplicatedStorage.UITemplates.Toast (Frame with Label + UIScale Pop)")
	end
	local gui = Players.LocalPlayer:WaitForChild("PlayerGui"):WaitForChild("Toasts", UIConfig.AuthoredWaitSeconds)
	local holder = if gui then gui:FindFirstChild("Stack") else nil
	if holder ~= nil then
		stack = holder
	else
		table.insert(problems, "StarterGui.Toasts.Stack (ScreenGui Toasts, DisplayOrder 30, Frame Stack + UIListLayout)")
	end
	if #problems > 0 then
		error(`[Toasts] author in Studio: {table.concat(problems, "; ")}`)
	end
end

function Toasts.Start(_self: any)
	Net.Client.on("Notify", function(text: string, kind: string?)
		local k: Kind = if kind == "Good" or kind == "Bad" or kind == "Reward" then kind else "Info"
		Toasts.show(text, k)
	end)
	Net.Client.on("ServerClosing", function()
		Toasts.show(LiveOps.Shutdown.Notice, "Info")
	end)
end

return Toasts
