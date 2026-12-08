--!strict
-- Screens: the panel stack, wired entirely by the authored name contract (Game Bible 27, 29, 35):
--   * any GuiButton with attribute Opens="<ScreenGui>" toggles that screen; any button named `Close` closes its own
--   * a panel ScreenGui has a `Panel` frame with a UIScale `Pop`: open = Enabled + Pop 0.6 -> 1 in 0.25 s Back Out,
--     close = Pop -> 0.9 in 0.15 s Quad In, then Enabled = false (never destroyed and rebuilt)
--   * ONE panel at a time: opening another closes the current one
--   * backdrop: Lighting.PanelBlur (BlurEffect) -> 14 and Lighting.PanelDim (ColorCorrectionEffect) dimmed while a
--     panel is open (ScreenGui attribute NoBlur = true skips it)
--   * gamepad: open selects the ScreenGui's DefaultButton attribute target (else a button named DefaultButton, else
--     Close); B closes the open panel
-- Missing authored pieces (PanelBlur, PanelDim, a screen an Opens names, a Panel/Pop) are boot errors listing all.
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local UIConfig = require(ReplicatedStorage.Shared.Config.UI)
local AnalyticsConfig = require(ReplicatedStorage.Shared.Config.Analytics)
local Motion = require(ReplicatedStorage.Shared.UI.Motion)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local SoundController = require(script.Parent.SoundController)

local M = Theme.Motion
local BACK_ACTION = "KitClosePanel"

local Screens = {}

local playerGui: Instance? = nil
local blur: BlurEffect? = nil
local dim: ColorCorrectionEffect? = nil
local current: ScreenGui? = nil
local openedSignal = Signal.new() -- (name)
local closedSignal = Signal.new() -- (name)
local reportedShop = false

local function screenOf(name: string): ScreenGui?
	local gui = if playerGui then (playerGui :: Instance):FindFirstChild(name) else nil
	if gui ~= nil and gui:IsA("ScreenGui") then
		return gui :: ScreenGui
	end
	return nil
end

local function popOf(gui: ScreenGui): UIScale?
	local panel = gui:FindFirstChild("Panel", true)
	local pop = if panel then panel:FindFirstChild("Pop") else nil
	if pop ~= nil and pop:IsA("UIScale") then
		return pop :: UIScale
	end
	return nil
end

local function setBackdrop(on: boolean)
	local b, d = blur, dim
	if b then
		Motion.tween(b, 0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, { Size = if on then M.Backdrop.Blur else 0 })
	end
	if d then
		Motion.tween(d, 0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, {
			Brightness = if on then M.Backdrop.Brightness else 0,
			Saturation = if on then M.Backdrop.Saturation else 0,
		})
	end
end

local function selectDefault(gui: ScreenGui)
	if UserInputService.PreferredInput ~= Enum.PreferredInput.Gamepad then
		return
	end
	local wanted: unknown = gui:GetAttribute("DefaultButton")
	local target = if type(wanted) == "string" then gui:FindFirstChild(wanted, true) else nil
	target = target or gui:FindFirstChild("DefaultButton", true) or gui:FindFirstChild("Close", true)
	if target ~= nil and target:IsA("GuiObject") then
		GuiService.SelectedObject = target :: GuiObject
	end
end

local function onBack(_action: string, state: Enum.UserInputState, _input: InputObject): Enum.ContextActionResult?
	if state ~= Enum.UserInputState.Begin or current == nil then
		return Enum.ContextActionResult.Pass
	end
	Screens.close((current :: ScreenGui).Name)
	return Enum.ContextActionResult.Sink
end

function Screens.isOpen(name: string): boolean
	return current ~= nil and (current :: ScreenGui).Name == name
end

-- The open panel's name, or nil.
function Screens.current(): string?
	return if current then (current :: ScreenGui).Name else nil
end

function Screens.close(name: string)
	local gui = current
	if gui == nil or gui.Name ~= name then
		return
	end
	current = nil
	local pop = popOf(gui)
	local function finish()
		if current ~= gui then
			gui.Enabled = false
		end
	end
	if pop then
		Motion.tween(pop, M.PanelClose.Time, M.PanelClose.Style, M.PanelClose.Direction, { Scale = M.PanelClose.ToScale }).Completed:Once(finish)
	else
		finish()
	end
	setBackdrop(false)
	ContextActionService:UnbindAction(BACK_ACTION)
	GuiService.SelectedObject = nil
	SoundController.play("Close")
	closedSignal:Fire(name)
