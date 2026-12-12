--!strict
-- HollowController: Pawprint Hollow (Config/Hollow, v135 review add 3). Every lobby plot lists the pets who live there (attribute
-- HollowPets, set by ShowcaseService). For the plots near your camera this puts a small copy of each pet on the plot and lets it
-- wander: trot to a random spot (clear of the fence and the relic pedestals) with a little hop, stop a moment, pick another.
-- All local and anchored: nothing to replicate, nothing to grab.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Hollow = require(ReplicatedStorage.Shared.Config.Hollow)
local CarryConfig = require(ReplicatedStorage.Shared.Config.Carry)
local PetGrow = require(ReplicatedStorage.Shared.Config.PetGrow)

local HollowController = {}

type Pet = {
	model: any,
	id: string,
	pos: Vector3, -- feet on the ground
	goal: Vector3,
	waitUntil: number,
	yaw: number,
	lift: number, -- pivot height above the feet
	phase: number,
	joyUntil: number, -- hopping with a heart until this time (the daily cuddle)
}

type Home = {
	plot: any,
	list: string,
	folder: any,
	pets: { Pet },
}

local homes: { [any]: Home } = {}
local watched: { [any]: boolean } = {} -- plots whose CuddledAt attribute is being listened to

local function plots(): { any }
	local map = Workspace:FindFirstChild("Map")
	local lobby = if map then map:FindFirstChild("Lobby") else nil
	local folder = if lobby then lobby:FindFirstChild("Plots") else nil
	return if folder then folder:GetChildren() else {}
end

-- A random spot on the plot's ground, clear of the fence and the pedestals.
local function randomSpot(plot: any): Vector3?
	local ground = plot:FindFirstChild("Ground")
	if ground == nil or not ground:IsA("BasePart") then
		return nil
	end
	local half = ground.Size / 2 - Vector3.new(Hollow.EdgeMargin, 0, Hollow.EdgeMargin)
	local top = ground.Position.Y + ground.Size.Y / 2
	for _ = 1, 12 do
		local x = ground.Position.X + (math.random() * 2 - 1) * half.X
		local z = ground.Position.Z + (math.random() * 2 - 1) * half.Z
		local clear = true
		for _, c in plot:GetChildren() do
			if string.sub(c.Name, 1, 9) == "Pedestal_" and c:IsA("BasePart") then
				if Vector3.new(c.Position.X - x, 0, c.Position.Z - z).Magnitude < Hollow.PedestalClear then
					clear = false
					break
				end
			end
		end
		if clear then
			return Vector3.new(x, top, z)
		end
	end
	return nil
end

-- A small floating label over a pet (its name, or a heart after a cuddle).
local function tag(model: any, name: string, text: string, color: Color3, height: number): any
	local core: any = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	if core == nil then
		return nil
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = name
	gui.Size = UDim2.fromOffset(150, 28)
	gui.StudsOffsetWorldSpace = Vector3.new(0, height, 0)
	gui.MaxDistance = PetGrow.NameTagDistance
	gui.Adornee = core
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
	label.TextSize = 18
	label.TextColor3 = color
	label.TextStrokeTransparency = 0.2
	label.TextStrokeColor3 = Color3.fromRGB(30, 20, 50)
	label.Text = text
	label.Parent = gui
	gui.Parent = core
	return gui
end

local function makePet(home: Home, id: string, petName: string?): Pet?
	local models = ReplicatedStorage:FindFirstChild("Models")
	local folder = if models then models:FindFirstChild("Creatures") else nil
	local template = if folder then folder:FindFirstChild(id) else nil
	local start = randomSpot(home.plot)
	if template == nil or not template:IsA("Model") or start == nil then
		return nil
	end
	local copy: any = template:Clone()
	CollectionService:RemoveTag(copy, CarryConfig.Tag)
	for _, d in copy:GetDescendants() do
		CollectionService:RemoveTag(d, CarryConfig.Tag)
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
		end
	end
	pcall(function()
		copy:ScaleTo(copy:GetScale() * Hollow.Scale)
	end)
	copy.Name = `Hollow_{id}`
	local cf, size = copy:GetBoundingBox()
	local lift = copy:GetPivot().Position.Y - (cf.Position.Y - size.Y / 2) -- pivot height above its lowest point
	local yaw = math.random() * math.pi * 2
	copy:PivotTo(CFrame.new(start + Vector3.new(0, lift, 0)) * CFrame.Angles(0, yaw, 0))
	copy.Parent = home.folder
	if petName and petName ~= "" then
		tag(copy, "NameTag", petName, Color3.fromRGB(255, 246, 210), size.Y / 2 + 0.9)
	end
	return { model = copy, id = id, pos = start, goal = start, waitUntil = os.clock() + math.random() * 2, yaw = yaw, lift = lift, phase = math.random() * 10, joyUntil = 0 }
