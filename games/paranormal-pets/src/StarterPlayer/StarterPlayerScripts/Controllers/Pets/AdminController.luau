--!strict
-- AdminController: a Studio-only test bar. It does NOTHING in a live server (RunService:IsStudio() is false there).
-- A small panel at the left edge, F2 toggles it. Buttons: every Form (skin) so you can preview each one on your dog without
-- unlocking it, plus None. The server (FormService) allows this only in Studio. Teleport buttons: Carnival (map 2, Moonlight Carnival) and
-- back to the Lobby; the server (LobbyService) moves the dog, only in Studio. Built in code because it is a dev tool, not part of the game UI.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService: any = game:GetService("UserInputService")

local Creatures = require(ReplicatedStorage.Shared.Config.Creatures)
local Net = require(ReplicatedStorage.Shared.Net.Net)

local AdminController = {}

local player = Players.LocalPlayer

-- Makes one button in the panel.
local function button(parent: any, text: string, order: number, color: Color3, onClick: () -> ())
	local b: any = Instance.new("TextButton")
	b.LayoutOrder = order
	b.Size = UDim2.new(1, 0, 0, 30)
	b.BackgroundColor3 = color
	b.TextColor3 = Color3.new(1, 1, 1)
	b.TextScaled = true
	b.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
	b.Text = text
	b.Parent = parent
	b.Activated:Connect(onClick)
end

-- Init: nothing to do. Must not yield.
function AdminController:Init() end

-- Start: builds the bar in Studio only.
function AdminController:Start()
	if not RunService:IsStudio() then
		return
	end
	local gui: any = Instance.new("ScreenGui")
	gui.Name = "AdminBar"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 50
	gui.Parent = player:WaitForChild("PlayerGui")

	local panel: any = Instance.new("ScrollingFrame") -- 50+ pets: it scrolls
	panel.Name = "Panel"
	panel.Position = UDim2.new(0, 8, 0.5, -230)
	panel.Size = UDim2.fromOffset(190, 460)
	panel.CanvasSize = UDim2.new()
	panel.AutomaticCanvasSize = Enum.AutomaticSize.Y
	panel.ScrollBarThickness = 8
	panel.BackgroundColor3 = Color3.fromRGB(20, 20, 28)
	panel.BackgroundTransparency = 0.15
	panel.Parent = gui
	local layout: any = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = panel

	local title: any = Instance.new("TextLabel")
	title.LayoutOrder = 0
	title.Size = UDim2.new(1, 0, 0, 30)
	title.BackgroundTransparency = 1
	title.TextColor3 = Color3.fromRGB(255, 214, 120)
	title.TextScaled = true
	title.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
	title.Text = "ADMIN: skins (F2)"
	title.Parent = panel

	local current = ""
	button(panel, "No skin", 1, Color3.fromRGB(90, 90, 100), function()
		if current ~= "" then
			Net.Client.fire("RequestEquipForm", current) -- asking for the one you wear takes it off
			current = ""
		end
	end)
	for i, creature in Creatures.List do
		local color = Creatures.RarityColors[creature.Rarity]
		button(panel, creature.DisplayName, i + 1, color, function()
			if current ~= "" and current ~= creature.Id then
				Net.Client.fire("RequestEquipForm", current) -- take the old one off first
			end
			if current ~= creature.Id then
				Net.Client.fire("RequestEquipForm", creature.Id)
				current = creature.Id
			end
		end)
	end

	local after = #Creatures.List + 2
	button(panel, "Teleport: Greenhouse", after + 2, Color3.fromRGB(40, 120, 60), function()
		Net.Client.fire("RequestStudioTeleport", "Greenhouse")
	end)
	button(panel, "Teleport: Carnival", after, Color3.fromRGB(150, 40, 60), function()
		Net.Client.fire("RequestStudioTeleport", "Carnival")
	end)
	button(panel, "Teleport: Lobby", after + 1, Color3.fromRGB(60, 70, 130), function()
		Net.Client.fire("RequestStudioTeleport", "Lobby")
	end)

	panel.Visible = false -- F2 opens it: it was covering the HUD
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if not processed and input.KeyCode == Enum.KeyCode.F2 then
			panel.Visible = not panel.Visible
		end
	end)
end

return AdminController
