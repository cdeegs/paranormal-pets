--!strict
-- SkinController: puts the voxel UI kit (Config/UISkin, Shared/UI/VoxelUI) on every screen, sign and prompt.
--   * Every ScreenGui in PlayerGui and every BillboardGui / SurfaceGui in the world is skinned by VoxelUI.auto
--     (panels, cards, buttons, bars, big labels), including screens other code builds later.
--   * ProximityPrompts (the boat's "Drive", the Doghouse, ...) are drawn as a voxel plate: key cap, action, hold bar.
-- Nothing happens until the kit images are uploaded (Config/UISkin.Ids.panel ~= 0), so the old look stays until then.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local ProximityPromptService: any = (game :: any):GetService("ProximityPromptService")
local UserInputService: any = game:GetService("UserInputService")
local E: any = Enum -- ProximityPrompt enums are not in the check stubs
local TweenService = game:GetService("TweenService")

local VoxelUI = require(ReplicatedStorage.Shared.UI.VoxelUI)
local UISkin = require(ReplicatedStorage.Shared.Config.UISkin)

local SkinController = {}

local player = Players.LocalPlayer

local function keyText(prompt: any, inputType: any): string
	if inputType == E.ProximityPromptInputType.Touch then
		return if prompt.HoldDuration > 0 then "Hold" else "Tap" -- a cage lock is a long hold, not a tap
	elseif inputType == E.ProximityPromptInputType.Gamepad then
		local k = prompt.GamepadKeyCode.Name
		return (string.gsub(k, "Button", ""))
	end
	return UserInputService:GetStringForKeyCode(prompt.KeyboardKeyCode)
end

-- The voxel prompt plate for one shown prompt. Returns a cleanup function.
local function showPrompt(prompt: any, inputType: any, gui: any): () -> ()
	local bb: any = Instance.new("BillboardGui")
	bb.Name = "VoxPrompt"
	bb.AlwaysOnTop = true
	bb.Size = UDim2.fromOffset(250, 78)
	bb.SizeOffset = Vector2.new(0, 0.6)
	bb.Active = true
	bb.Adornee = prompt.Parent
	bb.ResetOnSpawn = false
	bb:SetAttribute("Vox", "none")
	bb.Parent = gui

	local plate: any = Instance.new("TextButton")
	plate.Name = "Plate"
	plate.Text = ""
	plate.Size = UDim2.fromScale(1, 1)
	plate.BackgroundColor3 = UISkin.Panel
	plate.AutoButtonColor = false
	plate:SetAttribute("Vox", "none")
	plate.Parent = bb
	VoxelUI.chip(plate)

	local key: any = Instance.new("TextButton")
	key.Name = "Key"
	key.Text = keyText(prompt, inputType)
	key.TextSize = 26
	key.TextColor3 = Color3.new(1, 1, 1)
	key.Size = UDim2.fromOffset(60, 56)
	key.Position = UDim2.fromOffset(9, 9)
	key.BackgroundColor3 = UISkin.ButtonColors.teal
	key.Active = false
	key.Parent = plate
	VoxelUI.button(key, "teal")

	local action: any = Instance.new("TextLabel")
	action.Name = "Action"
	action.BackgroundTransparency = 1
	action.Position = UDim2.fromOffset(78, 10)
	action.Size = UDim2.new(1, -88, 0, 28)
	action.FontFace = VoxelUI.PixelFont
	action.TextScaled = true
	action.TextXAlignment = Enum.TextXAlignment.Left
	action.TextColor3 = UISkin.TitleText
	action.Text = prompt.ActionText
	action:SetAttribute("Vox", "none")
	local ac: any = Instance.new("UITextSizeConstraint")
	ac.MaxTextSize = 18
	ac.Parent = action
	local st: any = Instance.new("UIStroke")
	st.Color = UISkin.Ink
	st.Thickness = 2
	st.Parent = action
	action.Parent = plate

	local object: any = Instance.new("TextLabel")
	object.Name = "Object"
	object.BackgroundTransparency = 1
	object.Position = UDim2.fromOffset(78, 40)
	object.Size = UDim2.new(1, -88, 0, 18)
	object.FontFace = VoxelUI.BodyFont
	object.TextSize = 16
	object.TextXAlignment = Enum.TextXAlignment.Left
	object.TextColor3 = UISkin.Muted
	object.Text = prompt.ObjectText
	object:SetAttribute("Vox", "none")
	object.Parent = plate

	-- hold bar (only for prompts you hold)
	local track: any = nil
	local fill: any = nil
	if prompt.HoldDuration > 0 then
		track = Instance.new("Frame")
		track.Name = "Hold"
		track.Position = UDim2.new(0, 78, 1, -22)
		track.Size = UDim2.new(1, -90, 0, 14)
		track.BackgroundColor3 = Color3.fromRGB(10, 6, 20)
		track.Parent = plate
		fill = Instance.new("Frame")
		fill.Name = "Fill"
		fill.Size = UDim2.fromScale(0, 1)
		fill.BackgroundColor3 = UISkin.ButtonColors.teal
		fill.BorderSizePixel = 0
		fill.Parent = track
		VoxelUI.bar(track)
	end

	local conns: { any } = {}
	local tween: any = nil
	if fill and prompt:GetAttribute("Progress") ~= nil then
		-- a lock you work on over time (spook cages): the bar shows the saved progress, not this one hold
		fill.Size = UDim2.fromScale(math.clamp(prompt:GetAttribute("Progress") or 0, 0, 1), 1)
		conns[#conns + 1] = prompt:GetAttributeChangedSignal("Progress"):Connect(function()
			fill.Size = UDim2.fromScale(math.clamp(prompt:GetAttribute("Progress") or 0, 0, 1), 1)
		end)
	elseif fill then
		conns[#conns + 1] = prompt.PromptButtonHoldBegan:Connect(function()
			if tween then
				tween:Cancel()
			end
			fill.Size = UDim2.fromScale(0, 1)
			tween = TweenService:Create(fill, TweenInfo.new(prompt.HoldDuration, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(1, 1) })
			tween:Play()
		end)
		conns[#conns + 1] = prompt.PromptButtonHoldEnded:Connect(function()
			if tween then
				tween:Cancel()
			end
			fill.Size = UDim2.fromScale(0, 1)
		end)
	end
	conns[#conns + 1] = prompt:GetPropertyChangedSignal("ActionText"):Connect(function()
		action.Text = prompt.ActionText
	end)
	conns[#conns + 1] = prompt:GetPropertyChangedSignal("ObjectText"):Connect(function()
		object.Text = prompt.ObjectText
	end)
	-- touch / click: the plate is the button
	conns[#conns + 1] = plate.InputBegan:Connect(function(input: any)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			prompt:InputHoldBegin()
		end
	end)
	conns[#conns + 1] = plate.InputEnded:Connect(function(input: any)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			prompt:InputHoldEnd()
		end
	end)
	-- Phones: a hold prompt (a cage lock) also gets a big fixed button above Grab, so your thumb doesn't chase a swaying plate.
	local big: any = nil
	if inputType == E.ProximityPromptInputType.Touch and prompt.HoldDuration > 0 then
		local dogHud: any = gui:FindFirstChild("DogHUD")
		big = Instance.new("TextButton")
		big.Name = "HoldPrompt"
		big.AnchorPoint = Vector2.new(1, 1)
		big.Position = UDim2.new(0.835, 0, 0.65, 0) -- where the Send button goes (you can't send while your mouth is empty)
		big.Size = UDim2.fromOffset(150, 80) -- screen pixels (no AutoScale): about a thumb and a half on a phone
		big.BackgroundColor3 = UISkin.ButtonColors.teal
		big.AutoButtonColor = true
		big.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
		big.Text = "Hold"
		big.TextSize = 30
		big.TextColor3 = Color3.new(1, 1, 1)
		big.TextStrokeTransparency = 0.2
		big.Parent = if dogHud then dogHud else gui
		VoxelUI.button(big, "teal")
		conns[#conns + 1] = big.InputBegan:Connect(function(input: any)
			if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
				prompt:InputHoldBegin()
			end
		end)
		conns[#conns + 1] = big.InputEnded:Connect(function(input: any)
			if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
				prompt:InputHoldEnd()
			end
		end)
	end
	return function()
		for _, c in conns do
			c:Disconnect()
		end
		bb:Destroy()
		if big then
			prompt:InputHoldEnd()
			big:Destroy()
		end
	end
end

local function customize(prompt: any)
	if prompt:IsA("ProximityPrompt") and prompt:GetAttribute("Vox") ~= "none" then
		prompt.Style = E.ProximityPromptStyle.Custom
	end
end

-- Init: nothing to set up. Must not yield.
function SkinController:Init() end

-- Start: skins the screens, the world's signs and the prompts. May yield.
function SkinController:Start()
	if not VoxelUI.ready() then
		return -- images not uploaded yet: keep the old look
	end
	local playerGui = player:WaitForChild("PlayerGui")
	-- the Studio-only admin bar keeps its plain look
	local function plain(g: any)
		if g.Name == "AdminBar" then
			g:SetAttribute("Vox", "none")
			for _, d in g:GetDescendants() do
				if d:IsA("GuiObject") then
					d:SetAttribute("Vox", "none")
				end
			end
		end
	end
	for _, g in playerGui:GetChildren() do
		plain(g)
	end
	playerGui.ChildAdded:Connect(plain)
	-- Toasts: the template's small Accent strip is a colour bar, not a card (it showed as a blank icon square), and the stack
	-- sits at the right side so it never covers the Lamplighter alert or the guide line in the middle of the screen.
	local templates = ReplicatedStorage:FindFirstChild("UITemplates")
	local toast = if templates then templates:FindFirstChild("Toast") else nil
	local accent = if toast then toast:FindFirstChild("Accent", true) else nil
	if accent then
		accent:SetAttribute("Vox", "none")
	end
	task.spawn(function()
		local toasts: any = playerGui:WaitForChild("Toasts", 20)
		local stack: any = if toasts then toasts:FindFirstChild("Stack") else nil
		if stack and stack:IsA("GuiObject") then
			stack.AnchorPoint = Vector2.new(1, 0)
			stack.Position = UDim2.new(1, -16, 0.3, 0)
		end
	end)
	VoxelUI.auto(playerGui)
	VoxelUI.auto(Workspace)

	for _, d: any in Workspace:GetDescendants() do
		customize(d)
	end
	Workspace.DescendantAdded:Connect(function(d: any)
		if d:IsA("ProximityPrompt") then
			customize(d)
		end
	end)
	ProximityPromptService.PromptShown:Connect(function(prompt: any, inputType: any)
		if prompt.Style ~= E.ProximityPromptStyle.Custom then
			return
		end
		local cleanup = showPrompt(prompt, inputType, playerGui)
		local hidden: any = nil
		hidden = prompt.PromptHidden:Connect(function()
			hidden:Disconnect()
			cleanup()
		end)
	end)
end

return SkinController