end

function Screens.open(name: string)
	local gui = screenOf(name)
	if gui == nil then
		warn(`[Screens] PlayerGui.{name} doesn't exist: author a ScreenGui named {name} in StarterGui`)
		return
	end
	if current == gui then
		return
	end
	if current ~= nil then
		Screens.close((current :: ScreenGui).Name) -- one panel at a time
	end
	current = gui
	local pop = popOf(gui)
	gui.Enabled = true
	if pop then
		pop.Scale = M.PanelOpen.FromScale
		Motion.tween(pop, M.PanelOpen.Time, M.PanelOpen.Style, M.PanelOpen.Direction, { Scale = 1 })
	end
	local noBlur: unknown = gui:GetAttribute("NoBlur")
	setBackdrop(noBlur ~= true)
	ContextActionService:BindActionAtPriority(BACK_ACTION, onBack, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.ButtonB)
	selectDefault(gui)
	SoundController.play("Open")
	openedSignal:Fire(name)
	if name == "Shop" and not reportedShop then
		reportedShop = true
		local step = table.find(AnalyticsConfig.Funnel, "Opened Shop")
		if step and AnalyticsConfig.ClientSteps[step] then
			Net.Client.fire("ReportStep", step)
		end
	end
end

function Screens.toggle(name: string)
	if Screens.isOpen(name) then
		Screens.close(name)
	else
		Screens.open(name)
	end
end

function Screens.OnOpened(fn: (name: string) -> ()): Signal.Connection
	return openedSignal:Connect(fn)
end

function Screens.OnClosed(fn: (name: string) -> ()): Signal.Connection
	return closedSignal:Connect(fn)
end

local wired: { [GuiButton]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local function wire(inst: Instance)
	if not inst:IsA("GuiButton") then
		return
	end
	local button = inst :: GuiButton
	if wired[button] then
		return
	end
	local opens: unknown = button:GetAttribute("Opens")
	if type(opens) == "string" then
		wired[button] = true
		button.Activated:Connect(function()
			if button.Active then
				Screens.toggle(opens)
			end
		end)
	elseif button.Name == "Close" then
		local gui = button:FindFirstAncestorWhichIsA("ScreenGui")
		if gui then
			wired[button] = true
			button.Activated:Connect(function()
				Screens.close(gui.Name)
			end)
		end
	end
end

function Screens.Init(_self: any)
	playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local b = Lighting:FindFirstChild("PanelBlur")
	local d = Lighting:FindFirstChild("PanelDim")
	local problems: { string } = {}
	if b ~= nil and b:IsA("BlurEffect") then
		blur = b :: BlurEffect
	else
		table.insert(problems, "Lighting.PanelBlur (BlurEffect, Size 0)")
	end
	if d ~= nil and d:IsA("ColorCorrectionEffect") then
		dim = d :: ColorCorrectionEffect
	else
		table.insert(problems, "Lighting.PanelDim (ColorCorrectionEffect, Brightness 0, Saturation 0)")
	end
	if #problems > 0 then
		error(`[Screens] author in Studio: {table.concat(problems, "; ")}`)
	end
end

function Screens.Start(_self: any)
	local gui = playerGui :: Instance
	local problems: { string } = {}
	local checked: { [string]: boolean } = {}
	for _, inst in gui:GetDescendants() do
		wire(inst)
		local opens: unknown = inst:GetAttribute("Opens")
		if type(opens) == "string" and not checked[opens] then
			checked[opens] = true
			local screen = screenOf(opens)
			if screen == nil then
				table.insert(problems, `{inst:GetFullName()} opens "{opens}" but StarterGui has no ScreenGui named {opens}`)
			elseif table.find(UIConfig.NotPanels, opens) == nil and popOf(screen) == nil then
				table.insert(problems, `{opens} needs a Frame named Panel with a UIScale named Pop`)
			end
		end
	end
	gui.DescendantAdded:Connect(wire)
	if #problems > 0 then
		error(`[Screens] authored UI doesn't match the name contract: {table.concat(problems, "; ")}`)
	end
end

return Screens
