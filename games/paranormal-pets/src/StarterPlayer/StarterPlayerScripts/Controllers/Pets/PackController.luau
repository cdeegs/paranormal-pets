--!strict
-- PackController: the lobby Friends button and panel (Config/Extras.Friends).
--   * Invite friends (the Roblox invite box).
--   * Friends playing Paranormal Pets right now, each with a Join button (asks the server: RequestJoinFriend).
--   * Friends already in this server, and the Pack bonus: more coins for every real friend in your squad.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Extras = require(ReplicatedStorage.Shared.Config.Extras)
local Onboarding = require(ReplicatedStorage.Shared.Config.Onboarding)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local VoxelUI = require(ReplicatedStorage.Shared.UI.VoxelUI)

local PackController = {}

local player = Players.LocalPlayer
local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
local GOLD = Color3.fromRGB(255, 214, 90)
local PANEL = Color3.fromRGB(42, 27, 71)
local ROW = Color3.fromRGB(59, 39, 99)
local GREEN = Color3.fromRGB(70, 170, 90)
local BLUE = Color3.fromRGB(60, 110, 190)
local SOFT = Color3.fromRGB(200, 205, 225)

local button: any = nil
local panel: any = nil
local list: any = nil
local status: any = nil
local loading = false

local function label(parent: any, text: string, size: number, color: Color3, pos: UDim2, extent: UDim2, align: Enum.TextXAlignment?): any
	local l: any = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.FontFace = FONT
	l.Text = text
	l.TextSize = size
	l.TextColor3 = color
	l.TextWrapped = true
	l.TextXAlignment = align or Enum.TextXAlignment.Center
	l.Position = pos
	l.Size = extent
	l.Parent = parent
	return l
end

local function round(inst: any, radius: number, stroke: Color3?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, math.min(radius, 6))
	c.Parent = inst
	local s: any = Instance.new("UIStroke")
	s.Color = stroke or Color3.fromRGB(20, 12, 36)
	s.Thickness = if stroke then 3 else 2
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
end

local function inLobby(): boolean
	return player:GetAttribute("InMap") ~= true
end

local function smallButton(parent: any, text: string, color: Color3): any
	local b: any = Instance.new("TextButton")
	b.AnchorPoint = Vector2.new(1, 0.5)
	b.Position = UDim2.new(1, -8, 0.5, 0)
	b.Size = UDim2.fromOffset(110, 40)
	b.FontFace = FONT
	b.TextSize = 18
	b.TextColor3 = Color3.new(1, 1, 1)
	b.BackgroundColor3 = color
	b.Text = text
	round(b, 6)
	b.Parent = parent
	return b
end

local function row(name: string, note: string, order: number): any
	local r: any = Instance.new("Frame")
	r.Size = UDim2.new(1, -8, 0, 52)
	r.BackgroundColor3 = ROW
	r.LayoutOrder = order
	round(r, 6)
	r.Parent = list
	label(r, name, 18, Color3.new(1, 1, 1), UDim2.fromOffset(12, 4), UDim2.new(1, -140, 0, 24), Enum.TextXAlignment.Left)
	label(r, note, 13, SOFT, UDim2.fromOffset(12, 28), UDim2.new(1, -140, 0, 18), Enum.TextXAlignment.Left)
	return r
end