end

local function clearHome(plot: any)
	local home = homes[plot]
	if home then
		home.folder:Destroy()
		homes[plot] = nil
	end
end

-- Builds (or rebuilds when the list changed) the pets of one plot.
local function syncHome(plot: any)
	local list = plot:GetAttribute("HollowPets")
	if type(list) ~= "string" or list == "" then
		clearHome(plot)
		return
	end
	local names = plot:GetAttribute("HollowNames")
	local nameList: { string } = if type(names) == "string" then string.split(names, ",") else {}
	local key = `{list}|{if type(names) == "string" then names else ""}`
	local home = homes[plot]
	if home and home.list == key then
		return
	end
	clearHome(plot)
	local folder = Instance.new("Folder")
	folder.Name = `Hollow_{plot.Name}`
	folder.Parent = Workspace
	local newHome: Home = { plot = plot, list = key, folder = folder, pets = {} }
	for i, id in string.split(list, ",") do
		local pet = makePet(newHome, id, nameList[i])
		if pet then
			table.insert(newHome.pets, pet)
		end
	end
	homes[plot] = newHome
end

-- The daily cuddle (plot attribute CuddledAt, set by ShowcaseService): every pet on the plot hops with a heart for a moment.
local function cuddle(plot: any)
	local home = homes[plot]
	if home == nil then
		return
	end
	local now = os.clock()
	for _, pet in home.pets do
		pet.joyUntil = now + PetGrow.Cuddle.HopSeconds
		local _, size = pet.model:GetBoundingBox()
		local heart = tag(pet.model, "Heart", "\u{2665}", Color3.fromRGB(255, 120, 160), size.Y / 2 + 2.2)
		if heart then
			task.delay(PetGrow.Cuddle.HopSeconds, function()
				heart:Destroy()
			end)
		end
	end
end

local function step(dt: number)
	local now = os.clock()
	for _, home in homes do
		for _, pet in home.pets do
			local offset = Vector3.new(pet.goal.X - pet.pos.X, 0, pet.goal.Z - pet.pos.Z)
			local hop = 0
			if now < pet.joyUntil then
				pet.phase += dt * 12
				hop = math.abs(math.sin(pet.phase)) * Hollow.HopHeight * 3 -- happy hops on the spot
			elseif now < pet.waitUntil then
				-- resting: stands still
			elseif offset.Magnitude < 0.3 then
				pet.waitUntil = now + Hollow.Pause[1] + math.random() * (Hollow.Pause[2] - Hollow.Pause[1])
				pet.goal = randomSpot(home.plot) or pet.pos
			else
				local stepLen = math.min(offset.Magnitude, Hollow.Speed * dt)
				pet.pos += offset.Unit * stepLen
				pet.yaw = math.atan2(-offset.X, -offset.Z)
				pet.phase += dt * 9
				hop = math.abs(math.sin(pet.phase)) * Hollow.HopHeight
			end
			pet.model:PivotTo(CFrame.new(pet.pos + Vector3.new(0, pet.lift + hop, 0)) * CFrame.Angles(0, pet.yaw, 0))
		end
	end
end

-- Every half second: plots near the camera get their pets, far ones put them away.
local function refresh()
	local camera = Workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else Vector3.zero
	for _, plot in plots() do
		if not watched[plot] then
			watched[plot] = true
			plot:GetAttributeChangedSignal("CuddledAt"):Connect(function()
				cuddle(plot)
			end)
		end
		local ground = plot:FindFirstChild("Ground")
		local near = ground ~= nil and ground:IsA("BasePart") and (ground.Position - eye).Magnitude <= Hollow.ViewDistance
		if near then
			syncHome(plot)
		else
			clearHome(plot)
		end
	end
end

-- Init: nothing to set up. Must not yield.
function HollowController:Init() end

-- Start: the wander loop. Must not yield.
function HollowController:Start()
	task.spawn(function()
		while true do
			refresh()
			task.wait(0.5)
		end
	end)
	RunService.RenderStepped:Connect(step)
end

return HollowController
