--!strict
-- MarkerController: the few in-world markers, kept quiet like a hand-made Roblox game (Charlie: "declaudify").
--   * Bank coin: a bobbing voxel coin over the bank spot (boat or train), shown only while your mouth is full.
--   * Name tag: the item you would grab shows its name (coloured by rarity). Other loot shows nothing.
--   * Carry chip: a small chip at the bottom of the screen with the portrait, name and value of what you carry.
--   * Jackpot: the night's gold jackpot creature says "Jackpot" in gold; its chip shows the bigger value (Config/Fun.Jackpot).
--   * Lamplighter: a "?" over him while he checks a noise, a big red "!" for a moment when he spots someone (fair warning).
--   * Hidden: a small chip while your dog is inside a hiding barrel (a HideZone part in Workspace.Map).
-- It also switches off the old always-on labels ("Bank Here", "Bank on the Train", "Name (Weight)" over loot) in case a place
-- still has them. Client only reads.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CarryConfig = require(ReplicatedStorage.Shared.Config.Carry)
local Creatures = require(ReplicatedStorage.Shared.Config.Creatures)
local Relics = require(ReplicatedStorage.Shared.Config.Relics)
local MapPlaces = require(ReplicatedStorage.Shared.Pets.MapPlaces)
local Fun = require(ReplicatedStorage.Shared.Config.Fun)
local Expedition = require(ReplicatedStorage.Shared.Config.Expedition)
local VoxelUI = require(ReplicatedStorage.Shared.UI.VoxelUI)

local MarkerController = {}

local player = Players.LocalPlayer
local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
local RARITY_COLORS: { [string]: Color3 } = {
	Common = Color3.fromRGB(235, 235, 245),
	Rare = Color3.fromRGB(90, 190, 255),
	Epic = Color3.fromRGB(200, 120, 255),
	Legendary = Color3.fromRGB(255, 180, 60),
	Secret = Color3.fromRGB(255, 90, 140),
}
local RELIC_COLOR = Color3.fromRGB(255, 214, 90)
local TAG_RANGE = 12 -- studs: the name tag shows on the nearest loose item this close

local bankAnchor: any = nil
local bankGui: any = nil
local tagGui: any = nil
local tagLabel: any = nil
local chip: any = nil
local chipName: any = nil
local chipValue: any = nil
local chipPortrait: any = nil
local chipFor: string? = nil
local bankZone: BasePart? = nil
local lampGui: any = nil
local lampLabel: any = nil
local lastLampState = ""
local alertUntil = 0
local hiddenChip: any = nil
local hideZones: { BasePart } = {}
local GOLD = Color3.fromRGB(255, 214, 90)

local function baseInfo(id: string): (string, number, Color3)
	if id == Expedition.Rescue.ItemId then
		return "Friend's spirit", 0, Expedition.Rescue.Color -- carry it to the boat to bring your friend back
	end
	local c = Creatures.ById[id]
	if c then
		return c.DisplayName, c.BankValue, RARITY_COLORS[c.Rarity] or RARITY_COLORS.Common
	end
	local r = Relics.ById[id]
	if r then
		return r.DisplayName, r.Value, RELIC_COLOR
	end
	return id, 0, RELIC_COLOR
end

local function info(id: string, jackpot: boolean?): (string, number, Color3)
	local name, value, color = baseInfo(id)
	if jackpot then
		return `Jackpot {name}`, value * Fun.Jackpot.Multiplier, GOLD
	end
	return name, value, color
end

-- Old builder labels: always-on text over loot and the bank spots. Switch them off.
local function quiet(inst: Instance)
	if inst:IsA("BillboardGui") and inst.Name == "Label" then
		local parent = inst.Parent
		if parent and (parent.Name == "BankZone" or parent:FindFirstChild("GrabPoint") or (parent.Parent and CollectionService:HasTag(parent.Parent, CarryConfig.Tag))) then
			local gui: any = inst
			gui.Enabled = false
		end
	end
end

