--!strict
-- SquadController: lobby squads on your screen (Config/Squad, Services/Pets/SquadService).
--   * Your own "Squad up" prompt is hidden (you can't squad with yourself).
--   * An invite shows a card: "Bob wants you in their squad!" with Join and No thanks (goes away after InviteSeconds).
--   * Your squad shows as a chip at the top: each dog's name with a tick once they are in the portal, and a Leave button.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.Squad)
local Net = require(ReplicatedStorage.Shared.Net.Net)

local SquadController = {}

local player = Players.LocalPlayer
local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
local PANEL = Color3.fromRGB(26, 16, 44)
local TEAL = Color3.fromRGB(60, 255, 208)
local GREEN = Color3.fromRGB(91, 203, 91)
local GREY = Color3.fromRGB(90, 80, 120)

local function corner(p: Instance, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = p
end

local function btn(parent: Instance, text: string, color: Color3, pos: UDim2, size: UDim2): TextButton
	local b = Instance.new("TextButton")
	b.Text = text
	b.BackgroundColor3 = color
	b.TextColor3 = Color3.new(1, 1, 1)
	b.FontFace = FONT
	b.TextSize = 22
	b.Position = pos
	b.Size = size
	b:SetAttribute("Vox", "none")
	corner(b, 6)
	b.Parent = parent
	return b
end

local function hideOwnPrompt(character: Model)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	local prompt = root and root:WaitForChild("SquadPrompt", 10)
	if prompt and prompt:IsA("ProximityPrompt") then
		prompt.Enabled = false
		prompt:GetPropertyChangedSignal("Enabled"):Connect(function()
			if prompt.Enabled then
				prompt.Enabled = false
			end
		end)
	end
end

function SquadController:Init() end

function SquadController:Start()
	player.CharacterAdded:Connect(function(c)
		task.spawn(hideOwnPrompt, c)
	end)
	if player.Character then
		task.spawn(hideOwnPrompt, player.Character)
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "Squad"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 12
	gui.Parent = player:WaitForChild("PlayerGui")

	-- the invite card
	local card = Instance.new("Frame")
	card.Name = "Invite"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.4)
	card.Size = UDim2.fromOffset(380, 150)
	card.BackgroundColor3 = PANEL
	card.Visible = false
	card:SetAttribute("Vox", "none")
	corner(card, 8)
	local stroke = Instance.new("UIStroke")
	stroke.Color = TEAL
	stroke.Thickness = 3
	stroke.Parent = card
	card.Parent = gui
	local words = Instance.new("TextLabel")
	words.BackgroundTransparency = 1
	words.Position = UDim2.fromOffset(12, 10)
	words.Size = UDim2.new(1, -24, 0, 66)
	words.FontFace = FONT
	words.TextSize = 24
	words.TextWrapped = true
	words.TextColor3 = Color3.new(1, 1, 1)
	words:SetAttribute("Vox", "none")
	words.Parent = card
	local yes = btn(card, "Join", GREEN, UDim2.new(0, 16, 1, -62), UDim2.new(0.5, -24, 0, 50))
	local no = btn(card, "No thanks", GREY, UDim2.new(0.5, 8, 1, -62), UDim2.new(0.5, -24, 0, 50))
	local fromId: number? = nil
	local shownAt = 0
	local function answer(ok: boolean)
		if fromId then
			Net.Client.fire("RequestSquadAnswer", fromId, ok)
		end
		fromId = nil
		card.Visible = false
	end
	yes.Activated:Connect(function()
		answer(true)
	end)
	no.Activated:Connect(function()
		answer(false)
	end)
	Net.Client.on("SquadInvite", function(userId: number, name: string)
		fromId = userId
		words.Text = `{name} wants you in their squad!`
		card.Visible = true
		local mine = os.clock()
		shownAt = mine
		task.delay(Config.InviteSeconds, function()
			if shownAt == mine and card.Visible then
				answer(false)
			end
		end)
	end)

	-- the squad chip
	local chip = Instance.new("Frame")
	chip.Name = "Chip"
	chip.AnchorPoint = Vector2.new(0.5, 0)
	chip.Position = UDim2.new(0.5, 0, 0, 8)
	chip.Size = UDim2.fromOffset(0, 44)
	chip.AutomaticSize = Enum.AutomaticSize.X
	chip.BackgroundColor3 = PANEL
	chip.BackgroundTransparency = 0.15
	chip.Visible = false
	chip:SetAttribute("Vox", "none")
	corner(chip, 8)
	local cs = Instance.new("UIStroke")
	cs.Color = TEAL
	cs.Thickness = 2
	cs.Parent = chip
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 12)
	pad.PaddingRight = UDim.new(0, 6)
	pad.Parent = chip
	local row = Instance.new("UIListLayout")
	row.FillDirection = Enum.FillDirection.Horizontal
	row.VerticalAlignment = Enum.VerticalAlignment.Center
	row.Padding = UDim.new(0, 10)
	row.SortOrder = Enum.SortOrder.LayoutOrder
	row.Parent = chip
	chip.Parent = gui
	local names = Instance.new("TextLabel")
	names.BackgroundTransparency = 1
	names.Size = UDim2.fromOffset(0, 40)
	names.AutomaticSize = Enum.AutomaticSize.X
	names.FontFace = FONT
	names.TextSize = 20
	names.TextColor3 = Color3.new(1, 1, 1)
	names.LayoutOrder = 1
	names:SetAttribute("Vox", "none")
	names.Parent = chip
	local leaveBtn = btn(chip, "Leave", Color3.fromRGB(200, 80, 80), UDim2.new(), UDim2.fromOffset(80, 34))
	leaveBtn.TextSize = 18
	leaveBtn.LayoutOrder = 2
	leaveBtn.Activated:Connect(function()
		Net.Client.fire("RequestSquadLeave")
	end)
	Net.Client.on("SquadChanged", function(info: any)
		local list = info and info.names or {}
		if #list == 0 then
			chip.Visible = false
			return
		end
		local parts = {}
		for i, n in list do
			table.insert(parts, (if info.ready[i] then "✓ " else "") .. n)
		end
		names.Text = "Squad: " .. table.concat(parts, ", ")
		chip.Visible = true
	end)
	-- the chip is for the lobby: hidden during a night, back after
	player:GetAttributeChangedSignal("InMap"):Connect(function()
		leaveBtn.Visible = player:GetAttribute("InMap") ~= true
	end)
end

return SquadController