-- Friends already in this server first, then friends playing in other servers (Roblox's online list).
local function refresh()
	if list == nil or loading then
		return
	end
	loading = true
	for _, child in list:GetChildren() do
		if not child:IsA("UIListLayout") then
			child:Destroy()
		end
	end
	status.Text = "Looking for your friends..."
	local count = 0
	local here: { [number]: boolean } = {}
	for _, other in Players:GetPlayers() do
		if other ~= player then
			local ok, yes = pcall(function()
				return player:IsFriendsWith(other.UserId)
			end)
			if ok and yes then
				here[other.UserId] = true
				count += 1
				local r = row(other.DisplayName, if other:GetAttribute("InMap") == true then "Here! Out on a night now" else "Here! In the lobby", count)
				local tag = label(r, "Here!", 18, GREEN, UDim2.new(1, -118, 0, 0), UDim2.fromOffset(110, 52))
				tag.TextXAlignment = Enum.TextXAlignment.Center
			end
		end
	end
	local ok, online = pcall(function()
		return player:GetFriendsOnline(200)
	end)
	if ok and type(online) == "table" then
		for _, f in online do
			if f.PlaceId == game.PlaceId and not here[f.VisitorId] and f.GameId ~= game.JobId then
				count += 1
				local r = row(f.DisplayName or f.UserName or "Friend", "Playing Paranormal Pets", count)
				local join = smallButton(r, "Join", GREEN)
				local id = f.VisitorId
				join.Activated:Connect(function()
					join.Text = "..."
					Net.Client.fire("RequestJoinFriend", id)
				end)
			end
		end
	end
	if count == 0 then
		status.Text = "No friends playing right now. Invite some!"
	else
		status.Text = ""
	end
	loading = false
end

local function sync()
	if button == nil then
		return
	end
	button.Visible = inLobby()
	if panel.Visible and not button.Visible then
		panel.Visible = false
	end
end

-- Start: builds the button and panel. May yield.
function PackController:Start()
	local gui: any = Instance.new("ScreenGui")
	gui.Name = "Pack"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 21
	gui.Parent = player:WaitForChild("PlayerGui")

	local b: any = Instance.new("TextButton")
	b.Name = "FriendsButton"
	b.AnchorPoint = Vector2.new(0, 1)
	b.Position = UDim2.new(0, 12, 1, -138)
	b.Size = UDim2.fromOffset(200, 52)
	b.BackgroundColor3 = BLUE
	b.FontFace = FONT
	b.Text = "Friends"
	b.TextSize = 18
	b.TextColor3 = Color3.new(1, 1, 1)
	b:SetAttribute("VoxIcon", "friends")
	round(b, 10)
	b.Parent = gui
	button = b
	if UserInputService.TouchEnabled then
		local s = Onboarding.PhoneButtonScale
		b.AnchorPoint = Vector2.new(0, 0)
		b.Size = UDim2.fromOffset(math.floor(200 * s), math.floor(60 * s))
		b.Position = UDim2.new(0, 12, 0.2, 1 * math.floor(60 * s + 10))
	end

	local p: any = Instance.new("Frame")
	p.Name = "Panel"
	p.AnchorPoint = Vector2.new(0.5, 0.5)
	p.Position = UDim2.fromScale(0.5, 0.5)
	p.Size = UDim2.fromOffset(560, 480)
	p.BackgroundColor3 = PANEL
	p.Visible = false
	p.Parent = gui
	round(p, 14, Color3.fromRGB(60, 255, 208))
	panel = p
	if VoxelUI.ready() then
		p:SetAttribute("Vox", "panel")
		VoxelUI.titlePlate(p, "FRIENDS", "friends", 300)
	else
		label(p, "FRIENDS", 30, GOLD, UDim2.fromOffset(18, 8), UDim2.new(1, -80, 0, 36), Enum.TextXAlignment.Left)
	end
	local close: any = Instance.new("TextButton")
	close.Name = "Close"
	close.Text = if VoxelUI.ready() then "" else "X"
	close.FontFace = FONT
	close.TextSize = 20
	close.TextColor3 = Color3.new(1, 1, 1)
	close.BackgroundColor3 = Color3.fromRGB(120, 60, 60)
	close:SetAttribute("VoxColor", "red")
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -14, 0, -6)
	close.Size = UDim2.fromOffset(56, 50)
	close.ZIndex = 6
	close.Parent = p

	local body: any = Instance.new("Frame")
	body.BackgroundTransparency = 1
	body.Position = UDim2.fromOffset(20, 64)
	body.Size = UDim2.new(1, -40, 1, -76)
	body.Parent = p

	local per = math.floor(Extras.Friends.PerPal * 100 + 0.5)
	label(body, `Play with friends! +{per}% coins for each friend in your squad (up to +{per * Extras.Friends.MaxPals}%).`, 16, GOLD, UDim2.fromOffset(0, 0), UDim2.new(1, 0, 0, 40))

	local invite: any = Instance.new("TextButton")
	invite.Name = "InviteFriends"
	invite.AnchorPoint = Vector2.new(0.5, 0)
	invite.Position = UDim2.new(0.5, 0, 0, 46)
	invite.Size = UDim2.fromOffset(260, 52)
	invite.FontFace = FONT
	invite.TextSize = 20
	invite.TextColor3 = Color3.new(1, 1, 1)
	invite.BackgroundColor3 = BLUE
	invite.Text = "Invite friends"
	round(invite, 8)
	invite.Parent = body
	invite.Activated:Connect(function()
		pcall(function()
			local SocialService: any = (game :: any):GetService("SocialService")
			if SocialService:CanSendGameInviteAsync(player) then
				SocialService:PromptGameInvite(player)
			end
		end)
	end)

	label(body, "Friends playing now", 17, Color3.new(1, 1, 1), UDim2.fromOffset(0, 108), UDim2.new(1, 0, 0, 22), Enum.TextXAlignment.Left)
	local scroll: any = Instance.new("ScrollingFrame")
	scroll.Position = UDim2.fromOffset(0, 134)
	scroll.Size = UDim2.new(1, 0, 1, -134)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 8
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new()
	scroll:SetAttribute("Vox", "none")
	scroll.Parent = body
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = scroll
	list = scroll
	status = label(body, "", 16, SOFT, UDim2.fromOffset(0, 150), UDim2.new(1, -8, 0, 40))
	status.Name = "Status"

	-- phones: the panel shrinks to fit the screen
	local scale = Instance.new("UIScale")
	scale.Parent = p
	local function fit()
		local cam = Workspace.CurrentCamera
		local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
		scale.Scale = math.min(1, (vp.X - 20) / 560, (vp.Y - 40) / 480)
	end
	fit()
	if Workspace.CurrentCamera then
		Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	end

	b.Activated:Connect(function()
		p.Visible = not p.Visible and inLobby()
		if p.Visible then
			task.spawn(refresh)
		end
	end)
	close.Activated:Connect(function()
		p.Visible = false
	end)
	player:GetAttributeChangedSignal("InMap"):Connect(sync)
	Players.PlayerAdded:Connect(function()
		if p.Visible then
			task.defer(refresh)
		end
	end)
	Players.PlayerRemoving:Connect(function()
		if p.Visible then
			task.defer(refresh)
		end
	end)
	sync()
end

return PackController