local function makeBillboard(name: string, size: UDim2, offset: Vector3): any
	local gui: any = Instance.new("BillboardGui")
	gui.Name = name
	gui.ResetOnSpawn = false -- it lives in PlayerGui: without this every respawn (each night's LoadCharacter) deleted it
	gui.Size = size
	gui.StudsOffset = offset
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.Enabled = false
	gui:SetAttribute("Vox", "none")
	return gui
end

local function build()
	-- bank coin
	local part: any = Instance.new("Part")
	part.Name = "BankCoinAnchor"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.one
	part.Parent = Workspace.CurrentCamera
	bankAnchor = part
	bankGui = makeBillboard("BankCoin", UDim2.fromOffset(56, 56), Vector3.zero)
	bankGui.MaxDistance = 400
	bankGui.Parent = part
	if VoxelUI.icon("coin", bankGui, 56) == nil then
		local t: any = Instance.new("TextLabel") -- no image sheet yet: a plain gold dot
		t.BackgroundColor3 = RELIC_COLOR
		t.Size = UDim2.fromOffset(28, 28)
		t.Position = UDim2.fromOffset(14, 14)
		t.Text = ""
		local c: any = Instance.new("UICorner")
		c.CornerRadius = UDim.new(1, 0)
		c.Parent = t
		t.Parent = bankGui
	end

	-- name tag over the item you'd grab
	tagGui = makeBillboard("LootTag", UDim2.fromOffset(160, 26), Vector3.new(0, 2.4, 0))
	tagGui.MaxDistance = 40
	local l: any = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(1, 1)
	l.FontFace = FONT
	l.TextSize = 18
	l.TextStrokeTransparency = 0.1
	l.TextStrokeColor3 = Color3.fromRGB(13, 8, 24)
	l:SetAttribute("Vox", "none")
	l.Parent = tagGui
	tagLabel = l
	tagGui.Parent = player:WaitForChild("PlayerGui") -- billboards in PlayerGui always draw (and are never skinned as signs)

	-- "?" / "!" over the Lamplighter
	lampGui = makeBillboard("LampAlert", UDim2.fromOffset(80, 80), Vector3.new(0, 8, 0))
	lampGui.MaxDistance = 160
	local ll: any = Instance.new("TextLabel")
	ll.BackgroundTransparency = 1
	ll.Size = UDim2.fromScale(1, 1)
	ll.FontFace = Font.new("rbxasset://fonts/families/PressStart2P.json")
	ll.TextSize = 40
	ll.TextStrokeTransparency = 0
	ll.TextStrokeColor3 = Color3.fromRGB(13, 8, 24)
	ll:SetAttribute("Vox", "none")
	ll.Parent = lampGui
	lampLabel = ll
	lampGui.Parent = player:WaitForChild("PlayerGui")

	-- carry chip
	local gui: any = Instance.new("ScreenGui")
	gui.Name = "CarryChip"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local f: any = Instance.new("Frame")
	f.Name = "Chip"
	f.AnchorPoint = Vector2.new(0.5, 1)
	f.Position = UDim2.new(0.5, 0, 1, -14)
	f.Size = UDim2.fromOffset(220, 52)
	f.BackgroundColor3 = Color3.fromRGB(34, 22, 57)
	f.BackgroundTransparency = 0.15
	f.Visible = false
	f:SetAttribute("Vox", "chip")
	local corner: any = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = f
	local name: any = Instance.new("TextLabel")
	name.Name = "ItemName"
	name.BackgroundTransparency = 1
	name.Position = UDim2.fromOffset(56, 4)
	name.Size = UDim2.new(1, -64, 0, 24)
	name.FontFace = FONT
	name.TextSize = 18
	name.TextXAlignment = Enum.TextXAlignment.Left
	name.TextColor3 = Color3.new(1, 1, 1)
	name.ZIndex = 4
	name:SetAttribute("Vox", "none")
	name.Parent = f
	local value: any = Instance.new("TextLabel")
	value.Name = "Value"
	value.BackgroundTransparency = 1
	value.Position = UDim2.fromOffset(56, 26)
	value.Size = UDim2.new(1, -64, 0, 20)
	value.FontFace = FONT
	value.TextSize = 16
	value.TextXAlignment = Enum.TextXAlignment.Left
	value.TextColor3 = RELIC_COLOR
	value.ZIndex = 4
	value:SetAttribute("Vox", "none")
	value.Parent = f
	f.Parent = gui
	local hid: any = Instance.new("TextLabel")
	hid.Name = "Hidden"
	hid.AnchorPoint = Vector2.new(0.5, 1)
	hid.Position = UDim2.new(0.5, 0, 1, -74)
	hid.Size = UDim2.fromOffset(120, 34)
	hid.BackgroundColor3 = Color3.fromRGB(34, 22, 57)
	hid.BackgroundTransparency = 0.15
	hid.FontFace = FONT
	hid.TextSize = 18
	hid.TextColor3 = Color3.fromRGB(60, 255, 208)
	hid.Text = "Hidden"
	hid.Visible = false
	hid:SetAttribute("Vox", "chip")
	hid.Parent = gui
	hiddenChip = hid
	gui.Parent = player:WaitForChild("PlayerGui")
	chip, chipName, chipValue = f, name, value
end

local function rootPos(): Vector3?
	local character = player.Character
	local root = if character then character.PrimaryPart else nil
	return if root then root.Position else nil
end

-- The nearest loose item within TAG_RANGE.
local function nearestLoose(from: Vector3): any
	local best: any = nil
	local bestD = TAG_RANGE
	for _, inst in CollectionService:GetTagged(CarryConfig.Tag) do
		local item: any = inst
		if item:IsA("Model") and item:IsDescendantOf(Workspace) and item:GetAttribute(CarryConfig.CarriedByAttribute) == nil and item:GetAttribute("Caged") ~= true then
			local pivot: CFrame = item:GetPivot()
			local d = (pivot.Position - from).Magnitude
			if d < bestD then
				best, bestD = item, d
			end
		end
	end
	return best
end

local function step()
	local carrying = player:GetAttribute(CarryConfig.MouthAttribute)
	local running = Workspace:GetAttribute("RunState") == "Running" and player:GetAttribute("InMap") == true
	-- bank coin
	bankZone = if running and type(carrying) == "string" then MapPlaces.bankZone() else nil
	bankGui.Enabled = bankZone ~= nil
	-- name tag
	local from = rootPos()
	local target = if running and carrying == nil and from then nearestLoose(from) else nil
	if target then
		local name, _, color = info(tostring(target:GetAttribute(CarryConfig.ItemIdAttribute)), target:GetAttribute(Fun.Jackpot.Attribute) == true)
		tagLabel.Text = name
		tagLabel.TextColor3 = color
		tagGui.Adornee = target.PrimaryPart or target
	end
	tagGui.Enabled = target ~= nil
	-- carry chip
	local id = if running and type(carrying) == "string" then carrying else nil
	local jackpot = false
	if id then
		for _, inst in CollectionService:GetTagged(CarryConfig.Tag) do
			if inst:GetAttribute(CarryConfig.CarriedByAttribute) == player.UserId then
				jackpot = inst:GetAttribute(Fun.Jackpot.Attribute) == true
				break
			end
		end
	end
	local key = if id then `{id}|{jackpot}` else nil
	if key ~= chipFor then
		chipFor = key
		if chipPortrait then
			chipPortrait:Destroy()
			chipPortrait = nil
		end
		if id then
			local name, value, color = info(id, jackpot)
			chipName.Text = name
			chipName.TextColor3 = color
			-- a pet is a friend to bring home, not a price tag (v135 review change 2); relics keep their coins
			chipValue.Text = if Creatures.ById[id] then "Bring me home!" else `{value} coins`
			chipPortrait = VoxelUI.portrait(id, chip, 44, UDim2.fromOffset(6, 4))
			if chipPortrait then
				chipPortrait.ZIndex = 4
			end
		end
	end
	chip.Visible = id ~= nil
	-- Lamplighter "?" / "!"
	local lampState = Workspace:GetAttribute("LamplighterState") or ""
	if lampState ~= lastLampState then
		if lampState == "Chase" then
			alertUntil = os.clock() + Fun.Danger.AlertSeconds
		end
		lastLampState = lampState
	end
	local live = Workspace:FindFirstChild("Live")
	local lamp: any = if live then live:FindFirstChild("Lamplighter") else nil
	local mark = if not running or lamp == nil then ""
		elseif os.clock() < alertUntil or lampState == "Chase" then "!" -- red "!" for the whole chase (big pop at the start)
		elseif lampState == "Investigate" or lampState == "Search" then "?"
		else ""
	lampLabel.Text = mark
	lampLabel.TextColor3 = if mark == "!" then Color3.fromRGB(255, 70, 70) else Color3.fromRGB(255, 226, 120)
	lampLabel.TextSize = if os.clock() < alertUntil then 56 else 40
	lampGui.Adornee = if lamp then (lamp.PrimaryPart or lamp) else nil
	lampGui.Enabled = mark ~= "" and lamp ~= nil
	-- Hidden chip
	local hidden = false
	if running and from then
		for _, zone in hideZones do
			local p = zone.CFrame:PointToObjectSpace(from)
			local half = zone.Size / 2
			if math.abs(p.X) <= half.X and math.abs(p.Y) <= half.Y and math.abs(p.Z) <= half.Z then
				hidden = true
				break
			end
		end
	end
	hiddenChip.Visible = hidden
end

-- Init: nothing to set up. Must not yield.
function MarkerController:Init() end

-- Start: quiets old labels, builds the markers and updates them ten times a second. May yield.
function MarkerController:Start()
	for _, d in Workspace:GetDescendants() do
		quiet(d)
	end
	Workspace.DescendantAdded:Connect(function(d: Instance)
		if d:IsA("BillboardGui") then
			task.defer(quiet, d)
		end
	end)
	build()
	local map = Workspace:FindFirstChild("Map")
	if map then
		for _, d in map:GetDescendants() do
			if d:IsA("BasePart") and d.Name == "HideZone" then
				table.insert(hideZones, d :: BasePart)
			end
		end
	end
	local acc = 0
	RunService.RenderStepped:Connect(function(dt: number)
		local zone = bankZone
		if zone then
			bankAnchor.Position = zone.Position + Vector3.new(0, 7 + math.sin(os.clock() * 3) * 0.5, 0)
		end
		acc += dt
		if acc >= 0.1 then
			acc = 0
			step()
		end
	end)
end

return MarkerController
