--!strict
-- SquadService: squads made in the lobby (Config/Squad). Each squad is a list of players; every member carries the player attribute
-- Squad (a text id) and the Workspace never needs to know. The night waits for squad mates (ExpeditionService asks waitingFor()).
--   * The Squad tab (Pets/PackController) lists the dogs in the lobby; Invite sends them a card (RequestSquadInvite -> SquadInvite).
--   * RequestSquadAnswer(fromUserId, yes) joins the inviter's squad (making one if needed). RequestSquadLeave leaves.
--   * Squad members get SquadChanged({ names, ready, map, leader, going }) whenever the squad, who is ready or who is in the map changes.
--   * RequestSquadReady(on): the Ready button (player attribute SquadReady). When every dog in the squad is ready (pressed Ready, or
--     already in the map), a Config.GoSeconds countdown runs and then LobbyService.enter puts the rest of them in, together.
--   * RequestSquadMap(mapId): the leader (the first dog in the squad) picks the map; only a map everyone has unlocked.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.Squad)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local MapPlaces = require(ReplicatedStorage.Shared.Pets.MapPlaces)
local LobbyService = require(script.Parent.LobbyService)

local SquadService = {}

local squads: { [string]: { Player } } = {}
local invites: { [Player]: { [number]: number } } = {} -- invitee -> inviter userId -> os.clock() sent
local nextId = 0
local waitStarted: number? = nil
local lastNudge = 0
local squadMap: { [string]: string } = {} -- squad id -> the map the leader picked
local goingAt: { [string]: number } = {} -- squad id -> server time it goes in (everyone pressed Ready)

local function notify(player: Player, text: string, kind: string?)
	Net.Server.fire(player, "Notify", text, kind or "Info")
end

local function squadOf(player: Player): ({ Player }?, string?)
	local id = player:GetAttribute("Squad")
	if type(id) == "string" and squads[id] then
		return squads[id], id
	end
	return nil, nil
end

local function isReady(p: Player): boolean
	return p:GetAttribute("SquadReady") == true or p:GetAttribute("InMap") == true
end

-- The map the squad goes to: where its dogs already are, else the leader's pick, else the first map everyone has unlocked.
local function mapOf(id: string): string
	local list = squads[id] or {}
	for _, p in list do
		if p:GetAttribute("InMap") == true then
			return MapPlaces.runMap()
		end
	end
	local picked = squadMap[id]
	if picked then
		return picked
	end
	for _, mapId in MapPlaces.Portals do
		local all = true
		for _, p in list do
			if not LobbyService.canEnter(p, mapId) then
				all = false
			end
		end
		if all then
			return mapId
		end
	end
	return MapPlaces.Portals[1]
end

-- Sends every member the list of names, who is ready, where the squad goes, who picks it and when it goes in.
local function publish(id: string)
	local list = squads[id]
	if list == nil then
		return
	end
	local names, ready = {}, {}
	for _, p in list do
		table.insert(names, p.DisplayName)
		table.insert(ready, isReady(p))
	end
	local info = { names = names, ready = ready, map = mapOf(id), leader = if list[1] then list[1].UserId else 0, going = goingAt[id] }
	for _, p in list do
		Net.Server.fire(p, "SquadChanged", info)
	end
end

-- Everyone ready? Then count down and send the whole squad in together. Anyone un-readying (or leaving) calls it off.
local function checkGo(id: string)
	local list = squads[id]
	if list == nil then
		goingAt[id] = nil
		return
	end
	local state = Workspace:GetAttribute("RunState")
	local all = #list >= 2 and (state == "Lobby" or state == "Countdown")
	local anyLobby = false
	for _, p in list do
		if not isReady(p) then
			all = false
		end
		if p:GetAttribute("InMap") ~= true then
			anyLobby = true
		end
	end
	if not all or not anyLobby then
		if goingAt[id] then
			goingAt[id] = nil
			publish(id)
		end
		return
	end
	if goingAt[id] then
		return
	end
	local stamp = Workspace:GetServerTimeNow() + Config.GoSeconds
	goingAt[id] = stamp
	for _, p in list do
		notify(p, "Everyone's ready! Going in together...", "Reward")
	end
	publish(id)
	task.delay(Config.GoSeconds, function()
		if goingAt[id] ~= stamp or squads[id] == nil then
			return
		end
		goingAt[id] = nil
		local mapId = mapOf(id)
		for _, p in squads[id] do
			if p.Parent and p:GetAttribute("InMap") ~= true and p:GetAttribute("SquadReady") == true then
				LobbyService.enter(p, mapId)
			end
		end
		publish(id)
	end)
end

local function leave(player: Player)
	local list, id = squadOf(player)
	player:SetAttribute("Squad", nil)
	player:SetAttribute("SquadReady", nil)
	if list == nil or id == nil then
		Net.Server.fire(player, "SquadChanged", { names = {}, ready = {} })
		return
	end
	local i = table.find(list, player)
	if i then
		table.remove(list, i)
	end
	Net.Server.fire(player, "SquadChanged", { names = {}, ready = {} })
	if #list <= 1 then
		for _, p in list do
			p:SetAttribute("Squad", nil)
			p:SetAttribute("SquadReady", nil)
			Net.Server.fire(p, "SquadChanged", { names = {}, ready = {} })
			if p.Parent then
				notify(p, `{player.DisplayName} left your squad.`)
			end
		end
		squads[id] = nil
		squadMap[id] = nil
		goingAt[id] = nil
	else
		for _, p in list do
			notify(p, `{player.DisplayName} left your squad.`)
		end
		goingAt[id] = nil -- the countdown starts again once everyone left is ready
		publish(id)
		checkGo(id)
	end
