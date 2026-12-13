--!strict
-- PackController: the lobby Squad button and its panel with two tabs (Config/Extras.Friends, Config/Squad).
--   * Squad tab: your squad (names, Ready ticks, your Ready button, where the squad goes and the leader's Change button, Leave) and
--     every other dog in the lobby with an Invite button. When everyone is ready the whole squad goes in together (SquadService).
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
local SquadConfig = require(ReplicatedStorage.Shared.Config.Squad)
local Progression = require(ReplicatedStorage.Shared.Config.Progression)
local MapPlaces = require(ReplicatedStorage.Shared.Pets.MapPlaces)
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
local mode = "Squad" -- which tab is open: "Squad" or "Friends"
local tabButtons: { [string]: any } = {}
local refresh: () -> ()
local INVITED_FOR = 20 -- seconds the Invited tag stays (Config/Squad.InviteSeconds)
local invitedAt: { [number]: number } = {}
local squadInfo: any = { names = {}, ready = {} } -- the last SquadChanged (map, leader, going)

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

-- The Squad tab: your squad first, then every other dog in the lobby with Invite.
local function refreshSquad()
	local mySquad = player:GetAttribute("Squad")
	local count = 0
	if type(mySquad) == "string" then
		count += 1
		local head = row("Your squad", `Up to {SquadConfig.MaxSize} dogs go in together`, count)
		local leave = smallButton(head, "Leave", Color3.fromRGB(180, 70, 70))
		leave.Activated:Connect(function()
			Net.Client.fire("RequestSquadLeave")
			task.delay(0.3, refresh)
		end)
		-- where the squad goes: the leader can change it
		count += 1
		local mapId = if type(squadInfo.map) == "string" then squadInfo.map else MapPlaces.Portals[1]
		local mapDef = Progression.MapById[mapId]
		local leader = squadInfo.leader == player.UserId
		local going = type(squadInfo.going) == "number" and squadInfo.going > Workspace:GetServerTimeNow() - 0.5
		local where = row(`Going to: {if mapDef then mapDef.Name else mapId}`, if going then "Everyone's ready! Going in together..." elseif leader then "You pick the map" else "Your squad leader picks the map", count)
		if leader and not going then
			local change = smallButton(where, "Change", BLUE)
			change.Activated:Connect(function()
				local i = table.find(MapPlaces.Portals, mapId) or 0
				Net.Client.fire("RequestSquadMap", MapPlaces.Portals[i % #MapPlaces.Portals + 1])
			end)
		end
		for _, other in Players:GetPlayers() do
			if other:GetAttribute("Squad") == mySquad then
				count += 1
				local inMap = other:GetAttribute("InMap") == true
				local ready = inMap or other:GetAttribute("SquadReady") == true
				local r = row(if other == player then `{other.DisplayName} (you)` else other.DisplayName, if inMap then "In the portal: ready!" elseif ready then "Ready!" else "Not ready yet", count)
				if other == player and not inMap then
					-- your own Ready button: green when you are ready (press again to take it back)
					local b = smallButton(r, if ready then "Ready ✓" else "Ready", if ready then GREEN else Color3.fromRGB(200, 140, 40))
					b.Activated:Connect(function()
						Net.Client.fire("RequestSquadReady", not ready)
					end)
				else
					local tag = label(r, if ready then "Ready ✓" else "...", 18, if ready then GREEN else SOFT, UDim2.new(1, -118, 0, 0), UDim2.fromOffset(110, 52))
					tag.TextXAlignment = Enum.TextXAlignment.Center
				end
			end
		end
		count += 1
		local gap = row("Everyone presses Ready, then you all go in together", "Or walk into the portal: that counts as ready too", count)
		gap.BackgroundTransparency = 1
	end
	local others = 0
	for _, other in Players:GetPlayers() do
		if other ~= player and (type(mySquad) ~= "string" or other:GetAttribute("Squad") ~= mySquad) then
			others += 1
			count += 1
			local inSquad = other:GetAttribute("Squad") ~= nil
			local busy = other:GetAttribute("InMap") == true
			local r = row(other.DisplayName, if busy then "Out on a night" elseif inSquad then "Already in a squad" else "In the lobby", count)
			if not busy and not inSquad then
				local asked = os.clock() - (invitedAt[other.UserId] or -100) < INVITED_FOR
				local b = smallButton(r, if asked then "Invited" else "Invite", if asked then Color3.fromRGB(90, 80, 120) else GREEN)
				b.Activated:Connect(function()
					invitedAt[other.UserId] = os.clock()
					b.Text = "Invited"
					b.BackgroundColor3 = Color3.fromRGB(90, 80, 120)
					Net.Client.fire("RequestSquadInvite", other.UserId)
				end)
			end
		end
	end
	status.Text = if others == 0 and type(mySquad) ~= "string" then "Nobody else is here yet. Use the Friends tab to invite friends!" else ""
	loading = false
end

-- Friends already in this server first, then friends playing in other servers (Roblox's online list).
function refresh()
	if list == nil or loading then
		return
	end
	loading = true
	for _, child in list:GetChildren() do
		if not child:IsA("UIListLayout") then
			child:Destroy()
		end
	end
	for name, tab in tabButtons do
		tab.BackgroundColor3 = if name == mode then GOLD else BLUE
		tab.TextColor3 = if name == mode then Color3.fromRGB(30, 20, 50) else Color3.new(1, 1, 1)
	end
	if mode == "Squad" then
		refreshSquad()
		return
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
	b.Text = "Squad"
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
		VoxelUI.titlePlate(p, "SQUAD", "friends", 300)
	else
		label(p, "SQUAD", 30, GOLD, UDim2.fromOffset(18, 8), UDim2.new(1, -80, 0, 36), Enum.TextXAlignment.Left)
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

	-- the two tabs
	local tabs: any = Instance.new("Frame")
	tabs.BackgroundTransparency = 1
	tabs.Size = UDim2.new(1, 0, 0, 40)
	tabs.Parent = body
	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.Padding = UDim.new(0, 10)
	tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tabLayout.Parent = tabs
	for order, name in { "Squad", "Friends" } do
		local t: any = Instance.new("TextButton")
		t.LayoutOrder = order
		t.Name = name .. "Tab"
		t.Size = UDim2.fromOffset(150, 40)
		t.FontFace = FONT
		t.TextSize = 20
		t.Text = name
		t:SetAttribute("Vox", "none")
		round(t, 8)
		t.Parent = tabs
		tabButtons[name] = t
	end
	local friendsHead: any = Instance.new("Frame")
	friendsHead.Name = "FriendsHead"
	friendsHead.BackgroundTransparency = 1
	friendsHead.Position = UDim2.fromOffset(0, 48)
	friendsHead.Size = UDim2.new(1, 0, 0, 100)
	friendsHead.Visible = false
	friendsHead.Parent = body

	local per = math.floor(Extras.Friends.PerPal * 100 + 0.5)
	label(friendsHead, `Play with friends! +{per}% coins for each friend in your squad (up to +{per * Extras.Friends.MaxPals}%).`, 16, GOLD, UDim2.fromOffset(0, 0), UDim2.new(1, 0, 0, 40))

	local invite: any = Instance.new("TextButton")
	invite.Name = "InviteFriends"
	invite.AnchorPoint = Vector2.new(0.5, 0)
	invite.Position = UDim2.new(0.5, 0, 0, 44)
	invite.Size = UDim2.fromOffset(260, 44)
	invite.Size = UDim2.fromOffset(260, 52)
	invite.FontFace = FONT
	invite.TextSize = 20
	invite.TextColor3 = Color3.new(1, 1, 1)
	invite.BackgroundColor3 = BLUE
	invite.Text = "Invite friends"
	round(invite, 8)
	invite.Parent = friendsHead
	invite.Activated:Connect(function()
		pcall(function()
			local SocialService: any = (game :: any):GetService("SocialService")
			if SocialService:CanSendGameInviteAsync(player) then
				SocialService:PromptGameInvite(player)
			end
		end)
	end)

	label(friendsHead, "Friends playing now", 17, Color3.new(1, 1, 1), UDim2.fromOffset(0, 80), UDim2.new(1, 0, 0, 20), Enum.TextXAlignment.Left)
	local scroll: any = Instance.new("ScrollingFrame")
	scroll.Position = UDim2.fromOffset(0, 52)
	scroll.Size = UDim2.new(1, 0, 1, -52)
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
	status = label(body, "", 16, SOFT, UDim2.fromOffset(0, 70), UDim2.new(1, -8, 0, 40))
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

	local function setMode(name: string)
		mode = name
		friendsHead.Visible = name == "Friends"
		scroll.Position = UDim2.fromOffset(0, if name == "Friends" then 152 else 52)
		scroll.Size = UDim2.new(1, 0, 1, if name == "Friends" then -152 else -52)
		status.Position = UDim2.fromOffset(0, if name == "Friends" then 170 else 70)
		loading = false
		task.spawn(refresh)
	end
	for name, t in tabButtons do
		t.Activated:Connect(function()
			setMode(name)
		end)
	end
	-- the Squad tab follows the squads, who is ready and who is in a portal
	Net.Client.on("SquadChanged", function(info: any)
		squadInfo = info or { names = {}, ready = {} }
		if p.Visible and mode == "Squad" then
			task.defer(refresh)
		end
	end)
	local function watch(other: Player)
		for _, attr in { "Squad", "InMap", "SquadReady" } do
			other:GetAttributeChangedSignal(attr):Connect(function()
				if p.Visible and mode == "Squad" then
					task.defer(refresh)
				end
			end)
		end
	end
	for _, other in Players:GetPlayers() do
		watch(other)
	end
	Players.PlayerAdded:Connect(watch)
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