end

local function join(player: Player, leader: Player)
	if player == leader then
		return
	end
	local mine = squadOf(player)
	local theirs, id = squadOf(leader)
	if mine and mine == theirs then
		return
	end
	if mine then
		leave(player)
	end
	if theirs == nil then
		nextId += 1
		id = "S" .. nextId
		theirs = { leader }
		squads[id :: string] = theirs
		leader:SetAttribute("Squad", id)
	end
	local list = theirs :: { Player }
	if #list >= Config.MaxSize then
		notify(player, "That squad is full!")
		return
	end
	table.insert(list, player)
	player:SetAttribute("Squad", id)
	player:SetAttribute("SquadReady", nil)
	goingAt[id :: string] = nil
	for _, p in list do
		notify(p, `{player.DisplayName} joined the squad! Press Ready when you're set.`, "Reward")
	end
	publish(id :: string)
end

local function inLobby(player: Player): boolean
	return player:GetAttribute("InMap") ~= true
end

-- One dog asks another to join its squad (from the Squad tab). Both must be in the lobby.
local function invite(by: Player, target: Player)
	if by == target or not inLobby(by) or not inLobby(target) then
		return
	end
	local a, b = squadOf(by), squadOf(target)
	if a and a == b then
		notify(by, `{target.DisplayName} is already in your squad.`)
		return
	end
	invites[target] = invites[target] or {}
	;(invites[target] :: any)[by.UserId] = os.clock()
	Net.Server.fire(target, "SquadInvite", by.UserId, by.DisplayName)
	notify(by, `Asked {target.DisplayName} to join your squad...`)
end

-- How many squad mates of the dogs already in the map are still in the lobby, and their names.
function SquadService.waiting(): (number, { Player })
	local out: { Player } = {}
	for _, list in squads do
		local anyIn = false
		for _, p in list do
			if p:GetAttribute("InMap") == true then
				anyIn = true
			end
		end
		if anyIn then
			for _, p in list do
				if p.Parent and p:GetAttribute("InMap") ~= true then
					table.insert(out, p)
				end
			end
		end
	end
	return #out, out
end

-- True while the night should wait for squad mates (called by ExpeditionService during the countdown). After Config.MaxWait it
-- gives up and the night starts.
function SquadService.holdCountdown(): boolean
	local n, list = SquadService.waiting()
	local now = os.clock()
	if n == 0 then
		waitStarted = nil
		return false
	end
	waitStarted = waitStarted or now
	if now - (waitStarted :: number) > Config.MaxWait then
		return false
	end
	if now - lastNudge >= Config.NudgeEvery then
		lastNudge = now
		for _, p in list do
			notify(p, "Your squad is waiting! Step into their portal to get ready.", "Alert")
		end
	end
	return true
end

function SquadService:Init()
	Net.Server.on("RequestSquadAnswer", Remotes.RequestSquadAnswer, function(player: Player, fromUserId: number, yes: boolean)
		local mine = invites[player]
		local sent = if mine then mine[fromUserId] else nil
		if mine then
			mine[fromUserId] = nil
		end
		if not yes or sent == nil or os.clock() - sent > Config.InviteSeconds + 5 then
			return
		end
		local leader = Players:GetPlayerByUserId(fromUserId)
		if leader and inLobby(leader) and inLobby(player) then
			join(player, leader)
		end
	end)
	Net.Server.on("RequestSquadInvite", Remotes.RequestSquadInvite, function(player: Player, userId: number)
		local target = Players:GetPlayerByUserId(userId)
		if target then
			invite(player, target)
		end
	end)
	Net.Server.on("RequestSquadLeave", Remotes.RequestSquadLeave, function(player: Player)
		if inLobby(player) then
			leave(player)
		end
	end)
	Net.Server.on("RequestSquadReady", Remotes.RequestSquadReady, function(player: Player, on: boolean)
		local _, id = squadOf(player)
		if id == nil or not inLobby(player) then
			return
		end
		player:SetAttribute("SquadReady", if on then true else nil)
		publish(id)
		checkGo(id)
	end)
	Net.Server.on("RequestSquadMap", Remotes.RequestSquadMap, function(player: Player, mapId: string)
		local list, id = squadOf(player)
		if list == nil or id == nil or list[1] ~= player or not inLobby(player) then
			return
		end
		for _, p in list do
			if p:GetAttribute("InMap") == true then
				return -- part of the squad is already out there: that map it is
			end
			if not LobbyService.canEnter(p, mapId) then
				notify(player, `{p.DisplayName} hasn't unlocked that map yet.`)
				return
			end
		end
		squadMap[id] = mapId
		goingAt[id] = nil
		for _, p in list do
			p:SetAttribute("SquadReady", nil) -- a new map: everyone readies up again
		end
		publish(id)
	end)
end

function SquadService:Start()
	local function onPlayer(player: Player)
		player:GetAttributeChangedSignal("InMap"):Connect(function()
			if player:GetAttribute("InMap") == true then
				player:SetAttribute("SquadReady", nil)
			end
			local _, id = squadOf(player)
			if id then
				publish(id)
				checkGo(id)
			end
		end)
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, p in Players:GetPlayers() do
		onPlayer(p)
	end
	Players.PlayerRemoving:Connect(function(player)
		leave(player)
		invites[player] = nil
	end)
end

return SquadService
